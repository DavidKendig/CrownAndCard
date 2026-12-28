// SPDX-License-Identifier: AGPL-3.0-or-later
package games.liarsdice;

import games.liarsdice.LiarsDice;

/** How a house player leans. **/
typedef DiceStyle = {
	/** How often they bid as if they held more of a face than they do, 0 to 1. **/
	bluff:Float,

	/** How much they'd rather raise than call: added to what a raise seems worth. **/
	nerve:Float,

	/** How many dice above the lowest bid they'll jump. **/
	reach:Int,

	/** How far they believe that players hold what they bid on; 0 ignores the bids. **/
	trust:Float,
}

/**
	House players for Liar's Dice (§9.2, Normal). They weigh the odds that the
	last bid is a lie against what each raise is worth, which depends on whether
	the next player will believe it. They get a `View`, so they can't know more
	than their seat does.
**/
class LiarsDiceAi {
	// Tuned against one another, and against a guest who only counts the odds (LiarsDiceTest).

	/** Bids what the dice are good for, and believes what others say. **/
	public static final CAUTIOUS:DiceStyle = {bluff: .08, nerve: -.04, reach: 0, trust: .5};

	/** One bid in four is for dice that aren't there. **/
	public static final BLUFFER:DiceStyle = {bluff: .25, nerve: .02, reach: 1, trust: .3};

	/** Rather raises than calls, by two dice at once if need be. **/
	public static final RECKLESS:DiceStyle = {bluff: .15, nerve: .08, reach: 2, trust: .25};

	/** How far everyone is expected to believe a bid. **/
	static inline var READS = .5;

	/** The chance a bid seems to have when it's called half the time, and how sharply calls fall off above that. **/
	static inline var DOUBT = .4;

	static inline var EDGE = 9.0;

	/** How likely a bid that everyone believes is to come back round, as a share of an even split. **/
	static inline var RETURN = 1.4;

	/**
		How far a player's judgment wanders, for a raise and for a call, so the same dice aren't always played alike. This is what
		makes them Normal players: someone who only counts the odds holds their own against them (LiarsDiceTest).
	**/
	static inline var WAVER = .06;

	static inline var HUNCH = .3;

	/** The bid to make, or null to call the last bidder a liar. **/
	public static function decide(view:View, rng:rng.IRng, style:DiceStyle):Null<Bid> {
		var last = view.bids.length == 0 ? null : view.bids[view.bids.length - 1];
		var inPlay = 0, playing = 0;
		for (n in view.left) {
			inPlay += n;
			if (n > 0) playing++;
		}
		// A bluff is a bid for a hand with more of one face in it.
		var bluffed = rng.chance(style.bluff) ? rng.between(1, 6) : 0, extra = bluffed == 0 ? 0 : rng.between(1, 2);
		var best:Null<Bid> = null, bestWorth = 0.0;
		for (face in LiarsDice.FACES) {
			var held = holds(view, face), fewest = LiarsDice.fewest(face, last);
			// Their own dice can make a bid impossible: they never bid that, bluffing or not.
			var most = held + inPlay - view.dice.length;
			if (last != null) most = Std.int(Math.min(most, fewest + style.reach));
			if (most < fewest) continue;
			var hidden = odds(view, face, style.trust, view.seat), table = odds(view, face, READS, -1);
			for (count in fewest...most + 1) {
				var stands = atLeast(hidden, count - held - (face == bluffed ? extra : 0));
				// How it looks to someone who can't see these dice.
				var looks = atLeast(table, count);
				var called = 1 / (1 + Math.exp((looks - DOUBT) * EDGE));
				// The easier it is to follow, the likelier the bidding comes round again.
				var passes = 1 - RETURN * looks / playing;
				var worth = called * stands + (1 - called) * passes + style.nerve + wander(rng, WAVER);
				if (best == null || worth > bestWorth) {
					bestWorth = worth;
					best = {count: count, face: face};
				}
			}
		}
		if (last == null) return best;
		var stands = atLeast(odds(view, last.bid.face, style.trust, view.seat), last.bid.count - holds(view, last.bid.face));
		// Nobody raises over a bid that can't be true, or calls one their own dice make good.
		if (best == null || stands <= 0) return null;
		if (stands >= 1) return best;
		return 1 - stands + wander(rng, HUNCH) > bestWorth ? null : best;
	}

	static inline function wander(rng:rng.IRng, by:Float):Float return (rng.nextFloat() * 2 - 1) * by;

	/** How many of the seat's own dice count for a bid on `face`. **/
	static function holds(view:View, face:Int):Int {
		var n = 0;
		for (d in view.dice) if (LiarsDice.counts(d, face)) n++;
		return n;
	}

	/**
		The chance of each number of dice that count for `face`, under all the cups but `except`'s. Someone who has bid on a face more
		likely holds it, and ones to go with it: every bid adds `trust` to the one in six that each of their dice shows it.
	**/
	static function odds(view:View, face:Int, trust:Float, except:Int):Array<Float> {
		var out = [1.0];
		for (seat in 0...view.left.length) {
			if (seat == except || view.left[seat] == 0) continue;
			var all = 6.0, match = face == 1 ? 1.0 : 2.0;
			for (b in view.bids) if (b.seat == seat) {
				all += trust;
				if (b.bid.face == face) match += trust;
				if (b.bid.face == 1) {
					if (face != 1) match += trust;
				} else {
					all += trust / 2;
					match += trust / 2;
				}
			}
			var p = match / all;
			for (_ in 0...view.left[seat]) {
				out.push(0);
				var i = out.length;
				while (--i > 0) out[i] = out[i] * (1 - p) + out[i - 1] * p;
				out[0] *= 1 - p;
			}
		}
		return out;
	}

	/** The chance of `need` or more. **/
	static function atLeast(odds:Array<Float>, need:Int):Float {
		if (need <= 0) return 1;
		var p = 0.0;
		for (i in need...odds.length) p += odds[i];
		return p;
	}
}
