// SPDX-License-Identifier: AGPL-3.0-or-later
package games.threecard;

import cards.Card;
import games.poker.HandEval;

/**
	Ranks three-card poker hands (§6.4) as one integer where higher is better:
	the category first, then the deciding ranks. With three cards a straight
	is rarer than a flush and three of a kind rarer than either, so the order
	differs from the five-card game's.
**/
class ThreeCardHand {
	public static inline var HIGH_CARD = 0;
	public static inline var PAIR = 1;
	public static inline var FLUSH = 2;
	public static inline var STRAIGHT = 3;
	public static inline var TRIPS = 4;
	public static inline var STRAIGHT_FLUSH = 5;

	public static function score(cards:Array<Card>):Int {
		if (cards.length != 3) throw 'Need 3 cards, got ${cards.length}';
		var ranks = [for (c in cards) c.rank];
		ranks.sort((a, b) -> b - a);
		var high = ranks[0], mid = ranks[1], low = ranks[2];
		if (high == low) return make(TRIPS, high);
		// The middle card is always one of the pair.
		if (high == mid || mid == low) return make(PAIR, mid, high == mid ? low : high);
		var flush = cards[0].suit == cards[1].suit && cards[1].suit == cards[2].suit;
		// The ace is low only in A-2-3, the lowest straight; K-A-2 isn't one.
		var straight = high - low == 2;
		if (high == Card.ACE && mid == 3) {
			straight = true;
			high = 3;
			mid = 2;
			low = 1;
		}
		return make(straight ? (flush ? STRAIGHT_FLUSH : STRAIGHT) : flush ? FLUSH : HIGH_CARD, high, mid, low);
	}

	static inline function make(category:Int, first:Int, second = 0, third = 0):Int return category << 12 | first << 8 | second << 4 | third;

	public static inline function category(score:Int):Int return score >> 12;

	/** Whether the dealer may play this hand: queen high or anything better. **/
	public static inline function qualifies(score:Int):Bool return score >= Card.QUEEN << 8;

	/** "Pair of kings, 9 kicker": every rank that can decide a showdown is in it. **/
	public static function describe(score:Int):String {
		var first = score >> 8 & 15, second = score >> 4 & 15, third = score & 15;
		return switch category(score) {
			case HIGH_CARD: '${PlayLog.rank(first)}-${PlayLog.rank(second)}-${PlayLog.rank(third)} high';
			case PAIR: 'Pair of ${HandEval.plural(first)}, ${HandEval.rankName(second).toLowerCase()} kicker';
			case FLUSH: '${PlayLog.rank(first)}-${PlayLog.rank(second)}-${PlayLog.rank(third)} flush';
			case STRAIGHT: '${HandEval.rankName(first)}-high straight';
			case TRIPS: 'Three ${HandEval.plural(first)}';
			default: '${HandEval.rankName(first)}-high straight flush';
		}
	}
}
