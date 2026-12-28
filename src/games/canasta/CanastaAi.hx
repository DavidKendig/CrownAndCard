// SPDX-License-Identifier: AGPL-3.0-or-later
package games.canasta;

import cards.Card;

/** Simple heuristic Canasta: take a free meld off the discard pile, meld every rank it can, discard the costliest spare. **/
class CanastaAi {
	public static function takeTurn(game:Canasta, seat:Int):Void {
		if (game.canTakeDiscard()) game.takeDiscard() else game.drawFromStock();
		if (game.phase != Turn) return; // the stock ran out or the pile's top card took the last ones; the hand just ended

		for (rank in Canasta.WILD_RANK + 1...Card.ACE + 1) {
			var cards = game.layable(rank);
			if (cards.length == 0) continue;
			var at = game.meldOfRank(seat, rank);
			if (at < 0) game.meld(cards) else game.layOn(at, cards);
			if (game.phase != Turn) return; // that was the last card, and the hand's over
		}
		// Lay any spare wild cards onto the meld nearest a canasta rather than get stuck holding them.
		var spareWild = [for (c in game.hands[seat]) if (Canasta.isWild(c)) c];
		for (c in spareWild) {
			var best = -1;
			for (i in 0...game.melds[seat].length) {
				if (!game.canLayOn(i, [c])) continue;
				if (best < 0 || worth(game.melds[seat][i].cards.length) > worth(game.melds[seat][best].cards.length)) best = i;
			}
			if (best < 0) break;
			game.layOn(best, [c]);
			if (game.phase != Turn) return;
		}

		var spare = game.discards(), costliest = spare[0];
		for (c in spare) if (Canasta.pointValue(c) > Canasta.pointValue(costliest)) costliest = c;
		game.discard(costliest);
	}

	/** How much a wild card helps a meld of this many cards: the longer the better, until it's a canasta. **/
	static function worth(cards:Int):Int return cards < 7 ? cards : 0;
}
