// SPDX-License-Identifier: AGPL-3.0-or-later
package games.baccarat;

import cards.Card;
import games.PlayLog;
import games.baccarat.DealingShoe;
import games.baccarat.Tableau;

enum abstract PuntoPhase(String) to String {
	/** Between coups: `next` gets the table ready. **/
	var Waiting = "waiting";

	var Betting = "betting";

	/** The cards are out and the bets stand; `settle` pays them. **/
	var Dealt = "dealt";
}

/**
	The Ballroom's baccarat table (§6.4): punto banco from an eight-deck shoe. The third cards come by the table, so
	`deal` settles the whole coup and the screen only turns it up. The Player and the Banker pay 1:1 and push on a
	tie, which pays 8:1.

	A winning Banker bet owes the house 5%. That's a twentieth of the bet, so it's kept in twentieths of a Sovereign
	and never rounded until it's collected: at the end of the shoe, and when the player leaves, in whole Sovereigns
	rounded up. Rounding any other way would let small bets, or leaving early, dodge it. The chips it takes can't be
	bet (`spendable`), so the purse always covers it.
**/
class PuntoBanco {
	public static inline var DECKS = 8;
	public static inline var MIN_BET = 1;
	public static inline var MAX_BET = 50;
	public static inline var TIE_PAYS = 8;

	/** Twentieths of a Sovereign, the unit commission is kept in. **/
	public static inline var UNIT = 20;

	public var purse(default, null):Int;
	public var phase(default, null):PuntoPhase = Waiting;
	public final player:Array<Card> = [];
	public final banker:Array<Card> = [];

	/** The player's chips on each bet, by `Side`. **/
	public final bets = [0, 0, 0];

	public var winner(default, null):Side = Tie;

	/** Commission owed, in twentieths of a Sovereign. **/
	public var owed(default, null) = 0;

	/** What the last collection took, in Sovereigns. **/
	public var collected(default, null) = 0;

	/** What the last coup won or lost the player, before commission. **/
	public var net(default, null) = 0;

	/** The last coup was the shoe's last. **/
	public var shoeOver(default, null) = false;

	/** Coups dealt from this shoe. **/
	public var coup(default, null) = 0;

	/** The card turned up and burned, when this coup is the first of a fresh shoe. **/
	public var burned(default, null):Null<Card> = null;

	public final board = new Scoreboard();
	public final regulars:Array<BaccaratRegular>;

	final source:CardSource;

	public function new(source:CardSource, purse:Int, ?regulars:Array<BaccaratRegular>) {
		this.source = source;
		this.purse = purse;
		this.regulars = regulars == null ? [] : regulars;
	}

	/** Sovereigns set aside for the commission owed. **/
	public var reserved(get, never):Int;

	inline function get_reserved():Int return Math.ceil(owed / UNIT);

	/** What the player may bet. **/
	public var spendable(get, never):Int;

	inline function get_spendable():Int return purse - reserved;

	/** Sets the purse when the player sits down with their wallet, or takes a marker. Never with bets on the table. **/
	public function seatPurse(amount:Int):Void {
		if (phase == Dealt) throw 'Cannot change the purse during a coup';
		if (amount < reserved) throw 'seatPurse(): $amount does not cover the commission owed';
		purse = amount;
	}

	/** What `bets` win (or lose, below zero) when `winner` does. **/
	public static function outcome(bets:Array<Int>, winner:Side):Int
		return winner == Tie ? bets[Tie] * TIE_PAYS : bets[winner] - bets[winner.other] - bets[Tie];

	/** Opens the betting on the next coup: a fresh shoe and a clean scoreboard when the last one is done, and the regulars bet. **/
	public function next():Void {
		if (phase != Waiting) throw 'The last coup is still on the table';
		phase = Betting;
		shoeOver = false;
		burned = source.beforeCoup();
		if (burned != null) {
			var b = burned;
			board.clear();
			coup = 0;
			PlayLog.note('a fresh shoe: ${b.toString()} is turned up and burned with ${DealingShoe.burnCount(b)} more');
		}
		for (i => r in regulars) {
			r.bet(board.results);
			PlayLog.play(i + 1, r.wager() == 0 ? "sits this one out" : "bets " + describe(r.bets));
		}
	}

	/** True when the coup about to be dealt, or on the table, is the shoe's last. **/
	public var lastCoup(get, never):Bool;

	inline function get_lastCoup():Bool return source.lastCoup;

	public function canBet(stakes:Array<Int>):Bool {
		var sum = 0;
		for (s in stakes) {
			if (s != 0 && (s < MIN_BET || s > MAX_BET)) return false;
			sum += s;
		}
		return phase == Betting && stakes.length == 3 && sum <= spendable;
	}

	/** Takes the bets, by `Side` (none at all is fine: the regulars play on), and deals the whole coup. **/
	public function deal(stakes:Array<Int>):Void {
		if (!canBet(stakes)) throw 'Bets $stakes are not allowed now (purse $purse, owing $owed, phase $phase)';
		for (i in 0...3) bets[i] = stakes[i];
		purse -= wager();
		PlayLog.play(0, wager() == 0 ? "watches" : "bets " + describe(bets));
		coup++;
		player.resize(0);
		banker.resize(0);
		for (_ in 0...2) {
			player.push(source.draw());
			banker.push(source.draw());
		}
		var p = Tableau.total(player), b = Tableau.total(banker);
		if (!Tableau.natural(p) && !Tableau.natural(b)) {
			var third:Null<Int> = null;
			if (Tableau.playerDraws(p)) {
				var c = source.draw();
				player.push(c);
				third = Tableau.value(c);
			}
			if (Tableau.bankerDraws(b, third)) banker.push(source.draw());
		}
		winner = Tableau.winner(Tableau.total(player), Tableau.total(banker));
		phase = Dealt;
	}

	public function wager():Int return bets[0] + bets[1] + bets[2];

	/** Pays the coup, once the screen has turned its cards up. The shoe's last one collects the commission too. **/
	public function settle():Void {
		if (phase != Dealt) throw 'Nothing to settle';
		net = outcome(bets, winner);
		purse += wager() + net;
		PlayLog.note('Player ${PlayLog.cards(player)} (${Tableau.total(player)}), Banker ${PlayLog.cards(banker)} (${Tableau.total(banker)}): '
			+ (winner == Tie ? "a tie" : 'the ${winner.name} wins'));
		if (wager() > 0) PlayLog.play(0, net > 0 ? 'wins $net' : net < 0 ? 'loses ${-net}' : "comes out even");
		if (winner == Banker && bets[Banker] > 0) {
			owed += bets[Banker];
			PlayLog.play(0, 'owes ${sovereigns(owed)} commission');
		}
		for (i => r in regulars) if (r.wager() > 0) {
			var n = r.settle(winner);
			PlayLog.play(i + 1, n > 0 ? 'wins $n' : n < 0 ? 'loses ${-n}' : "comes out even");
		}
		board.add(winner);
		phase = Waiting;
		shoeOver = source.lastCoup;
		if (shoeOver) {
			PlayLog.note("that was the last coup of the shoe");
			collect();
		}
	}

	/** Takes the commission owed in whole Sovereigns, rounded up. **/
	public function collect():Void {
		if (phase == Dealt) throw 'The coup is not settled yet';
		collected = reserved;
		if (collected == 0) return;
		PlayLog.play(0, 'pays $collected commission');
		purse -= collected;
		owed = 0;
	}

	/** The player gets up. Cards that are out play for the bets on them, and the commission is paid. **/
	public function standUp():Void {
		if (phase == Dealt) settle();
		collect();
		for (i in 0...3) bets[i] = 0;
	}

	/** Twentieths as Sovereigns: "1.25". **/
	public static function sovereigns(twentieths:Int):String {
		var cents = twentieths % UNIT * 5;
		return Std.int(twentieths / UNIT) + (cents == 0 ? "" : "." + StringTools.lpad('$cents', "0", 2));
	}

	static function describe(bets:Array<Int>):String
		return [for (s in Side.ALL) if (bets[s] > 0) '${bets[s]} on the ${s.name}'].join(", ");
}
