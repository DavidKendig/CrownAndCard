// SPDX-License-Identifier: AGPL-3.0-or-later
package games.chess;

import games.chess.Position.*;
import haxe.ds.Vector;

/**
	What a position is worth, in hundredths of a pawn, from what can be seen
	on the board: material and where it stands (counted up as moves are made,
	Position.middle and ending), pawn structure, how freely the pieces move,
	and how safe the kings are. The weights slide from the middle game's to
	the endgame's as the pieces come off.
**/
class Evaluation {
	/** A man's worth by type, for exchanges. The king's is never counted. **/
	public static final VALUE = [0, 100, 320, 335, 500, 950, 0];

	/** Weight of each type in `Position.phase`; both sides together start with ALL. **/
	public static final PHASE = [0, 0, 1, 1, 2, 4, 0];

	static inline var ALL = 24;

	/** Worth of a man on a square, by `man << 7 | square`: White's above zero and Black's below. **/
	public static final MIDDLE = table(false);

	public static final ENDING = table(true);

	static function table(late:Bool):Vector<Int> {
		var out = new Vector<Int>(16 * 128);
		for (i in 0...out.length) out[i] = 0;
		for (type in PAWN...KING + 1) for (r in 0...8) for (f in 0...8) {
			var worth = (type == PAWN && late ? 125 : VALUE[type]) + stand(type, f, r, late);
			out[type << 7 | square(f, r)] = worth;
			out[(type | BLACK) << 7 | square(f, 7 - r)] = -worth;
		}
		return out;
	}

	/** What standing on a square adds for a white man. **/
	static function stand(type:Int, f:Int, r:Int, late:Bool):Int {
		var inFile = f < 4 ? f : 7 - f, inRank = r < 4 ? r : 7 - r, middle = inFile + inRank; // 0 in the corners, 6 in the middle
		return switch type {
			case PAWN if (late): [0, 0, 5, 15, 30, 55, 90, 0][r];
			case PAWN:
				[0, 0, 3, 8, 16, 30, 60, 0][r] + switch [inFile, r] {
					case [3, 1]: -16; // the center pawns want to go
					case [3, 3]: 20;
					case [3, 2], [2, 3]: 8;
					case [0 | 1, 3]: -6;
					default: 0;
				}
			case KNIGHT: late ? 10 * middle - 36 : 11 * middle - 38 + (r == 0 ? -10 : r == 4 || r == 5 ? 8 : 0);
			case BISHOP: late ? 3 * middle - 10 : 5 * middle - 14 + (r == 0 ? -10 : r == 1 && inFile == 1 ? 12 : 0);
			case ROOK: (r == 6 ? late ? 10 : 16 : 0) + (late ? 0 : inFile == 3 ? 6 : inFile == 2 ? 3 : 0);
			case QUEEN: late ? 5 * middle - 14 : middle - 3;
			case _ if (late): 11 * middle - 34;
			default: r == 0 ? [18, 28, 8, 0, 0, 4, 30, 20][f] : r == 1 ? -14 : -30 - 12 * r;
		}
	}

	// Attacks near a king weigh more the more pieces join in.
	static final SIEGE = [0, 0, 50, 75, 88, 94, 97, 99];

	/** Ranks passed pawns are worth more on, counted from their own side. **/
	static final PASSED = [0, 5, 10, 18, 38, 65, 105, 0];

	/** The least and most advanced pawn of each side on each file, with an empty file at each edge of the board. **/
	final rear = new Vector<Int>(20);

	final front = new Vector<Int>(20);
	final pawns = new Vector<Int>(20);

	public function new() {}

	/** What the position is worth to the side to move. **/
	public function of(p:Position):Int {
		for (i in 0...20) {
			rear[i] = 8;
			front[i] = -1;
			pawns[i] = 0;
		}
		// Ranks here count from each side's own edge.
		for (n in 0...32) {
			var at = p.men[n];
			if (at < 0 || typeOf(p.board[at]) != PAWN) continue;
			var of = n >> 4, i = of * 10 + file(at) + 1, r = of == 0 ? rank(at) : 7 - rank(at);
			pawns[i]++;
			if (r < rear[i]) rear[i] = r;
			if (r > front[i]) front[i] = r;
		}
		var middle = p.middle, ending = p.ending;
		for (of in 0...2) {
			var mg = 0, eg = 0, sign = of == 0 ? 1 : -1, own = of * 10, other = 10 - own, bishops = 0, besiegers = 0, siege = 0;
			var king = p.king(1 - of), kingFile = file(king), kingRank = rank(king);
			for (n in (of << 4)...(of << 4) + 16) {
				var at = p.men[n];
				if (at < 0) continue;
				var man = p.board[at], type = typeOf(man), f = file(at), r = of == 0 ? rank(at) : 7 - rank(at), i = own + f + 1;
				switch type {
					case PAWN:
						if (pawns[i] > 1 && r < front[i]) {
							mg -= 10;
							eg -= 18;
						}
						if (pawns[i - 1] == 0 && pawns[i + 1] == 0) {
							mg -= 11;
							eg -= 12;
						}
						// Passed: no enemy pawn ahead on its own file or beside it. The other side's ranks run the other way.
						var j = other + f + 1;
						if (r == front[i] && 7 - rear[j] <= r && 7 - rear[j - 1] <= r && 7 - rear[j + 1] <= r) {
							var worth = PASSED[r], ahead = at + (of == 0 ? 16 : -16);
							mg += worth >> 1;
							// Worth less with a man standing in its way, and more with the enemy king far off.
							eg += (p.board[ahead] == 0 ? worth : worth >> 1) + (r > 2 ? 3 * (apart(ahead, king) - apart(ahead, p.king(of))) : 0);
						}
					case KING:
						// The pawns in front of a king that has gone to one side.
						if (r <= 1 && (f <= 2 || f >= 5)) for (g in f - 1...f + 2) if (g >= 0 && g < 8) {
							var near = rear[own + g + 1];
							mg -= near == 8 ? 22 : near <= r ? 14 : near == r + 1 ? 0 : near == r + 2 ? 8 : 16;
						}
					case _:
						var reach = 0, near = 0;
						if (type == KNIGHT) {
							for (step in KNIGHT_STEPS) {
								var to = at + step;
								if (to & 0x88 != 0) continue;
								var there = p.board[to];
								if (there == 0 || sideOf(there) != of) reach++;
								if (beside(to, kingFile, kingRank)) near++;
							}
							mg += 4 * (reach - 4);
							eg += 4 * (reach - 4);
						} else {
							for (d in (type == BISHOP ? 4 : 0)...(type == ROOK ? 4 : 8)) {
								var step = RAYS[d], to = at + step;
								while (to & 0x88 == 0) {
									var there = p.board[to];
									if (beside(to, kingFile, kingRank)) near++;
									if (there == 0 || sideOf(there) != of) reach++;
									if (there != 0) break;
									to += step;
								}
							}
							switch type {
								case BISHOP:
									bishops++;
									mg += 4 * (reach - 6);
									eg += 5 * (reach - 6);
								case ROOK:
									mg += 2 * (reach - 7);
									eg += 4 * (reach - 7);
									if (pawns[i] == 0) {
										mg += pawns[other + f + 1] == 0 ? 22 : 11;
										eg += 6;
									}
								default:
									mg += reach - 13;
									eg += 2 * (reach - 13);
							}
						}
						if (near > 0) {
							besiegers++;
							siege += near * (type == QUEEN ? 14 : type == ROOK ? 10 : 6);
						}
				}
			}
			if (bishops > 1) {
				mg += 28;
				eg += 45;
			}
			mg += Std.int(siege * SIEGE[besiegers > 7 ? 7 : besiegers] / 100);
			middle += sign * mg;
			ending += sign * eg;
		}
		var phase = p.phase > ALL ? ALL : p.phase, score = Std.int((middle * phase + ending * (ALL - phase)) / ALL);
		score = finish(p, score);
		return (p.side == 0 ? score : -score) + 8; // having the move is worth a little
	}

	/** Endgames the counting gets wrong: ones with too little left to win, and ones where a bare king has to be driven to the edge. **/
	function finish(p:Position, score:Int):Int {
		var strong = score > 0 ? 0 : 1, weak = 1 - strong;
		for (f in 1...9) if (pawns[strong * 10 + f] > 0) return score;
		var own = pieces(p, strong), theirs = pieces(p, weak);
		// Without pawns it takes a rook's worth more than the other side has to win.
		if (own - theirs < 400) return score >> 3;
		for (f in 1...9) if (pawns[weak * 10 + f] > 0) return score;
		if (theirs > 0) return score;
		var king = p.king(weak), f = file(king), r = rank(king);
		var edge = 6 - (f < 4 ? f : 7 - f) - (r < 4 ? r : 7 - r), drive = 12 * edge + 6 * (14 - apart(p.king(strong), king));
		return score + (strong == 0 ? drive : -drive);
	}

	static function pieces(p:Position, side:Int):Int {
		var sum = 0;
		for (n in (side << 4) + 1...(side << 4) + 16) if (p.men[n] >= 0) sum += VALUE[typeOf(p.board[p.men[n]])];
		return sum;
	}

	static inline function beside(at:Int, kingFile:Int, kingRank:Int):Bool {
		var df = file(at) - kingFile, dr = rank(at) - kingRank;
		return df >= -1 && df <= 1 && dr >= -1 && dr <= 1;
	}

	/** Files and ranks between two squares, added up. **/
	static inline function apart(a:Int, b:Int):Int {
		var df = file(a) - file(b), dr = rank(a) - rank(b);
		return (df < 0 ? -df : df) + (dr < 0 ? -dr : dr);
	}
}
