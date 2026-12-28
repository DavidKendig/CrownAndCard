// SPDX-License-Identifier: AGPL-3.0-or-later
package games;

import cards.Card;
import cards.Deck;
import games.poker.HandEval;
import games.poker.PokerTable;
import games.poker.Pots;
import games.poker.StudAi;
import games.poker.StudTable;
import rng.ChaChaRng;
import utest.Assert;

/** Deals the hands a test asks for: `shuffle` stacks the deck, everything else comes from an ordinary stream. **/
private class StackedDeck extends rng.Xoshiro128ss {
	/** The cards in the order they leave the deck, burns included. **/
	final order:Array<Card>;

	/** One string of up to seven cards a seat, as they're dealt. The dealer is seat 0 and nobody folds before the last card it matters to. **/
	public function new(hands:Array<String>) {
		super(1, 2, 3, 4);
		var wanted = [for (h in hands) StudTest.h(h)], used = [for (h in wanted) for (c in h) c];
		var spare = [for (c in Deck.standard()) if (used.indexOf(c) < 0) c];
		order = [];
		for (k in 0...7) {
			if (k >= 3) order.push(spare.shift());
			for (i in 1...hands.length + 1) {
				var hand = wanted[i % hands.length];
				order.push(k < hand.length ? hand[k] : spare.shift());
			}
		}
		order = order.concat(spare);
	}

	override public function shuffle<T>(items:Array<T>):Void {
		var top = order.copy();
		top.reverse();
		for (i in 0...items.length) items[i] = cast top[i];
	}
}

class StudTest extends utest.Test {
	public static function h(codes:String):Array<Card> return [for (c in codes.split(" ")) Card.parse(c)];

	static function rng(label:String) return ChaChaRng.fromSeed(TestUtil.countingSeed()).fork('test-stud/$label');

	/** A table with these hands dealt from seat 1 on. **/
	static function dealt(hands:Array<String>, ?stacks:Array<Int>):StudTable {
		var t = new StudTable([for (i in 0...hands.length) 'P$i'], stacks == null ? [for (_ in hands) 100] : stacks);
		t.startHand(new StackedDeck(hands));
		return t;
	}

	static function chips(t:StudTable):Int {
		var sum = t.phase == HandOver ? 0 : t.pot;
		for (s in t.seats) sum += s.stack;
		return sum;
	}

	/** Everyone checks or calls until street `n` (8: to the end). **/
	static function checkTo(t:StudTable, n:Int):Void {
		while (t.phase == Betting && t.street < n) t.act(t.toAct, t.legal(t.toAct).canCheck ? Check : Call);
	}

	function testTheDeal() {
		var t = new StudTable(["A", "B", "C", "D"], [100, 100, 100, 100]);
		t.startHand(rng("deal"));
		Assert.equals(0, t.dealer);
		Assert.same([1, 2, 3, 0, 1, 2, 3, 0, 1, 2, 3, 0], t.dealt);
		Assert.equals(4, t.pot);
		for (i in 0...4) {
			Assert.equals(3, t.seats[i].cards.length);
			Assert.equals(1, t.up(i).length);
			Assert.equals(99, t.seats[i].stack);
		}
		checkTo(t, 7);
		for (i in 0...4) Assert.same(t.seats[i].cards.slice(2, 6), t.up(i));
		var seen = new Map<Int, Bool>();
		for (s in t.seats) {
			Assert.equals(7, s.cards.length);
			for (c in s.cards) {
				Assert.isFalse(seen.exists(c.index));
				seen.set(c.index, true);
			}
		}
		checkTo(t, 8);
		Assert.isTrue(t.showdown);
		Assert.equals(400, chips(t));
		// The next deal starts one seat on.
		t.startHand(rng("deal 2"));
		Assert.equals(1, t.dealer);
		Assert.equals(2, t.dealt[0]);
	}

	function testTheLowestUpCardBringsItIn() {
		function who(a:String, b:String, c:String, d:String):Int
			return dealt(['Kc Kd $a', 'Kh Ks $b', 'Qc Qd $c', 'Qh Qs $d']).bringIn;
		Assert.equals(2, who("9c", "8s", "2h", "3c"));
		Assert.equals(1, who("Ac", "Js", "Ah", "As")); // the ace is high
		// Suits break ties: clubs lowest, then diamonds, hearts and spades.
		Assert.equals(3, who("2s", "2h", "2d", "2c"));
		Assert.equals(2, who("2s", "2h", "2d", "3c"));
		Assert.equals(1, who("2s", "2h", "3d", "3c"));
	}

	function testTheBringIn() {
		var t = dealt(["Kc Kd 9c", "Kh Ks 8s", "Qc Qd 2h", "Qh Qs 3c"]);
		Assert.equals(2, t.toAct);
		var l = t.legal(2);
		Assert.isFalse(l.canFold);
		Assert.isFalse(l.canCheck);
		Assert.equals(2, l.toCall);
		Assert.same([4], l.raises);
		Assert.raises(() -> t.act(2, Fold));
		Assert.raises(() -> t.act(2, Check));
		t.act(2, Call);
		// The others call it, complete it or fold.
		Assert.equals(3, t.toAct);
		Assert.equals(2, t.legal(3).toCall);
		Assert.same([4], t.legal(3).raises);
		Assert.isFalse(t.legal(3).canCheck);
		t.act(3, Call);
		t.act(0, Call);
		t.act(1, Fold);
		// Nobody completed: the bring-in had its choice and doesn't act again.
		Assert.equals(4, t.street);
		Assert.equals(4 + 6, t.pot);
	}

	function testCompletingAtOnceAndAfterwards() {
		var hands = ["Kc Kd 9c", "Kh Ks 8s", "Qc Qd 2h", "Qh Qs 3c"];
		var t = dealt(hands);
		t.act(2, RaiseTo(4));
		Assert.equals(4, t.legal(3).toCall);
		Assert.same([8], t.legal(3).raises);
		t = dealt(hands);
		t.act(2, Call);
		t.act(3, RaiseTo(4));
		t.act(0, Fold);
		t.act(1, Call);
		// Now the bring-in owes 2 more and may raise.
		Assert.equals(2, t.toAct);
		Assert.equals(2, t.legal(2).toCall);
		Assert.isTrue(t.legal(2).canFold);
		Assert.same([8], t.legal(2).raises);
	}

	function testABetAndThreeRaises() {
		var hands = ["Kc Kd 9c", "Kh Ks 8s", "Qc Qd 2h", "Qh Qs 3c"];
		var t = dealt(hands);
		// The bring-in isn't one of the four.
		t.act(2, Call);
		t.act(3, RaiseTo(4));
		t.act(0, RaiseTo(8));
		t.act(1, RaiseTo(12));
		t.act(2, RaiseTo(16));
		Assert.same([], t.legal(3).raises);
		Assert.raises(() -> t.act(3, RaiseTo(20)));
		// Once it's reached, the limit stays, even when only two are left.
		t.act(3, Fold);
		t.act(0, Fold);
		Assert.equals(1, t.toAct);
		Assert.same([], t.legal(1).raises);
		// Two players who are alone before then may go on raising.
		t = dealt(hands);
		t.act(2, Call);
		t.act(3, Fold);
		t.act(0, Fold);
		for (to in [4, 8, 12, 16, 20, 24, 28]) t.act(t.toAct, RaiseTo(to));
		Assert.same([32], t.legal(t.toAct).raises);
		t.act(t.toAct, Call);
		Assert.equals(4, t.street);
		Assert.equals(4 + 56, t.pot);
	}

	function testTheHighestHandShowingActsFirst() {
		// Fourth street: a pair of threes beats ace-king.
		var t = dealt(["Kc Kd 9c Tc", "Kh Ks 3s 3d", "Qc Qd 2h 5h", "Qh Qs Ac Jd"]);
		checkTo(t, 4);
		Assert.equals(1, t.toAct);
		// Three to a flush or a straight count for nothing; the high card does.
		t = dealt(["Kc Kd 9c Tc Jc", "Kh Ks 3s 4s 5s", "Qc Qd 2h 5h 7d", "Qh Qs 6c 8d Ah"]);
		checkTo(t, 5);
		Assert.equals(3, t.toAct);
		// Equal boards: the first from the dealer's left, whatever the suits.
		t = dealt(["2c 2d As Ks", "Kh Kd 3s 4d", "Qc Qd Ac Kc", "Qh Qs 6h 8d"]);
		checkTo(t, 4);
		Assert.equals(0, t.dealer);
		Assert.equals(2, t.toAct);
		// The highest hand is all in: the next one with chips.
		t = dealt(["Kc Kd 9c Tc", "Kh Ks Ah As", "Qc Qd 2h 5h", "Qh Qs 6c 7d"], [100, 3, 100, 100]);
		checkTo(t, 4);
		Assert.isTrue(t.seats[1].allIn);
		Assert.equals(2, t.toAct);
	}

	function testTheLimitsDoubleOnFifthStreet() {
		var t = dealt(["Kc Kd 9c Tc 2s 7h", "Kh Ks 3s 4d 6h 8h", "Qc Qd 2h 5h 7d 9d", "Qh Qs Ac Jd 6s 3h"]);
		checkTo(t, 4);
		Assert.same([4], t.legal(t.toAct).raises);
		for (street in 5...8) {
			checkTo(t, street);
			Assert.same([8], t.legal(t.toAct).raises);
		}
		t.act(t.toAct, RaiseTo(8));
		Assert.same([16], t.legal(t.toAct).raises);
	}

	function testAnOpenPairOnFourthStreet() {
		var hands = ["Kc Kd 9c Tc", "Kh Ks 3s 3d", "Qc Qd 2h 5h", "Qh Qs Ac Jd"];
		var t = dealt(hands);
		checkTo(t, 4);
		Assert.same([4, 8], t.legal(1).raises);
		// The option is everyone's, also when the pair checks.
		t.act(1, Check);
		Assert.same([4, 8], t.legal(2).raises);
		// After a small bet a raise may be either; after a big one only big.
		t.act(2, RaiseTo(4));
		Assert.same([8, 12], t.legal(3).raises);
		t.act(3, RaiseTo(12));
		Assert.same([20], t.legal(0).raises);
		t = dealt(hands);
		checkTo(t, 4);
		t.act(1, RaiseTo(8));
		Assert.same([16], t.legal(2).raises);
		// A pair in the hole isn't an open one, nor is one that was folded.
		t = dealt(["Kc Kd 9c Tc", "3h 3s 3d 8h", "Qc Qd 2h 5h", "Qh Qs Ac Jd"]);
		checkTo(t, 4);
		Assert.same([4], t.legal(t.toAct).raises);
	}

	function testAShortAllInDoesNotLetAnyoneRaiseAgain() {
		// Seat 2 has 1 chip left for fourth street: a bet that's less than half.
		var hands = ["Kc Kd 9c Tc", "Kh Ks 3s 4d", "Qc Qd Ah 5h", "Qh Qs 2c Jd"];
		var t = dealt(hands, [100, 100, 4, 100]);
		checkTo(t, 4);
		t.act(2, RaiseTo(1));
		Assert.isTrue(t.seats[2].allIn);
		Assert.equals(0, t.bets);
		// The next player calls it, or completes it to a whole bet.
		Assert.equals(1, t.legal(3).toCall);
		Assert.same([4], t.legal(3).raises);
		// Seat 2 acts after a bet of 4 and pushes in 5: those who already bet only call.
		t = dealt(["Kc Kd 9c Tc", "Kh Ks 3s 4d", "Qc Qd 8h 5h", "Qh Qs 2c Ad"], [100, 100, 8, 100]);
		checkTo(t, 4);
		t.act(3, RaiseTo(4));
		t.act(0, Call);
		t.act(1, Call);
		t.act(2, RaiseTo(5));
		Assert.equals(3, t.toAct);
		Assert.equals(1, t.legal(3).toCall);
		Assert.same([], t.legal(3).raises);
		t.act(3, Call);
		t.act(0, Call);
		t.act(1, Call);
		Assert.equals(5, t.street);
		Assert.equals(4 + 8 + 20, t.pot);
	}

	function testHalfABetAllInCountsAsABet() {
		var t = dealt(["Kc Kd 9c Tc", "Kh Ks 3s 4d", "Qc Qd 8h 5h", "Qh Qs 2c Ad"], [100, 100, 9, 100]);
		checkTo(t, 4);
		t.act(3, RaiseTo(4));
		t.act(0, Call);
		t.act(1, Call);
		t.act(2, RaiseTo(6));
		Assert.equals(2, t.bets);
		// A full raise goes on top of the 6.
		Assert.same([10], t.legal(3).raises);
	}

	function testShortStacksAndTheBringIn() {
		var hands = ["Kc Kd 9c", "Kh Ks 8s", "Qc Qd 2h", "Qh Qs 3c"];
		// One chip after the ante: it goes in, and the others still pay 2.
		var t = dealt(hands, [100, 100, 2, 100]);
		Assert.equals(1, t.legal(2).toCall);
		Assert.same([], t.legal(2).raises);
		t.act(2, Call);
		Assert.equals(2, t.legal(3).toCall);
		t.act(3, Call);
		t.act(0, Fold);
		t.act(1, Fold);
		// Nobody can match the second chip, so it comes back, and the cards run out.
		Assert.equals(HandOver, t.phase);
		Assert.isTrue(t.showdown);
		Assert.equals(12 + 2 * 4, t.dealt.length);
		Assert.equals(6, t.pots[0].amount);
		Assert.equals(302, chips(t));
		// All in for the ante: the next player opens, completes or folds.
		t = dealt(hands, [100, 100, 1, 100]);
		Assert.equals(2, t.bringIn);
		Assert.equals(3, t.toAct);
		var l = t.legal(3);
		Assert.isTrue(l.canFold);
		Assert.equals(2, l.toCall);
		Assert.same([4], l.raises);
		// Everyone all in for the ante: no betting at all.
		t = dealt(hands, [1, 1, 1, 1]);
		Assert.equals(HandOver, t.phase);
		Assert.equals(4, chips(t));
	}

	function testSidePotsAndTheUncalledBet() {
		// Seat 1 has the best hand for 5 chips, seat 2 the next best for 17, seat 3 loses, seat 0 is out of its depth.
		var t = dealt(["2c 7d 9c Jh 3s 5h 8d", "Ah Ad As Kc Qd 2d 3d", "Kh Kd Ks 4c 6d 8c Tc", "Qh Qs 4h 6s 9d Jc 7s"], [100, 5, 17, 100]);
		while (t.phase == Betting) {
			var i = t.toAct, l = t.legal(i);
			// Seat 0 bets every street, everyone calls with what they have.
			t.act(i, i == 0 && l.raises.length > 0 && t.bets == 0 ? RaiseTo(l.raises[0]) : l.canCheck ? Check : Call);
		}
		Assert.equals(3, t.pots.length);
		Assert.same([{seat: 1, amount: 20}], t.pots[0].winners);
		Assert.same([{seat: 2, amount: 36}], t.pots[1].winners);
		// The two with chips play on for the rest; queens beat jack high.
		Assert.same([3], [for (w in t.pots[2].winners) w.seat]);
		Assert.equals(222, chips(t));
		// Heads-up on fifth street: a bet of 8 into a stack of 5. The other 3 come back, and nobody bets into an empty stack.
		t = dealt(["Ac Ad 9c Jh As", "Kh Kd 8s 4c 6d"], [100, 8]);
		checkTo(t, 5);
		Assert.equals(5, t.seats[1].stack);
		t.act(0, RaiseTo(8));
		Assert.equals(5, t.legal(1).toCall);
		Assert.same([], t.legal(1).raises);
		t.act(1, Call);
		Assert.equals(HandOver, t.phase);
		Assert.same([{amount: 16, winners: [{seat: 0, amount: 16}]}], t.pots);
		Assert.equals(108, t.seats[0].stack);
	}

	function testOddChipsGoByTheHighestCard() {
		// Seats 0 and 1 play the same straight; the ante of the third makes 13 chips. The king of spades takes the odd one.
		var t = dealt(["9c Td Jc Qh Kd 2s 3h", "9h Ts Jd Qs Ks 2d 4h", "2c 7d 4c 6h 5d 8s 3d"], [6, 6, 1]);
		checkTo(t, 8);
		Assert.same([{seat: 1, amount: 2}, {seat: 0, amount: 1}], t.pots[0].winners);
		Assert.same([{seat: 1, amount: 2}, {seat: 0, amount: 2}], t.pots[1].winners);
		Assert.same([5, 4, 4], Pots.shares(13, [2, 0, 1]));
		Assert.equals(13, chips(t));
	}

	function testShowdownOrder() {
		var hands = ["Kc Kd 9c Tc 2s 7h 5c", "Kh Ks 3s 4d 6h 8h 9s", "Qc Qd 2h 5h 7d 9d 3d", "Qh Qs Ac Jd 6s 3h 8d"];
		// No bet at the end: the highest hand showing, then to the left.
		var t = dealt(hands);
		checkTo(t, 8);
		Assert.same([3, 0, 1, 2], t.shows);
		// A bet: whoever bet or raised last.
		t = dealt(hands);
		checkTo(t, 7);
		t.act(3, Check);
		t.act(0, Check);
		t.act(1, RaiseTo(8));
		t.act(2, Call);
		t.act(3, Fold);
		t.act(0, Call);
		Assert.same([1, 2, 0], t.shows);
		Assert.equals(-1, t.scores[3]);
	}

	function testShowdownOrderWithPlayersAllIn() {
		var hands = ["Kc Kd 9c Tc 2s 7h 5c", "Kh Ks 3s 4d 6h 8h 9s", "Qc Qd 2h 5h 7d 9d 3d", "Qh Qs Ac Jd 6s 3h 8d"];
		// The highest hand showing is all in, so the next seat acts first, and shows first.
		var t = dealt(hands, [100, 100, 100, 3]);
		checkTo(t, 7);
		Assert.equals(3, t.highest());
		Assert.equals(0, t.toAct);
		checkTo(t, 8);
		Assert.equals(1, t.pots.length);
		Assert.same([0, 1, 2, 3], t.shows);
		// Nobody can bet at all: the highest hand.
		t = dealt(hands, [3, 3, 3, 3]);
		checkTo(t, 8);
		Assert.same([3, 0, 1, 2], t.shows);
		// The last side pot first, then the one before it, then who's in for the main pot alone.
		for (bet in [false, true]) {
			t = dealt(hands, [100, 11, 100, 3]);
			checkTo(t, 5);
			t.act(0, RaiseTo(8));
			checkTo(t, 6);
			Assert.isTrue(t.seats[1].allIn);
			t.act(0, RaiseTo(8));
			checkTo(t, 7);
			t.act(0, Check);
			t.act(2, bet ? RaiseTo(8) : Check);
			checkTo(t, 8);
			Assert.equals(3, t.pots.length);
			Assert.same(bet ? [2, 0, 1, 3] : [0, 2, 1, 3], t.shows);
		}
	}

	function testBestFiveOfSeven() {
		function five(codes:String):String {
			var best = HandEval.best(h(codes));
			best.sort((a, b) -> b.index - a.index);
			return [for (c in best) c.code].join(" ");
		}
		Assert.equals("Ac Kh Kd 9s 8c", five("Kh Kd Ac 9s 8c 4d 2h"));
		Assert.equals("Ah Qh 9h 5h 2h", five("Ah Qh 9h 5h 2h Ac As"));
		Assert.equals("As 5d 4c 3h 2h", five("As 2h 3h 4c 5d Kd Kc"));
		Assert.equals("Kh Kd Kc 9s 9d", five("Kh Kd Kc 9s 9d 8c 2h"));
		// A hand still being dealt: pairs and high cards, never a straight or a flush.
		Assert.equals("Pair of 9s", HandEval.describe(HandEval.value(h("9h 9c"))));
		Assert.equals("King high", HandEval.describe(HandEval.value(h("Th Jh Qh Kh"))));
		Assert.equals("Two pair, queens and 4s", HandEval.describe(HandEval.value(h("4h Qh Qc 4s"))));
		Assert.isTrue(HandEval.value(h("9h 9c 2d 3d")) > HandEval.value(h("Ah Kc Qd Jd")));
	}

	function testWalkingAway() {
		var hands = ["Kc Kd 9c", "Kh Ks 8s", "Qc Qd 3h", "Qh Qs 2c"];
		// Out of turn: the hand goes on without the seat.
		var t = dealt(hands);
		t.forfeit(1);
		Assert.equals(3, t.toAct);
		Assert.isTrue(t.seats[1].folded);
		checkTo(t, 8);
		Assert.equals(400, chips(t));
		Assert.equals(99, t.seats[1].stack);
		// On its turn, even when it owes the bring-in: the next seat opens.
		t = dealt(hands);
		t.forfeit(3);
		Assert.equals(0, t.toAct);
		Assert.isTrue(t.legal(0).canFold);
		Assert.equals(2, t.legal(0).toCall);
		// The last but one: the other seat has won.
		t.forfeit(0);
		t.forfeit(1);
		Assert.equals(HandOver, t.phase);
		Assert.same([{seat: 2, amount: 4, hand: ""}], t.results);
		Assert.equals(400, chips(t));
		// A second goodbye changes nothing.
		t.forfeit(1);
		Assert.equals(400, chips(t));
	}

	/** The AI's view holds nobody else's down cards, and swapping those changes nothing it does. **/
	function testHousePlayersSeeOnlyWhatTheyMay() {
		var a = ["Kc 9d 9c Tc 2s 7h 5c", "Kh Ks 3s 4d 6h 8h 9s", "Qc Qd 2h 5h 7d 9h 3d", "Qh Qs Ac Jd 6s 3h 8d"];
		var b = ["8c 2d 9c Tc 2s 7h Ah", "Kh Ks 3s 4d 6h 8h 9s", "4c 4h 2h 5h 7d 9h Ad", "Jh Js Ac Jd 6s 3h Th"];
		var ta = dealt(a), tb = dealt(b), looked = 0;
		while (ta.phase == Betting) {
			var i = ta.toAct;
			Assert.equals(i, tb.toAct);
			var va = ta.view(1), vb = tb.view(1);
			Assert.same(va, vb);
			Assert.equals(3, va.opponents.length + (ta.seats[3].folded ? 1 : 0));
			if (i == 1) {
				looked++;
				var style = {looseness: .5, aggression: .5};
				Assert.same(StudAi.decide(va, rng('view/$looked'), style, 10), StudAi.decide(vb, rng('view/$looked'), style, 10));
			}
			var action = i == 3 && ta.street == 5 && !ta.legal(3).canCheck ? Fold : ta.legal(i).canCheck ? Check : Call;
			if (ta.street == 5 && ta.currentBet == 0) action = RaiseTo(8);
			ta.act(i, action);
			tb.act(i, action);
		}
		Assert.equals(5, looked);
	}

	function testTheAiKnowsAGoodHand() {
		var style = {looseness: .5, aggression: .5};
		function equity(hands:Array<String>, street:Int):Float {
			var t = dealt(hands);
			checkTo(t, street);
			return StudAi.equity(t.view(1), rng("equity"), 150);
		}
		var aces = equity(["2c 7d 9c", "Ah Ad As", "3h 8d Jc", "4h 6s Td"], 3), junk = equity(["2c 7d 9c", "2h 7s Js", "3h 8d Jc", "4h 6s Td"], 3);
		Assert.isTrue(aces > .6, 'aces $aces');
		Assert.isTrue(junk < .28, 'junk $junk');
		// Four spades on fifth street are worth less once the others have shown five more.
		var live = equity(["2c 7d 9c Th 3d", "As Js 8s 4s 2h", "3h 8d Jc 5h 6d", "4h 6c Td 9h Qc"], 5);
		var gone = equity(["2c 7d 9s Ts 3s", "As Js 8s 4s 2h", "3h 8d 6s 5s 6d", "4h 6c Td 9h Qc"], 5);
		Assert.isTrue(live > gone + .1, 'live $live, gone $gone');
		// Trip aces raise; a hopeless hand facing a bet at the end folds.
		var t = dealt(["2c 7d 9c", "Ah Ad As", "3h 8d Jc", "4h 6s Td"]);
		Assert.isTrue(StudAi.decide(t.view(1), rng("raise"), style, 60).match(RaiseTo(_)));
		t = dealt(["Kc Kd Kh Ks 9c Tc 2s", "2c 3d 7h 8s Jd 4c 5s", "Ac Ad Ah As 9d Td 2h"]);
		checkTo(t, 7);
		while (t.toAct != 1) t.act(t.toAct, RaiseTo(t.legal(t.toAct).raises[0]));
		Assert.same(Fold, StudAi.decide(t.view(1), rng("fold"), style, 60));
	}

	/** What every seat should get out of a showdown, chip layer by chip layer, in fractions of a chip. **/
	static function fairShares(put:Array<Int>, scores:Array<Int>):Array<Float> {
		var due = [for (_ in put) 0.0], top = 0;
		for (i => p in put) if (scores[i] >= 0 && p > top) top = p;
		for (i => p in put) for (chip in 0...p) {
			var layer = chip < top ? chip : top - 1, best = -1;
			for (k => s in scores) if (put[k] > layer && s > best) best = s;
			var winners = [for (k => s in scores) if (put[k] > layer && s == best) k];
			for (w in winners) due[w] += 1 / winners.length;
		}
		return due;
	}

	/** Random play with every stack size: all bets legal, no chip lost, pots paid to the right hands, every hand ends. **/
	function testRandomHandsKeepEveryChip() {
		var r = rng("random"), hands = #if js 20000 #else 500 #end, showdowns = 0, sidePots = 0, allIns = 0, wrong = [];
		function check(ok:Bool, what:String) if (!ok && wrong.length < 5) wrong.push(what);
		var t:StudTable = null, total = 0;
		for (n in 0...hands) {
			if (n % 8 == 0 || !t.canStart()) {
				var seats = 2 + r.below(3);
				t = new StudTable([for (i in 0...seats) 'P$i'], [for (_ in 0...seats) r.chance(.5) ? 1 + r.below(12) : 1 + r.below(120)]);
				total = chips(t);
			}
			var acts = 0, walked = r.chance(.1) ? r.below(12) : -1, before = [for (s in t.seats) s.stack];
			t.startHand(r);
			while (t.phase == Betting && acts++ < 400) {
				if (acts == walked) {
					t.forfeit(r.below(t.seats.length));
					continue;
				}
				var i = t.toAct, s = t.seats[i], l = t.legal(i), level = t.currentBet;
				check(s.canAct, 'seat $i acts with nothing in play');
				for (to in l.raises) check(to > level && to <= s.bet + s.stack, 'raise to $to over $level');
				check(!l.canCheck || l.toCall == 0, "check facing a bet");
				if (l.raises.length > 0 && r.chance(.45)) t.act(i, RaiseTo(l.raises[r.below(l.raises.length)]));
				else if (l.canCheck) t.act(i, Check);
				else if (l.canFold && r.chance(.15)) t.act(i, Fold);
				else t.act(i, Call);
				check(chips(t) == total, 'chips ${chips(t)} of $total');
				for (s in t.seats) check(s.stack >= 0, "a stack below zero");
			}
			check(t.phase == HandOver, "the hand never ended");
			check(chips(t) == total, 'chips ${chips(t)} of $total');
			if (Lambda.exists(t.seats, s -> s.allIn)) allIns++;
			var paid = 0;
			for (p in t.results) paid += p.amount;
			for (p in t.pots) for (w in p.winners) paid -= w.amount;
			check(paid == 0, "the pots don't add up to the results");
			if (!t.showdown) continue;
			showdowns++;
			if (t.pots.length > 1) sidePots++;
			var due = fairShares([for (s in t.seats) s.total], t.scores);
			for (i => s in t.seats) {
				var got = 0;
				for (p in t.results) if (p.seat == i) got = p.amount;
				check(Math.abs(got - due[i]) < t.pots.length, 'seat $i got $got, not ${due[i]}');
				check(before[i] - s.total + got == s.stack, 'seat $i has ${s.stack}');
			}
			for (s in t.seats) if (s.live) check(s.cards.length == 7, 'a showdown with ${s.cards.length} cards');
			for (k in 1...t.shows.length) check(t.seats[t.shows[k]].total <= t.seats[t.shows[k - 1]].total, "a hand shown before one in a side pot");
		}
		Assert.equals("", wrong.join("; "));
		Assert.isTrue(showdowns > hands / 4 && sidePots > hands / 40 && allIns > hands / 10, '$showdowns showdowns, $sidePots side pots, $allIns all-ins');
	}

	/** House players against each other: legal, finished hands, and a tight one plays fewer of them than a loose one. **/
	function testHousePlayersPlayTheirStyles() {
		var r = rng("house"), hands = #if js 600 #else 25 #end;
		var styles = [{looseness: .3, aggression: .35}, {looseness: .7, aggression: .7}, {looseness: .3, aggression: .35}, {looseness: .7, aggression: .7}];
		var t = new StudTable(["A", "B", "C", "D"], [100, 100, 100, 100]), played = [0, 0, 0, 0], worst = 0;
		for (_ in 0...hands) {
			for (i in 0...4) t.setStack(i, 100);
			t.startHand(r);
			var acts = 0, folded = [false, false, false, false];
			while (t.phase == Betting) {
				var i = t.toAct, action = StudAi.decide(t.view(i), r, styles[i], #if js 40 #else 8 #end);
				if (t.street == 3 && action.match(Fold)) folded[i] = true;
				t.act(i, action);
				acts++;
			}
			if (acts > worst) worst = acts;
			for (i in 0...4) if (!folded[i]) played[i]++;
			Assert.equals(400, chips(t));
		}
		Assert.isTrue(worst < 100, 'a hand of $worst turns');
		#if js Assert.isTrue(played[0] + played[2] < (played[1] + played[3]) * .85, 'played $played'); #end
	}
}
