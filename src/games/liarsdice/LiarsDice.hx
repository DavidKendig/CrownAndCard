// SPDX-License-Identifier: AGPL-3.0-or-later
package games.liarsdice;

import games.PlayLog;

/** "At least `count` dice on the table show `face`." **/
typedef Bid = {count:Int, face:Int};

/** A bid and the seat that made it. **/
typedef Placed = {seat:Int, bid:Bid};

/** How a call of "Liar!" came out. **/
typedef Verdict = {
	caller:Int,
	bidder:Int,
	bid:Bid,

	/** Dice that count for the bid, the wild ones included. **/
	counted:Int,

	/** Whether there were as many as the bid said. **/
	stands:Bool,

	/** Who loses a die: the caller when the bid stands, otherwise the bidder. **/
	loser:Int,
}

/** Everything one seat can see before the cups come up. House players are given this and nothing else (§7.10). **/
typedef View = {
	seat:Int,

	/** The seat's own dice. **/
	dice:Array<Int>,

	/** How many dice each seat still has. **/
	left:Array<Int>,

	/** This round's bids, oldest first. **/
	bids:Array<Placed>,
}

enum abstract Phase(String) to String {
	/** Between rounds: `roll` comes next. **/
	var Ready = "ready";

	var Bidding = "bidding";

	/** The cups are up: `takeDie` comes next. **/
	var Revealed = "revealed";

	/** One seat has all the dice that are left, and the pot. **/
	var GameOver = "game over";
}

/**
	Liar's Dice (§6.4), the common-hand game: five dice under every cup, and
	everybody bids on all the dice on the table. Each bid is higher than the one
	before, or the last one is called. The loser of the call is a die poorer
	and starts the next round; the last seat with dice takes the pot.

	Ones are wild, and count for every other face. A bid on ones counts only the
	ones, so it's harder to make: ones rank above sixes, as aces do.

	Seats run clockwise; seat 0 is the player.
**/
class LiarsDice {
	public static inline var DICE = 5;

	/** What everyone can put in the pot. **/
	public static final STAKES = [5, 10, 25, 50];

	public final seats:Int;
	public final stake:Int;
	public var phase(default, null):Phase = Ready;
	public var round(default, null) = 0;
	public var toAct(default, null) = -1;

	/** Dice each seat still has. **/
	public final left:Array<Int>;

	/** This round's bids, oldest first. **/
	public var bids(default, null):Array<Placed> = [];

	/** The last call, from the moment the cups come up. **/
	public var verdict(default, null):Null<Verdict> = null;

	/** The seat that took the pot, or -1. **/
	public var winner(default, null) = -1;

	/** What lies under each cup. **/
	final cups:Array<Array<Int>>;

	/** Everyone's stake goes in the pot, and lots are drawn for who starts. **/
	public function new(seats:Int, stake:Int, rng:rng.IRng) {
		this.seats = seats;
		this.stake = stake;
		left = [for (_ in 0...seats) DICE];
		cups = [for (_ in 0...seats) []];
		toAct = rng.below(seats);
		PlayLog.note('Everyone puts $stake in the pot, which makes $pot');
	}

	/** Every stake; it all goes to one winner. **/
	public var pot(get, never):Int;

	inline function get_pot():Int return stake * seats;

	/** Dice under all the cups together. **/
	public var inPlay(get, never):Int;

	function get_inPlay():Int {
		var n = 0;
		for (d in left) n += d;
		return n;
	}

	/** Seats that still have dice. **/
	public var playing(get, never):Int;

	function get_playing():Int {
		var n = 0;
		for (d in left) if (d > 0) n++;
		return n;
	}

	/** The bid to beat, or null when the round is still open. **/
	public var last(get, never):Null<Placed>;

	inline function get_last():Null<Placed> return bids.length == 0 ? null : bids[bids.length - 1];

	/** Everybody shakes their dice under their cup, and the bidding starts. **/
	public function roll(rng:rng.IRng):Void {
		if (phase != Ready) throw 'No roll now ($phase)';
		round++;
		bids = [];
		verdict = null;
		for (i in 0...seats) cups[i] = [for (_ in 0...left[i]) rng.between(1, 6)];
		phase = Bidding;
		PlayLog.note('Round $round: $inPlay dice under the cups');
	}

	/** What `seat` knows. **/
	public function view(seat:Int):View return {seat: seat, dice: cups[seat].copy(), left: left.copy(), bids: bids.copy()};

	/** The dice under a cup that has come up; nothing while it still covers them. **/
	public function shown(seat:Int):Array<Int> return phase == Revealed ? cups[seat].copy() : [];

	/** Ones rank above sixes. **/
	static inline function rank(face:Int):Int return face == 1 ? 7 : face;

	/** The faces in the order they rank. **/
	public static final FACES = [2, 3, 4, 5, 6, 1];

	/** The fewest dice a bid on `face` can name after `last`, however many there are on the table. **/
	public static function fewest(face:Int, last:Null<Placed>):Int
		return last == null ? 1 : rank(face) > rank(last.bid.face) ? last.bid.count : last.bid.count + 1;

	/** Whether a die that shows `die` counts for a bid on `face`. **/
	public static inline function counts(die:Int, face:Int):Bool return die == face || die == 1;

	/** Whether `bid` can follow the last one: higher, and no more dice than there are. **/
	public function legal(bid:Bid):Bool
		return phase == Bidding && FACES.indexOf(bid.face) >= 0 && bid.count >= fewest(bid.face, last) && bid.count <= inPlay;

	/** False once the highest bid there is has been made; then all that's left is to call. **/
	public function canRaise():Bool return legal({count: inPlay, face: 1});

	public function bid(seat:Int, bid:Bid):Void {
		if (seat != toAct || !legal(bid)) throw 'Seat $seat cannot bid ${bid.count} x ${bid.face} now ($phase)';
		bids.push({seat: seat, bid: bid});
		PlayLog.play(seat, 'bids ${say(bid)}');
		toAct = next(seat);
	}

	/** `seat` calls the last bidder a liar: up come the cups. **/
	public function call(seat:Int):Void {
		if (phase != Bidding || seat != toAct || last == null) throw 'Seat $seat cannot call now ($phase)';
		var bid = last.bid, bidder = last.seat, counted = 0;
		for (cup in cups) for (d in cup) if (counts(d, bid.face)) counted++;
		var stands = counted >= bid.count;
		verdict = {caller: seat, bidder: bidder, bid: bid, counted: counted, stands: stands, loser: stands ? seat : bidder};
		phase = Revealed;
		toAct = -1;
		PlayLog.play(seat, "calls " + (bidder == 0 ? "you" : PlayLog.who(bidder)) + " a liar");
		for (i in 0...seats) if (left[i] > 0) PlayLog.play(i, 'shows ${cups[i].join(" ")}');
		PlayLog.note('The bid was ${say(bid)}, the count is $counted: it ${stands ? "stands" : "falls"}');
	}

	/** The loser of the call gives up a die, and starts the next round if they have one left. **/
	public function takeDie():Void {
		if (phase != Revealed) throw 'Nobody has lost a die ($phase)';
		var loser = verdict.loser;
		left[loser]--;
		cups[loser].pop();
		PlayLog.play(loser, left[loser] == 0 ? "loses the last die and is out" : 'loses a die, ${left[loser]} left');
		toAct = left[loser] > 0 ? loser : next(loser);
		phase = Ready;
		if (playing > 1) return;
		winner = toAct;
		toAct = -1;
		phase = GameOver;
		PlayLog.play(winner, 'wins the pot of $pot');
	}

	/** The next seat clockwise that still has dice. **/
	function next(seat:Int):Int {
		do seat = (seat + 1) % seats while (left[seat] == 0);
		return seat;
	}

	static final NUMBERS = ["no", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve", "thirteen",
		"fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen", "twenty"];

	public static function number(n:Int):String return n < NUMBERS.length ? NUMBERS[n] : '$n';

	/** A bid as it's said at the table: "five sixes", "one three". **/
	public static function say(bid:Bid):String
		return number(bid.count) + " " + (bid.count == 1 ? number(bid.face) : ["ones", "twos", "threes", "fours", "fives", "sixes"][bid.face - 1]);

	/** What the count says about the bid: "There are five sixes, and four were bid: that was the truth." **/
	public static function tell(v:Verdict):String {
		var found = say({count: v.counted, face: v.bid.face}), there = v.counted == 1 ? "There is" : "There are";
		if (v.stands) return '$there $found, and ${number(v.bid.count)} ${v.bid.count == 1 ? "was" : "were"} bid: that was the truth.';
		return '$there ${v.counted == 0 ? "" : "only "}$found: that was a lie.';
	}
}
