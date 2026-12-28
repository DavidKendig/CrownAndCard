// SPDX-License-Identifier: AGPL-3.0-or-later
package games;

import games.baccarat.Tableau;

/**
	The exact chances of a baccarat coup from a full shoe, over every order its six cards can come in. The counts are
	whole numbers below 2^53, so nothing is rounded. The rules come from `Tableau`; only the counting is done here.
**/
class BaccaratOdds {
	/** Chances of each result. The flags say what chemin de fer's three choices are; punto banco draws every time. **/
	public static function count(decks:Int, punterDrawsOn5:Bool, bankDraws3v9:Bool, bankDraws5v4:Bool):{player:Float, banker:Float, tie:Float} {
		// Floats throughout: whole-number products would overflow.
		var left = [for (v in 0...10) decks * (v == 0 ? 16. : 4.)], wins = [0., 0., 0.], all = decks * 52.;
		function finish(p:Int, b:Int, ways:Float) wins[(Tableau.winner(p, b) : Int)] += ways;
		function punter(p:Int) return Tableau.punterMayChoose(p) ? punterDrawsOn5 : Tableau.playerDraws(p);
		function bank(b:Int, third:Null<Int>) return Tableau.bankerMayChoose(b, third) ? (b == 3 ? bankDraws3v9 : bankDraws5v4) : Tableau.bankerDraws(b, third);
		// A coup that needs fewer than six cards counts for every way the rest could lie.
		var two = (all - 4) * (all - 5), one = all - 5;
		// A hand's own two cards can come in either order, so each pair is dealt once.
		for (p1 in 0...10) for (p2 in p1...10) {
			var pairs = left[p1]-- * left[p2]-- * (p1 == p2 ? 1 : 2), p = (p1 + p2) % 10;
			for (b1 in 0...10) for (b2 in b1...10) {
				var ways = pairs * left[b1]-- * left[b2]-- * (b1 == b2 ? 1 : 2), b = (b1 + b2) % 10;
				if (Tableau.natural(p) || Tableau.natural(b)) finish(p, b, ways * two);
				else if (punter(p)) for (third in 0...10) {
					var drawn = ways * left[third]--;
					if (bank(b, third)) for (v in 0...10) finish((p + third) % 10, (b + v) % 10, drawn * left[v]);
					else finish((p + third) % 10, b, drawn * one);
					left[third]++;
				} else if (bank(b, null)) for (v in 0...10) finish(p, (b + v) % 10, ways * left[v] * one);
				else finish(p, b, ways * two);
				left[b1]++;
				left[b2]++;
			}
			left[p1]++;
			left[p2]++;
		}
		var orders = all * (all - 1) * (all - 2) * (all - 3) * two;
		if (wins[0] + wins[1] + wins[2] != orders) throw 'counted ${wins[0] + wins[1] + wins[2]} orders of $orders';
		return {player: wins[0] / orders, banker: wins[1] / orders, tie: wins[2] / orders};
	}
}
