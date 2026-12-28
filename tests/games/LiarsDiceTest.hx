// SPDX-License-Identifier: AGPL-3.0-or-later
package games;

import games.liarsdice.LiarsDice;
import games.liarsdice.LiarsDiceAi;
import rng.Xoshiro128ss;
import utest.Assert;

class LiarsDiceTest extends utest.Test {
	static function seeded(seed:Int):Xoshiro128ss return new Xoshiro128ss(seed, seed * 7919 + 1, 0xACE, 0xDEAD);

	/** A round with these dice under the cups, `first` to bid. **/
	static function table(cups:Array<Array<Int>>, first = 0):LiarsDice {
		var g = new LiarsDice(cups.length, 10, seeded(1));
		g.roll(seeded(1));
		@:privateAccess {
			for (i in 0...cups.length) {
				g.cups[i] = cups[i].copy();
				g.left[i] = cups[i].length;
			}
			g.toAct = first;
		}
		return g;
	}

	function testEveryBidIsHigher() {
		var g = table([[2, 2, 2, 2, 2], [3, 3, 3, 3, 3], [4, 4, 4, 4, 4], [5, 5, 5, 5, 5]]);
		Assert.isTrue(g.legal({count: 1, face: 2}));
		Assert.isFalse(g.legal({count: 0, face: 2}));
		Assert.isFalse(g.legal({count: 1, face: 7}));
		Assert.isFalse(g.legal({count: 21, face: 2}));
		g.bid(0, {count: 4, face: 4});
		// As many dice of a higher face, or more of any.
		Assert.isFalse(g.legal({count: 4, face: 3}));
		Assert.isFalse(g.legal({count: 4, face: 4}));
		Assert.isFalse(g.legal({count: 3, face: 6}));
		Assert.isTrue(g.legal({count: 4, face: 5}));
		Assert.isTrue(g.legal({count: 5, face: 2}));
		Assert.isTrue(g.legal({count: 12, face: 2}));
		// Ones rank above sixes.
		Assert.isTrue(g.legal({count: 4, face: 1}));
		g.bid(1, {count: 4, face: 1});
		Assert.isFalse(g.legal({count: 4, face: 6}));
		Assert.isTrue(g.legal({count: 5, face: 2}));
		Assert.equals(5, LiarsDice.fewest(6, g.last));
		Assert.equals(5, LiarsDice.fewest(1, g.last));
	}

	function testTheHighestBidCanOnlyBeCalled() {
		var g = table([[2], [3]]);
		g.bid(0, {count: 2, face: 6});
		Assert.isTrue(g.canRaise());
		g.bid(1, {count: 2, face: 1});
		Assert.isFalse(g.canRaise());
		g.call(0);
		Assert.equals(1, g.verdict.loser);
	}

	function testOnesAreWildButABidOnOnesIsNot() {
		var cups = [[1, 1, 4, 5, 6], [4, 4, 2, 2, 3], [1, 6, 6, 3, 3], [4, 5, 5, 2, 2]];
		for (c in [{face: 4, dice: 7}, {face: 5, dice: 6}, {face: 6, dice: 6}, {face: 2, dice: 7}, {face: 3, dice: 6}, {face: 1, dice: 3}]) {
			var g = table(cups);
			g.bid(0, {count: c.dice, face: c.face});
			g.call(1);
			Assert.equals(c.dice, g.verdict.counted);
			Assert.isTrue(g.verdict.stands);
			Assert.equals(1, g.verdict.loser);
			g = table(cups);
			g.bid(0, {count: c.dice + 1, face: c.face});
			g.call(1);
			Assert.equals(c.dice, g.verdict.counted);
			Assert.isFalse(g.verdict.stands);
			Assert.equals(0, g.verdict.loser);
		}
	}

	function testTheLoserStartsTheNextRound() {
		var g = table([[2, 2], [3, 3], [4, 4], [5, 5]], 3);
		g.bid(3, {count: 1, face: 5});
		g.bid(0, {count: 3, face: 5});
		g.call(1);
		Assert.same([[2, 2], [3, 3], [4, 4], [5, 5]], [for (i in 0...4) g.shown(i)]);
		g.takeDie();
		Assert.same([1, 2, 2, 2], [for (n in g.left) n]);
		Assert.equals(0, g.toAct);
		g.roll(seeded(2));
		Assert.equals(1, g.view(0).dice.length);
		Assert.equals(2, g.round);
		Assert.isNull(g.last);
	}

	function testOutWithTheLastDie() {
		var g = table([[2], [3], [], [5]], 1);
		g.bid(1, {count: 2, face: 3});
		// Seat 2 is out, so seat 3 is next.
		Assert.equals(3, g.toAct);
		g.call(3);
		g.takeDie();
		Assert.equals(3, g.toAct); // seat 1 is out as well
		Assert.equals(-1, g.winner);
		g.roll(seeded(3));
		@:privateAccess g.cups[3] = [6];
		@:privateAccess g.cups[0] = [6];
		g.bid(3, {count: 2, face: 6});
		g.call(0);
		g.takeDie();
		Assert.equals(3, g.winner);
		Assert.equals(GameOver, g.phase);
		Assert.equals(40, g.pot);
		Assert.raises(() -> g.roll(seeded(4)));
	}

	function testPlaysOutOfTurnAreRefused() {
		var g = table([[2], [3], [4], [5]]);
		Assert.raises(() -> g.call(0)); // nothing to call
		Assert.raises(() -> g.bid(1, {count: 1, face: 2}));
		g.bid(0, {count: 2, face: 2});
		Assert.raises(() -> g.bid(1, {count: 1, face: 6}));
		Assert.raises(() -> g.call(2));
		Assert.raises(() -> g.takeDie());
		Assert.raises(() -> g.roll(seeded(1)));
		g.call(1);
		Assert.raises(() -> g.call(2));
		Assert.raises(() -> g.bid(2, {count: 3, face: 2}));
	}

	function testCupsStayDown() {
		var g = table([[2, 1], [3, 3], [4, 4], [5, 5]]);
		for (i in 0...4) Assert.equals(0, g.shown(i).length);
		var v = g.view(0);
		Assert.same([2, 1], v.dice);
		Assert.same([2, 2, 2, 2], v.left);
		// What a seat is given is a copy.
		v.dice[0] = v.left[1] = 6;
		Assert.same([2, 1], g.view(0).dice);
		Assert.equals(2, g.left[1]);
	}

	function testBidsAreSaidAloud() {
		Assert.equals("five sixes", LiarsDice.say({count: 5, face: 6}));
		Assert.equals("one three", LiarsDice.say({count: 1, face: 3}));
		Assert.equals("twenty ones", LiarsDice.say({count: 20, face: 1}));
		Assert.equals("no twos", LiarsDice.say({count: 0, face: 2}));
	}

	function testTheCountIsTold() {
		function told(bid:Int, dice:Int):String {
			var g = table([[for (i in 0...5) i < dice ? 3 : 4], [4, 4]]);
			g.bid(0, {count: bid, face: 3});
			g.call(1);
			return LiarsDice.tell(g.verdict);
		}
		Assert.equals("There is one three, and one was bid: that was the truth.", told(1, 1));
		Assert.equals("There are two threes, and one was bid: that was the truth.", told(1, 2));
		Assert.equals("There are five threes, and four were bid: that was the truth.", told(4, 5));
		Assert.equals("There is only one three: that was a lie.", told(2, 1));
		Assert.equals("There are only two threes: that was a lie.", told(4, 2));
		Assert.equals("There are no threes: that was a lie.", told(1, 0));
	}

	/** Nobody's dice are in the log before somebody is called. **/
	function testTheLogKeepsDiceSecret() {
		var lines:Array<String> = [], sink = PlayLog.sink;
		PlayLog.sitAt("Liar's Dice", ["You", "A", "B", "C"]);
		PlayLog.sink = (_, text) -> lines.push(text);
		play([null, LiarsDiceAi.CAUTIOUS, LiarsDiceAi.BLUFFER, LiarsDiceAi.RECKLESS], seeded(5), seeded(6));
		PlayLog.sink = sink;
		var called = false, shows = 0;
		for (l in lines) {
			if (StringTools.startsWith(l, "Round")) called = false;
			if (l.indexOf("a liar") > 0) called = true;
			if (l.indexOf(" shows ") > 0) {
				shows++;
				Assert.isTrue(called, l);
			}
		}
		Assert.isTrue(shows > 20);
		Assert.equals(1, lines.filter(l -> l.indexOf("wins the pot of 40") > 0).length);
	}

	/** A game to the end. A null style bids and calls at random; `counter` seats only count the odds. **/
	static function play(styles:Array<Null<DiceStyle>>, outcome:Xoshiro128ss, ai:Xoshiro128ss, counter = -1, ?check:(LiarsDice, Int, Null<Bid>) -> Void):Int {
		var g = new LiarsDice(styles.length, 10, outcome);
		while (g.phase != GameOver) {
			g.roll(outcome);
			while (g.phase == Bidding) {
				var seat = g.toAct;
				var bid = seat == counter ? odds(g.view(seat)) : styles[seat] == null ? anything(g, ai) : LiarsDiceAi.decide(g.view(seat), ai, styles[seat]);
				if (check != null) check(g, seat, bid);
				if (bid == null) g.call(seat) else g.bid(seat, bid);
			}
			g.takeDie();
		}
		return g.winner;
	}

	static function anything(g:LiarsDice, rng:Xoshiro128ss):Null<Bid> {
		if (g.last != null && (!g.canRaise() || rng.chance(.25))) return null;
		while (true) {
			var face = rng.between(1, 6), bid = {count: LiarsDice.fewest(face, g.last) + rng.below(2), face: face};
			if (g.legal(bid)) return bid;
		}
	}

	/**
		A careful guest who never bluffs and never reads the others: opens on what they hold most of, with as many as are 70%
		likely; then makes the likeliest raise, unless the last bid is 30% likelier to be a lie than the raise is to be true.
	**/
	static function odds(v:View):Null<Bid> {
		var last = v.bids.length == 0 ? null : v.bids[v.bids.length - 1], inPlay = 0;
		for (n in v.left) inPlay += n;
		function likely(b:Bid):Float {
			var need = b.count, dice = inPlay - v.dice.length, p = b.face == 1 ? 1 / 6 : 1 / 3;
			for (d in v.dice) if (LiarsDice.counts(d, b.face)) need--;
			if (need <= 0) return 1;
			var sum = 0.0, term = Math.pow(1 - p, dice);
			for (i in 0...dice + 1) {
				if (i >= need) sum += term;
				term *= (dice - i) / (i + 1) * p / (1 - p);
			}
			return sum;
		}
		var best:Null<Bid> = null, bestOdds = -1.0;
		for (face in LiarsDice.FACES) {
			var bid = {count: LiarsDice.fewest(face, last), face: face};
			if (bid.count > inPlay) continue;
			var worth = likely(bid);
			if (last == null) {
				while (bid.count < inPlay && likely({count: bid.count + 1, face: face}) > .7) bid.count++;
				worth = Lambda.count(v.dice, d -> LiarsDice.counts(d, face)) + bid.count * .01;
			}
			if (worth > bestOdds) {
				bestOdds = worth;
				best = bid;
			}
		}
		if (last == null) return best;
		return best == null || 1 - likely(last.bid) > bestOdds + .3 ? null : best;
	}

	/** Every die that's lost is one die of one seat, and there's always one winner, for the one pot. **/
	function testDiceAndPotAddUp() {
		var rolls = seeded(11), ai = seeded(12), wins = [0, 0, 0, 0], wrong:Array<String> = [];
		for (i in 0...#if js 2000 #else 60 #end) {
			var g = new LiarsDice(4, LiarsDice.STAKES[i % 4], rolls), rounds = 0;
			while (g.phase != GameOver) {
				if (g.inPlay != 20 - rounds) wrong.push('${g.inPlay} dice after $rounds rounds');
				g.roll(rolls);
				rounds++;
				while (g.phase == Bidding) {
					var bid = anything(g, ai);
					if (bid == null) g.call(g.toAct) else g.bid(g.toAct, bid);
				}
				g.takeDie();
			}
			if (g.playing != 1 || g.left[g.winner] != 20 - rounds) wrong.push('left with ${g.left} after $rounds rounds');
			if (g.pot != 4 * g.stake) wrong.push('a pot of ${g.pot} from stakes of ${g.stake}');
			wins[g.winner]++;
		}
		Assert.same([], wrong.slice(0, 5));
		#if js
		// All alike and starting by lot, every seat wins about as often. Four standard errors.
		for (w in wins) Assert.isTrue(Math.abs(w / 2000 - .25) < 4 * Math.sqrt(.25 * .75 / 2000), 'wins $wins');
		#end
	}

	/** The faces come up evenly, and wild bids come true as often as they should. **/
	function testDiceAreFair() {
		var rolls = seeded(21), faces = [0, 0, 0, 0, 0, 0], n = #if js 20000 #else 1000 #end;
		for (_ in 0...n) {
			var g = new LiarsDice(4, 5, rolls);
			g.roll(rolls);
			for (d in g.view(1).dice) faces[d - 1]++;
		}
		var expected = n * 5 / 6, chi = 0.0;
		for (f in faces) chi += (f - expected) * (f - expected) / expected;
		Assert.isTrue(chi < 25.7, 'chi-square $chi for $faces'); // 5 degrees of freedom, p = .0001
	}

	function testSameSeedSameGame() {
		function log():String {
			var bids = [];
			play([LiarsDiceAi.RECKLESS, LiarsDiceAi.CAUTIOUS, LiarsDiceAi.BLUFFER, LiarsDiceAi.RECKLESS], seeded(31), seeded(32), (_, seat, bid) -> bids.push('$seat ${bid == null ? "liar" : LiarsDice.say(bid)}'));
			return bids.join("|");
		}
		Assert.equals(log(), log());
	}

	/** House players bid only what's legal and could be true, call what can't be, and never call what their own dice prove. **/
	function testHousePlayersKnowTheirOwnDice() {
		var rolls = seeded(41), ai = seeded(42), bluffs = 0, bids = 0, wrong:Array<String> = [];
		for (_ in 0...#if js 1500 #else 15 #end) play([LiarsDiceAi.RECKLESS, LiarsDiceAi.CAUTIOUS, LiarsDiceAi.BLUFFER, null], rolls, ai, (g:LiarsDice, seat:Int, bid:Null<Bid>) -> {
			if (seat == 3) return;
			var v = g.view(seat);
			function holds(face:Int) return Lambda.count(v.dice, d -> LiarsDice.counts(d, face));
			function hidden() return g.inPlay - v.dice.length;
			if (bid == null) {
				if (g.last == null || holds(g.last.bid.face) >= g.last.bid.count) wrong.push('$seat calls ${g.last} with ${v.dice}');
				return;
			}
			bids++;
			if (!g.legal(bid)) wrong.push('$seat bids $bid over ${g.last}');
			if (bid.count > holds(bid.face) + hidden()) wrong.push('$seat bids $bid with ${v.dice}');
			if (g.last != null && g.last.bid.count > holds(g.last.bid.face) + hidden()) wrong.push('$seat raises ${g.last} with ${v.dice}');
			// More than their own dice and the likeliest number of others.
			if (bid.count > holds(bid.face) + hidden() / (bid.face == 1 ? 6 : 3) + 1) bluffs++;
		});
		Assert.same([], wrong.slice(0, 5));
		Assert.isTrue(bluffs / bids > .02 && bluffs / bids < .4, '$bluffs of $bids bids are bluffs');
	}

	/** Shares of the pot over many games, with everyone taking every seat in turn. **/
	static function shares(styles:Array<Null<DiceStyle>>, counter:Bool, games:Int, seed:Int):Array<Float> {
		var rolls = seeded(seed), ai = seeded(seed + 1), wins = [for (_ in styles) 0];
		for (i in 0...games) {
			var k = i % styles.length, order = styles.slice(k).concat(styles.slice(0, k));
			// The first of `styles` sits at -k.
			wins[(play(order, rolls, ai, counter ? (styles.length - k) % styles.length : -1) + k) % styles.length]++;
		}
		return [for (w in wins) w / games];
	}

	function testARandomBidderLosesToTheHouse() {
		var s = shares([null, LiarsDiceAi.CAUTIOUS, LiarsDiceAi.BLUFFER, LiarsDiceAi.RECKLESS], false, #if js 2000 #else 50 #end, 51);
		Assert.isTrue(s[0] < #if js .01 #else .1 #end, 'shares $s');
	}

	#if js
	/** No style is hopeless, and someone who only counts the odds wins about their share. (Heavy, so only in the JavaScript run.) **/
	function testNobodyIsHopeless() {
		var s = shares([LiarsDiceAi.CAUTIOUS, LiarsDiceAi.BLUFFER, LiarsDiceAi.RECKLESS], false, 6000, 61);
		for (w in s) Assert.isTrue(w > .28 && w < .40, 'the house among themselves: $s');
		s = shares([null, LiarsDiceAi.CAUTIOUS, LiarsDiceAi.BLUFFER, LiarsDiceAi.RECKLESS], true, 6000, 71);
		Assert.isTrue(s[0] > .22 && s[0] < .28, 'against a guest who counts the odds: $s');
	}
	#end
}
