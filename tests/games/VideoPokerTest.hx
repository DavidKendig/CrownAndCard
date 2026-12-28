// SPDX-License-Identifier: AGPL-3.0-or-later
package games;

import cards.Card;
import cards.Deck;
import games.videopoker.HoldAdvice;
import games.videopoker.VideoPoker;
import rng.ChaChaRng;
import utest.Assert;

/** Deals a deck in the order it's given: `shuffle` puts these cards first. **/
private class StackedDeck implements rng.IRng {
	final first:Array<Card>;

	public function new(codes:String) first = [for (c in codes.split(" ")) Card.parse(c)];

	public function shuffle<T>(items:Array<T>):Void {
		var deck:Array<Card> = cast items;
		for (c in first) deck.remove(c);
		for (i in 0...first.length) deck.insert(i, first[i]);
	}

	public function nextU32():Int throw "not used by VideoPoker";
	public function below(bound:Int):Int throw "not used by VideoPoker";
	public function between(lo:Int, hi:Int):Int throw "not used by VideoPoker";
	public function nextFloat():Float throw "not used by VideoPoker";
	public function chance(p:Float):Bool throw "not used by VideoPoker";
	public function pickWeighted<T>(items:Array<T>, weights:Array<Int>):T throw "not used by VideoPoker";
}

class VideoPokerTest extends utest.Test {
	static function h(codes:String):Array<Card> return [for (c in codes.split(" ")) Card.parse(c)];

	static function stream(name:String):ChaChaRng return ChaChaRng.fromSeed(TestUtil.countingSeed()).fork("test-video-poker/" + name);

	static function machine(codes:String, purse = 1000):{wallet:core.Wallet, game:VideoPoker} {
		var wallet = new core.Wallet(purse);
		return {wallet: wallet, game: new VideoPoker(wallet, new StackedDeck(codes))};
	}

	function testHandsAreWorthWhatTheTableSays() {
		Assert.equals(RoyalFlush, Pay.of(h("Th Jh Qh Kh Ah")));
		Assert.equals(StraightFlush, Pay.of(h("9h Th Jh Qh Kh")));
		Assert.equals(StraightFlush, Pay.of(h("Ah 2h 3h 4h 5h")));
		Assert.equals(FourOfAKind, Pay.of(h("2h 2c 2d 2s Kh")));
		Assert.equals(FullHouse, Pay.of(h("2h 2c 2d Ks Kh")));
		Assert.equals(Flush, Pay.of(h("2h 7h 9h Jh Kh")));
		Assert.equals(Straight, Pay.of(h("Ah 2c 3d 4s 5h")));
		Assert.equals(Straight, Pay.of(h("Ah Kc Qd Js Th")));
		Assert.equals(Nothing, Pay.of(h("2h Ac Kd Qs Jh")));
		Assert.equals(ThreeOfAKind, Pay.of(h("2h 2c 2d 4s 5h")));
		Assert.equals(TwoPair, Pay.of(h("2h 2c 3d 3s 5h")));
		Assert.equals(JacksOrBetter, Pay.of(h("Jh Jc 3d 4s 5h")));
		Assert.equals(JacksOrBetter, Pay.of(h("Ah Ac 3d 4s 5h")));
		Assert.equals(Nothing, Pay.of(h("Th Tc 3d 4s 5h")));
	}

	/** The 9/6 table at one coin and at five; only the royal is better than five times as good. **/
	function testPayTable() {
		Assert.same([0, 1, 2, 3, 4, 6, 9, 25, 50, 250], [for (p in 0...10) (cast p : Pay).coins(1)]);
		Assert.same([0, 5, 10, 15, 20, 30, 45, 125, 250, 4000], [for (p in 0...10) (cast p : Pay).coins(5)]);
		Assert.equals(1000, Pay.RoyalFlush.coins(4));
	}

	function testDrawTakesTheNextCardsOfTheSameDeck() {
		var m = machine("Kh 2c Kd 7s 9h Ks 3d 3h 5c");
		m.game.deal(5, 2);
		Assert.equals(990, m.wallet.sovereigns);
		m.game.toggle(0);
		m.game.toggle(1);
		m.game.toggle(1);
		m.game.toggle(2);
		m.game.draw();
		Assert.equals("K♥ K♠ K♦ 3♦ 3♥", PlayLog.cards(m.game.hand));
		Assert.equals("K♥ 2♣ K♦ 7♠ 9♥", PlayLog.cards(m.game.dealt));
		Assert.equals(FullHouse, m.game.result);
		Assert.equals(90, m.game.win);
		// Paid out once, when it's collected.
		Assert.equals(990, m.wallet.sovereigns);
		m.game.collect();
		m.game.collect();
		Assert.equals(1080, m.wallet.sovereigns);
	}

	function testNextDealCollectsTheLastWin() {
		var m = machine("Jh Jc 3d 4s 5h", 5);
		m.game.deal(5, 1);
		Assert.isFalse(m.game.canDeal(1, 1)); // not in the middle of a hand
		for (i in 0...5) m.game.toggle(i);
		m.game.draw();
		Assert.equals(0, m.wallet.sovereigns);
		Assert.isTrue(m.game.canDeal(5, 1));
		m.game.deal(5, 1);
		Assert.equals(0, m.wallet.sovereigns);
		Assert.equals(0, m.game.owed);
	}

	function testOnlyRealBetsAreTaken() {
		var g = machine("Jh Jc 3d 4s 5h", 20).game;
		Assert.isFalse(g.canDeal(0, 1));
		Assert.isFalse(g.canDeal(6, 1));
		Assert.isFalse(g.canDeal(1, 3));
		Assert.isFalse(g.canDeal(3, 10)); // more than the purse
		Assert.isTrue(g.canDeal(2, 10));
		Assert.raises(() -> g.deal(5, 5));
		Assert.raises(() -> g.draw());
		Assert.raises(() -> g.toggle(0));
	}

	/** Getting up in the middle of a hand settles it on the cards that are up. **/
	function testLeavingStandsOnTheHand() {
		var m = machine("Jh Jc 3d 4s 5h 6c 7c 8c");
		m.game.deal(5, 1);
		m.game.leave();
		Assert.equals(1000, m.wallet.sovereigns);
		m.game.leave();
		Assert.equals(1000, m.wallet.sovereigns);
		m = machine("2h 9c 3d 4s 5h Jh Js");
		m.game.deal(1, 10);
		m.game.leave();
		Assert.equals(990, m.wallet.sovereigns);
	}

	/** Every coin is in the purse, in the machine or paid out by the table, whatever the player does. **/
	function testMoneyIsConserved() {
		var wallet = new core.Wallet(3000), pick = stream("money"), g = new VideoPoker(wallet, stream("money-deck"));
		for (_ in 0...1500) {
			var before = wallet.sovereigns + g.owed;
			var coins = 1 + pick.below(5), value = VideoPoker.COIN_VALUES[pick.below(4)];
			if (!g.canDeal(coins, value)) break;
			g.deal(coins, value);
			Assert.equals(before - coins * value, wallet.sovereigns);
			for (i in 0...5) if (pick.chance(.5)) g.toggle(i);
			if (pick.chance(.1)) g.leave() else g.draw();
			Assert.equals(before - coins * value + Pay.of(g.hand).coins(coins) * value, wallet.sovereigns + g.owed);
			for (i in 0...5) if (g.held[i]) Assert.isTrue(g.hand[i].index == g.dealt[i].index);
			for (i in 0...5) for (j in 0...i) Assert.isFalse(g.hand[i].index == g.hand[j].index);
		}
	}

	function testAdviceOnHandsEveryoneKnows() {
		function hold(codes:String, coins = 5) return HoldAdvice.best(h(codes), coins).hold;
		Assert.equals(31, hold("Th Jh Qh Kh Ah"));
		Assert.equals(31, hold("Th Jh Qh Kh 9h")); // 250 in hand before one card short of 4000
		Assert.equals(15, hold("Th Jh Qh Kh 2h")); // but not a flush
		Assert.equals(0, hold("2c 4d 7h 8s Tc")); // nothing worth keeping
		Assert.equals(3, hold("Js Jd 9d 8d 7c"));
		Assert.equals(3, hold("5s 5d Kc 8d 2c")); // a low pair before a lone king
		Assert.equals(7, hold("5s 5d 5c Kd 2c")); // without the king for company
		Assert.equals(15, hold("4s 8s Js Ks 2d"));
		Assert.equals(31, hold("5s 5d 5c Kd Kc"));
	}

	/** The counted value of a hold against dealing every draw there is, for holds of two cards and up. **/
	function testAdviceMatchesDealingEveryDraw() {
		var rng = stream("every-draw");
		for (_ in 0...6) {
			var deck = Deck.standard();
			rng.shuffle(deck);
			var hand = deck.splice(0, 5), coins = 1 + rng.below(5), mask;
			do mask = rng.below(32) while (bitCount(mask) < 3);
			Assert.floatEquals(dealtOut(hand, deck, mask, coins), HoldAdvice.worth(hand, mask, coins), 1e-9);
		}
	}

	static function bitCount(v:Int):Int return v == 0 ? 0 : (v & 1) + bitCount(v >> 1);

	static function dealtOut(hand:Array<Card>, deck:Array<Card>, mask:Int, coins:Int):Float {
		var cards = [for (i in 0...5) if (mask & 1 << i != 0) hand[i]], total = 0.0, draws = 0;
		function more(from:Int):Void {
			if (cards.length == 5) {
				total += Pay.of(cards).coins(coins);
				draws++;
				return;
			}
			for (i in from...deck.length) {
				cards.push(deck[i]);
				more(i + 1);
				cards.pop();
			}
		}
		more(0);
		return total / draws;
	}

	#if js
	/**
		The whole machine, exactly (§7.9): each of the 2,598,960 deals held at its best. It's counted apart from the
		game's own advice, from how often every one to five cards lie in each paying hand; the advice is then held
		against it. Published figures: 99.54% at five coins, 98.37% below.
	**/
	function testExactReturn() {
		var choose = [for (n in 0...53) [for (k in 0...6) k == 0 ? 1 : 0]];
		for (n in 1...53) for (k in 1...6) choose[n][k] = choose[n - 1][k - 1] + choose[n - 1][k];
		// What all the hands that hold these cards pay together, for one to five of them; none at all is `all`.
		for (coins in [5, 1]) {
			var sums = [for (k in 0...6) new js.lib.Float64Array(choose[52][k])], pays = [for (p in 0...10) (cast p : Pay).coins(coins)];
			var spot = new js.lib.Int32Array(32), dealt = [], results = [for (_ in 0...10) 0];
			for (a in 4...52) for (b in 3...a) for (c in 2...b) for (d in 1...c) for (e in 0...d) {
				var pay = quickPay(a, b, c, d, e);
				results[pay]++;
				if (pay == 0) continue;
				var worth = pays[pay], cards = [e, d, c, b, a];
				for (mask in 0...32) {
					var k = 0, at = 0;
					for (i in 0...5) if (mask & 1 << i != 0) at += choose[cards[i]][++k];
					sums[k][at] += worth;
				}
			}
			Assert.same([2062860, 337920, 123552, 54912, 10200, 5108, 3744, 624, 36, 4], results);
			var total = 0.0, classes = 0, deals = 0.0, checked = 0;
			for (a in 4...52) for (b in 3...a) for (c in 2...b) for (d in 1...c) for (e in 0...d) {
				var cards = [e, d, c, b, a], alike = alikeButForSuits(cards);
				if (alike == 0) continue;
				classes++;
				deals += alike;
				// hold[m]: what every draw to the cards in m pays, the other dealt cards being gone (inclusion and exclusion).
				var size = new js.lib.Int32Array(32);
				for (mask in 0...32) {
					var k = 0, at = 0;
					for (i in 0...5) if (mask & 1 << i != 0) at += choose[cards[i]][++k];
					spot[mask] = at;
					size[mask] = k;
				}
				var best = -1.0, values = [];
				for (mask in 0...32) {
					var sum = 0.0, others = 31 & ~mask, extra = others;
					while (true) {
						var with = mask | extra;
						sum += (size[extra] & 1 == 1 ? -1 : 1) * sums[size[with]][spot[with]];
						if (extra == 0) break;
						extra = (extra - 1) & others;
					}
					var value = sum / choose[47][5 - size[mask]];
					values.push(value);
					if (value > best) best = value;
				}
				total += best * alike;
				if (classes % 29 != 0) continue;
				var hand = [for (c in cards) Card.fromIndex(c)], advice = HoldAdvice.best(hand, coins);
				checked++;
				if (Math.abs(advice.value - best) > 1e-9 || Math.abs(values[advice.hold] - best) > 1e-9) Assert.fail('${PlayLog.cards(hand)}: advice ${advice.value}, exact $best');
				for (mask in 0...32) if (Math.abs(HoldAdvice.worth(hand, mask, coins) - values[mask]) > 1e-9) Assert.fail('${PlayLog.cards(hand)} holding $mask');
			}
			Assert.equals(134459, classes);
			Assert.equals(2598960., deals);
			Assert.isTrue(checked > 4500);
			Assert.floatEquals(coins == 5 ? VideoPoker.RETURN_AT_FIVE : VideoPoker.RETURN_BELOW_FIVE, total / deals / coins, 5e-7);
		}
	}

	/** The pay of five different cards, without the game's evaluator. **/
	static function quickPay(a:Int, b:Int, c:Int, d:Int, e:Int):Int {
		var ra = a >> 2, rb = b >> 2, rc = c >> 2, rd = d >> 2, re = e >> 2; // high to low, deuce 0 to ace 12
		var same = (ra == rb ? 1 : 0) + (rb == rc ? 1 : 0) + (rc == rd ? 1 : 0) + (rd == re ? 1 : 0);
		if (same == 0) {
			var flush = (a & 3) == (b & 3) && (b & 3) == (c & 3) && (c & 3) == (d & 3) && (d & 3) == (e & 3);
			var straight = ra - re == 4 || (ra == 12 && rb == 3);
			return straight ? (flush ? (re == 8 ? 9 : 8) : 4) : flush ? 5 : 0;
		}
		if (same == 1) return (ra == rb ? ra : rb == rc ? rb : rc == rd ? rc : rd) >= 9 ? 1 : 0;
		if (same == 2) return ra == rc || rb == rd || rc == re ? 3 : 2;
		return ra == rd || rb == re ? 7 : 6;
	}

	/** How many deals differ from this one only in which suit is which, or 0 if another of them stands for them all. **/
	static function alikeButForSuits(cards:Array<Int>):Int {
		var suits = [0, 0, 0, 0];
		for (c in cards) suits[c & 3] |= 1 << (c >> 2);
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
