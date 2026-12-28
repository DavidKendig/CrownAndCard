// SPDX-License-Identifier: AGPL-3.0-or-later
package games.chess;

import haxe.ds.Vector;

/**
	A chess position with the full rules of movement (FIDE Laws, articles 3
	and 5): it lists the moves, makes them and takes them back.

	The board is 16 squares wide and only its left half is used ("0x88"):
	`rank * 16 + file`. A step off the edge then always sets a bit of 0x88, so
	one test catches it. A piece is its type (PAWN to KING), plus 8 for Black.

	Every man keeps its number for as long as the position lives, 0 to 15 for
	White and 16 to 31 for Black, with the kings at 0 and 16. A captured man's
	square is -1, and taking the move back stands him where he was.
**/
class Position {
	public static inline var PAWN = 1;
	public static inline var KNIGHT = 2;
	public static inline var BISHOP = 3;
	public static inline var ROOK = 4;
	public static inline var QUEEN = 5;
	public static inline var KING = 6;

	/** Added to a black man's type. **/
	public static inline var BLACK = 8;

	// Castling rights, as bits.
	static inline var WHITE_SHORT = 1;
	static inline var WHITE_LONG = 2;
	static inline var BLACK_SHORT = 4;
	static inline var BLACK_LONG = 8;

	public static inline var START = "rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1";

	/** FEN's letters by type; capitals are White's. **/
	public static inline var LETTERS = ".pnbrqk";

	/** The most moves a position can have is 218. **/
	public static inline var MOST_MOVES = 256;

	public static final KNIGHT_STEPS = [33, 31, 18, 14, -14, -18, -31, -33];

	/** The rook's four ways, then the bishop's. The king and the queen have them all. **/
	public static final RAYS = [16, 1, -1, -16, 17, 15, -15, -17];

	/** The man on each square: 0 for none. **/
	public final board = new Vector<Int>(128);

	/** Where each man stands, or -1. **/
	public final men = new Vector<Int>(32);

	/** The number of the man on each square. **/
	final manAt = new Vector<Int>(128);

	/** 0 when White is to move, 1 when Black is. **/
	public var side(default, null) = 0;

	/** The square a pawn has just stepped over, when an enemy pawn stands ready to take it there. Otherwise -1. **/
	public var enPassant(default, null) = -1;

	/** Moves by either side since the last capture or pawn move. **/
	public var quiet(default, null) = 0;

	/** The move number, counted by White's moves. **/
	public var number(default, null) = 1;

	/** Moves made and not taken back. **/
	public var made(default, null) = 0;

	/** Two halves of a number that stands for the position (Zobrist). **/
	public var keyA(default, null) = 0;

	public var keyB(default, null) = 0;

	/** Material and squares, for the middle game and the endgame, White's less Black's (see Evaluation). **/
	public var middle(default, null) = 0;

	public var ending(default, null) = 0;

	/** What is left on the board besides pawns and kings: 24 at the start (see Evaluation). **/
	public var phase(default, null) = 0;

	var castling = 0;

	// What the moves made changed, to take them back.
	final pastCaptured:Array<Int> = [];
	final pastCastling:Array<Int> = [];
	final pastEnPassant:Array<Int> = [];
	final pastQuiet:Array<Int> = [];
	final pastKeyA:Array<Int> = [];
	final pastKeyB:Array<Int> = [];

	/** The rights that are left once something moves from or to a square. **/
	static final KEEPS:Vector<Int> = {
		var keeps = new Vector<Int>(128);
		for (s in 0...128) keeps[s] = 15;
		keeps[0x00] = 15 - WHITE_LONG;
		keeps[0x07] = 15 - WHITE_SHORT;
		keeps[0x04] = 15 - WHITE_SHORT - WHITE_LONG;
		keeps[0x70] = 15 - BLACK_LONG;
		keeps[0x77] = 15 - BLACK_SHORT;
		keeps[0x74] = 15 - BLACK_SHORT - BLACK_LONG;
		keeps;
	}

	// The numbers behind the keys: one for each man on each square, then the castling rights, en passant and the side to move.
	static inline var KEY_CASTLING = 16 * 128;
	static inline var KEY_EN_PASSANT = KEY_CASTLING + 16;
	static inline var KEY_SIDE = KEY_EN_PASSANT + 128;
	static final KEYS_A = keys(1);
	static final KEYS_B = keys(2);

	static function keys(seed:Int):Vector<Int> {
		// Fixed numbers, not chance: the same position always has the same key.
		var rng = new rng.Xoshiro128ss(seed, 0x2545F491, 0x6C8E9CF5, 0x14057B7E), out = new Vector<Int>(KEY_SIDE + 1);
		for (_ in 0...20) rng.nextU32();
		for (i in 0...out.length) out[i] = rng.nextU32();
		return out;
	}

	public function new(fen = START) read(fen);

	// --- Squares and men ---

	public static inline function square(file:Int, rank:Int):Int return rank << 4 | file;

	public static inline function file(square:Int):Int return square & 7;

	public static inline function rank(square:Int):Int return square >> 4;

	public static inline function typeOf(man:Int):Int return man & 7;

	/** 0 for a white man, 1 for a black one. **/
	public static inline function sideOf(man:Int):Int return man >> 3;

	/** "e4". **/
	public static function name(square:Int):String return "abcdefgh".charAt(file(square)) + (rank(square) + 1);

	/** The square with a name, or -1. **/
	public static function named(name:String):Int {
		var f = "abcdefgh".indexOf(name.charAt(0)), r = "12345678".indexOf(name.charAt(1));
		return name.length != 2 || f < 0 || r < 0 ? -1 : square(f, r);
	}

	public inline function king(side:Int):Int return men[side << 4];

	// --- FEN ---

	/** Reads a position in Forsyth-Edwards Notation. Throws when it isn't one, or when a king is missing or could be taken. **/
	public function read(fen:String):Void {
		var parts = ~/\s+/g.split(StringTools.trim(fen)), rows = parts[0].split("/");
		if (rows.length != 8) throw 'FEN needs eight ranks: $fen';
		for (s in 0...128) board[s] = manAt[s] = 0;
		for (i in 0...32) men[i] = -1;
		keyA = keyB = middle = ending = phase = made = 0;
		var next = [1, 17];
		for (row in 0...8) {
			var f = 0;
			for (i in 0...rows[row].length) {
				var ch = rows[row].charAt(i), empty = "12345678".indexOf(ch), type = LETTERS.indexOf(ch.toLowerCase());
				if (empty >= 0) {
					f += empty + 1;
					continue;
				}
				if (type < 1 || f > 7) throw 'FEN has a bad rank "${rows[row]}"';
				var of = ch == ch.toLowerCase() ? 1 : 0, man = of << 4;
				if (type != KING) man = next[of]++;
				else if (men[man] >= 0) throw "FEN has two kings of one color";
				if (man > of * 16 + 15) throw "FEN has more than sixteen men of one color";
				if (type == PAWN && (row == 0 || row == 7)) throw "FEN has a pawn on the first or last rank";
				put(type | of << 3, man, square(f++, 7 - row));
			}
			if (f != 8) throw 'FEN has a bad rank "${rows[row]}"';
		}
		if (men[0] < 0 || men[16] < 0) throw "FEN has no king for one color";
		side = parts[1] == "b" ? 1 : 0;
		if (side == 1) toggle(KEY_SIDE);
		castling = 0;
		var rights = parts.length > 2 ? parts[2] : "-";
		// A right without its king and rook at home means nothing.
		if (rights.indexOf("K") >= 0 && board[0x04] == KING && board[0x07] == ROOK) castling |= WHITE_SHORT;
		if (rights.indexOf("Q") >= 0 && board[0x04] == KING && board[0x00] == ROOK) castling |= WHITE_LONG;
		if (rights.indexOf("k") >= 0 && board[0x74] == BLACK + KING && board[0x77] == BLACK + ROOK) castling |= BLACK_SHORT;
		if (rights.indexOf("q") >= 0 && board[0x74] == BLACK + KING && board[0x70] == BLACK + ROOK) castling |= BLACK_LONG;
		toggle(KEY_CASTLING + castling);
		enPassant = -1;
		var stepped = parts.length > 3 ? named(parts[3]) : -1;
		if (stepped >= 0 && board[stepped] == 0 && rank(stepped) == (side == 0 ? 5 : 2)) markEnPassant(stepped, side);
		quiet = count(parts[4], 0);
		number = count(parts[5], 1);
		if (attacked(king(1 - side), side)) throw "FEN has the king of the side not to move in check";
	}

	static function count(s:Null<String>, least:Int):Int {
		var n = s == null ? null : Std.parseInt(s);
		return n == null || n < least ? least : n;
	}

	/** The position in Forsyth-Edwards Notation. The en passant square is only given when a pawn can really take there. **/
	public function fen():String {
		var stepped = canTakeEnPassant() ? name(enPassant) : "-";
		return '${placement()} ${side == 0 ? "w" : "b"} ${rights()} $stepped $quiet $number';
	}

	/** What counts for the same position coming up again (article 9.2): the men, the side to move, and the same moves allowed. **/
	public function sameness():String return '${placement()} $side ${rights()} ${canTakeEnPassant() ? enPassant : -1}';

	function placement():String {
		var rows = [];
		for (row in 0...8) {
			var out = "", empty = 0;
			for (f in 0...8) {
				var man = board[square(f, 7 - row)];
				if (man == 0) {
					empty++;
					continue;
				}
				if (empty > 0) out += empty;
				empty = 0;
				var ch = LETTERS.charAt(typeOf(man));
				out += sideOf(man) == 0 ? ch.toUpperCase() : ch;
			}
			rows.push(empty > 0 ? out + empty : out);
		}
		return rows.join("/");
	}

	function rights():String {
		var out = (castling & WHITE_SHORT != 0 ? "K" : "") + (castling & WHITE_LONG != 0 ? "Q" : "") + (castling & BLACK_SHORT != 0 ? "k" : "")
			+ (castling & BLACK_LONG != 0 ? "q" : "");
		return out == "" ? "-" : out;
	}

	/** Whether taking en passant is a legal move now. A pawn that shields its king can stand ready and still not be allowed to. **/
	function canTakeEnPassant():Bool
		return enPassant >= 0 && Lambda.exists(legalMoves(), m -> m.kind == Move.EN_PASSANT);

	// --- Changing the board ---

	inline function toggle(key:Int):Void {
		keyA ^= KEYS_A[key];
		keyB ^= KEYS_B[key];
	}

	/** Counts a man on a square in or out (`sign`), in the keys and the evaluation's running sums. **/
	inline function tally(man:Int, at:Int, sign:Int):Void {
		toggle(man << 7 | at);
		var i = man << 7 | at;
		middle += sign * Evaluation.MIDDLE[i];
		ending += sign * Evaluation.ENDING[i];
		phase += sign * Evaluation.PHASE[typeOf(man)];
	}

	inline function put(man:Int, number:Int, at:Int):Void {
		board[at] = man;
		manAt[at] = number;
		men[number] = at;
		tally(man, at, 1);
	}

	inline function lift(at:Int):Void {
		tally(board[at], at, -1);
		men[manAt[at]] = -1;
		board[at] = 0;
	}

	inline function shift(from:Int, to:Int):Void {
		var man = board[from], number = manAt[from];
		tally(man, from, -1);
		board[from] = 0;
		put(man, number, to);
	}

	/** Notes the square stepped over, if a pawn of `taker` stands beside it to take there. **/
	inline function markEnPassant(at:Int, taker:Int):Void {
		var pawn = PAWN | taker << 3, behind = taker == 0 ? -16 : 16;
		if ((at + behind - 1) & 0x88 == 0 && board[at + behind - 1] == pawn || (at + behind + 1) & 0x88 == 0 && board[at + behind + 1] == pawn) {
			enPassant = at;
			toggle(KEY_EN_PASSANT + at);
		}
	}

	/** Plays a move from `moves` or `legalMoves`. **/
	public function make(m:Move):Void {
		var from = m.from, to = m.to, man = board[from], taken = m.kind == Move.EN_PASSANT ? (from & 0x70) | (to & 7) : to, captured = board[taken];
		pastCaptured[made] = captured == 0 ? 0 : captured | manAt[taken] << 4 | taken << 9;
		pastCastling[made] = castling;
		pastEnPassant[made] = enPassant;
		pastQuiet[made] = quiet;
		pastKeyA[made] = keyA;
		pastKeyB[made] = keyB;
		made++;
		quiet++;
		if (captured != 0) {
			lift(taken);
			quiet = 0;
		}
		if (enPassant >= 0) {
			toggle(KEY_EN_PASSANT + enPassant);
			enPassant = -1;
		}
		shift(from, to);
		if (typeOf(man) == PAWN) {
			quiet = 0;
			if (m.promotion != 0) {
				var number = manAt[to];
				lift(to);
				put(m.promotion | side << 3, number, to);
			} else if (m.kind == Move.DOUBLE_STEP) markEnPassant((from + to) >> 1, 1 - side);
		} else if (m.kind == Move.CASTLE) {
			if (to > from) shift(to + 1, to - 1) else shift(to - 2, to + 1);
		}
		var left = castling & KEEPS[from] & KEEPS[to];
		if (left != castling) {
			toggle(KEY_CASTLING + castling);
			castling = left;
			toggle(KEY_CASTLING + castling);
		}
		toggle(KEY_SIDE);
		number += side;
		side ^= 1;
	}

	/** Takes back the last move made, which was `m`. **/
	public function unmake(m:Move):Void {
		made--;
		side ^= 1;
		number -= side;
		var from = m.from, to = m.to;
		if (m.promotion != 0) {
			var number = manAt[to];
			lift(to);
			put(PAWN | side << 3, number, to);
		}
		shift(to, from);
		if (m.kind == Move.CASTLE) {
			if (to > from) shift(to - 1, to + 1) else shift(to + 1, to - 2);
		}
		var captured = pastCaptured[made];
		if (captured != 0) put(captured & 15, (captured >> 4) & 31, captured >> 9);
		castling = pastCastling[made];
		enPassant = pastEnPassant[made];
		quiet = pastQuiet[made];
		keyA = pastKeyA[made];
		keyB = pastKeyB[made];
	}

	/** Passes the move to the other side, for the search. **/
	public function pass():Void {
		pastEnPassant[made] = enPassant;
		pastQuiet[made] = quiet;
		pastKeyA[made] = keyA;
		pastKeyB[made] = keyB;
		made++;
		// Nothing before a pass can come up again after it.
		quiet = 0;
		if (enPassant >= 0) toggle(KEY_EN_PASSANT + enPassant);
		enPassant = -1;
		toggle(KEY_SIDE);
		side ^= 1;
	}

	public function unpass():Void {
		made--;
		side ^= 1;
		enPassant = pastEnPassant[made];
		quiet = pastQuiet[made];
		keyA = pastKeyA[made];
		keyB = pastKeyB[made];
	}

	/** Whether this position has come up before since the last capture or pawn move. **/
	public function repeated():Bool {
		var i = made - 4, first = made - quiet;
		while (i >= first && i >= 0) {
			if (pastKeyA[i] == keyA && pastKeyB[i] == keyB) return true;
			i -= 2;
		}
		return false;
	}

	// --- Attacks ---

	/** Whether any man of `by` attacks a square. **/
	public function attacked(at:Int, by:Int):Bool {
		var color = by << 3, behind = by == 0 ? -16 : 16;
		if ((at + behind - 1) & 0x88 == 0 && board[at + behind - 1] == color + PAWN) return true;
		if ((at + behind + 1) & 0x88 == 0 && board[at + behind + 1] == color + PAWN) return true;
		for (step in KNIGHT_STEPS) if ((at + step) & 0x88 == 0 && board[at + step] == color + KNIGHT) return true;
		for (i in 0...8) {
			var step = RAYS[i], s = at + step, slider = i < 4 ? ROOK : BISHOP;
			if (s & 0x88 != 0) continue;
			if (board[s] == color + KING) return true;
			while (s & 0x88 == 0) {
				var man = board[s];
				if (man != 0) {
					if (man == color + slider || man == color + QUEEN) return true;
					break;
				}
				s += step;
			}
		}
		return false;
	}

	public inline function inCheck():Bool return attacked(king(side), 1 - side);

	/** Whether the side that has just moved left its own king to be taken, so the move wasn't allowed. **/
	public inline function leftInCheck():Bool return attacked(king(1 - side), side);

	// --- Moves ---

	/**
		Writes the moves of the side to move into `out` from `at` on, and returns where they end. They keep to how the men
		move; the ones that leave their own king in check aren't sorted out yet (`leftInCheck`). With `captures`, only
		captures and pawns becoming queens.
	**/
	public function moves(out:Vector<Int>, at:Int, captures = false):Int {
		var us = side << 3, first = side << 4;
		for (n in first...first + 16) {
			var from = men[n];
			if (from < 0) continue;
			switch typeOf(board[from]) {
				case PAWN:
					var ahead = side == 0 ? 16 : -16, last = rank(from) == (side == 0 ? 6 : 1), to = from + ahead;
					if (board[to] == 0) {
						if (last) at = promote(out, at, from, to, captures);
						else if (!captures) {
							out[at++] = Move.make(from, to);
							if (rank(from) == (side == 0 ? 1 : 6) && board[to + ahead] == 0) out[at++] = Move.make(from, to + ahead, 0, Move.DOUBLE_STEP);
						}
					}
					for (sideways in 0...2) {
						to = from + ahead + (sideways == 0 ? -1 : 1);
						if (to & 0x88 != 0) continue;
						if (board[to] != 0) {
							if (sideOf(board[to]) == side) continue;
							if (last) at = promote(out, at, from, to, captures) else out[at++] = Move.make(from, to);
						} else if (to == enPassant) out[at++] = Move.make(from, to, 0, Move.EN_PASSANT);
					}
				case KNIGHT:
					for (step in KNIGHT_STEPS) {
						var to = from + step;
						if (to & 0x88 != 0) continue;
						var there = board[to];
						if (there == 0 ? !captures : there & 8 != us) out[at++] = Move.make(from, to);
					}
				case KING:
					for (step in RAYS) {
						var to = from + step;
						if (to & 0x88 != 0) continue;
						var there = board[to];
						if (there == 0 ? !captures : there & 8 != us) out[at++] = Move.make(from, to);
					}
					if (!captures) at = castles(out, at, from);
				case type:
					for (i in (type == BISHOP ? 4 : 0)...(type == ROOK ? 4 : 8)) {
						var step = RAYS[i], to = from + step;
						while (to & 0x88 == 0) {
							var there = board[to];
							if (there != 0) {
								if (there & 8 != us) out[at++] = Move.make(from, to);
								break;
							}
							if (!captures) out[at++] = Move.make(from, to);
							to += step;
						}
					}
			}
		}
		return at;
	}

	static inline function promote(out:Vector<Int>, at:Int, from:Int, to:Int, queenOnly:Bool):Int {
		out[at++] = Move.make(from, to, QUEEN);
		if (!queenOnly) {
			out[at++] = Move.make(from, to, KNIGHT);
			out[at++] = Move.make(from, to, ROOK);
			out[at++] = Move.make(from, to, BISHOP);
		}
		return at;
	}

	/** Castling: neither has moved, nothing stands between them, and the king isn't in check, passes through none, and ends in none. **/
	function castles(out:Vector<Int>, at:Int, from:Int):Int {
		var short = castling & (side == 0 ? WHITE_SHORT : BLACK_SHORT) != 0, long = castling & (side == 0 ? WHITE_LONG : BLACK_LONG) != 0;
		if (!short && !long || attacked(from, 1 - side)) return at;
		if (short && board[from + 1] == 0 && board[from + 2] == 0 && !attacked(from + 1, 1 - side)) out[at++] = Move.make(from, from + 2, 0, Move.CASTLE);
		if (long && board[from - 1] == 0 && board[from - 2] == 0 && board[from - 3] == 0 && !attacked(from - 1, 1 - side))
			out[at++] = Move.make(from, from - 2, 0, Move.CASTLE);
		return at;
	}

	/** Every move the rules allow. **/
	public function legalMoves():Array<Move> {
		var all = new Vector<Int>(MOST_MOVES), n = moves(all, 0);
		return [for (i in 0...n) if (isLegal(all[i])) (all[i] : Move)];
	}

	/** Whether a move from `moves` leaves the king out of check. **/
	public function isLegal(m:Move):Bool {
		make(m);
		var ok = !leftInCheck();
		unmake(m);
		return ok;
	}

	public function hasLegalMove():Bool {
		var all = new Vector<Int>(MOST_MOVES), n = moves(all, 0);
		for (i in 0...n) if (isLegal(all[i])) return true;
		return false;
	}

	/** Whether neither side has the men to give mate, however badly the other plays: bare kings, one knight or bishop, or only bishops on squares of one color. **/
	public function deadDrawn():Bool {
		var knights = 0, light = 0, dark = 0;
		for (n in 0...32) if (men[n] >= 0) switch typeOf(board[men[n]]) {
			case KING:
			case KNIGHT: knights++;
			case BISHOP: if ((file(men[n]) + rank(men[n])) & 1 == 0) dark++ else light++;
			default: return false;
		}
		return knights == 0 ? light == 0 || dark == 0 : knights == 1 && light + dark == 0;
	}

	/** Counts the lines of moves `depth` long: the standard proof that the moves are right ("perft"). **/
	public function perft(depth:Int):Float {
		var all = new Vector<Int>(MOST_MOVES), n = moves(all, 0), lines = 0.;
		for (i in 0...n) {
			make(all[i]);
			if (!leftInCheck()) lines += depth <= 1 ? 1 : perft(depth - 1);
			unmake(all[i]);
		}
		return lines;
	}
}
