// SPDX-License-Identifier: AGPL-3.0-or-later
package games;

import cards.Card;
import cards.Deck;
import games.threecard.ThreeCardHand;
import games.threecard.ThreeCardPoker;
import rng.ChaChaRng;
import utest.Assert;

/** Deals the player and the dealer the hands it's given. **/
private class StackedDeck implements rng.IRng {
	final first:Array<Card>;

	public function new(player:Array<Card>, dealer:Array<Card>) first = [for (i in 0...6) i % 2 == 0 ? player[i >> 1] : dealer[i >> 1]];

	public function shuffle<T>(items:Array<T>):Void {
		var deck:Array<Card> = cast items;
		for (c in first) deck.remove(c);
		for (i in 0...first.length) deck.insert(i, first[i]);
	}

	public function nextU32():Int throw "not used by ThreeCardPoker";
	public function below(bound:Int):Int throw "not used by ThreeCardPoker";
	public function between(lo:Int, hi:Int):Int throw "not used by ThreeCardPoker";
	public function nextFloat():Float throw "not used by ThreeCardPoker";
	public function chance(p:Float):Bool throw "not used by ThreeCardPoker";
	public function pickWeighted<T>(items:Array<T>, weights:Array<Int>):T throw "not used by ThreeCardPoker";
}

class ThreeCardPokerTest extends utest.Test {
	static function h(codes:String):Array<Card> return [for (c in codes.split(" ")) Card.parse(c)];

	static function score(codes:String):Int return ThreeCardHand.score(h(codes));

	static function stream(name:String):ChaChaRng return ChaChaRng.fromSeed(TestUtil.countingSeed()).fork("test-three-card/" + name);

	static function table(player:String, dealer:String, purse = 1000):{wallet:core.Wallet, game:ThreeCardPoker} {
		var wallet = new core.Wallet(purse);
		return {wallet: wallet, game: new ThreeCardPoker(wallet, new StackedDeck(h(player), h(dealer)))};
	}

	/** What a hand wins (or loses) for these bets. **/
	static function net(player:String, dealer:String, ante:Int, pairPlus:Int, stay = true):Int {
		var t = table(player, dealer);
		t.game.deal(ante, pairPlus);
		if (ante > 0) if (stay) t.game.playOn() else t.game.fold();
		t.game.collect();
		return t.wallet.sovereigns - 1000;
	}

	/** From the lowest hand to the highest; neighbors must be in order, not equal. **/
	function testRankingOfThreeCards() {
		var order = [
			"2c 3d 5h", "2c 4d 5h", "7c 8d Th", "Jc 9d 8h", "Qc 3d 2h", "Qc 6d 4h", "Qc 7d 2h", "Kc Qd Th", "Ac 3d 4h", "Ac Kd 2h", "Ac Kd Jh", // K-A-2 is no straight
			"2c 2d 3h", "2c 2d Ah", "3c 3d 2h", "Ac Ad Kh", // pairs, then the kicker
			"2c 3c 5c", "Kc Ac 2c", "Ac Kc Jc", // flushes
			"Ac 2d 3h", "2c 3d 4h", "Tc Jd Qh", "Qc Kd Ah", // straights, the ace low only with 2 and 3
			"2c 2d 2h", "Ac Ad Ah", // three of a kind
			"Ac 2c 3c", "2c 3c 4c", "Qc Kc Ac",
		];
		for (i in 1...order.length) Assert.isTrue(score(order[i]) > score(order[i - 1]), '${order[i]} should beat ${order[i - 1]}');
		// Suits never decide, nor does the order of the cards.
		Assert.equals(score("Kc 9d 4h"), score("4s Kh 9c"));
		Assert.equals(score("Ac 2d 3h"), score("3s Ah 2c"));
	}

	function testQueenHighQualifies() {
		Assert.isTrue(ThreeCardHand.qualifies(score("Qc 3d 2h")));
		Assert.isTrue(ThreeCardHand.qualifies(score("2c 2d 3h")));
		Assert.isTrue(ThreeCardHand.qualifies(score("Ac 2d 3h")));
		Assert.isFalse(ThreeCardHand.qualifies(score("Jc Td 8h")));
	}

	function testDescriptions() {
		Assert.equals("Q-6-4 high", ThreeCardHand.describe(score("4c Qd 6h")));
		Assert.equals("Pair of sixes, ace kicker", ThreeCardHand.describe(score("6c Ad 6h")));
		Assert.equals("K-10-4 flush", ThreeCardHand.describe(score("Tc Kc 4c")));
		Assert.equals("3-high straight", ThreeCardHand.describe(score("Ac 2d 3h")));
		Assert.equals("Three jacks", ThreeCardHand.describe(score("Jc Jd Jh")));
		Assert.equals("Ace-high straight flush", ThreeCardHand.describe(score("Qc Kc Ac")));
	}

	function testAnteAndPlay() {
		Assert.equals(20, net("Kc 9d 4h", "Qc 9s 4d", 10, 0)); // both win
		Assert.equals(-20, net("Qc 9s 4d", "Kc 9d 4h", 10, 0));
		Assert.equals(0, net("Kc 9d 4h", "Kd 9h 4s", 10, 0)); // a tie
		Assert.equals(10, net("Qc 9s 4d", "Jc 9d 8h", 10, 0)); // the dealer can't play
		Assert.equals(10, net("5c 4s 2d", "Jc 9d 8h", 10, 0)); // even over a worse hand
		Assert.equals(-10, net("Kc 9d 4h", "2c 3d 5h", 10, 0, false));
	}

	function testAnteBonusPaysWhateverTheDealerHolds() {
		Assert.equals(30, net("4c 5d 6h", "Qc 9s 4d", 10, 0)); // 20 and a straight's 10
		Assert.equals(20, net("4c 5d 6h", "Jc 9s 3d", 10, 0));
		Assert.equals(-10, net("4c 5d 6h", "7c 8s 9d", 10, 0)); // beaten, with a bonus
		Assert.equals(60, net("4c 4d 4h", "Qc 9s 3d", 10, 0));
		Assert.equals(20, net("4c 4d 4h", "7c 7s 7d", 10, 0));
		Assert.equals(70, net("4c 5c 6c", "Qc 9s 3d", 10, 0));
		Assert.equals(-10, net("4c 5c 6c", "Qc 9s 3d", 10, 0, false)); // folded, the bonus goes with the ante
	}

	function testPairPlus() {
		var pays = ["Kc 9d 4h" => -10, "4c 4d 9h" => 10, "Kc 9c 4c" => 40, "Ac 2d 3h" => 60, "9c 9d 9h" => 300, "Jc Qc Kc" => 400];
		for (cards => won in pays) Assert.equals(won, net(cards, "As Ad Ah", 0, 10), cards);
		// Settled on the player's cards alone: beaten or folded, a pair still pays.
		Assert.equals(-10 * 2 + 10, net("4c 4d 9h", "As Ad Kh", 10, 10));
		Assert.equals(-10 + 10, net("4c 4d 9h", "As Ad Kh", 10, 10, false));
	}

	function testPairPlusAloneIsSettledAtOnce() {
		var t = table("4c 4d 9h", "As Ad Kh", 1);
		t.game.deal(0, 1);
		Assert.equals(Over, t.game.phase);
		Assert.equals(2, t.game.owed);
		Assert.equals(0, t.wallet.sovereigns);
		Assert.raises(() -> t.game.playOn());
		Assert.raises(() -> t.game.fold());
	}

	function testOnlyBetsThatCanBeFinishedAreTaken() {
		var g = table("Kc 9d 4h", "Qc 9s 4d", 20).game;
		Assert.isTrue(g.canDeal(10, 0));
		Assert.isTrue(g.canDeal(5, 10));
		Assert.isFalse(g.canDeal(10, 1)); // nothing left for Play
		Assert.isFalse(g.canDeal(0, 0));
		Assert.isFalse(g.canDeal(-1, 5));
		Assert.isFalse(table("Kc 9d 4h", "Qc 9s 4d").game.canDeal(51, 0));
		Assert.isFalse(table("Kc 9d 4h", "Qc 9s 4d").game.canDeal(1, 51));
		g.deal(10, 0);
		Assert.isFalse(g.canDeal(1, 0)); // not in the middle of a hand
		Assert.raises(() -> g.deal(1, 0));
		g.playOn();
		// The purse is empty, but 40 lie on the table.
		Assert.isTrue(g.canDeal(20, 0));
		g.deal(20, 0);
		Assert.equals(1000 - 980, g.ante);
	}

	/** Getting up folds the ante, never Pair Plus, and nothing is paid twice. **/
	function testLeaving() {
		var t = table("4c 4d 9h", "Qc 9s 3d");
		t.game.deal(10, 5);
		t.game.leave();
		Assert.equals(1000 - 10 + 5, t.wallet.sovereigns);
		t.game.leave();
		Assert.equals(995, t.wallet.sovereigns);
		t.game.deal(10, 0);
		t.game.playOn();
		t.game.leave();
		Assert.equals(1015, t.wallet.sovereigns);
	}

	/** Every chip is in the purse, on the table or paid by the table, whatever the player does. **/
	function testMoneyIsConserved() {
		var wallet = new core.Wallet(40000), pick = stream("money"), g = new ThreeCardPoker(wallet, stream("money-deck"));
		for (_ in 0...2000) {
			var before = wallet.sovereigns + g.owed, ante = pick.below(51), pairPlus = pick.below(51);
			if (!g.canDeal(ante, pairPlus)) continue;
			g.deal(ante, pairPlus);
			Assert.equals(before - ante - pairPlus, wallet.sovereigns + g.owed - (g.phase == Over ? g.returned : 0));
			if (g.phase == Deciding) if (pick.chance(.1)) g.leave() else if (pick.chance(.3)) g.fold() else g.playOn();
			Assert.equals(before - g.staked + g.returned, wallet.sovereigns + g.owed);
			Assert.isTrue(wallet.sovereigns >= 0);
			if (pick.chance(.5)) g.collect();
		}
		Assert.isTrue(g.handsPlayed > 1500);
	}

	/** How many of the 22,100 hands are of each kind, and what Pair Plus keeps of them (§7.9). **/
	function testHandFrequencies() {
		var counts = [0, 0, 0, 0, 0, 0], back = 0, deck = Deck.standard();
		for (a in 2...52) for (b in 1...a) for (c in 0...b) counts[ThreeCardHand.category(ThreeCardHand.score([deck[a], deck[b], deck[c]]))]++;
		Assert.same([16440, 3744, 1096, 720, 52, 48], counts);
		for (i in 0...6) if (ThreeCardPoker.PAIR_PLUS[i] > 0) back += counts[i] * (ThreeCardPoker.PAIR_PLUS[i] + 1);
		Assert.floatEquals(ThreeCardPoker.PAIR_PLUS_EDGE, 1 - back / 22100, 5e-5);
	}

	#if js
	/** Every hand against every dealer's hand (§7.9): the ante's exact cost, and that Q-6-4 is where playing starts to pay. **/
	function testExactAnteEdge() {
		var deck = Deck.standard(), scores = new js.lib.Int32Array(52 * 52 * 52);
		for (a in 2...52) for (b in 1...a) for (c in 0...b) scores[(a * 52 + b) * 52 + c] = ThreeCardHand.score([deck[a], deck[b], deck[c]]);
		var line = score("Qc 6d 4h"), strategy = 0.0, best = 0.0, hands = 0;
		for (a in 2...52) for (b in 1...a) for (c in 0...b) {
			// One of each set of hands that differ only in suits: the first to use clubs, then diamonds, then hearts.
			var alike = alikeButForSuits(c, b, a);
			if (alike == 0) continue;
			hands += alike;
			var mine = scores[(a * 52 + b) * 52 + c], net = 0;
			for (x in 2...52) if (x != a && x != b && x != c) for (y in 1...x) if (y != a && y != b && y != c) for (z in 0...y) if (z != a && z != b && z != c) {
				var theirs = scores[(x * 52 + y) * 52 + z];
				net += !ThreeCardHand.qualifies(theirs) ? 1 : mine > theirs ? 2 : mine < theirs ? -2 : 0;
			}
			var play = net / 18424 + ThreeCardPoker.ANTE_BONUS[ThreeCardHand.category(mine)];
			strategy += alike * (mine >= line ? play : -1);
			best += alike * Math.max(play, -1);
		}
		Assert.equals(22100, hands);
		Assert.floatEquals(ThreeCardPoker.ANTE_EDGE, -strategy / hands, 5e-5);
		Assert.floatEquals(best, strategy, 1e-6);
	}

	/** The table itself, dealt 200,000 times: what the bets cost has to match the edges above within a 99.9% confidence interval. **/
	function testRealizedEdges() {
		var hands = 200000, wallet = new core.Wallet(10 * hands), g = new ThreeCardPoker(wallet, stream("edges")), line = score("Qc 6d 4h");
		var lost = [0, 0], squares = [0.0, 0.0];
		for (_ in 0...hands) {
			g.deal(1, 1);
			if (g.playerScore >= line) g.playOn() else g.fold();
			for (i => net in [g.anteBack + g.playBack + g.bonus - g.ante - g.play, g.pairPlusBack - g.pairPlus]) {
				lost[i] -= net;
				squares[i] += net * net;
			}
			g.collect();
		}
		Assert.equals(10 * hands - lost[0] - lost[1], wallet.sovereigns);
		for (i => edge in [ThreeCardPoker.ANTE_EDGE, ThreeCardPoker.PAIR_PLUS_EDGE]) {
			var mean = lost[i] / hands, error = Math.sqrt((squares[i] / hands - mean * mean) / hands);
			Assert.isTrue(Math.abs(mean - edge) < 3.29 * error, 'bet $i cost $mean a hand instead of $edge');
		}
	}

	/** How many hands differ from this one only in which suit is which, or 0 if another of them stands for them all. **/
	static function alikeButForSuits(a:Int, b:Int, c:Int):Int {
		var suits = [0, 0, 0, 0];
		for (card in [a, b, c]) suits[card & 3] |= 1 << (card >> 2);
		var orders = 24, run = 1;
		for (i in 1...4) {
			if (suits[i] > suits[i - 1]) return 0;
			run = suits[i] == suits[i - 1] ? run + 1 : 1;
			orders = Std.int(orders / run);
		}
		return orders;
	}
	#end
}
