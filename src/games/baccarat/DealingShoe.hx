// SPDX-License-Identifier: AGPL-3.0-or-later
package games.baccarat;

import cards.Card;
import cards.Shoe;

/** Where the cards come from. The tables use a real shoe; tests stack the deck. **/
interface CardSource {
	/** Called before each coup. Opens a fresh shoe when the last one is done, and returns the card it burned; otherwise null. **/
	function beforeCoup():Null<Card>;

	function draw():Card;

	/** True when the coup being dealt is the shoe's last. **/
	var lastCoup(get, never):Bool;
}

/**
	A baccarat shoe. The first card of a fresh one is turned up and burned, with as many more face down as it
	counts (ten for a ten or a court card). The cut card lies 14 cards from the end: the coup it comes out in is
	finished and one more is played, which can never need more cards than there are.
**/
class DealingShoe implements CardSource {
	public static inline var CUT = 14;

	final shoe:Shoe;
	var fresh = true;
	var last = false;

	/** `rng` should be the table's own shuffle stream (§7.3). **/
	public function new(decks:Int, rng:rng.IRng) {
		var size = decks * Card.COUNT;
		// Half a card over, so rounding can't move the cut card.
		shoe = new Shoe(decks, (size - CUT + .5) / size, rng);
	}

	public function beforeCoup():Null<Card> {
		if (last) {
			shoe.shuffle();
			fresh = true;
		}
		// Out already as this coup starts, so it's the last.
		last = shoe.cutCardReached;
		if (!fresh) return null;
		fresh = false;
		var burned = shoe.draw();
		for (_ in 0...burnCount(burned)) shoe.draw();
		return burned;
	}

	/** How many cards go face down after the one turned up. **/
	public static function burnCount(c:Card):Int {
		var v = Tableau.value(c);
		return v == 0 ? 10 : v;
	}

	public function draw():Card return shoe.draw();

	public var lastCoup(get, never):Bool;

	function get_lastCoup():Bool return last;

	public var remaining(get, never):Int;

	inline function get_remaining():Int return shoe.remaining;
}
