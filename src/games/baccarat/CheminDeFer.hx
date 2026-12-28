// SPDX-License-Identifier: AGPL-3.0-or-later
package games.baccarat;

import cards.Card;
import games.PlayLog;
import games.baccarat.DealingShoe;
import games.baccarat.Tableau;

enum abstract CheminPhase(String) to String {
	/** `toAct` is offered the bank: `takeBank` or `declineBank`. **/
	var Offering = "offering";

	/** `toAct` answers the bank: `call`. **/
	var Calling = "calling";

	/** The bets are in: `deal`. **/
	var Ready = "ready";

	/** `toAct` plays the punters' hand: `draw`. **/
	var PunterTurn = "punter";

	/** `toAct` plays the bank's hand: `draw`. **/
	var BankerTurn = "banker";

	/** The hands are done: `settle`. **/
	var Showdown = "showdown";

	/** The bank won or tied, and `toAct` may play it again: `keepBank` or `passBank`. **/
	var Keeping = "keeping";
}

/** What a seat answers when a bank is up. **/
enum Call {
	/** The whole bank, alone. **/
	Banco;

	/** A part of it. **/
	Stake(amount:Int);

	Pass;
}

class CheminSeat {
	public final name:String;
	public var purse:Int;

	/** Chips against the bank. **/
	public var stake = 0;

	/** Commission this seat has paid beyond its exact 5%, in twentieths of a Sovereign. It counts toward the next. **/
	public var paidAhead = 0;

	/** What it last said or did, for the table to show. **/
	public var said = "";

	/** What a house player sits down with, and buys again when they run out. **/
	public final buyIn:Int;

	public function new(name:String, purse:Int) {
		this.name = name;
		this.purse = buyIn = purse;
	}
}

/**
	Chemin de fer (§6.4): six decks, and the players hold the bank in turn. Seats run counterclockwise, the way the
	bank does, so the next seat is the one to the right; seat 0 is the player. The rules are the classic ones as
	pagat.com gives them, with the table's limits on top:

	- The banker puts up 5 to 50. From the banker's right on, each of the others may call banco (the whole bank,
	  alone), stake a part of what's left, or pass; a banco sends the parts back. Whoever has just lost a banco to
	  this bank may call it again before anyone else (banco suivi). What nobody covers goes back to the banker.
	- The largest stake plays the punters' hand, the first to the banker's right among equals. It draws on 0 to 4,
	  stands on 6 and 7 and chooses on 5; if nobody else has bet, as after a banco, it only has to draw on 0. The
	  banker follows the third-card table, except with 3 against a 9 and 5 against a 4, where they choose (`Tableau`).
	  An 8 or 9 in two cards ends the coup.
	- The bank pays its losses and moves on. When it wins or ties, everything stays in it, except what would take it
	  over 50; the banker may add to it, or pass it on and take it all home. A passed bank goes to the first seat to
	  the right that puts up as much, and otherwise to the next in turn. If anyone else took it, the seat it skipped
	  comes next.
	- The house keeps 5% of what the bank wins, taken from the win in whole Sovereigns rounded up. What was rounded
	  is noted for that seat (`paidAhead`) and comes off its next commission, so in all a sitting costs exactly 5%
	  rounded up once, however the wins are cut up.
**/
class CheminDeFer {
	public static inline var DECKS = 6;
	public static inline var MIN_BANK = 5;
	public static inline var MAX_BANK = 50;

	/** Twentieths of a Sovereign, the unit commission is kept in. **/
	static inline var UNIT = 20;

	public final seats:Array<CheminSeat>;
	public var phase(default, null):CheminPhase = Offering;
	public var toAct(default, null) = -1;

	/** Whose bank it is, or -1 while it's being offered. **/
	public var banker(default, null) = -1;

	/** The chips in the bank. **/
	public var bank(default, null) = 0;

	/** The smallest bank the seat being asked may put up. **/
	public var least(default, null) = MIN_BANK;

	/** The offer has gone all round and nobody wanted it. **/
	public var offeredTwice(default, null) = false;

	/** The seat being asked has just lost a banco to this bank, and may call it again before the others. **/
	public var suivi(default, null) = false;

	/** Who plays for the punters, or -1. **/
	public var punter(default, null) = -1;

	public final punterCards:Array<Card> = [];
	public final bankerCards:Array<Card> = [];

	/** The card turned up and burned, when this coup opened a fresh shoe. **/
	public var burned(default, null):Null<Card> = null;

	/** The result of the last coup, once it's settled. `won` is what the bank won, or paid out below zero, and `fee` what the house kept of it. **/
	public var result(default, null):Null<{winner:Side, won:Int, fee:Int}> = null;

	/** Coups this banker has won in a row. **/
	public var wins(default, null) = 0;

	public var coup(default, null) = 0;

	/** Everything the house has kept, and everything the house players have bought on top of their first purses. **/
	public var houseTake(default, null) = 0;

	public var bought(default, null) = 0;

	final source:CardSource;

	/** Whose turn the bank is next. **/
	var turn:Int;

	/** Seats still to be asked. **/
	var asking:Array<Int> = [];

	/** Who called banco for this coup, or -1. **/
	var bancoBy = -1;

	/** Who lost a banco to this bank in the last coup, or tied when calling it again; or -1. **/
	var lostBanco = -1;

	/** The seat that has just passed a winning bank, and isn't asked to take it back; or -1. **/
	var retired = -1;

	public function new(source:CardSource, seats:Array<CheminSeat>, first:Int) {
		this.source = source;
		this.seats = seats;
		turn = first;
		offer(first, MIN_BANK);
	}

	/** Sets a purse when the player sits down with their wallet, or takes a marker. **/
	public function seatPurse(seat:Int, amount:Int):Void {
		if (amount < 0) throw 'seatPurse(): negative amount $amount';
		seats[seat].purse = amount;
	}

	inline function right(seat:Int):Int return (seat + 1) % seats.length;

	/** Every seat but `not`, from `from` on. **/
	function round(from:Int, not:Int):Array<Int>
		return [for (i in 0...seats.length) if ((from + i) % seats.length != not) (from + i) % seats.length];

	/** Chips `seat` has on the table: its stake, and the bank if it's theirs. **/
	public function atRisk(seat:Int):Int return seats[seat].stake + (seat == banker ? bank : 0);

	/** What's bet against the bank so far. **/
	public var covered(get, never):Int;

	function get_covered():Int {
		var sum = 0;
		for (s in seats) sum += s.stake;
		return sum;
	}

	/** What's still open. **/
	public var open(get, never):Int;

	inline function get_open():Int return bank - covered;

	// --- The bank changes hands -----------------------------------------------------

	function offer(from:Int, least:Int):Void {
		phase = Offering;
		this.least = least;
		banker = punter = lostBanco = -1;
		refill();
		wins = 0;
		asking = round(from, retired);
		offerNext();
	}

	/** A house player who can't open a bank any more quietly buys more chips. **/
	function refill():Void for (i in 1...seats.length) {
		var s = seats[i];
		if (i != banker && s.stake == 0 && s.purse < MIN_BANK) {
			s.purse += s.buyIn;
			bought += s.buyIn;
		}
	}

	/** Asks the next seat that can afford it. **/
	function offerNext():Void {
		while (asking.length > 0 && seats[asking[0]].purse < least) asking.shift();
		if (asking.length > 0) {
			toAct = asking[0];
			return;
		}
		// Nobody would match a passed bank, or nobody wants one at all: round again from whoever's turn it is.
		offeredTwice = least == MIN_BANK;
		offer(turn, MIN_BANK);
	}

	public function takeBank(stake:Int):Void {
		if (phase != Offering) throw 'No bank is offered now';
		var s = seats[toAct];
		if (stake < least || stake > MAX_BANK || stake > s.purse) throw 'A bank of $stake is not allowed (at least $least, purse ${s.purse})';
		banker = toAct;
		s.purse -= stake;
		bank = stake;
		s.said = 'Bank of $stake';
		PlayLog.play(banker, 'takes the bank for $stake');
		// A passed bank taken out of turn leaves the turn where it was.
		if (retired < 0 || banker == turn) turn = right(banker);
		retired = -1;
		offeredTwice = false;
		openCalls();
	}

	public function declineBank():Void {
		if (phase != Offering) throw 'No bank is offered now';
		seats[toAct].said = "No, thank you";
		PlayLog.play(toAct, "declines the bank");
		asking.shift();
		offerNext();
	}

	/** Plays the bank again with `stake` in it: at least what's there, and more from the banker's purse if they like. **/
	public function keepBank(stake:Int):Void {
		if (phase != Keeping) throw 'There is no bank to keep';
		var s = seats[banker];
		if (stake < least || stake > MAX_BANK || stake > bank + s.purse) throw 'A bank of $stake is not allowed (at least $least, bank $bank, purse ${s.purse})';
		s.said = stake > bank ? 'Bank of $stake' : "Again";
		PlayLog.play(banker, stake > bank ? 'keeps the bank and makes it $stake' : 'keeps the bank at $stake');
		s.purse -= stake - bank;
		bank = stake;
		openCalls();
	}

	/** Takes the bank home, and it's offered on for as much. **/
	public function passBank():Void {
		if (phase != Keeping) throw 'There is no bank to pass';
		var s = seats[banker], worth = bank;
		s.purse += bank;
		bank = 0;
		s.said = "Passes the bank";
		PlayLog.play(banker, 'passes the bank and takes $worth');
		retired = banker;
		turn = right(banker);
		offer(turn, Std.int(Math.max(MIN_BANK, worth)));
	}

	/** Whether the banker still has enough for the smallest bank. **/
	public var canKeep(get, never):Bool;

	inline function get_canKeep():Bool return phase == Keeping && bank + seats[banker].purse >= least;

	// --- Calls ----------------------------------------------------------------------

	function openCalls():Void {
		refill();
		phase = Calling;
		punter = bancoBy = -1;
		result = null;
		for (i => s in seats) if (i != banker) s.said = "";
		asking = round(right(banker), banker);
		suivi = lostBanco >= 0 && seats[lostBanco].purse >= bank;
		if (suivi) toAct = lostBanco else callNext();
	}

	function callNext():Void {
		suivi = false;
		// Once the bank is covered, only a banco can still change it.
		while (asking.length > 0 && seats[asking[0]].purse < (open > 0 ? 1 : bank)) asking.shift();
		if (asking.length > 0) toAct = asking[0] else closeCalls();
	}

	/** No house player will be asked after this one. **/
	public var lastHouseCaller(get, never):Bool;

	function get_lastHouseCaller():Bool {
		for (i in asking) if (i != 0 && i != toAct) return false;
		return true;
	}

	public function canCall(c:Call):Bool {
		if (phase != Calling) return false;
		return switch c {
			case Pass: true;
			case Banco: seats[toAct].purse >= bank;
			case Stake(n): asking[0] == toAct && n >= 1 && n <= open && n <= seats[toAct].purse;
		}
	}

	/**
		Which of `steps`, smallest first, `toAct` may stake, and all that others have left of the bank after them, each
		amount once. All of an open bank is a banco, so it isn't here.
	**/
	public function stakes(steps:Array<Int>):Array<Int>
		return steps.filter(s -> s < open).concat([open]).filter(s -> s < bank && canCall(Stake(s)));

	public function call(c:Call):Void {
		if (!canCall(c)) throw '$c is not allowed now';
		var s = seats[toAct];
		// Out of turn, a suivi keeps the seat's place in the round.
		if (asking[0] == toAct) asking.shift();
		switch c {
			// All of an uncovered bank is a banco, whatever it's called.
			case Banco | Stake(_ == bank => true):
				for (o in seats) if (o.stake > 0) o.said = "Stands aside";
				sendStakesBack();
				s.stake = bank;
				s.purse -= bank;
				s.said = suivi ? "Banco suivi!" : "Banco!";
				PlayLog.play(toAct, suivi ? 'calls banco suivi for $bank' : 'calls banco for $bank');
				asking = [];
				bancoBy = toAct;
			case Stake(n):
				s.stake = n;
				s.purse -= n;
				s.said = 'Stakes $n';
				PlayLog.play(toAct, 'stakes $n against the bank');
			case Pass:
				s.said = "Passes";
				PlayLog.play(toAct, suivi ? "lets the banco go" : "passes");
		}
		callNext();
	}

	function sendStakesBack():Void for (s in seats) {
		s.purse += s.stake;
		s.stake = 0;
	}

	function closeCalls():Void {
		toAct = punter = -1;
		var s = seats[banker], back = open;
		if (back > 0) {
			s.purse += back;
			bank -= back;
		}
		if (bank == 0) {
			PlayLog.note("nobody covers the bank, and it moves on");
			offer(turn, MIN_BANK);
			return;
		}
		if (back > 0) PlayLog.note('$bank is covered; $back goes back to the banker');
		for (i in round(right(banker), banker)) if (punter < 0 || seats[i].stake > seats[punter].stake) punter = i;
		phase = Ready;
	}

	// --- The coup -------------------------------------------------------------------

	public function deal():Void {
		if (phase != Ready) throw 'The bets are not in';
		punterCards.resize(0);
		bankerCards.resize(0);
		coup++;
		burned = source.beforeCoup();
		if (burned != null) PlayLog.note('a fresh shoe: ${burned.toString()} is turned up and burned with ${DealingShoe.burnCount(burned)} more');
		for (_ in 0...2) {
			punterCards.push(source.draw());
			bankerCards.push(source.draw());
		}
		if (Tableau.natural(punterTotal) || Tableau.natural(bankerTotal)) {
			phase = Showdown;
			return;
		}
		phase = PunterTurn;
		toAct = punter;
	}

	public var punterTotal(get, never):Int;

	inline function get_punterTotal():Int return Tableau.total(punterCards);

	public var bankerTotal(get, never):Int;

	inline function get_bankerTotal():Int return Tableau.total(bankerCards);

	/** The value of the punters' third card, or null if they stood. **/
	public var third(get, never):Null<Int>;

	inline function get_third():Null<Int> return punterCards.length > 2 ? Tableau.value(punterCards[2]) : null;

	/** Only the seat playing the punters' hand has chips against the bank. **/
	public var alone(get, never):Bool;

	inline function get_alone():Bool return punter >= 0 && seats[punter].stake == covered;

	/** Whether `toAct` may choose. `mustDraw` says what the third-card table makes of the hand, and otherwise they keep to it. **/
	public var free(get, never):Bool;

	function get_free():Bool
		return phase == PunterTurn ? Tableau.punterMayChoose(punterTotal, alone) : phase == BankerTurn && Tableau.bankerMayChoose(bankerTotal, third);

	public var mustDraw(get, never):Bool;

	function get_mustDraw():Bool
		return phase == PunterTurn ? Tableau.playerDraws(punterTotal) : Tableau.bankerDraws(bankerTotal, third);

	/** `toAct` takes a third card, face up, or stands. **/
	public function draw(card:Bool):Void {
		if (phase != PunterTurn && phase != BankerTurn) throw 'No hand is being played';
		if (!free && card != mustDraw) throw 'The rules do not allow that with this hand';
		var hand = phase == PunterTurn ? punterCards : bankerCards;
		if (card) hand.push(source.draw());
		seats[toAct].said = card ? "Card" : "No card";
		PlayLog.play(toAct, card ? 'draws ${hand[2].toString()}' : "stands");
		if (phase == PunterTurn) {
			phase = BankerTurn;
			toAct = banker;
		} else {
			phase = Showdown;
			toAct = -1;
		}
	}

	/** Turns the hands up and moves the chips. **/
	public function settle():Void {
		if (phase != Showdown) throw 'The coup is not over';
		var winner = Tableau.winner(punterTotal, bankerTotal), b = seats[banker];
		PlayLog.note('bank ${PlayLog.cards(bankerCards)} ($bankerTotal), punters ${PlayLog.cards(punterCards)} ($punterTotal): '
			+ (winner == Tie ? "a tie, and the stakes go back" : winner == Banker ? 'the bank wins $bank' : 'the bank pays $bank'));
		if (winner == Player) {
			result = {winner: winner, won: -bank, fee: 0};
			for (s in seats) {
				s.purse += s.stake * 2;
				s.stake = 0;
			}
			bank = 0;
			offer(turn, MIN_BANK);
		} else {
			if (winner == Tie) {
				result = {winner: winner, won: 0, fee: 0};
				sendStakesBack();
				if (bancoBy != lostBanco) lostBanco = -1;
			} else {
				var won = covered, fee = commission(b, won);
				result = {winner: winner, won: won, fee: fee};
				for (s in seats) s.stake = 0;
				bank += won - fee;
				wins++;
				lostBanco = bancoBy;
				if (fee > 0) PlayLog.play(banker, 'pays $fee commission');
				if (bank > MAX_BANK) {
					b.purse += bank - MAX_BANK;
					bank = MAX_BANK;
				}
			}
			phase = Keeping;
			toAct = banker;
			least = Std.int(Math.max(MIN_BANK, bank));
		}
		punter = -1;
	}

	/** Takes 5% of a win from it, in whole Sovereigns rounded up, after what the seat has paid ahead. **/
	function commission(s:CheminSeat, won:Int):Int {
		// 5% of a Sovereign is one twentieth.
		var fee = Math.ceil(Math.max(0, won - s.paidAhead) / UNIT);
		s.paidAhead += fee * UNIT - won;
		houseTake += fee;
		return fee;
	}

	/** Chips are out on a coup that has to be played to its end before anyone can take them back. **/
	public var dealt(get, never):Bool;

	inline function get_dealt():Bool return phase == PunterTurn || phase == BankerTurn || phase == Showdown;

	/**
		A player gets up and takes everything of theirs with them: a stake or a bank that hasn't been dealt to, and the
		purse, which is what this returns. A coup they have chips on has to be played out first.
	**/
	public function standUp(seat:Int):Int {
		if (dealt && atRisk(seat) > 0) throw 'The coup has to be played out first';
		var s = seats[seat];
		if (seat == banker) {
			if (phase == Keeping) passBank();
			else {
				sendStakesBack();
				s.purse += bank;
				bank = 0;
				offer(turn, MIN_BANK);
			}
		}
		if (s.stake > 0) {
			s.purse += s.stake;
			s.stake = 0;
			// The rest of the bets stand, if there are any.
			if (phase == Ready) closeCalls();
		}
		var took = s.purse;
		s.purse = 0;
		s.paidAhead = 0;
		s.said = "";
		if (toAct == seat) if (phase == Offering) declineBank() else if (phase == Calling) call(Pass);
		return took;
	}
}
