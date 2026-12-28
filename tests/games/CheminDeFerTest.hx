// SPDX-License-Identifier: AGPL-3.0-or-later
package games;

import cards.Card;
import games.baccarat.CheminAi;
import games.baccarat.CheminDeFer;
import games.baccarat.DealingShoe;
import games.baccarat.Tableau;
import rng.ChaChaRng;
import utest.Assert;

/** Deals fixed cards over and over: punter, banker, punter, banker, then the third cards. **/
private class Stacked implements CardSource {
	public var cards:Array<Card>;

	var pos = 0;

	public function new(codes:String) stack(codes);

	public function stack(codes:String):Void {
		cards = [for (c in codes.split(" ")) Card.parse(c)];
		pos = 0;
	}

	public function draw():Card return cards[pos++ % cards.length];

	public function beforeCoup():Null<Card> return null;

	public var lastCoup(get, never):Bool;

	function get_lastCoup():Bool return false;
}

class CheminDeFerTest extends utest.Test {
	static inline var BANK_WINS = "Ts Ts 6h 7d";
	static inline var PUNTERS_WIN = "Ts Ts 7d 6h";
	static inline var TIE = "Ts Ts 7d 7h";

	var source:Stacked;

	/** Five seats with 100 each; the bank is offered to `first`. **/
	function table(codes = BANK_WINS, first = 1, purses = 100):CheminDeFer {
		source = new Stacked(codes);
		return new CheminDeFer(source, [for (n in ["You", "A", "B", "C", "D"]) new CheminSeat(n, purses)], first);
	}

	function rng(seed:Int):ChaChaRng {
		var b = haxe.io.Bytes.alloc(32);
		b.setInt32(0, seed);
		return ChaChaRng.fromSeed(b);
	}

	/** Deals the coup and plays it out by the third-card table. **/
	function finish(t:CheminDeFer):Void {
		t.deal();
		while (t.phase != Showdown) t.draw(t.mustDraw);
		t.settle();
	}

	function purses(t:CheminDeFer):Array<Int> return [for (s in t.seats) s.purse];

	function total(t:CheminDeFer):Int {
		var sum = t.bank + t.covered;
		for (s in t.seats) sum += s.purse;
		return sum + t.houseTake - t.bought;
	}

	function testCallsGoRoundFromTheBankersRight() {
		var t = table();
		Assert.equals(Offering, t.phase);
		Assert.equals(1, t.toAct);
		t.takeBank(20);
		Assert.equals(1, t.banker);
		var asked = [];
		for (i in 0...4) {
			asked.push(t.toAct);
			t.call(i < 2 ? Stake(4 + i * 2) : Pass);
		}
		Assert.same([2, 3, 4, 0], asked);
		// 4 and 6 of the 20 are covered: the rest goes back, and the larger stake plays.
		Assert.equals(Ready, t.phase);
		Assert.equals(10, t.bank);
		Assert.equals(3, t.punter);
		Assert.same([100, 90, 96, 94, 100], purses(t));
	}

	function testAmongEqualStakesTheFirstPlays() {
		var t = table();
		t.takeBank(20);
		t.call(Pass);
		t.call(Stake(5));
		t.call(Stake(5));
		t.call(Stake(5));
		Assert.equals(3, t.punter);
	}

	function testBancoSendsTheStakesBack() {
		var t = table();
		t.takeBank(20);
		t.call(Stake(15));
		t.call(Stake(5));
		// It's covered, but a banco still beats the parts.
		Assert.equals(0, t.open);
		Assert.isFalse(t.canCall(Stake(1)));
		Assert.isTrue(t.canCall(Banco));
		t.call(Banco);
		Assert.equals(Ready, t.phase);
		Assert.equals(4, t.punter);
		Assert.same([100, 80, 100, 100, 80], purses(t));
		// Staking all of an open bank is a banco too, and ends the calls.
		t = table();
		t.takeBank(20);
		t.call(Stake(20));
		Assert.equals(Ready, t.phase);
		Assert.equals("Banco!", t.seats[2].said);
	}

	function testCallsKeepToTheLimits() {
		var t = table(BANK_WINS, 1, 30);
		Assert.raises(() -> t.takeBank(4));
		Assert.raises(() -> t.takeBank(31));
		Assert.raises(() -> t.call(Pass));
		t.takeBank(30);
		Assert.isFalse(t.canCall(Stake(0)));
		Assert.isFalse(t.canCall(Stake(31)));
		t.call(Stake(29));
		Assert.isFalse(t.canCall(Stake(2)));
		Assert.isTrue(t.canCall(Stake(1)));
		Assert.isFalse(table(BANK_WINS, 1, 100).canCall(Banco));
		Assert.raises(() -> table(BANK_WINS, 1, 100).takeBank(51));
	}

	/** The stakes on offer when a part of the bank is taken: each once, up to what's left, even where that's one of the steps. **/
	function testStakesOnOffer() {
		var steps = [1, 2, 5, 10, 25, 50];
		function offered(bank:Int, taken:Int):Array<Int> {
			var t = table();
			t.takeBank(bank);
			if (taken > 0) t.call(Stake(taken));
			return t.stakes(steps);
		}
		Assert.same([1, 2, 5, 10, 25], offered(45, 20));
		Assert.same([1, 2, 5], offered(20, 15));
		Assert.same([1, 2], offered(20, 18));
		Assert.same([1], offered(20, 19));
		Assert.same([1, 2, 5, 10, 13], offered(33, 20));
		// All of an open bank is a banco, and nothing's left of a covered one.
		Assert.same([1, 2, 5, 10], offered(25, 0));
		var t = table();
		t.takeBank(20);
		t.call(Stake(12));
		t.call(Stake(8));
		Assert.same([], t.stakes(steps));
		// No more than the purse holds.
		t = table(BANK_WINS, 1, 30);
		t.takeBank(30);
		t.call(Stake(5));
		t.seatPurse(3, 7);
		Assert.same([1, 2, 5], t.stakes(steps));
	}

	/** The bank wins 20: 1 goes to the house, 39 stays in the bank, and whoever called banco may call it again first. **/
	function testBankWinsStaysAndSuivi() {
		var t = table();
		t.takeBank(20);
		for (_ in 0...3) t.call(Pass);
		t.call(Banco); // the player, last in the round
		finish(t);
		Assert.equals(Banker, t.result.winner);
		Assert.equals(20, t.result.won);
		Assert.equals(1, t.result.fee);
		Assert.equals(39, t.bank);
		Assert.equals(Keeping, t.phase);
		Assert.equals(1, t.toAct);
		Assert.same([80, 80, 100, 100, 100], purses(t));
		Assert.equals(39, t.least);
		Assert.raises(() -> t.keepBank(38));
		t.keepBank(39);
		Assert.isTrue(t.suivi);
		Assert.equals(0, t.toAct);
		Assert.isFalse(t.canCall(Stake(5)));
		// Letting it go keeps the seat's place in the round.
		t.call(Pass);
		Assert.isFalse(t.suivi);
		var asked = [];
		for (_ in 0...4) {
			asked.push(t.toAct);
			t.call(t.toAct == 0 ? Stake(10) : Pass);
		}
		Assert.same([2, 3, 4, 0], asked);
		// A part lost gives no such right.
		finish(t);
		t.keepBank(t.least);
		Assert.isFalse(t.suivi);
		Assert.equals(2, t.toAct);
	}

	function testSuiviSurvivesATie() {
		var t = table();
		t.takeBank(20);
		t.call(Pass);
		t.call(Banco);
		finish(t);
		t.keepBank(t.least);
		source.stack(TIE);
		t.call(Banco);
		Assert.equals("Banco suivi!", t.seats[3].said);
		finish(t);
		Assert.equals(Tie, t.result.winner);
		Assert.equals(39, t.bank);
		Assert.equals(80, t.seats[3].purse);
		t.keepBank(t.least);
		Assert.isTrue(t.suivi);
		Assert.equals(3, t.toAct);
		// Not once they've let it go, though.
		t.call(Pass);
		for (_ in 0...4) t.call(t.toAct == 2 ? Stake(5) : Pass);
		finish(t);
		Assert.equals(Tie, t.result.winner);
		t.keepBank(t.least);
		Assert.isFalse(t.suivi);
	}

	function testBankLosesAndMovesOn() {
		var t = table(PUNTERS_WIN);
		t.takeBank(20);
		t.call(Stake(5));
		t.call(Stake(8));
		t.call(Pass);
		t.call(Pass);
		finish(t);
		Assert.equals(-13, t.result.won);
		Assert.same([100, 87, 105, 108, 100], purses(t));
		Assert.equals(0, t.houseTake);
		Assert.equals(Offering, t.phase);
		Assert.equals(2, t.toAct);
		Assert.equals(-1, t.banker);
	}

	/** Winnings over the table's limit go home with the banker. **/
	function testBankStopsAtTheLimit() {
		var t = table();
		t.takeBank(40);
		t.call(Banco);
		finish(t);
		Assert.equals(50, t.bank);
		Assert.equals(60 + 80 - 2 - 50, t.seats[1].purse);
		Assert.raises(() -> t.keepBank(51));
		t.keepBank(50);
	}

	/** A banker may add to a winning bank. **/
	function testKeepingAndRaising() {
		var t = table();
		t.takeBank(10);
		t.call(Banco);
		finish(t);
		Assert.equals(19, t.bank);
		t.keepBank(50);
		Assert.equals(50, t.bank);
		Assert.equals(90 - 31, t.seats[1].purse);
	}

	/** A passed bank goes to whoever puts up as much. Taken out of turn, it leaves the turn with the seat it skipped. **/
	function testPassingTheBank() {
		var t = table();
		t.takeBank(20);
		t.call(Banco);
		finish(t);
		t.passBank();
		Assert.equals(80 + 39, t.seats[1].purse);
		Assert.equals(39, t.least);
		Assert.equals(2, t.toAct);
		Assert.raises(() -> t.takeBank(38));
		t.declineBank();
		t.takeBank(39);
		Assert.equals(3, t.banker);
		source.stack(PUNTERS_WIN);
		t.call(Banco);
		finish(t);
		Assert.equals(2, t.toAct); // not seat 4
		// Nobody matches it: the next in turn may have it for any stake, but not the one who passed it.
		t = table();
		t.takeBank(20);
		t.call(Banco);
		finish(t);
		t.passBank();
		for (i in [2, 3, 4, 0]) {
			Assert.equals(i, t.toAct);
			t.declineBank();
		}
		Assert.equals(5, t.least);
		var asked = [];
		for (_ in 0...8) {
			asked.push(t.toAct);
			t.declineBank();
		}
		Assert.same([2, 3, 4, 0, 2, 3, 4, 0], asked);
		Assert.isTrue(t.offeredTwice);
		t.takeBank(5);
		Assert.isFalse(t.offeredTwice);
	}

	function testUncoveredBankMovesOn() {
		var t = table();
		t.takeBank(20);
		for (_ in 0...4) t.call(Pass);
		Assert.equals(Offering, t.phase);
		Assert.equals(2, t.toAct);
		Assert.same([100, 100, 100, 100, 100], purses(t));
	}

	/** A tie on a bank with little against it leaves less in it than the smallest bank: it has to be made up. **/
	function testSmallBankIsMadeUp() {
		var t = table(TIE);
		t.takeBank(5);
		for (_ in 0...3) t.call(Pass);
		t.call(Stake(2));
		finish(t);
		Assert.equals(2, t.bank);
		Assert.isTrue(t.canKeep);
		Assert.raises(() -> t.keepBank(2));
		t.keepBank(5);
		Assert.equals(95, t.seats[1].purse);
	}

	/** With others' chips in, the rules decide every hand but the punters' 5 and the bank's 3 against a 9 and 5 against a 4. **/
	function testWhoMayChoose() {
		function code(v:Int) return v == 0 ? "Ts" : v == 1 ? "As" : '${v}s';
		for (p in 0...8) for (b in 0...8) for (third in 0...10) {
			var t = table('Ts Th ${code(p)} ${code(b)} ${code(third)} Ts');
			t.takeBank(5);
			t.call(Stake(3));
			t.call(Stake(2));
			while (t.phase == Calling) t.call(Pass);
			t.deal();
			Assert.equals(PunterTurn, t.phase);
			Assert.equals(2, t.toAct);
			Assert.isFalse(t.alone);
			Assert.equals(p == 5, t.free);
			if (p != 5) Assert.raises(() -> t.draw(p > 5));
			t.draw(p <= 5);
			Assert.equals(1, t.toAct);
			var drew = p <= 5, open = drew && (b == 3 && third == 9 || b == 5 && third == 4);
			Assert.equals(open, t.free, '$b against $third');
			var must = Tableau.bankerDraws(b, drew ? third : null);
			if (!open) Assert.raises(() -> t.draw(!must));
			t.draw(open ? third == 4 : must);
			Assert.equals(Showdown, t.phase);
		}
		// A natural on either side ends it.
		for (codes in ["Ts Ts 8h 2d", "Ts Ts 2h 9d"]) {
			var t = table(codes);
			t.takeBank(5);
			t.call(Banco);
			t.deal();
			Assert.equals(Showdown, t.phase);
			Assert.equals(2, t.punterCards.length);
		}
	}

	/** Whoever plays against the bank alone, after a banco or because nobody else staked, is only held to draw on 0. House players keep to the table all the same. **/
	function testPlayingAlone() {
		function code(v:Int) return v == 0 ? "Ts" : v == 1 ? "As" : '${v}s';
		for (banco in [true, false]) for (p in 0...8) for (card in [true, false]) {
			function dealt() {
				var t = table('Ts Th ${code(p)} 6h 3s');
				t.takeBank(10);
				t.call(banco ? Banco : Stake(4));
				while (t.phase == Calling) t.call(Pass);
				t.deal();
				Assert.equals(PunterTurn, t.phase);
				Assert.isTrue(t.alone);
				return t;
			}
			var t = dealt();
			Assert.equals(p > 0, t.free);
			Assert.equals(p <= 5, t.mustDraw);
			if (p == 0 && !card) Assert.raises(() -> t.draw(card));
			else {
				t.draw(card);
				Assert.equals(card ? 3 : 2, t.punterCards.length);
				Assert.equals(BankerTurn, t.phase);
			}
			if (p == 5) continue;
			for (style in STYLES) {
				t = dealt();
				CheminAi.act(t, [for (_ in 0...5) style], rng(p));
				Assert.equals(p < 5 ? 3 : 2, t.punterCards.length);
			}
		}
	}

	/** However a bank's wins are cut up, the house has taken 5% of them, rounded up once. **/
	function testCommissionCannotBeDodged() {
		for (stake in [1, 2, 3, 5]) {
			var t = table(), won = 0;
			t.takeBank(5);
			for (_ in 0...30) {
				t.call(Stake(stake));
				while (t.phase == Calling) t.call(Pass);
				finish(t);
				won += stake;
				Assert.equals(Math.ceil(won / 20), t.houseTake, '$won won in stakes of $stake');
				t.seats[2].purse = 100;
				t.keepBank(t.least);
				t.seats[1].purse = 100;
			}
		}
	}

	function testStandingUp() {
		// In the middle of the calls, with a stake down.
		var t = table();
		t.takeBank(20);
		t.call(Stake(5));
		for (_ in 0...2) t.call(Pass);
		Assert.equals(0, t.toAct);
		Assert.equals(100, t.standUp(0));
		Assert.equals(Ready, t.phase);
		// The bets are in, and the player's was the only one.
		t = table();
		t.takeBank(20);
		for (_ in 0...3) t.call(Pass);
		t.call(Stake(7));
		Assert.equals(100, t.standUp(0));
		Assert.equals(Offering, t.phase);
		Assert.equals(100, t.seats[1].purse);
		// Offered the bank, holding it before the deal, and after a win.
		t = table(BANK_WINS, 0);
		Assert.equals(100, t.standUp(0));
		Assert.equals(1, t.toAct);
		t = table(BANK_WINS, 0);
		t.takeBank(50);
		t.call(Stake(5));
		Assert.equals(100, t.standUp(0));
		Assert.equals(100, t.seats[1].purse);
		t = table(BANK_WINS, 0);
		t.takeBank(50);
		t.call(Banco);
		t.deal();
		Assert.raises(() -> t.standUp(0));
		while (t.phase != Showdown) t.draw(t.mustDraw);
		t.settle();
		Assert.equals(147, t.standUp(0));
		Assert.equals(1, t.toAct);
		// Nobody is asked anything with an empty purse.
		t.takeBank(50);
		while (t.phase == Calling) {
			Assert.notEquals(0, t.toAct);
			t.call(Pass);
		}
	}

	static final STYLES = [CheminAi.BOOK, CheminAi.COLONEL, CheminAi.ILSE, CheminAi.CRAKE, CheminAi.ZELENKA];

	/** Thousands of coups with the house players and a player who does anything, leaving at any time: no chip is made or lost. **/
	function testMoneyIsConserved() {
		var r = rng(21), t = new CheminDeFer(new DealingShoe(6, rng(22)), [for (i in 0...5) new CheminSeat('$i', 200)], 3);
		var brought = 1000, steps = 0, banks = [0, 0, 0, 0, 0], punters = [0, 0, 0, 0, 0], banker = -1, longest = 0, since = 0, coup = 0;
		while (t.coup < 4000) {
			steps++;
			if (!t.dealt && r.chance(.01)) {
				brought -= t.standUp(0);
				Assert.equals(0, t.atRisk(0));
			}
			if (t.seats[0].purse == 0 && t.atRisk(0) == 0 && r.chance(.3)) {
				t.seatPurse(0, 100);
				brought += 100;
			}
			switch t.phase {
				case Ready:
					punters[t.punter]++;
					if (t.banker != banker) banks[t.banker]++;
					banker = t.banker;
					t.deal();
				case Showdown: t.settle();
				case Calling if (t.toAct == 0):
					var c = r.chance(.2) ? Banco : r.chance(.6) ? Stake(r.between(1, 50)) : Pass;
					t.call(t.canCall(c) ? c : Pass);
				case Offering if (t.toAct == 0):
					if (r.chance(.6)) t.takeBank(r.between(t.least, Std.int(Math.min(50, t.seats[0].purse)))) else t.declineBank();
				case Keeping if (t.toAct == 0):
					if (t.canKeep && r.chance(.7)) t.keepBank(t.least) else t.passBank();
				case PunterTurn, BankerTurn if (t.toAct == 0): t.draw(t.free ? r.chance(.5) : t.mustDraw);
				default: CheminAi.act(t, STYLES, r);
			}
			if (total(t) != brought || t.bank < 0 || t.bank > 50 || t.open < 0) {
				Assert.fail('coup ${t.coup}, ${t.phase}: ${total(t)} on the table, $brought brought');
				return;
			}
			for (s in t.seats) if (s.purse < 0 || s.stake < 0 || s.stake > 50) {
				Assert.fail('${s.name} has ${s.purse} and ${s.stake} staked');
				return;
			}
			since = t.coup == coup ? since + 1 : 0;
			coup = t.coup;
			if (since > longest) longest = since;
		}
		Assert.isTrue(longest < 60, 'went $longest steps without a coup');
		// Everyone gets to hold the bank and to play a hand.
		for (i in 0...5) Assert.isTrue(banks[i] > 100 && punters[i] > 100, 'seat $i: ${banks[i]} banks, ${punters[i]} hands');
	}

	/** House players decide from their own hand and the open card: other hidden cards don't change a thing. **/
	function testHousePlayersOnlySeeTheirOwnCards() {
		for (seed in 0...40) {
			var said = [];
			// The bank holds 5 against a 4, over a punters' hand of 0, then of 4.
			for (hidden in ["Ts Th", "2s 2h"]) {
				var h = hidden.split(" "), t = table('${h[0]} Td ${h[1]} 5d 4c Ts');
				t.takeBank(20);
				t.call(Banco);
				t.deal();
				t.draw(true);
				Assert.isTrue(t.free);
				CheminAi.act(t, STYLES, rng(seed));
				said.push(t.bankerCards.length);
			}
			Assert.equals(said[0], said[1]);
		}
	}

	/** Each of them is who they are (§8.1). **/
	function testStylesShow() {
		var r = rng(31);
		function share(f:Void->Bool) return Lambda.count([for (_ in 0...2000) f()], b -> b) / 2000;
		function banco(style, bank, suivi, players)
			return share(() -> CheminAi.call(style, {bank: bank, open: bank, purse: 300, suivi: suivi, players: players, needed: false}, r) == Banco);
		Assert.equals(1., share(() -> CheminAi.punterDraws(CheminAi.COLONEL, r)));
		Assert.isTrue(share(() -> CheminAi.punterDraws(CheminAi.CRAKE, r)) < .25);
		// The Baroness ignores small banks, takes on big ones, and doesn't let go of one that beat her.
		Assert.equals(0., banco(CheminAi.ILSE, 10, false, false));
		Assert.isTrue(banco(CheminAi.ILSE, 40, false, false) > .4);
		Assert.isTrue(banco(CheminAi.ILSE, 40, true, false) > .9);
		// Crake would rather beat the player than anyone.
		Assert.isTrue(banco(CheminAi.CRAKE, 20, false, true) > 2.5 * banco(CheminAi.CRAKE, 20, false, false));
		// The Colonel never plays a fourth coup with the same bank.
		Assert.equals(0, CheminAi.keep(CheminAi.COLONEL, 50, 50, 3, 100, r));
		// Someone always covers a bank nobody else has.
		for (style in STYLES) for (bank in [5, 20, 50])
			Assert.isTrue(CheminAi.call(style, {bank: bank, open: bank, purse: 40, suivi: false, players: false, needed: true}, r) != Pass);
	}

	/**
		What the three choices are worth, from the exact chances of a full six-deck shoe. Played by the punto banco table
		the bank has the edge before the house's 5% and the punters after it; a punter who stands on 5 gives a little away.
	**/
	function testExactChances() {
		var book = BaccaratOdds.count(6, true, true, true);
		Assert.floatEquals(.446279, book.player, 1e-6);
		Assert.floatEquals(.458653, book.banker, 1e-6);
		Assert.floatEquals(.012374, book.banker - book.player, 1e-6);
		Assert.floatEquals(-.010558, .95 * book.banker - book.player, 1e-6);
		var stands = BaccaratOdds.count(6, false, true, true);
		Assert.floatEquals(.015242, stands.banker - stands.player, 1e-6);
		// Against a punter who draws on 5, drawing is right for the bank in both of its cases, by a hair in the second.
		Assert.floatEquals(.012020, chance(true, false, true), 1e-6);
		Assert.floatEquals(.012347, chance(true, true, false), 1e-6);
	}

	/** The bank's edge over the punters, before the house's share. **/
	function chance(five:Bool, nine:Bool, four:Bool):Float {
		var c = BaccaratOdds.count(6, five, nine, four);
		return c.banker - c.player;
	}
}
