// SPDX-License-Identifier: AGPL-3.0-or-later
package games.videopoker;

import cards.Card;
import games.videopoker.VideoPoker;

/**
	The best cards to hold (§6.4), worked out exactly: what each of the 32
	ways to hold pays on average over every draw the other 47 cards allow.

	Holding nothing alone leaves 1,533,939 draws, so they're counted instead
	of dealt. Hands with a matching rank are counted rank by rank, carrying
	only what the hand is so far; straights and flushes have no matching ranks
	and are counted by their ten runs and four suits. All 32 take well under a
	frame. It sees only the five dealt cards, as the player does.
**/
class HoldAdvice {
	// What a hand's matching ranks make of it so far. A low pair pays nothing, but one card can still make it something.
	static inline var NOTHING = 0;
	static inline var LOW_PAIR = 1;
	static inline var HIGH_PAIR = 2;
	static inline var TWO_PAIR = 3;
	static inline var TRIPS = 4;
	static inline var FULL_HOUSE = 5;
	static inline var QUADS = 6;
	static inline var STATES = 7;

	static final PAYS:Array<Pay> = [Nothing, Nothing, JacksOrBetter, TwoPair, ThreeOfAKind, FullHouse, FourOfAKind];

	/** Which of the five cards to hold, as bits, and what that pays on average, in coins. **/
	public static function best(hand:Array<Card>, coins:Int):{hold:Int, value:Float} {
		var hold = 0, value = -1.0;
		// From holding everything down, so that of two equal holds the one with more cards wins.
		var mask = 31;
		while (mask >= 0) {
			var v = worth(hand, mask, coins);
			if (v > value) {
				value = v;
				hold = mask;
			}
			mask--;
		}
		return {hold: hold, value: value};
	}

	/** What holding the cards in `mask` pays on average, in coins. **/
	public static function worth(hand:Array<Card>, mask:Int, coins:Int):Float {
		var draws = 5, kept = [for (_ in 0...Card.ACE + 1) 0], left = [for (_ in 0...Card.ACE + 1) 4];
		// The cards still to come, and those held, as one bit for each rank in each suit.
		var stock = [for (_ in 0...4) 0x7FFC], hold = [for (_ in 0...4) 0], ranks = 0;
		for (i in 0...5) {
			var c = hand[i], s:Int = c.suit;
			left[c.rank]--;
			stock[s] &= ~(1 << c.rank);
			if (mask & 1 << i == 0) continue;
			draws--;
			kept[c.rank]++;
			hold[s] |= 1 << c.rank;
			ranks |= 1 << c.rank;
		}
		var total = 0.0;
		var ways = matching(kept, left, draws);
		for (state in 1...STATES) total += ways[state] * PAYS[state].coins(coins);
		// No straight and no flush holds two of a rank.
		if (bits(ranks) == 5 - draws) total += runsAndSuits(left, stock, hold, ranks, draws, coins);
		return total / choose(47, draws);
	}

	/** In how many ways `draws` more cards end in each state, by how many of every rank they bring. **/
	static function matching(kept:Array<Int>, left:Array<Int>, draws:Int):Array<Float> {
		// ways[n * STATES + state]: n cards drawn so far.
		var ways = [for (_ in 0...(draws + 1) * STATES) 0.0];
		ways[NOTHING] = 1;
		for (rank in 2...Card.ACE + 1) {
			var next = [for (_ in 0...ways.length) 0.0];
			for (n in 0...draws + 1) for (state in 0...STATES) {
				var w = ways[n * STATES + state];
				if (w == 0) continue;
				for (more in 0...Std.int(Math.min(draws - n, left[rank])) + 1)
					next[(n + more) * STATES + after(state, rank, kept[rank] + more)] += w * choose(left[rank], more);
			}
			ways = next;
		}
		return ways.slice(draws * STATES);
	}

	/** What `count` cards of one rank make of a hand that was `state` without them. **/
	static function after(state:Int, rank:Int, count:Int):Int
		return switch count {
			case 0, 1: state;
			case 2: state == NOTHING ? (rank >= Card.JACK ? HIGH_PAIR : LOW_PAIR) : state == TRIPS ? FULL_HOUSE : TWO_PAIR;
			case 3: state == NOTHING ? TRIPS : FULL_HOUSE;
			default: QUADS;
		}

	/** What the draws that end in a straight, a flush or both pay together, in coins. **/
	static function runsAndSuits(left:Array<Int>, stock:Array<Int>, hold:Array<Int>, ranks:Int, draws:Int, coins:Int):Float {
		var straights = 0.0, flushes = 0.0, straightFlushes = 0, royals = 0;
		for (s in 0...4) if (hold[s] == ranks) flushes += choose(bits(stock[s]), draws);
		for (high in 5...Card.ACE + 1) {
			// The ace is the low card of the lowest run.
			var run = high == 5 ? 1 << Card.ACE | 0x3C : 0x1F << high - 4;
			if (ranks & ~run != 0) continue;
			var need = run & ~ranks, ways = 1.0;
			for (r in 2...Card.ACE + 1) if (need & 1 << r != 0) ways *= left[r];
			straights += ways;
			for (s in 0...4) if (hold[s] == ranks && need & ~stock[s] == 0) if (high == Card.ACE) royals++ else straightFlushes++;
		}
		var both = straightFlushes + royals;
		return (straights - both) * Pay.Straight.coins(coins) + (flushes - both) * Pay.Flush.coins(coins)
			+ straightFlushes * Pay.StraightFlush.coins(coins) + royals * Pay.RoyalFlush.coins(coins);
	}

	/** How many ways there are to take `k` of `n` cards, for the few cards a hand draws. **/
	static function choose(n:Int, k:Int):Float {
		var ways = 1.0;
		for (i in 0...k) ways = ways * (n - i) / (i + 1);
		return ways;
	}

	static function bits(v:Int):Int {
		var n = 0;
		while (v != 0) {
			v &= v - 1;
			n++;
		}
		return n;
	}
}
