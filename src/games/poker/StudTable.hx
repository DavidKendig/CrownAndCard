// SPDX-License-Identifier: AGPL-3.0-or-later
package games.poker;

import games.PlayLog;
import cards.Card;
import cards.Deck;
import games.poker.PokerTable;

typedef StudLegal = {
	/** False only for the seat that has to bring it in. **/
	var canFold:Bool;

	var canCheck:Bool;

	/** Chips it takes to stay in: the bring-in itself for the seat that owes it. **/
	var toCall:Int;

	/** Totals for this round the seat may bet or raise to: one, both limits on an open pair, or none. **/
	var raises:Array<Int>;
}

/** Another player's hand, as the table sees it. **/
typedef StudHand = {
	var up:Array<Card>;

	/** Bets and raises this seat has made so far this hand. **/
	var pushes:Int;
}

/** Everything one seat may know: its own cards, the up cards it has seen and the betting. The AI gets this and nothing else. **/
typedef StudView = {
	var cards:Array<Card>;

	/** The other hands still in. **/
	var opponents:Array<StudHand>;

	/** Up cards of the hands that folded. **/
	var dead:Array<Card>;

	/** 3 to 7. **/
	var street:Int;

	var pot:Int;

	/** Full bets and raises made this round. **/
	var bets:Int;

	var legal:StudLegal;
}

/** One pot of a showdown and who got it. **/
typedef StudPot = {amount:Int, winners:Array<{seat:Int, amount:Int}>};

/**
	Seven-card stud (§6.4), fixed limit, best high hand. Seats run clockwise;
	seat 0 is the player, and the deal passes to the left after every hand.

	Everyone antes and gets two cards down and one up; three more come up and
	the last one down, with a betting round after each. The lowest up card
	brings it in (suits break ties, clubs lowest); from fourth street on the
	highest hand showing acts first (ties by who's dealt to first). Bets and
	raises are the small bet on third and fourth street and the big bet after
	that; an open pair on fourth street lets anyone bet either.

	Where Pagat (pagat.com/poker/variants/7stud.html) is silent, Robert's
	Rules of Poker decide: a round takes a bet and three raises, without a
	limit once two players with chips are left before it's reached; an all-in
	for half a bet or more counts as a bet, and a shorter one doesn't let
	anyone raise again; odd chips go by the highest card, then its suit.
**/
class StudTable {
	public static inline var ANTE = 1;
	public static inline var BRING_IN = 2;
	public static inline var SMALL_BET = 4;
	public static inline var BIG_BET = 8;
	public static inline var MAX_RAISES = 3;

	public final seats:Array<Seat>;
	public var phase(default, null):Phase = Waiting;
	public var dealer(default, null) = -1;
	public var handNumber(default, null) = 0;

	/** How many cards the hands have: 3 to 7. **/
	public var street(default, null) = 3;

	public var currentBet(default, null) = 0;
	public var toAct(default, null) = -1;

	/** The seat with the lowest up card on third street. **/
	public var bringIn(default, null) = -1;

	/** Full bets and raises this round. The bring-in isn't one. **/
	public var bets(default, null) = 0;

	/** Bets and raises each seat has made this hand. **/
	public var pushes(default, null):Array<Int>;

	/** The seat each card went to, in the order they were dealt. **/
	public var dealt(default, null):Array<Int> = [];

	/** True when the hand went to a showdown. **/
	public var showdown(default, null) = false;

	/** The seats in the order they show their hands. **/
	public var shows(default, null):Array<Int> = [];

	/** HandEval.score of the hands shown, -1 for the others. **/
	public var scores(default, null):Array<Int> = [];

	/** The main pot, then the side pots. **/
	public var pots(default, null):Array<StudPot> = [];

	/** What each seat takes out of the hand. **/
	public var results(default, null):Array<Payout> = [];

	var deck:Array<Card> = [];

	/** The round's last full bet; the next one goes on top of it. **/
	var level = 0;

	/** What a bet or raise may add. **/
	var units:Array<Int> = [];

	/** No more raises this round. **/
	var capped = false;

	/** The seat that bet or raised last this round, or -1. **/
	var aggressor = -1;

	/** The seat that acted first this round, from fourth street on, or -1 when there was nobody to bet. **/
	var opener = -1;

	public function new(names:Array<String>, stacks:Array<Int>) {
		seats = [for (i in 0...names.length) new Seat(names[i], stacks[i])];
		pushes = [for (_ in seats) 0];
	}

	/** Everything put in this hand, this round's bets too. **/
	public var pot(get, never):Int;

	function get_pot():Int {
		var sum = 0;
		for (s in seats) sum += s.total;
		return sum;
	}

	/** Whether a hand's card number `k` lies face up: the third to the sixth. **/
	public static inline function isUp(k:Int):Bool return k >= 2 && k <= 5;

	/** The cards of `seat` that everyone sees. **/
	public function up(seat:Int):Array<Card> return seats[seat].cards.slice(2, 6);

	public function canStart():Bool {
		var n = 0;
		for (s in seats) if (s.stack > 0) n++;
		return n >= 2;
	}

	public function startHand(rng:rng.IRng):Void {
		if (phase == Betting) throw 'A hand is in progress';
		if (!canStart()) throw 'Need two players with chips';
		handNumber++;
		PlayLog.note('Hand $handNumber is dealt');
		showdown = false;
		shows = [];
		scores = [];
		pots = [];
		results = [];
		dealt = [];
		for (i => s in seats) {
			s.cards = [];
			s.folded = s.allIn = false;
			s.bet = s.total = 0;
			s.sittingOut = s.stack <= 0;
			pushes[i] = 0;
		}
		dealer = next(dealer, s -> !s.sittingOut);
		deck = Deck.standard();
		rng.shuffle(deck);
		for (i => s in seats) if (!s.sittingOut) put(i, ANTE);
		for (s in seats) s.bet = 0; // antes are dead money, not bets
		phase = Betting;
		street = 3;
		for (_ in 0...3) dealRound();
		noteUpCards();
		bringIn = lowest();
		startRound([SMALL_BET]);
		currentBet = BRING_IN;
		toAct = bringIn;
		// A low card that's all in for the ante leaves the opening to the next player.
		if (!seats[bringIn].canAct) toAct = next(bringIn, s -> s.canAct);
		if (!contested()) endRound();
	}

	/** One card to every hand still in, from the dealer's left. **/
	function dealRound():Void {
		var i = dealer;
		for (_ in 0...seats.length) {
			i = (i + 1) % seats.length;
			if (!seats[i].live) continue;
			seats[i].cards.push(deck.pop());
			dealt.push(i);
		}
	}

	function noteUpCards():Void {
		if (street == 7) {
			PlayLog.note("The last card is dealt face down");
			return;
		}
		PlayLog.note('${["Third", "Fourth", "Fifth", "Sixth"][street - 3]} street: '
			+ [for (s in seats) if (s.live) '${s.name} ${s.cards[street - 1].toString()}'].join(", "));
	}

	/** The seat with the lowest up card: by rank with the ace high, then clubs, diamonds, hearts, spades, as a card's index runs. **/
	function lowest():Int {
		var low = -1;
		for (i => s in seats) if (s.live && (low < 0 || s.cards[2].index < seats[low].cards[2].index)) low = i;
		return low;
	}

	/** The seat with the best hand showing. Four cards make no straight or flush; a tie goes to the first from the dealer's left. **/
	public function highest():Int {
		var high = -1, best = -1;
		for (k in 1...seats.length + 1) {
			var i = (dealer + k) % seats.length;
			if (!seats[i].live) continue;
			var v = HandEval.value(up(i));
			if (v > best) {
				best = v;
				high = i;
			}
		}
		return high;
	}

	function put(seat:Int, amount:Int):Void {
		var s = seats[seat];
		if (amount > s.stack) amount = s.stack;
		s.stack -= amount;
		s.bet += amount;
		s.total += amount;
		if (s.stack == 0) s.allIn = true;
	}

	/** The next seat after `from`, clockwise, that passes `ok`; -1 if none. **/
	function next(from:Int, ok:Seat->Bool):Int {
		for (k in 1...seats.length + 1) {
			var i = (from + k) % seats.length;
			if (ok(seats[i])) return i;
		}
		return -1;
	}

	public function legal(seat:Int):StudLegal {
		var s = seats[seat], most = s.bet + s.stack, raises = [];
		// Raising only makes sense against somebody who still has chips.
		if (s.canRaise && !capped && Lambda.exists(seats, o -> o != s && o.canAct)) for (u in units) {
			var to = Std.int(Math.min(level + u, most));
			if (to > currentBet && raises.indexOf(to) < 0) raises.push(to);
		}
		return {
			canFold: !(street == 3 && seat == bringIn && s.bet == 0),
			canCheck: s.bet == currentBet,
			toCall: Std.int(Math.min(currentBet - s.bet, s.stack)),
			raises: raises,
		};
	}

	/** `Call` also brings it in for the least; `RaiseTo` completes that to the small bet, bets and raises. **/
	public function act(seat:Int, action:Action):Void {
		if (phase != Betting || seat != toAct) throw 'Seat $seat cannot act now';
		var s = seats[seat], l = legal(seat), opens = !l.canFold;
		var what = switch action {
			case Fold:
				if (!l.canFold) throw 'The low card has to bring it in';
				s.folded = true;
				"folds";
			case Check:
				if (!l.canCheck) throw 'Cannot check facing a bet';
				"checks";
			case Call:
				if (l.toCall == 0) throw 'Nothing to call';
				put(seat, l.toCall);
				opens ? 'brings it in for ${l.toCall}' : 'calls ${l.toCall}';
			case RaiseTo(amount):
				if (l.raises.indexOf(amount) < 0) throw 'Illegal raise to $amount (${l.raises.join(" or ")})';
				var how = street == 3 && level == 0 ? "completes to" : currentBet == 0 ? "bets" : "raises to";
				raise(seat, amount);
				'$how $amount';
		}
		PlayLog.by(s.name, what + (s.allIn ? " (all in)" : ""));
		s.acted = true;
		s.canRaise = false;
		advance(seat);
	}

	function raise(seat:Int, amount:Int):Void {
		var added = amount - level;
		put(seat, amount - seats[seat].bet);
		currentBet = amount;
		aggressor = seat;
		pushes[seat]++;
		// Less than half a bet, all in: the others may call it or complete it, but nobody gets to raise a second time for it.
		if (added * 2 < units[0]) return;
		level = amount;
		if (added == BIG_BET) units = [BIG_BET];
		bets++;
		if (bets > MAX_RAISES && Lambda.count(seats, s -> s.canAct) > 2) capped = true;
		for (i => o in seats) if (i != seat) {
			o.acted = false;
			o.canRaise = true;
		}
	}

	function advance(from:Int):Void {
		if (liveCount() == 1) {
			awardUncontested();
			return;
		}
		toAct = next(from, s -> s.canAct && (!s.acted || s.bet < currentBet));
		if (toAct < 0 || !contested()) endRound();
	}

	function liveCount():Int return Lambda.count(seats, s -> s.live);

	/** Whether anyone is left to bet against: two seats with chips, or one that somebody all in has bet more than. **/
	function contested():Bool {
		var actors = [for (s in seats) if (s.canAct) s];
		return actors.length >= 2 || (actors.length == 1 && Lambda.exists(seats, s -> s.live && s.bet > actors[0].bet));
	}

	function startRound(units:Array<Int>):Void {
		for (s in seats) {
			s.bet = 0;
			s.acted = false;
			s.canRaise = true;
		}
		this.units = units;
		currentBet = level = bets = 0;
		capped = false;
		aggressor = opener = -1;
	}

	function endRound():Void {
		refund();
		if (street == 7) {
			finish();
			return;
		}
		street++;
		deck.pop(); // burn
		dealRound();
		noteUpCards();
		var openPair = street == 4 && Lambda.exists(seats, s -> s.live && s.cards[2].rank == s.cards[3].rank);
		startRound(street > 4 ? [BIG_BET] : openPair ? [SMALL_BET, BIG_BET] : [SMALL_BET]);
		var high = highest();
		toAct = seats[high].canAct ? high : next(high, s -> s.canAct);
		if (contested()) opener = toAct;
		else endRound();
	}

	/** Gives back what a bet has over the next largest one: nobody can win it. **/
	function refund():Void {
		var top = -1, second = 0;
		for (i => s in seats) if (top < 0 || s.bet > seats[top].bet) {
			if (top >= 0) second = seats[top].bet;
			top = i;
		} else if (s.bet > second) second = s.bet;
		var s = seats[top], extra = s.bet - second;
		if (extra == 0 || s.folded) return;
		s.bet -= extra;
		s.total -= extra;
		s.stack += extra;
		s.allIn = false;
		PlayLog.by(s.name, 'takes back $extra that nobody called');
	}

	/** Folds `seat` out of turn (the player walked away in the middle of a hand). **/
	public function forfeit(seat:Int):Void {
		var s = seats[seat];
		if (phase != Betting || !s.live) return;
		PlayLog.by(s.name, "leaves the table and folds");
		s.folded = true;
		if (liveCount() == 1) awardUncontested();
		else if (toAct == seat) advance(seat);
		else if (!contested()) endRound();
	}

	function awardUncontested():Void {
		refund();
		var winner = next(-1, s -> s.live), amount = pot;
		PlayLog.by(seats[winner].name, 'wins $amount (everyone else folded)');
		seats[winner].stack += amount;
		pots = [{amount: amount, winners: [{seat: winner, amount: amount}]}];
		results = [{seat: winner, amount: amount, hand: ""}];
		closeHand();
	}

	/** Settles the main pot and the side pots. **/
	function finish():Void {
		showdown = true;
		// Whoever bet last on the river shows first; if nobody did, whoever acted first, or the highest hand if nobody could. The others follow to the left.
		var first = aggressor >= 0 ? aggressor : opener >= 0 ? opener : highest();
		for (k in 0...seats.length) {
			var i = (first + k) % seats.length;
			if (seats[i].live) shows.push(i);
		}
		// Those in a side pot show before anyone who is all in for less (this sort keeps the order among equals).
		haxe.ds.ArraySort.sort(shows, (a, b) -> seats[b].total - seats[a].total);
		scores = [for (s in seats) s.live ? HandEval.score(s.cards) : -1];
		for (i in shows) PlayLog.by(seats[i].name, 'shows ${PlayLog.cards(seats[i].cards)}: ${HandEval.describe(scores[i])}');
		var won = [for (_ in seats) 0];
		for (p in Pots.divide(seats)) {
			var winners = Pots.winners(p, scores);
			winners.sort((a, b) -> highCard(b) - highCard(a));
			var shares = Pots.shares(p.amount, winners);
			for (k => i in winners) won[i] += shares[k];
			pots.push({amount: p.amount, winners: [for (k => i in winners) {seat: i, amount: shares[k]}]});
		}
		for (i => amount in won) if (amount > 0) {
			seats[i].stack += amount;
			results.push({seat: i, amount: amount, hand: HandEval.describe(scores[i])});
			PlayLog.by(seats[i].name, 'wins $amount');
		}
		closeHand();
	}

	/** The highest of a seat's seven cards, by rank and then suit: it settles who gets an odd chip. **/
	function highCard(seat:Int):Int {
		var high = 0;
		for (c in seats[seat].cards) if (c.index > high) high = c.index;
		return high;
	}

	function closeHand():Void {
		for (s in seats) s.bet = 0;
		phase = HandOver;
		toAct = -1;
	}

	/** What `seat` may know when it decides. Nobody's down cards but its own are in it. **/
	public function view(seat:Int):StudView {
		var opponents = [], dead = [];
		for (i => s in seats) if (i != seat) {
			if (s.live) opponents.push({up: up(i), pushes: pushes[i]});
			else dead = dead.concat(up(i));
		}
		return {cards: seats[seat].cards.copy(), opponents: opponents, dead: dead, street: street, pot: pot, bets: bets, legal: legal(seat)};
	}

	/** Chips go into or out of a seat between hands (buy-ins, cashing out). **/
	public function setStack(seat:Int, amount:Int):Void {
		if (phase == Betting) throw 'Not during a hand';
		seats[seat].stack = amount;
	}
}
