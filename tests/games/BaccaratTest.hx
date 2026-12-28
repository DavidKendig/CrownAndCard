// SPDX-License-Identifier: AGPL-3.0-or-later
package games;

import cards.Card;
import games.baccarat.BaccaratRegular;
import games.baccarat.DealingShoe;
import games.baccarat.PuntoBanco;
import games.baccarat.Scoreboard;
import games.baccarat.Tableau;
import rng.ChaChaRng;
import utest.Assert;

/** Deals fixed coups: player, banker, player, banker, then the third cards. `coups` says how many the shoe holds. **/
private class Stacked implements CardSource {
	final cards:Array<Card>;
	var pos = 0;
	var left:Int;

	public function new(codes:String, coups = 1000) {
		cards = [for (c in codes.split(" ")) Card.parse(c)];
		left = coups;
	}

	public function draw():Card return cards[pos++ % cards.length];

	public function beforeCoup():Null<Card> {
		left--;
		return null;
	}

	public var lastCoup(get, never):Bool;

	function get_lastCoup():Bool return left == 0;
}

class BaccaratTest extends utest.Test {
	/** The printed third-card table: a row for each banker total, D draws, S stands, for a third card of 0 to 9 and for none. **/
	static final TABLE = [
		"DDDDDDDDDD D", // 0
		"DDDDDDDDDD D",
		"DDDDDDDDDD D",
		"DDDDDDDDSD D", // 3 stands only against an 8
		"SSDDDDDDSS D",
		"SSSSDDDDSS D",
		"SSSSSSDDSS S",
		"SSSSSSSSSS S", // 7
	];

	function table(codes:String, purse = 1000, coups = 1000):PuntoBanco {
		var t = new PuntoBanco(new Stacked(codes, coups), purse);
		t.next();
		return t;
	}

	/** Plays one coup with these bets on the Player, the Banker and the Tie. **/
	function play(t:PuntoBanco, player:Int, banker:Int, tie:Int):Void {
		if (t.phase == Waiting) t.next();
		t.deal([player, banker, tie]);
		t.settle();
	}

	function rng(seed:Int):ChaChaRng {
		var b = haxe.io.Bytes.alloc(32);
		b.setInt32(0, seed);
		return ChaChaRng.fromSeed(b);
	}

	function testCardsCountTheirLastDigit() {
		for (c in [{hand: "As 2d", total: 3}, {hand: "Td Kh", total: 0}, {hand: "9s 9d", total: 8}, {hand: "7c 8d 6h", total: 1}, {hand: "Js 5h", total: 5}])
			Assert.equals(c.total, Tableau.total([for (k in c.hand.split(" ")) Card.parse(k)]), c.hand);
		Assert.isTrue(Tableau.natural(8) && Tableau.natural(9) && !Tableau.natural(7));
	}

	function testThirdCardTable() {
		for (total in 0...8) {
			for (third in 0...10)
				Assert.equals(TABLE[total].charAt(third) == "D", Tableau.bankerDraws(total, third), 'banker $total against a third card of $third');
			Assert.equals(TABLE[total].charAt(11) == "D", Tableau.bankerDraws(total, null), 'banker $total against two cards');
			Assert.equals(total <= 5, Tableau.playerDraws(total));
		}
	}

	/** Chemin de fer leaves the punter's 5 and two of the banker's cases open, and nothing else but to a punter alone, on anything but 0. **/
	function testOptionalCases() {
		var open = [];
		for (total in 0...10) {
			Assert.equals(total == 5, Tableau.punterMayChoose(total));
			Assert.equals(total > 0, Tableau.punterMayChoose(total, true));
			for (third in 0...10) if (Tableau.bankerMayChoose(total, third)) open.push('$total/$third');
			Assert.isFalse(Tableau.bankerMayChoose(total, null));
		}
		Assert.same(["3/9", "5/4"], open);
	}

	/** Every way the table can go, dealt at the table itself. **/
	function testDealFollowsTheTable() {
		function code(v:Int) return v == 0 ? "Ts" : v == 1 ? "As" : '${v}s';
		// The player's two cards make 0 to 7 (a ten and the rest), the banker's too.
		for (p in 0...10) for (b in 0...10) for (third in 0...10) {
			var t = table('Ts Th ${code(p)} ${code(b)} ${code(third)} 2d');
			t.deal([0, 0, 0]);
			var naturals = p >= 8 || b >= 8, playerDrew = !naturals && p <= 5;
			var bankerDrew = !naturals && TABLE[b].charAt(playerDrew ? third : 11) == "D";
			Assert.equals(playerDrew ? 3 : 2, t.player.length, 'player $p, banker $b, third $third');
			Assert.equals(bankerDrew ? 3 : 2, t.banker.length, 'player $p, banker $b, third $third');
		}
	}

	function testPayouts() {
		// 9 over 7: the Player wins on a natural.
		var t = table("4s Ts 5h 7d");
		play(t, 10, 20, 5);
		Assert.equals(Player, t.winner);
		Assert.equals(1000 + 10 - 20 - 5, t.purse);
		Assert.equals(0, t.owed);
		// 7 over 6: the Banker wins, and owes a twentieth of the bet.
		t = table("Ts Ts 6h 7d");
		play(t, 10, 25, 5);
		Assert.equals(Banker, t.winner);
		Assert.equals(1000 - 10 + 25 - 5, t.purse);
		Assert.equals(25, t.owed);
		Assert.equals("1.25", PuntoBanco.sovereigns(t.owed));
		// 6 all: the Tie pays 8 to 1, the others push.
		t = table("Ts Ts 6h 6d");
		play(t, 10, 25, 5);
		Assert.equals(Tie, t.winner);
		Assert.equals(1040, t.purse);
		Assert.equals(0, t.owed);
	}

	function testBetsWithinLimitsAndPurse() {
		var t = table("Ts Ts 6h 7d", 60);
		Assert.isTrue(t.canBet([0, 0, 0]));
		Assert.isTrue(t.canBet([1, 0, 0]));
		Assert.isTrue(t.canBet([50, 5, 5]));
		Assert.isFalse(t.canBet([51, 0, 0]));
		Assert.isFalse(t.canBet([-1, 0, 0]));
		Assert.isFalse(t.canBet([50, 10, 1]));
		Assert.raises(() -> t.deal([50, 10, 1]));
		Assert.raises(() -> t.settle());
		t.deal([50, 0, 0]);
		Assert.isFalse(t.canBet([1, 0, 0]));
		Assert.raises(() -> t.seatPurse(100));
	}

	/** The commission is exact, can't be bet, and is collected in whole Sovereigns rounded up. **/
	function testCommission() {
		var t = table("Ts Ts 6h 7d", 10);
		play(t, 0, 1, 0);
		Assert.equals(11, t.purse);
		Assert.equals(1, t.owed);
		Assert.equals("0.05", PuntoBanco.sovereigns(t.owed));
		Assert.equals(10, t.spendable);
		t.next();
		Assert.isTrue(t.canBet([10, 0, 0]));
		Assert.isFalse(t.canBet([11, 0, 0]));
		for (_ in 0...19) play(t, 0, 1, 0);
		// Twenty bets of 1 owe exactly 1, as one bet of 20 does.
		Assert.equals(20, t.owed);
		Assert.equals(1, t.reserved);
		play(t, 0, 1, 0);
		Assert.equals(2, t.reserved);
		t.standUp();
		Assert.equals(10 + 21 - 2, t.purse);
		Assert.equals(0, t.owed);
		Assert.equals(2, t.collected);
	}

	/** A purse that only holds what it owes still pays. **/
	function testCommissionNeverOverdraws() {
		var t = table("Ts Ts 6h 7d Ts Ts 7h 6d", 1); // the Banker wins, then the Player, and so on
		play(t, 0, 1, 0);
		Assert.equals(2, t.purse);
		Assert.equals(1, t.spendable);
		play(t, 0, 1, 0);
		Assert.equals(1, t.purse);
		Assert.equals(0, t.spendable);
		t.collect();
		Assert.equals(0, t.purse);
	}

	function testShoeEndCollectsCommission() {
		var t = table("Ts Ts 6h 7d", 100, 3);
		play(t, 0, 10, 0);
		play(t, 0, 10, 0);
		Assert.isFalse(t.shoeOver);
		Assert.equals(20, t.owed);
		play(t, 0, 10, 0);
		Assert.isTrue(t.shoeOver);
		Assert.equals(2, t.collected);
		Assert.equals(0, t.owed);
		Assert.equals(128, t.purse);
	}

	/** Getting up with the cards out: they play for the bets, and the commission is paid. **/
	function testLeavingInMidCoup() {
		var t = table("Ts Ts 6h 7d", 100);
		t.deal([0, 50, 0]);
		Assert.equals(50, t.purse);
		t.standUp();
		Assert.equals(150 - 3, t.purse);
		t.next();
		t.standUp();
		Assert.equals(147, t.purse);
	}

	function testShoeBurnsAndCuts() {
		Assert.equals(10, DealingShoe.burnCount(Card.parse("Ks")));
		Assert.equals(1, DealingShoe.burnCount(Card.parse("Ah")));
		Assert.equals(7, DealingShoe.burnCount(Card.parse("7h")));
		for (seed in 0...20) {
			var shoe = new DealingShoe(8, rng(seed)), pick = rng(1000 + seed);
			for (_ in 0...3) {
				var b = shoe.beforeCoup();
				Assert.notNull(b);
				Assert.equals(416 - 1 - DealingShoe.burnCount(b), shoe.remaining);
				// Coups of 4 to 6 cards: the one the cut card comes out in, and one more.
				var before = shoe.remaining;
				while (true) {
					for (_ in 0...pick.between(4, 6)) shoe.draw();
					if (shoe.lastCoup) break;
					before = shoe.remaining;
					Assert.isNull(shoe.beforeCoup());
				}
				Assert.isTrue(before <= DealingShoe.CUT, 'the last coup started with $before left');
				Assert.isTrue(before >= DealingShoe.CUT - 5);
			}
		}
	}

	/** The big road drawn out: P and B where the wins stand, "." for none. **/
	function drawn(results:String):{rows:Array<String>, board:Scoreboard} {
		var s = new Scoreboard();
		for (i in 0...results.length) s.add(results.charAt(i) == "P" ? Player : results.charAt(i) == "B" ? Banker : Tie);
		var rows = [for (_ in 0...Scoreboard.ROWS) [for (_ in 0...s.columns) "."]];
		for (c in s.road) {
			Assert.equals(".", rows[c.row][c.col], 'two wins in one cell in $results');
			rows[c.row][c.col] = c.side == Player ? "P" : c.side == Banker ? "B" : "T";
		}
		return {rows: [for (r in rows) r.join("")], board: s};
	}

	function testBigRoad() {
		Assert.same(["PBPB", "P.P.", "..P.", "....", "....", "...."], drawn("PPBPPPB").rows);
		// Nine Bankers: six down and three along the bottom. The next streak starts beside the first cell.
		Assert.same(["BP..", "BP..", "B...", "B...", "B...", "BBBB"], drawn("BBBBBBBBBPP").rows);
		// A second dragon meets the first one's tail and turns a row higher, and stays there past its end.
		Assert.same(["BPB...", "BP....", "BP....", "BP....", "BPPPPP", "BBB..."], drawn("BBBBBBBB" + "PPPPPPPPP" + "B").rows);
		// Six in a row: the sixth lies along the top, and the next win starts beyond it.
		var six = drawn("BBBBBBBBBBBB" + "PPPPPPPPPPP" + "BBBBBBBBBB" + "PPPPPPPPP" + "BBBBBBBB" + "PPPP" + "B");
		Assert.equals("BPBPBPPPPB.", six.rows[0]);
	}

	function testTiesOnTheBigRoad() {
		var b = drawn("TTPTPTTB").board;
		Assert.same([Player, Player, Banker], [for (c in b.road) c.side]);
		// Two ties before the first win stand in its cell, and each later one on the win before it.
		Assert.same([3, 2, 0], [for (c in b.road) c.ties]);
		Assert.equals(8, b.results.length);
		// Only ties so far: one cell, no win in it.
		b = drawn("TTT").board;
		Assert.equals(1, b.road.length);
		Assert.isTrue(b.road[0].side == Tie && b.road[0].ties == 3);
		// A tie doesn't break a streak.
		Assert.same(["B", "B", "B", ".", ".", "."], drawn("BTBTTB").rows);
	}

	function testBigRoadNeverPutsTwoWinsInOneCell() {
		var r = rng(5);
		for (_ in 0...60) {
			var stay = r.nextFloat(), side = "P", all = "";
			for (_ in 0...90) {
				if (r.chance(.09)) all += "T";
				else {
					if (!r.chance(stay)) side = side == "P" ? "B" : "P";
					all += side;
				}
			}
			var d = drawn(all), wins = 0, ties = 0;
			for (c in d.board.road) {
				if (c.side != Tie) wins++;
				ties += c.ties;
				Assert.isTrue(c.row >= 0 && c.row < 6);
			}
			Assert.equals(90, wins + ties);
		}
	}

	/** Thousands of coups with random bets: the purse moves by exactly what the bets won, less a rounded-up twentieth of the Banker's. **/
	function testMoneyIsConserved() {
		var r = rng(9), t = new PuntoBanco(new DealingShoe(8, rng(10)), 500, [new Ilse(rng(11)), new Reggie(rng(12))]);
		var expected = 500, bankWins = 0, shoes = 0, coups = 0, longest = 0;
		for (_ in 0...6000) {
			if (t.phase == Waiting) t.next();
			if (t.spendable < 1) {
				expected += 500 - t.reserved;
				t.collect();
				bankWins = 0;
				Assert.equals(0, t.purse);
				t.seatPurse(500);
			}
			var bets = [for (_ in 0...3) r.chance(.5) ? r.between(1, 50) : 0];
			if (!t.canBet(bets)) bets = [0, 1, 0];
			t.deal(bets);
			t.settle();
			coups++;
			var p = Tableau.total(t.player), b = Tableau.total(t.banker);
			expected += p == b ? bets[2] * 8 : (p > b ? 1 : -1) * (bets[0] - bets[1]) - bets[2];
			if (b > p) bankWins += bets[1];
			if (t.shoeOver || r.chance(.02)) {
				if (t.shoeOver) shoes++;
				t.standUp();
				expected -= Math.ceil(bankWins / 20);
				bankWins = 0;
				if (coups > longest) longest = coups;
				if (t.shoeOver) coups = 0;
			}
			if (t.owed != bankWins || t.purse != expected || t.purse < t.reserved) {
				Assert.fail('purse ${t.purse}, expected $expected; owing ${t.owed}, expected $bankWins');
				return;
			}
		}
		Assert.isTrue(shoes > 60, '$shoes shoes');
		Assert.isTrue(longest > 75 && longest < 100, 'about 80 coups a shoe, had $longest');
	}

	/** Same shoe, same cards, whoever else is betting. **/
	function testRegularsNeverTouchTheCards() {
		var alone = new PuntoBanco(new DealingShoe(8, rng(3)), 1000);
		var company = new PuntoBanco(new DealingShoe(8, rng(3)), 1000, [new Ilse(rng(4)), new Reggie(rng(5))]);
		for (_ in 0...300) {
			for (t in [alone, company]) {
				t.next();
				t.deal([1, 0, 0]);
				t.settle();
			}
			Assert.equals(PlayLog.cards(alone.player) + "/" + PlayLog.cards(alone.banker), PlayLog.cards(company.player) + "/" + PlayLog.cards(company.banker));
		}
	}

	/** The Baroness rides streaks and doubles after losses, up to the limit; Reggie keeps to small bets. **/
	function testRegularsKeepToTheirWays() {
		var ilse = new Ilse(rng(1));
		ilse.bet([Banker, Tie, Banker, Banker]);
		Assert.same([0, 10, 0], ilse.bets);
		var stakes = [];
		for (_ in 0...5) {
			ilse.settle(Player);
			ilse.bet([Banker, Banker, Banker]);
			stakes.push(ilse.wager());
		}
		Assert.same([20, 40, 50, 50, 50], stakes);
		Assert.equals(0, ilse.settle(Tie));
		ilse.bet([Player, Banker, Player, Banker]);
		Assert.same([50, 0, 0], ilse.bets);
		ilse.settle(Player);
		ilse.bet([]);
		Assert.equals(10, ilse.wager());
		var reggie = new Reggie(rng(2)), ties = 0;
		for (_ in 0...400) {
			reggie.bet([Player]);
			Assert.isTrue(reggie.wager() <= 10);
			if (reggie.bets[2] > 0) ties++;
		}
		Assert.isTrue(ties > 120 && ties < 200, '$ties ties of 400');
	}

	/** The house's edge on each bet, from the exact chances of a full eight-deck shoe (§7.9). **/
	function testHouseEdges() {
		var c = BaccaratOdds.count(8, true, true, true);
		Assert.floatEquals(.446247, c.player, 1e-6);
		Assert.floatEquals(.458597, c.banker, 1e-6);
		Assert.floatEquals(.095156, c.tie, 1e-6);
		Assert.floatEquals(.012351, c.banker - c.player, 1e-6);
		Assert.floatEquals(.010579, c.player - .95 * c.banker, 1e-6);
		Assert.floatEquals(.143596, 1 - 9 * c.tie, 1e-6);
	}

	#if js
	/** The table itself, over two million coups: each result within a 99.9% interval of its exact chance. **/
	function testDealtShoesMatchTheChances() {
		var t = new PuntoBanco(new DealingShoe(8, new rng.Xoshiro128ss(1, 2, 3, 4)), 1000), n = 2000000, seen = [0, 0, 0];
		for (_ in 0...n) {
			if (t.phase == Waiting) t.next();
			t.deal([0, 0, 0]);
			t.settle();
			seen[t.winner]++;
		}
		for (i => p in [.446247, .458597, .095156])
			Assert.floatEquals(p, seen[i] / n, 3.29 * Math.sqrt(p * (1 - p) / n), 'result $i came ${seen[i]} times');
	}
	#end
}
