// SPDX-License-Identifier: AGPL-3.0-or-later
package games;

import games.chess.ChessGame;
import games.chess.ChessPlayer;
import games.chess.ChessSearch;
import games.chess.Move;
import games.chess.Notation;
import games.chess.Openings;
import games.chess.Position;
import haxe.io.Bytes;
import rng.ChaChaRng;
import utest.Assert;
import world.GardenChess;
import world.GridMap;

class ChessTest extends utest.Test {
	static inline var KIWIPETE = "r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1";

	static function rng(seed = 7):ChaChaRng return ChaChaRng.fromSeed(Bytes.ofString(StringTools.lpad('$seed', "0", 32)));

	/** The moves allowed for the man on a square, as squares, sorted. **/
	static function from(p:Position, square:String):String {
		var all = [for (m in p.legalMoves()) if (m.from == Position.named(square)) Position.name(m.to)];
		all.sort(Reflect.compare);
		return all.join(" ");
	}

	static function allows(p:Position, text:String):Bool return Notation.read(p, text) != Move.NONE;

	static function game(moves:String, fen = Position.START):ChessGame
		return PlayLog.quietly(() -> {
			var g = new ChessGame(fen);
			for (text in moves.split(" ")) if (text != "") {
				var m = Notation.read(g.position, text);
				if (m == Move.NONE) throw '$text is not a move in ${g.position.fen()}';
				g.play(m);
			}
			g;
		});

	// --- The rules ---

	/** The numbers of the Chess Programming Wiki's positions. **/
	function testCountsEveryMoveThereIs() {
		var positions = [
			{fen: Position.START, leaves: [20, 400, 8902, 197281]},
			{fen: KIWIPETE, leaves: [48, 2039, 97862, 4085603]},
			{fen: "8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1", leaves: [14, 191, 2812, 43238, 674624]},
			{fen: "r3k2r/Pppp1ppp/1b3nbN/nP6/BBP1P3/q4N2/Pp1P2PP/R2Q1RK1 w kq - 0 1", leaves: [6, 264, 9467, 422333]},
			{fen: "r2q1rk1/pP1p2pp/Q4n2/bbp1p3/Np6/1B3NBn/pPPP1PPP/R3K2R b KQ - 0 1", leaves: [6, 264, 9467, 422333]},
			{fen: "rnbq1k1r/pp1Pbppp/2p5/8/2B5/8/PPP1NnPP/RNBQK2R w KQ - 1 8", leaves: [44, 1486, 62379, 2103487]},
			{fen: "r4rk1/1pp1qppp/p1np1n2/2b1p1B1/2B1P1b1/P1NP1N2/1PP1QPPP/R4RK1 w - - 0 10", leaves: [46, 2079, 89890, 3894594]},
		];
		for (t in positions) {
			var p = new Position(t.fen), before = p.fen(), a = p.keyA, b = p.keyB;
			for (i => n in t.leaves) if (n <= #if js 5000000 #else 3000 #end) Assert.equals(n, Std.int(p.perft(i + 1)), '${t.fen} at depth ${i + 1}');
			Assert.equals(before, p.fen());
			Assert.isTrue(p.keyA == a && p.keyB == b, "the keys came out changed");
		}
	}

	function testCastlesOnlyWhenItMay() {
		Assert.equals("c1 d1 d2 e2 f1 f2 g1", from(new Position("4k3/8/8/8/8/8/8/R3K2R w KQ - 0 1"), "e1"));
		Assert.equals("c8 d7 d8 e7 f7 f8 g8", from(new Position("r3k2r/8/8/8/8/8/8/4K3 b kq - 0 1"), "e8"));
		// Without the right to, or with something in between.
		Assert.equals("d1 d2 e2 f1 f2 g1", from(new Position("4k3/8/8/8/8/8/8/R3K2R w K - 0 1"), "e1"));
		Assert.equals("d1 d2 e2 f1 f2 g1", from(new Position("4k3/8/8/8/8/8/8/RN2K2R w KQ - 0 1"), "e1"));
		// Not out of check, through it or into it. But the rook may be attacked, and cross b1.
		Assert.equals("d1 d2 f1 f2", from(new Position("4k3/8/8/8/4r3/8/8/R3K2R w KQ - 0 1"), "e1"));
		Assert.equals("c1 d1 d2 e2", from(new Position("4k3/8/8/8/5r2/8/8/R3K2R w KQ - 0 1"), "e1"));
		Assert.equals("c1 d1 d2 e2 f1 f2", from(new Position("4k3/8/8/8/6r1/8/8/R3K2R w KQ - 0 1"), "e1"));
		Assert.equals("c1 d1 d2 e2 f1 f2 g1", from(new Position("4k3/8/8/8/1r5r/8/8/R3K2R w KQ - 0 1"), "e1"));
		// The right is lost for good once the king or that rook has moved, or the rook was taken.
		function rights(after:String):String return game(after, "4k2r/8/8/8/8/8/8/R3K2R w KQk - 0 1").position.fen().split(" ")[2];
		Assert.equals("KQk", rights(""));
		Assert.equals("Kk", rights("Rb1"));
		Assert.equals("k", rights("Ke2"));
		Assert.equals("Q", rights("Rxh8+"));
		Assert.equals("r4rk1/8/8/8/8/8/8/2KR3R w - - 2 2", game("O-O-O O-O", "r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1").position.fen());
	}

	function testTakesInPassing() {
		var g = game("e4 a6 e5 d5");
		Assert.equals("rnbqkbnr/1pp1pppp/p7/3pP3/8/8/PPPP1PPP/RNBQKBNR w KQkq d6 0 3", g.position.fen());
		Assert.equals("d6 e6", from(g.position, "e5"));
		// Only right away.
		Assert.equals("e6", from(game("e4 a6 e5 d5 h3 h6").position, "e5"));
		g = game("e4 a6 e5 d5 exd6");
		Assert.equals("rnbqkbnr/1pp1pppp/p2P4/8/8/8/PPPP1PPP/RNBQKBNR b KQkq - 0 3", g.position.fen());
		Assert.equals(Position.PAWN | Position.BLACK, g.taken[1][0]);
		// Both pawns leave the rank, so the king would stand open to the rook.
		Assert.equals("e6", from(new Position("4k3/8/8/K2pP2r/8/8/8/8 w - d6 0 1"), "e5"));
		// The one that takes is pinned to its king on a slope: along it he may take, across it he can't move at all.
		Assert.equals("d6", from(new Position("4k3/2b5/8/3pP3/5K2/8/8/8 w - d6 0 1"), "e5"));
		Assert.equals("", from(new Position("4k3/6b1/8/3pP3/3K4/8/8/8 w - d6 0 1"), "e5"));
		// Taking the pawn that gives check is a way out of it.
		Assert.isTrue(allows(new Position("4k3/8/8/3pP3/4K3/8/8/8 w - d6 0 1"), "exd6"));
	}

	function testPawnsBecomeAnything() {
		var p = new Position("1n2k3/P7/8/8/8/8/8/4K3 w - - 0 1");
		Assert.equals("a8 a8 a8 a8 b8 b8 b8 b8", from(p, "a7"));
		for (t in ["Q", "R", "B", "N"]) {
			var g = game('axb8=$t', p.fen());
			Assert.equals('1${t}2k3', g.position.fen().split("/")[0]);
			Assert.equals('axb8=$t' + (t == "Q" || t == "R" ? "+" : ""), g.written[0]);
		}
		Assert.isFalse(allows(p, "a8"), "a pawn has to say what it becomes");
	}

	function testMateAndStalemate() {
		var g = game("f3 e5 g4 Qh4#");
		Assert.same(Checkmate(1), g.ending);
		Assert.equals("0-1", g.result());
		Assert.equals("Qh4#", g.written[3]);
		Assert.equals(0, g.legal.length);
		Assert.equals("Checkmate by Black, 0-1", g.describe());
		Assert.raises(() -> g.play(Notation.read(new Position(), "e4")));
		g = game("Qg6", "7k/8/5K2/8/8/8/6Q1/8 w - - 0 1");
		Assert.same(Stalemate, g.ending);
		Assert.equals("1/2-1/2", g.result());
		Assert.equals(-1, g.winner());
	}

	function testDrawsThemselves() {
		// The third time the same position stands on the board, counting the first.
		var g = game("Nf3 Nf6 Ng1 Ng8 Nf3 Nf6 Ng1");
		Assert.isFalse(g.over);
		Assert.same(Repetition, game("Nf3 Nf6 Ng1 Ng8 Nf3 Nf6 Ng1 Ng8").ending);
		// It isn't the same when a right to castle has gone meanwhile.
		g = game("Rg1 Rg8 Rh1 Rh8 Rg1 Rg8 Rh1 Rh8", "4k2r/7p/8/8/8/8/7P/4K2R w Kk - 0 1");
		Assert.isFalse(g.over);
		Assert.same(Repetition, game("Rg1 Rg8 Rh1 Rh8 Rg1 Rg8 Rh1 Rh8 Rg1 Rg8", "4k2r/7p/8/8/8/8/7P/4K2R w Kk - 0 1").ending);

		// Fifty moves each, unless the last one gives mate.
		Assert.isFalse(game("Ra2", "4k3/8/8/8/8/8/8/R3K3 w - - 98 80").over);
		Assert.same(FiftyMoves, game("Ra2 Kd8", "4k3/8/8/8/8/8/8/R3K3 w - - 98 80").ending);
		Assert.same(Checkmate(0), game("Ra8#", "6k1/5ppp/8/8/8/8/8/R3K3 w - - 99 80").ending);
		Assert.isFalse(game("h3", "4k3/8/8/8/8/8/7P/R3K3 w - - 99 80").over);

		// Too little left on the board.
		for (fen in ["4k3/8/8/8/8/8/8/4K3", "4k3/8/8/8/8/8/8/4KB2", "4kn2/8/8/8/8/8/8/4K3", "4kb2/8/8/8/8/8/8/2B1K3"]) Assert.same(DeadPosition, new ChessGame('$fen w - - 0 1').ending, fen);
		for (fen in ["4k3/8/8/8/8/8/4P3/4K3", "4k3/8/8/8/8/8/8/2N1KN2", "4kb2/8/8/8/8/8/8/4KB2", "4kn2/8/8/8/8/8/8/4KN2", "4k3/8/8/8/8/8/8/4K2R"])
			Assert.isFalse(new ChessGame('$fen w - - 0 1').over, fen);
	}

	function testResignsAndAgrees() {
		var g = game("e4 e5");
		g.resign(0);
		Assert.equals("0-1", g.result());
		Assert.equals("White resigns", g.reason());
		// The first result stands.
		g.agreeDraw();
		Assert.equals("0-1", g.result());
		g = game("e4");
		g.agreeDraw();
		Assert.equals("Draw agreed, 1/2-1/2", g.describe());
	}

	// --- Writing it down ---

	function testReadsAndWritesNotation() {
		// Two knights by file, two rooks by rank, three queens by both.
		Assert.equals("Nbd2", game("Nbd2", "4k3/8/8/8/8/5N2/8/1N2K3 w - - 0 1").written[0]);
		Assert.equals("R1a3", game("R1a3", "4k3/8/8/R7/8/8/8/R3K3 w - - 0 1").written[0]);
		Assert.equals("Qh4e1", game("Qh4e1", "1k6/8/8/8/4Q2Q/8/8/K6Q w - - 0 1").written[0]);
		// A pinned one doesn't count.
		Assert.equals("Nd4", game("Nd4", "4k3/8/8/1b6/8/3N1N2/8/5K2 w - - 0 1").written[0]);
		Assert.equals("exd6", game("e4 a6 e5 d5 exd6").written[4]);
		Assert.equals("O-O-O+", game("O-O-O+", "3k4/8/8/8/8/8/8/R3K3 w Q - 0 1").written[0]);
		// Every move of a busy position can be read back.
		var p = new Position(KIWIPETE);
		for (m in p.legalMoves()) Assert.equals((m : Int), (Notation.read(p, Notation.write(p, m)) : Int));
		Assert.equals(KIWIPETE, p.fen());
		for (bad in ["", "e9", "Ke3", "Nd2", "exd5 e.p.", "0-0"]) Assert.isFalse(allows(p, bad), bad);
	}

	function testReadsPositions() {
		for (fen in [Position.START, KIWIPETE, "rnbqkbnr/ppp1pppp/8/8/3pP3/8/PPPP1PPP/RNBQKBNR b KQkq e3 0 3", "8/8/8/8/8/8/k7/2K4R b - - 13 57"])
			Assert.equals(fen, new Position(fen).fen());
		// A square nobody can take on isn't noted, so the same position is always written the same way.
		Assert.equals("rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1", game("e4").position.fen());
		for (bad in ["", "8/8/8/8/8/8/8/8 w - - 0 1", "4k3/8/8/8/8/8/8/4K2X w - - 0 1", "4k3/8/8/8/8/8/8/P3K3 w - - 0 1", "4k3/4R3/8/8/8/8/8/4K3 w - - 0 1"])
			Assert.raises(() -> new Position(bad));
	}

	function testTheGameOnTheBoard() {
		var g = ChessGame.unfinished();
		Assert.equals("r1bqk2r/pppp1ppp/2n2n2/2b1p3/2B1P3/2PP1N2/PP3PPP/RNBQK2R b KQkq - 0 5", g.position.fen());
		Assert.equals("5...", g.count());
		Assert.equals(g.position.fen(), g.replay().fen());
	}

	/** What the table sees is what the log gets, under the players' names. **/
	function testLogsTheMoves() {
		var lines = [];
		PlayLog.sink = (table, text) -> lines.push('$table: $text');
		PlayLog.sitAt("Garden chess", ["You", "Chess player"]);
		var g = ChessGame.unfinished();
		g.names = ["Chess player", "You"];
		for (text in ["d6", "O-O"]) g.play(Notation.read(g.position, text));
		g.resign(1);
		PlayLog.sink = null;
		Assert.same(["Garden chess: You: plays 5...d6", "Garden chess: Chess player: plays 6.O-O", "Garden chess: You: resigns", "Garden chess: Black resigns, 1-0"],
			[for (l in lines) if (l.indexOf("plays") > 0 || l.indexOf("resigns") > 0) l]);
	}

	// --- The opponent ---

	static function best(fen:String, depth:Int, limit = 1 << 28):String {
		var p = new Position(fen), s = new ChessSearch(p, depth, limit);
		s.think(1 << 28);
		return Notation.write(p, s.ranked[0].move);
	}

	function testFindsMates() {
		Assert.equals("Ra8#", best("6k1/5ppp/8/8/8/8/8/R3K3 w - - 0 1", 2));
		Assert.equals("Qxf7#", best("r1bqkb1r/pppp1ppp/2n2n2/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR w KQkq - 0 1", 2));
		// In two: only one first move works.
		Assert.equals("Qxh7+", best("r1bq2rk/pp3pbp/2p1p1pQ/7P/3P4/2PB1N2/PP3PPR/2KR4 w - - 0 1", 3));
		Assert.equals("Kb6", best("k7/8/2K5/8/8/8/8/7R w - - 0 1", 4));
	}

	function testTakesWhatHangs() {
		Assert.equals("exd5", best("rnb1kbnr/ppp1pppp/8/3q4/4P3/8/PPPP1PPP/RNBQKBNR w KQkq - 0 1", 1));
		// But not a pawn that's guarded, with the queen.
		Assert.notEquals("Qxe5", best("rnbqkbnr/pp3ppp/3p4/2p1p2Q/4P3/8/PPPP1PPP/RNB1KBNR w KQkq - 0 1", 1));
		// And it gets away with what's attacked: the fork wins a rook for nothing.
		Assert.equals("Nc7+", best("r3k3/pp3ppp/8/3N4/8/8/PP3PPP/4K3 w q - 0 1", 2));
	}

	/** A queen up, it wins instead of leaving the king without a move. **/
	function testWinsWithoutStalemate() {
		var p = new Position("7k/8/5K2/8/8/8/6Q1/8 w - - 0 1"), text = best(p.fen(), 3);
		p.make(Notation.read(p, text));
		Assert.isTrue(p.hasLegalMove() || p.inCheck(), '$text is stalemate');
		#if js
		// Queen and rook each mate a bare king by themselves.
		for (fen in ["8/8/8/2k5/8/8/8/3QK3 w - - 0 1", "8/8/8/2k5/8/8/8/3RK3 w - - 0 1"]) {
			var g = game("", fen), one = new ChessPlayer(ChessPlayer.STRENGTHS[2], rng());
			while (!g.over) {
				one.begin(g);
				g.play(one.think(1 << 28));
			}
			Assert.same(Checkmate(0), g.ending, fen);
		}
		#end
	}

	/** However it's sliced, it thinks the same. **/
	function testSlicesChangeNothing() {
		for (fen in [KIWIPETE, "r1bqk2r/pppp1ppp/2n2n2/2b1p3/2B1P3/2PP1N2/PP3PPP/RNBQK2R b KQkq - 0 5", "8/2p5/3p4/KP5r/1R3p1k/8/4P1P1/8 w - - 0 1"]) {
			var limit = #if js 60000 #else 1500 #end, whole = new ChessSearch(new Position(fen), 9, limit, 50);
			whole.think(1 << 28);
			for (slice in [1, 200]) {
				var s = new ChessSearch(new Position(fen), 9, limit, 50), times = 1;
				while (!s.think(slice)) times++;
				Assert.equals(whole.nodes, s.nodes);
				Assert.isTrue(times > 5, 'it thought in $times slices of $slice');
				Assert.same([for (r in whole.ranked) '${(r.move : Int)} ${r.score}'], [for (r in s.ranked) '${(r.move : Int)} ${r.score}']);
				Assert.equals(fen, s.position.fen());
			}
		}
	}

	function testOnlyPlaysLegalMoves() {
		// Both sides at Friendly strength, from the first move to the end or for a good while. A game throws at an illegal move.
		var g = game(""), a = new ChessPlayer(ChessPlayer.STRENGTHS[0], rng(1)), b = new ChessPlayer(ChessPlayer.STRENGTHS[0], rng(2));
		PlayLog.quietly(() -> while (!g.over && g.moves.length < #if js 300 #else 60 #end) {
			var p = g.side == 0 ? a : b;
			p.begin(g);
			var m = Move.NONE;
			while (m == Move.NONE) m = p.think(500);
			g.play(m);
		});
		Assert.isTrue(g.moves.length > 20);
	}

	/** The same stream gives the same game, another one another. **/
	function testChanceComesFromTheStream() {
		function moves(seed:Int):String {
			var g = game("e4 e5 Nf3 Nc6 Bc4 h6 d3 a6"), one = new ChessPlayer(ChessPlayer.STRENGTHS[0], rng(seed));
			for (_ in 0...6) {
				one.begin(g);
				PlayLog.quietly(() -> g.play(one.think(1 << 28)));
			}
			return g.written.join(" ");
		}
		Assert.equals(moves(3), moves(3));
		Assert.isTrue(moves(3) != moves(4) || moves(3) != moves(5));
		// The strongest never slips.
		Assert.equals(0., ChessPlayer.STRENGTHS[2].slips);
		for (i in 1...3) Assert.isTrue(ChessPlayer.STRENGTHS[i].depth > ChessPlayer.STRENGTHS[i - 1].depth && ChessPlayer.STRENGTHS[i].slips < ChessPlayer.STRENGTHS[i - 1].slips);
	}

	function testKnowsSomeOpenings() {
		// Reading them all in checks every line; a wrong one throws.
		var p = new Position(), first = new Map<Int, Bool>(), chance = rng();
		for (_ in 0...60) first.set(Openings.pick(p, chance), true);
		Assert.isTrue(Lambda.count(first) >= 3);
		// The game on the garden board can go on in more than one way.
		var here = ChessGame.unfinished().position;
		Assert.isTrue(here.isLegal(Openings.pick(here, chance)));
		Assert.equals((Move.NONE : Int), (Openings.pick(new Position(KIWIPETE), chance) : Int));
	}

	function testConsidersADraw() {
		function answer(fen:String):Bool {
			var one = new ChessPlayer(ChessPlayer.STRENGTHS[1], rng()), out = null;
			one.consider(game("", fen));
			while (out == null) out = one.answer(500);
			return out;
		}
		// The side to move has offered. A rook down it takes the draw, a rook up it doesn't.
		Assert.isTrue(answer("4k3/pp4pp/8/8/8/8/PP4PP/R3K3 w - - 0 20"));
		Assert.isFalse(answer("r3k3/pp4pp/8/8/8/8/PP4PP/4K3 w - - 0 20"));
		// An even game is played on, until there's little left in it.
		Assert.isFalse(answer(Position.START));
		Assert.isFalse(ChessPlayer.takesDraw(0, new Position("4k3/pp4pp/8/8/8/8/PP4PP/4K3 w - - 0 20")));
		Assert.isTrue(ChessPlayer.takesDraw(0, new Position("4k3/pp4pp/8/8/8/8/PP4PP/4K3 w - - 0 40")));
	}

	// --- The garden board ---

	/** A hall of 22 by 16 m with a board in its middle. **/
	static function garden(?rows:Array<String>):{map:GridMap, board:GardenChess} {
		var sector = {name: "Garden", floorZ: 0., ceilZ: 9., floorTex: "", ceilTex: "", wallTex: "", upperTex: "", shade: 0.};
		if (rows == null) rows = [for (y in 0...16) y == 0 || y == 15 ? StringTools.rpad("", "#", 22) : "#" + StringTools.rpad("", "a", 20) + "#"];
		var map = new GridMap(rows, ["a" => sector]);
		return {map: map, board: new GardenChess(map, 11, 8)};
	}

	static function wait(b:GardenChess):Void for (_ in 0...600) b.update(1 / 60);

	/** Every man stands where the game says, in what he is, and can be bumped into there and nowhere else. **/
	static function checkBoard(map:GridMap, b:GardenChess):Void {
		var p = b.game.position, on = 0;
		for (m in b.men) {
			if (m.square >= 0) {
				on++;
				var at = b.placeOf(m.square);
				Assert.equals(p.board[m.square], m.type | m.side << 3);
				Assert.equals(m.type, m.shape);
				Assert.floatEquals(at.x, m.x);
				Assert.floatEquals(at.y, m.y);
				Assert.floatEquals(b.floor, m.z);
				Assert.isTrue(map.blocked(m.x, m.y, .1, b.floor));
			}
			Assert.floatEquals((m.prop.x0 + m.prop.x1) / 2, m.x);
			Assert.floatEquals((m.prop.y0 + m.prop.y1) / 2, m.y);
		}
		for (r in 0...8) for (f in 0...8) {
			var s = Position.square(f, r), at = b.placeOf(s);
			if (p.board[s] != 0) on-- else Assert.isFalse(map.blocked(at.x, at.y, .1, b.floor), 'something invisible stands on ${Position.name(s)}');
			Assert.equals(s, b.squareAt(at.x, at.y));
		}
		Assert.equals(0, on);
		// Nobody shares a place.
		for (i in 0...b.men.length) for (j in 0...i) if (Math.abs(b.men[i].x - b.men[j].x) < .3 && Math.abs(b.men[i].y - b.men[j].y) < .3)
			Assert.isTrue(b.men[i].z < b.floor || b.men[j].z < b.floor, "two men in one place");
	}

	static function plays(b:GardenChess, moves:String):Void
		PlayLog.quietly(() -> for (text in moves.split(" ")) {
			b.play(Notation.read(b.game.position, text));
			wait(b);
		});

	function testTheMenFollowTheGame() {
		var g = garden(), b = g.board;
		Assert.equals(32, b.men.length);
		checkBoard(g.map, b);
		// Black takes a pawn and White castles.
		plays(b, "Nxe4 dxe4 d6 O-O Bxf2+ Rxf2");
		checkBoard(g.map, b);
		Assert.equals("f2", Position.name(Lambda.find(b.men, m -> m.type == Position.ROOK && m.side == 0 && m.square != Position.named("a1")).square));
		// White's catch stands in the east, at the right hand, and Black's in the west, each from the player's own end.
		for (m in b.men) if (m.square < 0) {
			Assert.floatEquals(m.side == 1 ? 11 + 3.9 : 11 - 3.9, m.x);
			Assert.isTrue(m.side == 1 ? m.y < 7 : m.y > 9);
			Assert.isTrue(g.map.blocked(m.x, m.y, .1, 0));
		}
		// In passing, and a pawn that becomes a knight.
		b.begin("4k3/P7/8/8/3p4/8/4P3/4K3 w - - 0 1");
		wait(b);
		checkBoard(g.map, b);
		plays(b, "e4 dxe3 a8=N");
		checkBoard(g.map, b);
		Assert.equals(Position.KNIGHT, b.manOn(Position.named("a8")).shape);
		Assert.equals(28, Lambda.count(b.men, m -> m.square < 0));
	}

	function testANewGameFromAnywhere() {
		var g = garden(), b = g.board;
		// In the middle of a move, with somebody walking off, and twice in a row.
		PlayLog.quietly(() -> b.play(Notation.read(b.game.position, "Bxf2+")));
		for (_ in 0...20) b.update(1 / 60);
		b.begin();
		for (_ in 0...9) b.update(1 / 60);
		Assert.isFalse(b.settled());
		b.begin();
		wait(b);
		Assert.isTrue(b.settled());
		checkBoard(g.map, b);
		Assert.isTrue(Lambda.foreach(b.men, m -> m.square >= 0));
		Assert.equals(Position.START, b.game.position.fen());
	}

	function testEveryoneFindsAPlaceBesideTheBoard() {
		// All thirty taken, in the open and with a wall close to the west side: there a third row or no place at all has to do.
		var near = [for (y in 0...16) y == 0 || y == 15 ? StringTools.rpad("", "#", 22) : "#######" + StringTools.rpad("", "a", 14) + "#"];
		for (g in [garden(), garden(near)]) {
			g.board.begin("4k3/8/8/8/8/8/8/4K2R w - - 0 1");
			wait(g.board);
			checkBoard(g.map, g.board);
			for (m in g.board.men) if (m.spot >= 0) Assert.isTrue(g.map.openAt(m.x, m.y, .1));
		}
	}

	function testPointsAtWhatIsSeen() {
		var b = garden().board;
		for (side in [0, 1]) {
			var eye = b.viewpoint(side);
			Assert.isTrue(side == 0 ? eye.y < 8 : eye.y > 8);
			for (s in 0...128) if (s & 0x88 == 0) {
				var at = b.placeOf(s);
				Assert.equals(s, b.squareSeen(eye.x, eye.y, eye.z, at.x - eye.x, at.y - eye.y, -eye.z), Position.name(s));
			}
		}
		// A king's head counts as his square, though the floor behind it is another one.
		var eye = b.viewpoint(0), king = b.placeOf(Position.named("e1"));
		Assert.equals(Position.named("e1"), b.squareSeen(eye.x, eye.y, eye.z, king.x - eye.x, king.y - eye.y, .85 - eye.z));
		Assert.equals(-1, b.squareSeen(eye.x, eye.y, eye.z, 0, 0, 1));
		Assert.equals(-1, b.squareSeen(eye.x, eye.y, eye.z, 6, 0, -.5));
	}

	function testStepsUpFromAnySide() {
		var g = garden(), b = g.board;
		for (i in 0...4) {
			var a = i * Math.PI / 2, x = 11 + 4.4 * Math.cos(a), y = 8 + 4.4 * Math.sin(a);
			Assert.isTrue(b.near(x, y, a + Math.PI));
			Assert.isFalse(b.near(x, y, a));
			Assert.isFalse(b.near(11 + 6 * Math.cos(a), 8 + 6 * Math.sin(a), a + Math.PI));
		}
		Assert.isTrue(b.near(12.5, 9, -2.5), "standing among the men");
		// Whoever plays stands clear of every place a man could take.
		for (from in [{x: 11., y: 8.}, {x: 12.5, y: 6.6}, {x: 14.9, y: 9.}, {x: 7.4, y: 8.4}]) {
			var to = b.stepBack(from.x, from.y, 0);
			Assert.isFalse(b.inTheWay(to.x, to.y));
			Assert.isFalse(g.map.blocked(to.x, to.y, GridMap.WALKER, 0));
			Assert.isTrue(Math.abs(to.x - from.x) < 5 && Math.abs(to.y - from.y) < 5);
		}
		Assert.same({x: 11., y: 3.}, b.stepBack(11, 3, 0));
	}
}
