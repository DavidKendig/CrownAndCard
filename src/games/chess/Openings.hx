// SPDX-License-Identifier: AGPL-3.0-or-later
package games.chess;

/** The first moves everyone knows, so that games don't all begin alike. **/
class Openings {
	static final LINES = [
		// Open games
		"e4 e5 Nf3 Nc6 Bb5 a6 Ba4 Nf6 O-O Be7 Re1 b5 Bb3 d6 c3 O-O",
		"e4 e5 Nf3 Nc6 Bb5 Nf6 O-O Nxe4 d4 Nd6 Bxc6 dxc6 dxe5 Nf5",
		"e4 e5 Nf3 Nc6 Bc4 Bc5 c3 Nf6 d3 d6 O-O O-O Re1 a6",
		"e4 e5 Nf3 Nc6 Bc4 Bc5 c3 Nf6 d3 a6 O-O d6 Re1 Ba7",
		"e4 e5 Nf3 Nc6 Bc4 Bc5 c3 Nf6 d3 O-O O-O d5 exd5 Nxd5",
		"e4 e5 Nf3 Nc6 Bc4 Nf6 d3 Be7 O-O O-O Re1 d6",
		"e4 e5 Nf3 Nc6 d4 exd4 Nxd4 Nf6 Nxc6 bxc6 e5 Qe7 Qe2 Nd5",
		"e4 e5 Nf3 Nf6 Nxe5 d6 Nf3 Nxe4 d4 d5 Bd3",
		// Half-open games
		"e4 c5 Nf3 d6 d4 cxd4 Nxd4 Nf6 Nc3 a6 Be2 e5 Nb3 Be7",
		"e4 c5 Nf3 Nc6 d4 cxd4 Nxd4 Nf6 Nc3 d6 Be2 e5",
		"e4 c5 Nf3 e6 d4 cxd4 Nxd4 Nc6 Nc3 Qc7 Be2 a6",
		"e4 c5 c3 Nf6 e5 Nd5 d4 cxd4 Nf3 Nc6",
		"e4 e6 d4 d5 Nc3 Nf6 Bg5 Be7 e5 Nfd7 Bxe7 Qxe7",
		"e4 e6 d4 d5 exd5 exd5 Nf3 Nf6 Bd3 Bd6 O-O O-O",
		"e4 c6 d4 d5 Nc3 dxe4 Nxe4 Bf5 Ng3 Bg6 h4 h6 Nf3 Nd7",
		"e4 c6 d4 d5 e5 Bf5 Nf3 e6 Be2 c5",
		"e4 d5 exd5 Qxd5 Nc3 Qa5 d4 Nf6 Nf3 c6",
		"e4 d6 d4 Nf6 Nc3 g6 Nf3 Bg7 Be2 O-O O-O",
		// Queen's pawn and the flanks
		"d4 d5 c4 e6 Nc3 Nf6 Bg5 Be7 e3 O-O Nf3 h6 Bh4",
		"d4 d5 c4 c6 Nf3 Nf6 Nc3 dxc4 a4 Bf5 e3 e6 Bxc4",
		"d4 d5 c4 dxc4 Nf3 Nf6 e3 e6 Bxc4 c5 O-O a6",
		"d4 d5 Nf3 Nf6 Bf4 e6 e3 Bd6 Bg3 O-O",
		"d4 Nf6 c4 g6 Nc3 Bg7 e4 d6 Nf3 O-O Be2 e5 O-O",
		"d4 Nf6 c4 e6 Nc3 Bb4 e3 O-O Bd3 d5 Nf3 c5 O-O",
		"d4 Nf6 c4 e6 Nf3 b6 g3 Bb7 Bg2 Be7 O-O O-O",
		"d4 f5 g3 Nf6 Bg2 e6 Nf3 Be7 O-O O-O",
		"c4 e5 Nc3 Nf6 Nf3 Nc6 g3 d5 cxd5 Nxd5 Bg2 Nb6",
		"Nf3 d5 g3 Nf6 Bg2 e6 O-O Be7 d3 O-O",
	];

	/** The known answers to each position, once for every line they're in. **/
	static var known:Null<Map<String, Array<Move>>> = null;

	/** A known move here, the popular ones more often, or NONE. **/
	public static function pick(p:Position, rng:rng.IRng):Move {
		if (known == null) {
			known = new Map();
			for (line in LINES) {
				var at = new Position();
				for (text in line.split(" ")) {
					var m = Notation.read(at, text), here = at.sameness();
					if (m == Move.NONE) throw 'The opening "$line" goes wrong at $text';
					if (!known.exists(here)) known.set(here, []);
					known.get(here).push(m);
					at.make(m);
				}
			}
		}
		var answers = known.get(p.sameness());
		return answers == null ? Move.NONE : answers[rng.below(answers.length)];
	}
}
