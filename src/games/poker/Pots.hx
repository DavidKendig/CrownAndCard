// SPDX-License-Identifier: AGPL-3.0-or-later
package games.poker;

import games.poker.PokerTable.Seat;

typedef Pot = {
	var amount:Int;

	/** The live seats that paid their full share of it. **/
	var eligible:Array<Int>;
}

/** The main pot and the side pots (§6.4), as every poker game here divides them at a showdown. **/
class Pots {
	/**
		Splits what the seats put in this hand, the main pot first. `carried` is dead money for the main pot.
		Chips a folded seat put in above the last live seat's level go to the last pot.
	**/
	public static function divide(seats:Array<Seat>, carried = 0):Array<Pot> {
		var levels = [];
		for (s in seats) if (s.live && levels.indexOf(s.total) < 0) levels.push(s.total);
		levels.sort((a, b) -> a - b);
		var prev = 0, pots = [];
		for (li => level in levels) {
			var amount = 0;
			for (s in seats) amount += Std.int(Math.max(0, Math.min(s.total, level) - prev));
			if (li == 0) amount += carried;
			if (li == levels.length - 1) for (s in seats) if (s.total > level) amount += s.total - level;
			pots.push({amount: amount, eligible: [for (i => s in seats) if (s.live && s.total >= level) i]});
			prev = level;
		}
		return pots;
	}

	/** The best hands among the pot's seats; `scores` holds HandEval.score for each seat. **/
	public static function winners(pot:Pot, scores:Array<Int>):Array<Int> {
		var best = -1;
		for (i in pot.eligible) if (scores[i] > best) best = scores[i];
		return [for (i in pot.eligible) if (scores[i] == best) i];
	}

	/** What each of `winners` gets of `amount`. Chips that don't divide go one each to the first of them. **/
	public static function shares(amount:Int, winners:Array<Int>):Array<Int> {
		var share = Std.int(amount / winners.length), odd = amount - share * winners.length;
		return [for (k in 0...winners.length) share + (k < odd ? 1 : 0)];
	}
}
