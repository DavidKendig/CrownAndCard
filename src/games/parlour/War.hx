// SPDX-License-Identifier: AGPL-3.0-or-later
package games.parlour;

import games.PlayLog;
import cards.Card;
import cards.Deck;

/** One battle: the face-up cards each war turned over, and who took the lot. **/
typedef Battle = {
	/** Face-up pairs, [you, them], one per round of the battle (more than one means war). **/
	var faceUp:Array<Array<Card>>;

	/** Every card won, face-down ones included. **/
	var cards:Int;

	var winner:Int;
}

/**
	War (bicyclecards.com): 26 cards each. Both turn up a card; the higher
	rank (aces high) takes both, to the bottom of their stack. Equal ranks
	mean war: each puts one card face down and one face up, and the higher
	face-up card takes everything; repeat while they match. First to hold all
	52 wins. The winner's own cards go under first, then the loser's: put away
	yours first every time, close to half of all deals went round in circles
	and never ended.

	House rule for what the printed rules leave open: a player who runs short
	in a war turns up their last card instead; one with no cards at all loses.
**/
class War {
	public static inline var YOU = 0;
	public static inline var THEM = 1;

	/** Index 0 is the top of each stack. **/
	public final stacks:Array<Array<Card>>;

	public var winner(default, null) = -1;
	public var battles(default, null) = 0;

	public function new(rng:rng.IRng) {
		var deck = Deck.standard();
		rng.shuffle(deck);
		stacks = [[for (i in 0...26) deck[i * 2]], [for (i in 0...26) deck[i * 2 + 1]]];
	}

	public static function fromStacks(a:Array<Card>, b:Array<Card>, rng:rng.IRng):War {
		var g = new War(rng);
		g.stacks[0] = a.copy();
		g.stacks[1] = b.copy();
		return g;
	}

	public function battle():Battle {
		if (winner >= 0) throw 'The game is over';
		battles++;
		var pile:Array<Array<Card>> = [[], []];
		var faceUp:Array<Array<Card>> = [];
		while (true) {
			// Each turns up a card (the last one, if short during a war).
			var up:Array<Card> = [for (p in 0...2) stacks[p].shift()];
			for (p in 0...2) pile[p].push(up[p]);
			faceUp.push(up);
			PlayLog.note('${PlayLog.who(YOU)} ${up[0].toString()}, ${PlayLog.who(THEM)} ${up[1].toString()}' + (up[0].rank == up[1].rank ? ": war!" : ""));
			if (up[0].rank != up[1].rank) {
				return finish(faceUp, pile, up[0].rank > up[1].rank ? YOU : THEM);
			}
			// War: one face down, then another face up. Out of cards entirely loses.
			for (p in 0...2) if (stacks[p].length == 0) return finish(faceUp, pile, 1 - p);
			for (p in 0...2) if (stacks[p].length > 1) pile[p].push(stacks[p].shift());
		}
	}

	function finish(faceUp:Array<Array<Card>>, pile:Array<Array<Card>>, w:Int):Battle {
		var count = pile[0].length + pile[1].length;
		for (p in [w, 1 - w]) for (c in pile[p]) stacks[w].push(c);
		if (stacks[1 - w].length == 0) winner = w;
		PlayLog.play(w, 'takes $count cards');
		return {faceUp: faceUp, cards: count, winner: w};
	}
}
