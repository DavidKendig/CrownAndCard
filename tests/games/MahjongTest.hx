// SPDX-License-Identifier: AGPL-3.0-or-later
package games;

import games.mahjong.Analysis;
import games.mahjong.MahjongAi;
import games.mahjong.MahjongGame;
import games.mahjong.Scoring;
import games.mahjong.TileLayout;
import games.mahjong.Tiles;
import rng.ChaChaRng;
import utest.Assert;

class MahjongTest extends utest.Test {
	/** "123m 55p 777z": digits then a suit (m characters, p dots, s bamboo, z honors 1-7 = E S W N white green red). **/
	static function t(code:String):Array<Int> {
		var out = [];
		for (part in code.split(" ")) {
			if (part == "") continue;
			var suit = part.charAt(part.length - 1);
			var base = switch suit {
				case "m": 0;
				case "p": 9;
				case "s": 18;
				default: 27;
			}
			for (i in 0...part.length - 1) out.push(base + Std.parseInt(part.charAt(i)) - 1);
		}
		Tiles.sort(out);
		return out;
	}

	static function c(code:String) return Tiles.counts(t(code));

	static function rng(label:String) return ChaChaRng.fromSeed(TestUtil.countingSeed()).fork('test-mahjong/$label');

	function testCompleteHands() {
		Assert.isTrue(Analysis.isComplete(c("123m 456p 789s 234s 55p"), 0));
		Assert.isTrue(Analysis.isComplete(c("11m 22m 33p 44p 55s 66s 77z"), 0)); // seven pairs
		Assert.isTrue(Analysis.isComplete(c("19m 19p 19s 1234567z 1z"), 0)); // thirteen orphans
		Assert.isFalse(Analysis.isComplete(c("123m 456p 789s 234s 56p"), 0));
		// Four of a kind isn't two pairs.
		Assert.isFalse(Analysis.isSevenPairs(c("1111m 22m 33p 44p 55s 66s"), 0));
		// With one set melded, 11 concealed tiles complete the hand.
		Assert.isTrue(Analysis.isComplete(c("456p 789s 234s 55p"), 1));
	}

	function testShantenAndWaits() {
		Assert.equals(-1, Analysis.shanten(c("123m 456p 789s 234s 55p"), 0));
		Assert.equals(0, Analysis.shanten(c("123m 456p 789s 23s 55p"), 0));
		Assert.same(t("1s 4s"), Analysis.waits(c("123m 456p 789s 23s 55p"), 0));
		Assert.same(t("5p 6s"), Analysis.waits(c("123m 456p 789s 55p 66s"), 0)); // a double-pair (shanpon) wait
		Assert.equals(1, Analysis.shanten(c("123m 456p 78s 23s 55p 9m"), 0));
		Assert.equals(0, Analysis.shanten(c("11m 22m 33p 44p 55s 66s 7z"), 0)); // seven pairs, ready
	}

	/** A table where seat 0, the dealer, holds `hand` with the winning tile among them; dora is none of these tiles. **/
	function table(variant:Variant, hand:String):MahjongGame {
		var g = new MahjongGame(variant, ["A", "B", "C", "D"], rng('table/$variant'));
		g.startHand();
		var p = g.players[0];
		p.hand.resize(0);
		for (x in t(hand)) p.hand.push(x);
		p.firstTurn = false;
		for (i in 0...5) {
			g.indicators[i] = Tiles.WHITE; // dora = green dragon, absent from the test hands
			g.ura[i] = Tiles.WHITE;
		}
		return g;
	}

	function testRiichiPinfuTsumo() {
		var g = table(Riichi, "123m 456p 789s 234s 55p");
		var s = Scoring.riichi(g, 0, g.players[0].hand, t("4s")[0], true);
		Assert.isTrue(s.valid);
		Assert.equals(2, s.han); // menzen tsumo + pinfu
		Assert.equals(20, s.fu);
		Assert.equals(320.0, s.base);
	}

	function testRiichiFuForClosedRonWithKanchanAndTerminalPung() {
		// 111m concealed (8 fu), kanchan 4-6s on 5s (2 fu), closed ron (10 fu): 40 fu. Yaku: none but... add riichi.
		var g = table(Riichi, "111m 456p 789s 456s 22p");
		g.players[0].riichi = true;
		var s = Scoring.riichi(g, 0, g.players[0].hand, t("5s")[0], false);
		Assert.isTrue(s.valid);
		Assert.equals(40, s.fu);
		Assert.equals(1, s.han);
	}

	function testOpenHandNeedsAYaku() {
		var g = table(Riichi, "456p 789s 234s 55p");
		g.players[0].melds.push({type: Chow, kind: 0, from: 3, called: 0, added: false}); // 123m chowed
		var s = Scoring.riichi(g, 0, g.players[0].hand, t("4s")[0], false);
		Assert.isFalse(s.valid);
		// A red dragon pung is a yaku.
		var h = table(Riichi, "456p 789s 234s 55p");
		h.players[0].melds.push({type: Pung, kind: Tiles.RED, from: 2, called: Tiles.RED, added: false});
		Assert.isTrue(Scoring.riichi(h, 0, h.players[0].hand, t("4s")[0], false).valid);
	}

	function testSevenPairsAndOrphans() {
		var g = table(Riichi, "11m 22m 33p 44p 55s 66s 77s");
		var s = Scoring.riichi(g, 0, g.players[0].hand, t("7s")[0], false);
		Assert.equals(25, s.fu);
		Assert.isTrue(s.han >= 2);
		var k = table(Riichi, "19m 19p 19s 1234567z 1z");
		Assert.equals(1, Scoring.riichi(k, 0, k.players[0].hand, Tiles.EAST, false).yakuman.length);
	}

	function testClassicFaan() {
		var g = table(Classic, "111m 555p 999s 222s 77z");
		g.players[0].flowers.push(Tiles.FIRST_BONUS + g.seatWind(0)); // own flower
		var s = Scoring.classic(g, 0, g.players[0].hand, t("2s")[0], false);
		// All pungs 3, concealed 1, own flower 1: 5 faan.
		Assert.equals(5, s.faan);
		Assert.equals(24, s.points);
		var f = table(Classic, "123p 456p 789p 111p 99p");
		Assert.isTrue(Scoring.classic(f, 0, f.players[0].hand, t("9p")[0], true).faan >= 7); // pure one suit
	}

	function testClaimsFollowTheRules() {
		var g = new MahjongGame(Riichi, ["A", "B", "C", "D"], rng("claims"));
		g.startHand();
		// Seat 0 (the dealer) draws and discards 5 dots; seat 1 (next) may chow, seat 2 only pung.
		g.draw();
		var p0 = g.players[0];
		p0.hand.resize(0);
		for (x in t("5p 123m 456m 789m 11s 22s")) p0.hand.push(x);
		p0.drawn = t("5p")[0];
		g.players[1].hand.resize(0);
		for (x in t("34p 111m 222s 333s 7z")) g.players[1].hand.push(x);
		g.players[2].hand.resize(0);
		for (x in t("55p 1m 2m 3m 4m 5m 6m 7m 8m 9m 1s 2s")) g.players[2].hand.push(x);
		g.players[3].hand.resize(0);
		for (x in t("67p 1z 2z 3z 4z 5z 6z 7z 1s 2s 3s 4s")) g.players[3].hand.push(x);
		g.discard(0, t("5p")[0]);
		Assert.equals(Claims, g.phase);
		var chi = false;
		for (o in g.claimOptions(1)) switch o {
			case Chi(_): chi = true;
			default:
		}
		Assert.isTrue(chi);
		Assert.isTrue(g.claimOptions(2).indexOf(Pon) >= 0);
		// Seat 3 is before the discarder: no chow for it.
		Assert.equals(0, g.claimOptions(3).length);
		// Pung beats chow.
		g.decide(1, Chi(t("3p")[0]));
		g.decide(2, Pon);
		Assert.equals(2, g.turn);
		Assert.equals(Act, g.phase);
		Assert.equals(1, g.players[2].melds.length);
		// The table turns the called tile toward the seat it came from.
		var m = g.players[2].melds[0];
		Assert.equals(0, m.from);
		Assert.equals(t("5p")[0], m.called);
	}

	function testRiichiStakesAThousand() {
		var g = new MahjongGame(Riichi, ["A", "B", "C", "D"], rng("riichi"));
		g.startHand();
		g.draw();
		var p = g.players[0];
		p.hand.resize(0);
		for (x in t("123m 456p 789s 23s 55p 9m")) p.hand.push(x);
		p.drawn = t("9m")[0];
		Assert.isTrue(g.canRiichi(0));
		g.discard(0, t("9m")[0], true);
		Assert.isTrue(p.riichi);
		Assert.equals(24000, p.score);
		Assert.equals(1, g.riichiSticks);
	}

	/**
		A hand in progress, built rather than dealt: seat 0 deals and has just drawn `drawn`, which is among the tiles of its
		hand; the other seats hold `others` (seat 1 first). Dora count for nothing unless a test sets the indicators.
	**/
	function position(variant:Variant, hand:String, drawn:String, ?others:Array<String>):MahjongGame {
		var g = new MahjongGame(variant, ["A", "B", "C", "D"], rng('position/$variant'));
		g.startHand();
		g.draw();
		var idle = "147m 258p 369s 1234z"; // completes on nothing, and can't call a single tile
		hold(g, 0, hand);
		for (i in 1...4) hold(g, i, others != null && i <= others.length && others[i - 1] != "" ? others[i - 1] : idle);
		g.players[0].drawn = t(drawn)[0];
		g.players[0].flowers.resize(0);
		for (i in 0...5) if (variant == Riichi) g.indicators[i] = g.ura[i] = Tiles.NORTH;
		return g;
	}

	/** The same, but not on the first go-around any more. **/
	function later(variant:Variant, hand:String, drawn:String, ?others:Array<String>):MahjongGame {
		var g = position(variant, hand, drawn, others);
		for (p in g.players) p.firstTurn = false;
		return g;
	}

	static function hold(g:MahjongGame, seat:Int, code:String) {
		g.players[seat].hand.resize(0);
		for (x in t(code)) g.players[seat].hand.push(x);
	}

	static function k(code:String):Int return t(code)[0];

	/** Every seat that may claim lets the tile go. **/
	static function pass(g:MahjongGame) for (s in g.undecided()) if (g.phase == Claims) g.decide(s, null);

	/** The seat to play draws `tile` (put on top of the wall) and discards it again. **/
	static function drawAndDiscard(g:MahjongGame, tile:String) {
		g.wall[0] = k(tile);
		g.draw();
		g.discard(g.turn, k(tile));
	}

	/** A row of tiles as letters: u upright, s sideways, S sideways on top of the one before, d face down. **/
	static function row(tiles:Array<LaidTile>):String return [for (x in tiles) !x.faceUp ? "d" : x.stacked ? "S" : x.sideways ? "s" : "u"].join("");

	static function lines(g:MahjongGame):String return g.result.lines.join("; ");

	// --- Which way the tiles lie ---

	/** WRC 8.12: called from the left, across or the right, the sideways tile is first, in the middle (second of four) or last. **/
	function testASidewaysTileShowsWhoDiscardedIt() {
		for (variant in [Riichi, Classic]) for (seat in 0...4) {
			var left = (seat + 3) % 4, across = (seat + 2) % 4, right = (seat + 1) % 4;
			for (c in [{from: left, pung: "suu", kong: "suuu"}, {from: across, pung: "usu", kong: "usuu"}, {from: right, pung: "uus", kong: "uuus"}]) {
				Assert.equals(c.pung, row(TileLayout.meld(variant, {type: Pung, kind: 5, from: c.from, called: 5, added: false}, seat)));
				Assert.equals(c.kong, row(TileLayout.meld(variant, {type: Kong, kind: 5, from: c.from, called: 5, added: false}, seat)));
			}
		}
	}

	/** The claimed tile of a run is the one turned: first in Riichi (WRC 8.12), in its place in the run in Classic. **/
	function testARunTurnsTheClaimedTile() {
		for (called in 3...6) {
			var m:Meld = {type: Chow, kind: 3, from: 3, called: called, added: false};
			var riichi = TileLayout.meld(Riichi, m, 0), classic = TileLayout.meld(Classic, m, 0);
			Assert.equals("suu", row(riichi));
			Assert.equals(called, riichi[0].kind);
			Assert.isTrue(riichi[1].kind < riichi[2].kind);
			Assert.same([3, 4, 5], [for (x in classic) x.kind]);
			Assert.same([for (kind in 3...6) kind == called], [for (x in classic) x.sideways]);
		}
	}

	/** WRC 8.12: the added tile lies sideways against the turned one; in Classic upright at the end away from it. **/
	function testAnAddedKongKeepsItsSidewaysTile() {
		for (c in [{from: 3, riichi: "sSuu", classic: "suuu"}, {from: 2, riichi: "usSu", classic: "usuu"}, {from: 1, riichi: "uusS", classic: "uuus"}]) {
			var m:Meld = {type: Kong, kind: 5, from: c.from, called: 5, added: true};
			Assert.equals(c.riichi, row(TileLayout.meld(Riichi, m, 0)));
			Assert.equals(c.classic, row(TileLayout.meld(Classic, m, 0)));
		}
	}

	/** WRC 8.12: the outer two face down, the inner two face up, none sideways. **/
	function testAClosedKongHidesItsOuterTiles() {
		for (variant in [Riichi, Classic]) {
			var laid = TileLayout.meld(variant, {type: ClosedKong, kind: 5, from: -1, called: -1, added: false}, 2);
			Assert.equals("duud", row(laid));
			Assert.equals(5, laid[1].kind);
		}
	}

	/** WRC 8.9: the riichi discard lies sideways, and no other. **/
	function testTheRiichiDiscardLiesSideways() {
		var g = position(Riichi, "123m 456p 789s 23s 55p 9m", "9m");
		g.discard(0, k("9m"), true);
		pass(g);
		for (i in 0...4) drawAndDiscard(g, "6z");
		Assert.equals("su", row(TileLayout.pond(g.players[0])));
		Assert.equals("u", row(TileLayout.pond(g.players[1])));
	}

	/** WRC 8.9: claimed for a meld, the riichi tile leaves the pond and the next discard is turned; claimed again, the next one. **/
	function testAClaimedRiichiTileIsReplacedByTheNextDiscard() {
		var g = position(Riichi, "123m 456p 789s 23s 55p 9m", "9m", ["", "99m 147p 258s 12344z", "11z 147m 258p 369s 67z"]);
		var p = g.players[0];
		g.discard(0, k("9m"), true);
		g.decide(2, Pon);
		Assert.isTrue(p.riichi);
		Assert.equals("", row(TileLayout.pond(p)));
		Assert.equals("usu", row(TileLayout.meld(Riichi, g.players[2].melds[0], 2)));
		g.discard(2, k("3z"));
		drawAndDiscard(g, "6z");
		drawAndDiscard(g, "1z");
		g.decide(3, Pon);
		Assert.equals("", row(TileLayout.pond(p)));
		g.discard(3, k("7z"));
		drawAndDiscard(g, "6z");
		for (i in 0...4) drawAndDiscard(g, "6z");
		Assert.equals("su", row(TileLayout.pond(p)));
		// All three were laid sideways, and furiten still counts the two that are gone.
		Assert.same([true, true, true, false], p.sideways);
		Assert.same([k("9m"), k("1z"), k("6z"), k("6z")], p.discards);
	}

	// --- Kongs, dora and the dead wall ---

	/** WRC 8.7 and 8.13: every kind of kong turns over one more indicator, before the discard, and the dead wall stays at fourteen. **/
	function testEveryKongTurnsOverADoraIndicator() {
		function dead(g:MahjongGame) return g.rinshan.length + g.indicators.length + g.ura.length;
		// Closed.
		var g = position(Riichi, "1111m 456p 789s 23s 55p", "1m");
		var left = g.tilesLeft;
		g.kong(0, k("1m"));
		Assert.equals(1, g.doraShown);
		g.rinshan[0] = k("4z");
		g.draw();
		Assert.equals(2, g.doraShown);
		Assert.equals(left - 1, g.tilesLeft);
		Assert.equals(14, dead(g));
		Assert.isTrue(g.replacementDraw);
		// Called: seat 2 takes the tile, draws, and seat 3 plays after it.
		g = position(Riichi, "7z 456p 789s 23s 55p 78m 1z", "7z", ["", "777z 147m 258p 369s 1z"]);
		g.discard(0, k("7z"));
		g.decide(2, Kan);
		Assert.equals(1, g.doraShown);
		g.rinshan[0] = k("4z");
		g.draw();
		Assert.equals(2, g.doraShown);
		Assert.equals(2, g.turn);
		g.discard(2, k("4z"));
		pass(g);
		Assert.equals(3, g.turn);
		Assert.equals(14, dead(g));
		// Added.
		g = position(Riichi, "7z 456p 789s 23s 55p", "7z");
		g.players[0].melds.push({type: Pung, kind: k("7z"), from: 1, called: k("7z"), added: false});
		g.kong(0, k("7z"));
		g.draw();
		Assert.equals(2, g.doraShown);
		Assert.equals("uusS", row(TileLayout.meld(Riichi, g.players[0].melds[0], 0)));
	}

	/** WRC 8.7: play goes on after a fourth kong, and there's never a fifth. **/
	function testNoFifthKong() {
		for (variant in [Riichi, Classic]) {
			var g = position(variant, "1111m 456p 789s 23s 55p", "1m", ["", "999m 147p 258s 1234z"]);
			for (kind in t("2222z")) g.players[1].melds.push({type: ClosedKong, kind: kind, from: -1, called: -1, added: false});
			Assert.equals(variant == Riichi ? 0 : 1, g.kongOptions(0).length);
			g.players[1].melds.pop();
			Assert.equals(1, g.kongOptions(0).length);
		}
	}

	/** WRC 8.7.2 and 8.7.3: a kong needs a tile from the wall, so not on the turn of a call. **/
	function testNoKongStraightAfterACall() {
		for (variant in [Riichi, Classic]) {
			var g = position(variant, "7z 456p 789s 23s 55p 78m 1z", "7z", ["", "77z 1111m 258p 369s 1z"]);
			g.discard(0, k("7z"));
			g.decide(2, Pon);
			Assert.equals(0, g.kongOptions(2).length);
		}
	}

	/** WRC 8.11.1: the tile added to a kong can be won on. The kong never stood: it's a pung again and turns over no indicator. **/
	function testRobbingAKong() {
		for (variant in [Riichi, Classic]) {
			var g = later(variant, "4s 456p 789s 11z 55p", "4s", ["", "123m 456p 678p 23s 99p"]);
			g.players[0].melds.push({type: Pung, kind: k("4s"), from: 3, called: k("4s"), added: false});
			g.kong(0, k("4s"));
			Assert.equals(Claims, g.phase);
			Assert.same([Ron], g.claimOptions(2));
			g.decide(2, Ron);
			Assert.equals(2, g.result.winner);
			Assert.equals(0, g.result.from);
			Assert.isTrue(g.result.robbed);
			Assert.isTrue(lines(g).indexOf("Robbing a kong") >= 0, lines(g));
			Assert.equals(1, g.doraShown);
			Assert.equals("suu", row(TileLayout.meld(variant, g.players[0].melds[0], 0)));
			Assert.isTrue(g.result.deltas[0] < 0 && g.result.deltas[1] == 0 && g.result.deltas[3] == 0);
		}
		// Let go, it stands, and in Riichi whoever let it go is furiten.
		var g = position(Riichi, "4s 456p 789s 11z 55p", "4s", ["", "123m 456p 678p 23s 99p"]);
		g.players[0].melds.push({type: Pung, kind: k("4s"), from: 3, called: k("4s"), added: false});
		g.kong(0, k("4s"));
		g.decide(2, null);
		Assert.isTrue(g.furiten(2));
		Assert.equals(0, g.turn);
		g.draw();
		Assert.equals(2, g.doraShown);
	}

	/** WRC 8.11.1: not a closed kong, even for thirteen orphans. **/
	function testAClosedKongCannotBeRobbed() {
		for (variant in [Riichi, Classic]) {
			var g = position(variant, "1111m 456p 789s 23s 55p", "1m", ["", "99m 19p 19s 1234567z"]);
			g.kong(0, k("1m"));
			Assert.equals(Draw, g.phase);
			Assert.isNull(g.result);
		}
	}

	/** WRC 8.13: ura-dora only for a winner in riichi, one under each face-up indicator. **/
	function testUraDoraAreTurnedOverForARiichiWin() {
		for (declare in [true, false]) {
			var g = position(Riichi, "1111m 456p 789s 23s 55p", "1m");
			g.kong(0, k("1m"));
			g.rinshan[0] = k("4z");
			g.draw();
			g.ura[1] = k("4p"); // makes 5 of dots dora
			g.discard(0, k("4z"), declare);
			pass(g);
			for (i in 0...3) drawAndDiscard(g, "6z");
			g.wall[0] = k("4s");
			g.draw();
			g.tsumo(0);
			Assert.equals(declare ? 2 : 0, g.result.ura.length);
			Assert.equals(declare, lines(g).indexOf("Ura-dora: 3") >= 0, lines(g));
		}
	}

	/** WRC 8.9.1, with its two examples of kongs that aren't allowed. **/
	function testAClosedKongAfterRiichi() {
		function may(hand:String, drawn:String, ?meld:String) {
			var g = position(Riichi, hand, drawn);
			if (meld != null) g.players[0].melds.push({type: ClosedKong, kind: k(meld), from: -1, called: -1, added: false});
			g.players[0].riichi = true;
			return g.kongOptions(0).length > 0;
		}
		Assert.isTrue(may("1111m 456p 789s 23s 55p", "1m"));
		Assert.isFalse(may("1111s 3s 123p 456p 789p", "1s")); // 1113: a pung and a pair wait, or a pair and a middle wait
		Assert.isFalse(may("1111s 3s 123p 456p", "1s", "2s")); // the middle wait would need a fifth 2, and still counts
		Assert.isFalse(may("1111m 456p 789s 23s 55p", "5p")); // not the tile just drawn
		Assert.isFalse(may("2222m 3m 456p 789s 555z", "2m")); // 2223 also waits on 1 and 4
		Assert.isFalse(may("777888999m 66p 12s 7m", "7m")); // three pungs or three runs: the waits stay, the hand changes
	}

	// --- Riichi ---

	/** WRC 8.9: the stake goes down once the tile has passed; won on, the riichi is void and nothing is staked. **/
	function testTheStakeIsPaidOnceTheDiscardPasses() {
		var g = position(Riichi, "123m 456p 789s 23s 55p 9m", "9m", ["999p 123p 456s 78m 77z"]);
		g.discard(0, k("9m"), true);
		Assert.equals(25000, g.players[0].score);
		Assert.equals(0, g.riichiSticks);
		g.decide(1, Ron);
		Assert.equals(0, g.riichiSticks);
		Assert.isFalse(g.players[0].riichi);
		Assert.equals(g.result.deltas[1], -g.result.deltas[0]);
		Assert.equals(25000 + g.result.deltas[0], g.players[0].score);
		// Called for a meld instead, it stands.
		g = position(Riichi, "123m 456p 789s 23s 55p 9m", "9m", ["", "99m 147p 258s 12344z"]);
		g.discard(0, k("9m"), true);
		g.decide(2, Pon);
		Assert.equals(24000, g.players[0].score);
		Assert.equals(1, g.riichiSticks);
	}

	function testRiichiNeedsAClosedReadyHandAStakeAndFourTiles() {
		function may(?change:MahjongGame->Void, hand = "123m 456p 789s 23s 55p 9m") {
			var g = position(Riichi, hand, "9m");
			if (change != null) change(g);
			return g.canRiichi(0);
		}
		Assert.isTrue(may());
		Assert.isFalse(may(g -> g.players[0].score = 900));
		Assert.isTrue(may(g -> g.wall.resize(4)));
		Assert.isFalse(may(g -> g.wall.resize(3)));
		Assert.isFalse(may("123m 456p 789s 27s 55p 9m"));
		Assert.isFalse(may(g -> g.players[0].melds.push({type: Pung, kind: k("1z"), from: 1, called: k("1z"), added: false}), "456p 789s 23s 55p 9m"));
		Assert.isTrue(may(g -> g.players[0].melds.push({type: ClosedKong, kind: k("1z"), from: -1, called: -1, added: false}), "456p 789s 23s 55p 9m"));
		// Waiting on a fifth copy of a tile one holds four of isn't ready (WRC 3.3).
		Assert.isFalse(may(g -> g.players[0].melds.push({type: ClosedKong, kind: k("2s"), from: -1, called: -1, added: false}), "456p 789s 13s 55p 9m"));
	}

	/** WRC 8.11.2. **/
	function testFuriten() {
		// A wait among one's own discards, even a claimed one: no win on a discard, but one by self-draw.
		var g = position(Riichi, "4s 456p 789s 22s 55p 78m 1z", "4s", ["123m 456p 789s 23s 55z"]);
		g.players[1].discards.push(k("1s"));
		g.players[1].claimed.push(true);
		g.players[1].sideways.push(false);
		g.players[1].riichi = true;
		g.discard(0, k("4s"));
		Assert.same([], g.claimOptions(1));
		g.wall[0] = k("4s");
		g.draw();
		Assert.isTrue(g.canTsumo(1));
		// Letting a tile go: until one's next draw. Here the hand has no yaku either, and that makes no difference.
		g = later(Riichi, "4s 456p 789s 22s 55p 78m 1z", "4s", ["", "456p 789s 23s 55z"]);
		g.players[2].melds.push({type: Chow, kind: 0, from: 1, called: 0, added: false});
		g.discard(0, k("4s"));
		Assert.same([], g.claimOptions(2));
		Assert.isTrue(g.furiten(2));
		drawAndDiscard(g, "6z");
		Assert.isTrue(g.furiten(2));
		g.wall[0] = k("4z");
		g.draw();
		Assert.isFalse(g.furiten(2));
		// After riichi: for the rest of the hand.
		g = position(Riichi, "4s 456p 789s 22s 55p 78m 1z", "4s", ["", "123m 456p 789s 23s 55z"]);
		g.players[2].riichi = true;
		g.discard(0, k("4s"));
		g.decide(2, null);
		for (i in 0...3) drawAndDiscard(g, "6z");
		Assert.isTrue(g.furiten(2));
	}

	/** Any call or kong breaks ippatsu, double riichi and the first go-around for everyone (WRC 11.5). **/
	function testACallBreaksIppatsuAndTheFirstGoAround() {
		for (call in [false, true]) {
			var g = position(Riichi, "123m 456p 789s 23s 55p 9m", "9m", ["", "99m 147p 258s 12344z"]);
			g.discard(0, k("9m"), true);
			Assert.isTrue(g.players[0].doubleRiichi);
			if (call) {
				g.decide(2, Pon);
				g.discard(2, k("3z"));
			} else g.decide(2, null);
			while (g.turn != 0) drawAndDiscard(g, "6z");
			g.wall[0] = k("4s");
			g.draw();
			g.tsumo(0);
			Assert.equals(!call, lines(g).indexOf("Ippatsu") >= 0, lines(g));
			Assert.isTrue(lines(g).indexOf("Double riichi") >= 0);
			Assert.isTrue(lines(g).indexOf("Blessing") < 0);
		}
		// A closed kong counts as well.
		var g = position(Riichi, "1111m 456p 789s 23s 55p", "1m");
		g.kong(0, k("1m"));
		g.rinshan[0] = k("4z");
		g.draw();
		g.discard(0, k("4z"), true);
		Assert.isFalse(g.players[0].doubleRiichi);
	}

	function testWinsOnTheFirstGoAround() {
		var g = position(Riichi, "123m 456p 789s 234s 55p", "4s");
		g.tsumo(0);
		Assert.isTrue(lines(g).indexOf("tenhou") >= 0);
		Assert.same([48000, -16000, -16000, -16000], g.result.deltas);
		g = position(Riichi, "1z 456p 789s 22s 55p 78m 3z", "1z", ["123m 456p 789s 23s 55z"]);
		g.discard(0, k("1z"));
		g.wall[0] = k("4s");
		g.draw();
		g.tsumo(1);
		Assert.isTrue(lines(g).indexOf("chiihou") >= 0);
		// On a discard before the first draw: a mangan, whatever the hand (WRC 11.5.4).
		g = position(Riichi, "4s 456p 789s 22s 55p 78m 3z", "4s", ["123m 456p 789s 23s 55z"]);
		g.discard(0, k("4s"));
		g.decide(1, Ron);
		Assert.isTrue(lines(g).indexOf("renhou") >= 0);
		Assert.equals(8000, g.result.deltas[1]);
	}

	/** WRC 11.5.1: a replacement tile is never also the last tile of the wall. **/
	function testLastTilesAndReplacementTiles() {
		var g = position(Riichi, "1111m 456p 789s 23s 55p", "1m");
		g.kong(0, k("1m"));
		g.wall.resize(1);
		g.rinshan[0] = k("4s");
		g.draw();
		Assert.equals(0, g.tilesLeft);
		g.tsumo(0);
		Assert.isTrue(lines(g).indexOf("rinshan") >= 0 && lines(g).indexOf("haitei") < 0, lines(g));
		// The last tile of the wall, and the discard after it: no more calls, only wins.
		for (tsumo in [true, false]) {
			g = position(Riichi, "4z 456p 789s 22s 55p 78m 3z", "4z", ["123m 456p 789s 23s 55z", "44s 147m 258p 12344z"]);
			for (p in g.players) p.firstTurn = false;
			g.discard(0, k("4z"));
			pass(g);
			if (tsumo) {
				g.wall.resize(1);
				g.wall[0] = k("4s");
				g.draw();
				g.tsumo(1);
			} else {
				drawAndDiscard(g, "6z");
				drawAndDiscard(g, "6z");
				g.wall.resize(1);
				g.wall[0] = k("4s");
				g.draw();
				g.discard(3, k("4s"));
				Assert.same([], g.claimOptions(2));
				g.decide(1, Ron);
			}
			Assert.isTrue(lines(g).indexOf(tsumo ? "haitei" : "houtei") >= 0, lines(g));
		}
	}

	// --- Claims ---

	/** WRC 8.3: not the tile just called, nor the other end of its run; Classic bars only the same tile. **/
	function testSwapCalling() {
		for (variant in [Riichi, Classic]) {
			var g = position(variant, "4s 456p 789s 22p 55p 78m 1z", "4s", ["147m 22368s 23344z", "44478s 123m 12p 777z"]);
			g.discard(0, k("4s"));
			g.decide(2, null);
			g.decide(1, Chi(k("2s")));
			Assert.equals(1, g.turn);
			var legal = g.legalDiscards(1);
			Assert.isTrue(legal.indexOf(k("2s")) >= 0);
			g.discard(1, k("2s"));
			Assert.equals(0, g.barred.length);
			g = position(variant, "1s 456p 789s 22p 55p 78m 1z", "1s", ["147m 1234s 233446z"]);
			g.discard(0, k("1s"));
			g.decide(1, Chi(k("1s")));
			legal = g.legalDiscards(1);
			Assert.isFalse(legal.indexOf(k("1s")) >= 0);
			Assert.equals(variant == Classic, legal.indexOf(k("4s")) >= 0);
			g = position(variant, "4s 456p 789s 22p 55p 78m 1z", "4s", ["", "44478s 123m 12p 777z"]);
			g.discard(0, k("4s"));
			g.decide(2, Pon);
			Assert.isFalse(g.legalDiscards(2).indexOf(k("4s")) >= 0);
		}
		// A run that would leave nothing else to discard can't be called.
		var g = later(Riichi, "1s 456p 789s 22p 55p 78m 1z", "1s", ["1234s"]);
		for (kind in t("5s 6m 7p")) g.players[1].melds.push({type: Pung, kind: kind, from: 0, called: kind, added: false});
		g.discard(0, k("1s"));
		Assert.same([], g.claimOptions(1));
	}

	/** WRC 8.2: one winner, the first in turn after the discarder; a win beats a pung and a pung beats a run. **/
	function testOnlyOneWinner() {
		for (variant in [Riichi, Classic]) {
			var g = position(variant, "4s 456p 789s 22p 55p 78m 1z", "4s", ["44s 147m 258p 12344z", "123m 456p 789p 23s 99m", "123m 456p 789p 23s 99p"]);
			g.discard(0, k("4s"));
			g.decide(3, Ron);
			g.decide(1, Pon);
			g.decide(2, Ron);
			Assert.equals(2, g.result.winner);
			Assert.same([false, false, true, false], g.result.shown);
			Assert.equals(0, g.result.deltas[3]);
			// In Riichi the winner leaves the tile in the discarder's pond (WRC 8.11).
			Assert.equals(variant == Riichi ? 1 : 0, TileLayout.pond(g.players[0]).length);
		}
	}

	// --- Drawn hands ---

	/** WRC 9.2: ready hands are shown and the others stay down; the players who aren't ready pay 3,000 between them. **/
	function testADrawnHandShowsTheReadyHands() {
		var ready = "123m 456p 789s 23s 55p", not = "147m 258p 369s 1234z";
		for (c in [
			{hands: [not, not, not], shown: 0, pay: [0, 0, 0, 0]},
			{hands: [ready, not, not], shown: 1, pay: [-1000, 3000, -1000, -1000]},
			{hands: [ready, ready, not], shown: 2, pay: [-1500, 1500, 1500, -1500]},
			{hands: [ready, ready, ready], shown: 3, pay: [-3000, 1000, 1000, 1000]},
		]) {
			var g = position(Riichi, "147m 258p 369s 12344z", "4z", c.hands);
			g.wall.resize(0);
			g.discard(0, k("4z"));
			g.draw();
			Assert.equals(-1, g.result.winner);
			Assert.equals(c.shown, [for (s in g.result.shown) if (s) s].length);
			Assert.same(c.pay, g.result.deltas);
			Assert.equals(1, g.dealer); // the dealer wasn't ready
			Assert.equals(1, g.honba);
		}
		// Waiting only on a fifth 2 of bamboo isn't ready (WRC 3.3).
		var five = new MahjongGame(Riichi, ["A", "B", "C", "D"], rng("five")).players[0];
		for (x in t("456p 789s 13s 55p")) five.hand.push(x);
		for (kong in t("1z 2s")) {
			five.melds.resize(0);
			five.melds.push({type: ClosedKong, kind: kong, from: -1, called: -1, added: false});
			Assert.same(kong == k("2s") ? [] : [k("2s")], five.waits());
		}
		// Nobody shows a hand at a Classic draw, and the dealer goes on.
		var g = position(Classic, "147m 258p 369s 12344z", "4z", [ready, not, not]);
		g.wall.resize(0);
		g.discard(0, k("4z"));
		g.draw();
		Assert.same([false, false, false, false], g.result.shown);
		Assert.same([0, 0, 0, 0], g.result.deltas);
		Assert.equals(0, g.dealer);
	}

	// --- Points ---

	static function worth(han:Int, fu:Int, ?yakuman:Array<String>):RiichiResult {
		var raw = fu * Math.pow(2, han + 2);
		return {valid: true, han: han, fu: fu, yakuman: yakuman == null ? [] : yakuman, base: yakuman != null ? 8000 * yakuman.length : raw, lines: [], label: ""};
	}

	/** The scoring table of WRC 13.4, honba and all. **/
	function testRiichiPayments() {
		Assert.same([-1000, 1000, 0, 0], Scoring.riichiPayments(worth(1, 30), 1, 0, 0, 0, []));
		Assert.same([1500, -1500, 0, 0], Scoring.riichiPayments(worth(1, 30), 0, 1, 0, 0, []));
		Assert.same([-4500, 4500, 0, 0], Scoring.riichiPayments(worth(3, 30), 1, 0, 0, 2, []));
		Assert.same([-2200, 4600, -1200, -1200], Scoring.riichiPayments(worth(3, 30), 1, -1, 0, 2, []));
		Assert.same([3900, -1300, -1300, -1300], Scoring.riichiPayments(worth(2, 40), 0, -1, 0, 0, []));
	}

	/** The counters and the sticks on the table go to the winner on top of the hand (WRC 9.1, 9.3). **/
	function testTheWinnerTakesTheHonbaAndTheSticks() {
		var g = later(Riichi, "123m 456p 789s 234s 55p", "4s");
		@:privateAccess {
			g.honba = 2;
			g.riichiSticks = 3;
		}
		g.tsumo(0);
		Assert.equals("2 han 20 fu: 700 all", g.result.value);
		Assert.equals("Plus honba 600 and riichi sticks 3000", g.result.bonus);
		Assert.same([5700, -900, -900, -900], g.result.deltas);
		Assert.equals(0, g.riichiSticks);
	}

	/** WRC 11.2.2, examples 1 to 5: seat 0 fed the dealer (seat 3) the third dragon; one honba. **/
	function testLiabilityPayments() {
		var fed = [{yakuman: Scoring.BIG_DRAGONS, seat: 0}];
		var one = worth(0, 0, [Scoring.BIG_DRAGONS]), two = worth(0, 0, [Scoring.BIG_DRAGONS, "All honors (tsuuiisou)"]);
		Assert.same([-48300, 0, 0, 48300], Scoring.riichiPayments(one, 3, -1, 3, 1, fed));
		Assert.same([-24000, -24300, 0, 48300], Scoring.riichiPayments(one, 3, 1, 3, 1, fed));
		Assert.same([-64100, -16100, -16100, 96300], Scoring.riichiPayments(two, 3, -1, 3, 1, fed));
		Assert.same([-24000, -72300, 0, 96300], Scoring.riichiPayments(two, 3, 1, 3, 1, fed));
		// Only the player who fed the last of three visible sets is liable.
		var g = position(Riichi, "7z 456p 789s 22s 55p 78m 1z", "7z", ["", "77z 456p 23s 9m 1z"]);
		var q = g.players[2];
		q.melds.push({type: Pung, kind: Tiles.WHITE, from: 1, called: Tiles.WHITE, added: false});
		q.melds.push({type: ClosedKong, kind: Tiles.GREEN, from: -1, called: -1, added: false});
		g.discard(0, k("7z"));
		g.decide(2, Pon);
		Assert.same([{yakuman: Scoring.BIG_DRAGONS, seat: 0}], q.liabilities);
	}

	/** WRC 11.2 and 11.3. **/
	function testDoubleWindPairAndRoundingUpToMangan() {
		// The dealer's pair of east winds in the east round is worth 2 fu, not 4: 20 + 10 closed + 8 for the nines + 2.
		var g = table(Riichi, "11z 123m 456p 999p 789s");
		g.players[0].riichi = true;
		Assert.equals(40, Scoring.riichi(g, 0, g.players[0].hand, k("9s"), false).fu);
		// 4 han 30 fu and 3 han 60 fu would be 1,920.
		g = table(Riichi, "234m 567m 345p 678s 55s");
		g.players[0].riichi = g.players[0].ippatsu = true;
		var s = Scoring.riichi(g, 0, g.players[0].hand, k("8s"), false); // riichi, ippatsu, pinfu, all simples
		Assert.equals(4, s.han);
		Assert.equals(30, s.fu);
		Assert.equals("Mangan: 12000", s.label);
	}

	// --- Flowers ---

	/** Flowers and seasons are laid out and replaced at once, in the deal and in play. **/
	function testFlowersAreReplacedAtOnce() {
		var g = new MahjongGame(Classic, ["A", "B", "C", "D"], rng("flowers")), seen = 0;
		for (hand in 0...4) {
			g.startHand();
			for (p in g.players) {
				Assert.equals(13, p.hand.length);
				for (x in p.hand) Assert.isFalse(Tiles.isBonus(x));
				seen += p.flowers.length;
			}
			g.wall[0] = Tiles.FIRST_BONUS;
			g.wall[g.wall.length - 1] = Tiles.FIRST_BONUS + 1;
			g.wall[g.wall.length - 2] = 0;
			var p = g.players[g.turn], had = p.flowers.length, left = g.tilesLeft;
			g.draw();
			Assert.equals(had + 2, p.flowers.length);
			Assert.equals(0, p.drawn);
			Assert.equals(14, p.hand.length);
			Assert.equals(left - 3, g.tilesLeft);
			Assert.isTrue(g.replacementDraw);
		}
		Assert.isTrue(seen > 0);
	}

	/**
		A table that holds the claims open looks the same whether a tile could have been called or not, until it closes them:
		the same phase and turn, and the stake of a riichi not down yet.
	**/
	function testHeldClaimsDontTellWhoCouldCall() {
		function seen(g:MahjongGame) return '${g.phase}, seat ${g.turn}, ${[for (p in g.players) p.score].join("/")}, sticks ${g.riichiSticks}';
		for (other in ["", "99m 14m 258p 36s 1234z"]) {
			var g = position(Riichi, "123m 456p 789s 23s 55p 9m", "9m", ["", other]);
			g.holdClaims = true;
			g.discard(0, k("9m"), true);
			Assert.equals(other == "" ? 0 : 1, g.undecided().length);
			Assert.equals("claims, seat 0, 25000/25000/25000/25000, sticks 0", seen(g));
			if (other != "") Assert.raises(() -> g.closeClaims());
			pass(g);
			Assert.equals("claims, seat 0, 25000/25000/25000/25000, sticks 0", seen(g));
			g.closeClaims();
			Assert.equals("draw, seat 1, 24000/25000/25000/25000, sticks 1", seen(g));
		}
	}

	/** A claim made while they're held open counts as soon as they close. **/
	function testHeldClaimsAreCarriedOut() {
		var g = later(Classic, "123m 456p 789s 23s 55p 9m", "9m", ["", "99m 14m 258p 36s 1234z"]);
		g.holdClaims = true;
		g.discard(0, k("9m"));
		g.decide(2, Pon);
		Assert.equals(0, g.players[2].melds.length);
		g.closeClaims();
		Assert.equals(1, g.players[2].melds.length);
		Assert.equals(2, g.turn);
		Assert.equals(Act, g.phase);
	}

	// --- The house players ---

	/** With the same view of the table, an AI plays the same whatever the other hands, the wall and the face-down indicators are. **/
	function testTheAiSeesOnlyItsOwnSeat() {
		var g = new MahjongGame(Riichi, ["A", "B", "C", "D"], rng("blind")), mix = rng("blind/mix");
		g.startHand();
		for (step in 0...40) {
			if (g.phase == Draw) g.draw();
			if (g.phase != Act && g.phase != Claims) break;
			var seat = g.phase == Act ? g.turn : g.undecided()[0];
			var asked = g.phase;
			function choice():String return Std.string(asked == Act ? cast MahjongAi.turn(g.view(seat)) : cast MahjongAi.claim(g.view(seat)));
			var before = choice();
			var hidden = g.wall.concat(g.rinshan).concat(g.ura).concat(g.indicators.slice(g.doraShown));
			for (s in 0...4) if (s != seat) hidden = hidden.concat(g.players[s].hand);
			mix.shuffle(hidden);
			var real = [for (p in g.players) p.hand.copy()];
			for (s in 0...4) if (s != seat) for (i in 0...real[s].length) g.players[s].hand[i] = hidden.pop();
			Assert.equals(before, choice());
			for (s in 0...4) for (i in 0...real[s].length) g.players[s].hand[i] = real[s][i];
			play(g);
		}
	}

	/** One step of a game the AI plays for all four seats. **/
	static function play(g:MahjongGame) switch g.phase {
		case Draw:
			g.draw();
		case Act:
			switch MahjongAi.turn(g.view(g.turn)) {
				case Win: g.tsumo(g.turn);
				case DeclareKong(kind): g.kong(g.turn, kind);
				case Discard(tile, riichi): g.discard(g.turn, tile, riichi);
			}
		case Claims:
			var waiting = g.undecided();
			if (waiting.length == 0) g.closeClaims();
			else g.decide(waiting[0], MahjongAi.claim(g.view(waiting[0])));
		default:
	}

	/** Four of every tile, wherever it is, and exactly one sideways discard for a player in riichi. **/
	function checkTable(g:MahjongGame, where:String) {
		var c = [for (_ in 0...Tiles.LAST_BONUS + 1) 0];
		for (x in g.wall.concat(g.rinshan).concat(g.indicators).concat(g.ura)) c[x]++;
		for (p in g.players) {
			for (x in p.hand.concat(p.flowers)) c[x]++;
			for (kind => n in p.melded()) c[kind] += n;
			for (x in TileLayout.pond(p)) c[x.kind]++;
			var turned = [for (x in TileLayout.pond(p)) if (x.sideways) x].length;
			if (turned > 1 || (turned == 1 && !p.riichi && g.result == null)) Assert.fail('$where: $turned sideways discards');
		}
		for (kind in 0...Tiles.KINDS) if (c[kind] != 4) Assert.fail('$where: ${c[kind]} of ${Tiles.name(kind)}');
		if (g.variant == Riichi && g.rinshan.length + g.indicators.length + g.ura.length != 14) Assert.fail('$where: the dead wall is off');
	}

	/** One step with any legal choice, wins and kongs more often than not: odd positions the AI never gets into. **/
	static function playWildly(g:MahjongGame, r:rng.IRng) switch g.phase {
		case Draw:
			g.draw();
		case Act:
			var kongs = g.kongOptions(g.turn), legal = g.legalDiscards(g.turn), riichi = g.canRiichi(g.turn) ? g.riichiDiscards(g.turn) : [];
			if (g.canTsumo(g.turn) && r.chance(.6)) g.tsumo(g.turn);
			else if (kongs.length > 0 && r.chance(.8)) g.kong(g.turn, kongs[r.below(kongs.length)]);
			else if (riichi.length > 0 && r.chance(.8)) g.discard(g.turn, riichi[r.below(riichi.length)], true);
			else g.discard(g.turn, r.chance(.7) ? MahjongAi.bestDiscard(g.view(g.turn)) : legal[r.below(legal.length)]);
		case Claims:
			var s = g.undecided()[0], options = g.pending[s];
			g.decide(s, r.chance(.5) ? null : options[r.below(options.length)]);
		default:
	}

	/** Hands played to the end: no tile lost or made at any step, and the points balance. **/
	function run(g:MahjongGame, hands:Int, step:MahjongGame->Void, name:String) {
		var total = 0;
		for (q in g.players) total += q.score;
		while (g.phase != GameOver && hands-- > 0) {
			g.startHand();
			var guard = 0;
			while ((g.phase == Draw || g.phase == Act || g.phase == Claims) && guard++ < 2000) {
				step(g);
				if (g.result == null) checkTable(g, name);
			}
			Assert.isTrue(g.phase == HandOver || g.phase == GameOver);
			var sum = g.riichiSticks * MahjongGame.RIICHI_STAKE;
			for (q in g.players) sum += q.score;
			Assert.equals(total, sum);
		}
	}

	/** Half of them with the claims held open, as on screen. **/
	function testHandsPlayedByTheAi() {
		for (variant in [Riichi, Classic]) for (n in 0...#if js 60 #else 1 #end) {
			var g = new MahjongGame(variant, ["A", "B", "C", "D"], rng('sim/$variant/$n'));
			g.holdClaims = n % 2 == 0;
			run(g, #if js 99 #else 2 #end, play, '$variant $n');
		}
	}

	function testHandsPlayedWildly() {
		var r = rng("wild");
		for (variant in [Riichi, Classic]) for (n in 0...#if js 100 #else 1 #end)
			run(new MahjongGame(variant, ["A", "B", "C", "D"], rng('wild/$variant/$n')), #if js 99 #else 2 #end, g -> playWildly(g, r), 'wild $variant $n');
	}
}
