// SPDX-License-Identifier: AGPL-3.0-or-later
package games;

import cards.Card;
import games.canasta.Canasta;
import games.canasta.CanastaAi;
import rng.ChaChaRng;
import utest.Assert;

class CanastaTest extends utest.Test {
	static function rng(label:String) return ChaChaRng.fromSeed(TestUtil.countingSeed()).fork('test-canasta/$label');

	static function h(codes:String):Array<Card> return [for (c in codes.split(" ")) Card.parse(c)];

	/** A throwaway deal that just needs to populate the stock; tests overwrite both hands directly. **/
	function baseline():Canasta {
		var g = new Canasta();
		var order = h("3c 3d 4c 4d 5c 5d 6c 6d 7c 7d 8c 8d 9c 9d Tc Td Jc Jd Qc Qd Kc Kd Ac Ad Kh");
		g.startDeal(order);
		return g;
	}

	function testMeldingThreeNaturalsWorks() {
		var g = baseline();
		g.drawFromStock();
		g.hands[0].resize(0);
		for (c in h("7c 7d 7h Kc Qd")) g.hands[0].push(c);
		g.meld(h("7c 7d 7h"));
		Assert.equals(1, g.melds[0].length);
		Assert.equals(7, g.melds[0][0].rank);
		Assert.equals(3, g.melds[0][0].cards.length);
		Assert.equals(2, g.hands[0].length);
	}

	function testWildCardsCannotOutnumberNaturals() {
		var g = baseline();
		g.drawFromStock();
		g.hands[0].resize(0);
		for (c in h("7c 2d 2h Kc")) g.hands[0].push(c);
		Assert.raises(() -> g.meld(h("7c 2d 2h"))); // 1 natural, 2 wild: too many wild
	}

	function testTwoNaturalsAndAWildCanCompleteAMeld() {
		var g = baseline();
		g.drawFromStock();
		g.hands[0].resize(0);
		for (c in h("7c 7d 2h Kc Qd")) g.hands[0].push(c);
		g.meld(h("7c 7d 2h")); // 2 natural + 1 wild: allowed
		Assert.equals(1, g.melds[0].length);
	}

	function testTakingTheDiscardPileNeedsTwoNaturalMatchesOrAnExistingMeld() {
		var g = baseline();
		g.discardPile.resize(0);
		g.discardPile.push(Card.parse("9c"));
		g.hands[0].resize(0);
		for (c in h("9d Kh Qc")) g.hands[0].push(c); // only 1 natural nine: not enough
		Assert.isFalse(g.canTakeDiscard());
		g.hands[0].push(Card.parse("9h")); // now 2 naturals
		Assert.isTrue(g.canTakeDiscard());
		g.takeDiscard();
		Assert.equals(0, g.discardPile.length);
		Assert.equals(3, g.melds[0][0].cards.length);
	}

	/** The top card has to go down for the pile to be taken (pagat.com): it can't just be collected. **/
	function testTheTopCardOfThePileIsMeldedAtOnce() {
		var g = baseline();
		g.discardPile.resize(0);
		for (c in h("9s Kc 9c")) g.discardPile.push(c);
		g.hands[0].resize(0);
		for (c in h("9d 9h Qc")) g.hands[0].push(c);
		g.takeDiscard();
		Assert.equals(1, g.melds[0].length);
		Assert.same(["9c", "9d", "9h"], [for (c in g.melds[0][0].cards) c.code]);
		Assert.same(["Qc", "9s", "Kc"], [for (c in g.hands[0]) c.code]); // the pile's own nine isn't used for it
		Assert.equals(Turn, g.phase);
		// On a meld that's down it needs nothing from the hand.
		g.discard(Card.parse("Kc"));
		g.drawFromStock();
		g.discard(g.discards()[0]);
		g.discardPile.resize(0);
		for (c in h("4c 9c")) g.discardPile.push(c);
		g.takeDiscard();
		Assert.equals(4, g.melds[0][0].cards.length);
		Assert.same(["Qc", "9s", "4c"], [for (c in g.hands[0]) c.code]);
	}

	function testTakingThePileCanGoOut() {
		var g = baseline();
		g.melds[0].push({rank: 8, cards: h("8c 8d 8h 8s 8c 8d 8h")});
		g.discardPile.resize(0);
		g.discardPile.push(Card.parse("9c"));
		g.hands[0].resize(0);
		for (c in h("9d 9h")) g.hands[0].push(c);
		g.takeDiscard();
		Assert.equals(HandOver, g.phase);
		Assert.equals(0, g.goneOut);
	}

	/** Four jacks and a king, no canasta: all four can't go down, but three can. **/
	function testAsManyOfARankAsTheRulesAllowGoDown() {
		Assert.equals(3, holding("Jc Jd Jh Js Kc").layable(Card.JACK).length);
		Assert.equals(4, holding("Jc Jd Jh Js Kc 4s").layable(Card.JACK).length);
		Assert.equals(4, holding("Jc Jd Jh Js Kc", true).layable(Card.JACK).length);
		Assert.equals(0, holding("Jc Jd Jh Kc").layable(Card.JACK).length);
		Assert.equals(0, holding("Jc Jd Kc 4s 5s").layable(Card.JACK).length);
		var g = holding("Jc Jd Jh Kc 4s Js Jc");
		g.meld(h("Jc Jd Jh"));
		Assert.equals(2, g.layable(Card.JACK).length);
		g.hands[0].remove(Card.parse("4s"));
		Assert.equals(1, g.layable(Card.JACK).length);
	}

	/** The hand is scored when nobody can draw any more, only without the 100 for going out (pagat.com). **/
	function testTheHandIsScoredWhenTheStockRunsOut() {
		var g = baseline();
		g.stock.resize(0);
		g.melds[0].push({rank: 8, cards: h("8c 8d 8h 8s 8c 8d 8h")});
		g.hands[0].resize(0);
		for (c in h("Kc 4s")) g.hands[0].push(c);
		g.hands[1].resize(0);
		g.hands[1].push(Card.parse("Ac"));
		g.drawFromStock();
		Assert.equals(HandOver, g.phase);
		Assert.equals(-1, g.goneOut);
		Assert.equals(555, g.scores[0]); // 70 and 500 for the natural canasta, less 15 in the hand
		Assert.equals(-20, g.scores[1]);
	}

	function testGoingOutRequiresACanasta() {
		var g = baseline();
		g.drawFromStock();
		g.hands[0].resize(0);
		for (c in h("7c 7d 7h Kc Qd")) g.hands[0].push(c);
		g.meld(h("7c 7d 7h"));
		g.hands[0].pop();
		Assert.raises(() -> g.discard(Card.parse("Kc"))); // only one card left, but no canasta yet
	}

	function testGoingOutWithACanastaScoresTheHand() {
		var g = baseline();
		g.drawFromStock();
		g.hands[0].resize(0);
		for (c in h("7c 7d 7h 7s 2c 2d 2h Kc")) g.hands[0].push(c);
		g.hands[1].resize(0);
		for (c in h("3c 4d 5h 6s Qc")) g.hands[1].push(c);
		g.meld(h("7c 7d 7h 7s 2c 2d 2h")); // 4 natural + 3 wild: a 7-card (mixed) canasta
		Assert.isTrue(g.hasCanasta(0));
		g.discard(Card.parse("Kc"));
		Assert.equals(HandOver, g.phase);
		Assert.equals(0, g.goneOut);
		// Seat 0: 4x5 (sevens) + 3x20 (wild) = 80, +300 mixed-canasta bonus, +100 for going out.
		Assert.equals(480, g.scores[0]);
		// Seat 1: no melds, all 5 cards score against them (5+5+5+5+10).
		Assert.equals(-30, g.scores[1]);
	}

	/** Deals, and hands seat 0 these cards in its turn, with one seven-card canasta down if asked for. **/
	function holding(codes:String, canasta = false):Canasta {
		var g = baseline();
		g.drawFromStock();
		if (canasta) g.melds[0].push({rank: 8, cards: h("8c 8d 8h 8s 8c 8d 8h")});
		g.hands[0].resize(0);
		for (c in h(codes)) g.hands[0].push(c);
		return g;
	}

	/** Melding down to a single card without a canasta was a dead end: it could neither be discarded nor melded. **/
	function testTwoCardsStayBehindUntilThereIsACanasta() {
		var g = holding("7c 7d 7h Kc");
		Assert.isFalse(g.canMeld(h("7c 7d 7h")));
		Assert.raises(() -> g.meld(h("7c 7d 7h")));
		Assert.equals(4, g.hands[0].length); // nothing left the hand
		Assert.isFalse(holding("7c 7d 7h").canMeld(h("7c 7d 7h"))); // nor all of them
		Assert.isTrue(holding("7c 7d 7h Kc 4s").canMeld(h("7c 7d 7h")));
		var on = holding("7c 7d 7h Kc 4s 7s");
		on.meld(h("7c 7d 7h"));
		Assert.isTrue(on.canLayOn(0, h("7s")));
		on.layOn(0, h("7s"));
		Assert.isFalse(on.canLayOn(0, h("4s")));
		on.hands[0].remove(Card.parse("4s"));
		on.hands[0].push(Card.parse("7s"));
		Assert.isFalse(on.canLayOn(0, h("7s"))); // the king would be all that's left
		Assert.isTrue(holding("7c 7d 7h Kc", true).canMeld(h("7c 7d 7h"))); // with a canasta the king can go out
	}

	function testMeldingTheLastCardGoesOut() {
		var g = holding("7c 7d 7h", true);
		g.meld(h("7c 7d 7h"));
		Assert.equals(HandOver, g.phase);
		Assert.equals(0, g.goneOut);
		// Sevens 15, eights 70, a natural canasta 500 and 100 for going out.
		Assert.equals(685, g.scores[0]);
		// The meld that makes the canasta may use the last cards too.
		var laid = holding("7c 7d 7h 7s 9c 9d", false);
		laid.meld(h("7c 7d 7h 7s"));
		laid.hands[0].resize(0);
		for (c in h("7c 7d 2h")) laid.hands[0].push(c);
		laid.layOn(0, h("7c 7d 2h"));
		Assert.equals(0, laid.goneOut);
	}

	/** Deuces can't be thrown, but a hand of nothing else would have no way to end the turn. **/
	function testADeuceIsOnlyDiscardedFromAHandOfDeuces() {
		var g = holding("2c Kd");
		Assert.same(["Kd"], [for (c in g.discards()) c.code]);
		Assert.raises(() -> g.discard(Card.parse("2c")));
		var deuces = holding("2c 2h");
		Assert.equals(2, deuces.discards().length);
		deuces.discard(Card.parse("2h"));
		Assert.equals(1, deuces.turn);
		Assert.isFalse(deuces.canTakeDiscard());
	}

	function testARankThatIsDownIsNotMeldedTwice() {
		var g = holding("7c 7d 7h 7s 7c 7d Kc Qd");
		g.meld(h("7c 7d 7h"));
		g.meld(h("7s 7c 7d"));
		Assert.equals(1, g.melds[0].length);
		Assert.equals(6, g.melds[0][0].cards.length);
	}

	/** Two decks: one seven of clubs isn't three of them. **/
	function testACardCannotBeMeldedTwice() {
		var g = holding("7c 7d Kc Qd 4s");
		Assert.raises(() -> g.meld(h("7c 7c 7c")));
		Assert.equals(5, g.hands[0].length);
	}

	/** Two hands of one card used to pass the same discards to and fro forever. **/
	function testThePileIsOnlyTakenIfItsTopCardCanGoDown() {
		var g = baseline();
		g.melds[0].push({rank: 9, cards: h("9c 9d 9h")});
		g.discardPile.resize(0);
		g.discardPile.push(Card.parse("9s"));
		g.hands[0].resize(0);
		g.hands[0].push(Card.parse("Kc"));
		Assert.isFalse(g.canTakeDiscard()); // laying the nine down would leave the king alone
		g.hands[0].push(Card.parse("Qc"));
		Assert.isTrue(g.canTakeDiscard());
	}

	/** House player against house player: every turn ends, every card is accounted for and somebody wins. **/
	function testHousePlayersFinishTheirGames() {
		var r = rng("games"), out = 0, hands = 0;
		for (_ in 0...3) {
			var g = new Canasta();
			while (g.phase != GameOver && hands < 200) {
				g.dealFrom(r);
				hands++;
				var turns = 0;
				while (g.phase == Draw && turns++ < 400) {
					var seat = g.turn;
					CanastaAi.takeTurn(g, seat);
					var total = g.hands[0].length + g.hands[1].length + g.stock.length + g.discardPile.length;
					for (side in g.melds) for (m in side) total += m.cards.length;
					if (total != 104) Assert.fail('$total cards on the table');
				}
				Assert.isTrue(g.phase == HandOver || g.phase == GameOver, 'hand $hands stopped in ${g.phase}');
				if (g.phase != HandOver && g.phase != GameOver) return;
				if (g.goneOut >= 0) out++;
			}
			Assert.isTrue(g.winner >= 0);
		}
		Assert.isTrue(out * 2 > hands, 'went out in only $out of $hands hands');
	}
}
