// SPDX-License-Identifier: AGPL-3.0-or-later
package games.poker;

import cards.Card;
import cards.Deck;
import games.poker.PokerAi.PokerStyle;
import games.poker.PokerTable.Action;
import games.poker.StudTable.StudView;

/**
	Seven-card stud opponents (§9.2): Monte Carlo equity, as at the Hold'em
	table, over the cards the seat hasn't seen. Up cards count, folded ones
	too, so an NPC knows when its flush cards are gone. An opponent who has
	bet or raised is dealt the better of two or three down-card pairs in each
	sample, which is all the AI reads into the betting.

	It works from a StudView, which holds nothing the seat can't see.
**/
class StudAi {
	/** What a call has to be worth beyond its pot odds, by street (3 to 7): bets are still to come on the early ones. **/
	static final CUSHION = [.04, .04, .025, .01, -.01];

	public static function decide(v:StudView, rng:rng.IRng, style:PokerStyle, samples = 160):Action {
		var l = v.legal, equity = equity(v, rng, samples), players = v.opponents.length + 1;
		// 1 is an even share of the pot, whatever the number of hands in it.
		var edge = equity * players;
		// On an open pair the bigger bet goes in with the stronger hand.
		function raise():Action return RaiseTo(l.raises[edge > 1.75 ? l.raises.length - 1 : 0]);
		var worth = 1.42 - .24 * style.aggression + .1 * v.bets;
		var pushes = l.raises.length > 0 && edge > worth;
		if (l.canCheck) {
			if (pushes || (l.raises.length > 0 && rng.chance((.04 + .14 * style.aggression) / v.opponents.length))) return raise();
			return Check;
		}
		if (pushes) return raise();
		if (!l.canFold) return Call;
		var odds = l.toCall / (v.pot + l.toCall);
		if (equity + .2 * (style.looseness - .5) >= odds + CUSHION[v.street - 3]) return Call;
		return Fold;
	}

	/** Share of the pot the seat wins on average once every hand has its seven cards. **/
	public static function equity(v:StudView, rng:rng.IRng, samples:Int):Float {
		var seen = v.cards.concat(v.dead);
		for (o in v.opponents) seen = seen.concat(o.up);
		var unseen = [for (c in Deck.standard()) if (seen.indexOf(c) < 0) c];
		var total = 0.0;
		for (_ in 0...samples) {
			// A partial Fisher-Yates shuffle: only the cards this sample needs.
			var at = 0;
			function draw(n:Int):Array<Card> return [for (_ in 0...n) {
				var j = at + rng.below(unseen.length - at), c = unseen[j];
				unseen[j] = unseen[at];
				unseen[at++] = c;
			}];
			var mine = HandEval.score(v.cards.concat(draw(7 - v.cards.length))), ties = 1;
			for (o in v.opponents) {
				var hand = o.up.concat(draw(2));
				for (_ in 0...(o.pushes > 2 ? 2 : o.pushes)) {
					var other = o.up.concat(draw(2));
					if (HandEval.value(other) > HandEval.value(hand)) hand = other;
				}
				var score = HandEval.score(hand.concat(draw(7 - hand.length)));
				if (score > mine) {
					ties = 0;
					break;
				}
				if (score == mine) ties++;
			}
			if (ties > 0) total += 1 / ties;
		}
		return total / samples;
	}
}
