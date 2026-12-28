// SPDX-License-Identifier: AGPL-3.0-or-later
package games.chess;

import games.chess.Position.*;
import haxe.ds.Vector;
import haxe.io.Int32Array;

/** A move and what it's worth to the side that plays it, in hundredths of a pawn. **/
typedef RankedMove = {move:Move, score:Int};

/** Where a position on the line being looked at has got to. **/
private enum abstract Stage(Int) from Int to Int {
	var Arrive;
	var NextMove;

	/** Back from a move looked at fully. **/
	var Full;

	/** Back from a move only checked for being better than the best so far. **/
	var Scout;

	/** Back from the same, not looked at as deep. **/
	var Reduced;

	/** Back from letting the other side move twice. **/
	var Passed;
}

/**
	Looks ahead for the best move: alpha-beta, a little deeper each time
	(iterative deepening), with captures followed to the end.

	It has to stop at any moment and go on in a later frame, so it doesn't
	call itself: each position on the line it's looking at keeps its place in
	the arrays below, and `think` takes as many steps as it's allowed. How far
	it looks is counted in positions, never in seconds. So the move doesn't
	depend on how the thinking is sliced or how fast the PC is.
**/
class ChessSearch {
	/** Worth of giving mate now. One a move later is worth one less for each half-move. **/
	public static inline var MATE = 30000;

	/** Scores beyond this are forced mates. **/
	public static inline var MATED = MATE - 500;

	static inline var ENDLESS = 32000;

	/** Half-moves the line can grow to, and with captures on top. **/
	static inline var DEEPEST = 60;

	static inline var LINE = DEEPEST + 40;

	/** The best moves found, best first, from the deepest look that got anywhere. **/
	public var ranked(default, null):Array<RankedMove> = [];

	/** Half-moves the last finished look went ahead. **/
	public var depth(default, null) = 0;

	/** Positions looked at. **/
	public var nodes(default, null) = 0;

	public var done(default, null) = false;

	/** The board it thinks on. It's back as it was once the thinking is done. **/
	public var position(get, never):Position;

	inline function get_position():Position return p;

	final p:Position;
	final eval = new Evaluation();
	final most:Int;
	final limit:Int;

	/** Every move within this much of the best gets its true score. **/
	final margin:Int;

	// The line being looked at, by half-moves from the start.
	final stage = zeros(LINE);
	final alpha = zeros(LINE);
	final beta = zeros(LINE);
	final left = zeros(LINE);
	final best = zeros(LINE);
	final bestMove = zeros(LINE);
	final floor = zeros(LINE);
	final playing = zeros(LINE);
	final tried = zeros(LINE);
	final checked = zeros(LINE);
	final standing = zeros(LINE);
	final first = zeros(LINE + 1);
	final end = zeros(LINE);
	final next = zeros(LINE);
	final killerA = zeros(LINE);
	final killerB = zeros(LINE);

	/** Every line's moves and how promising they look, one half-move after another. **/
	final moves = zeros(LINE * MOST_MOVES);

	final promise = zeros(LINE * MOST_MOVES);

	/** Quiet moves that refuted something, by man and square. **/
	final history = zeros(16 * 128);

	/** Positions met before: key, key, move, and score with depth and bound. **/
	final table:Int32Array;

	final mask:Int;
	var ply = 0;
	var score = 0;

	/** The moves from here, best first, with this look's scores. **/
	final root:Array<RankedMove>;

	var looked = 0;

	static function zeros(n:Int):Vector<Int> {
		var v = new Vector<Int>(n);
		for (i in 0...n) v[i] = 0;
		return v;
	}

	/**
		Thinks about `position`, which it uses as its own board. It looks `most` half-moves ahead at the most, and at about
		`limit` positions. `margin` asks for the true score of every move that close to the best one.
	**/
	public function new(position:Position, most:Int, limit:Int, margin = 0) {
		p = position;
		this.most = most < DEEPEST - 10 ? most : DEEPEST - 10;
		this.limit = limit;
		this.margin = margin;
		var size = 1024;
		while (size < limit && size < 1 << 17) size <<= 1;
		mask = size - 1;
		table = new Int32Array(size * 4);
		root = [for (m in p.legalMoves()) {move: m, score: 0}];
		// Captures first, for the first look.
		root.sort((a, b) -> worthTrying(b.move) - worthTrying(a.move));
		ranked = root.copy();
		if (root.length == 0) done = true else begin(1);
	}

	/** Goes on thinking for about `budget` positions. True once it has made up its mind. **/
	public function think(budget:Int):Bool {
		var enough = nodes + budget;
		while (!done && nodes < enough) if (nodes >= limit && depth > 0) stop() else step();
		return done;
	}

	/** Starts a look `ahead` half-moves deep. **/
	function begin(ahead:Int):Void {
		ply = 0;
		looked = 0;
		left[0] = ahead;
		alpha[0] = -ENDLESS;
		beta[0] = ENDLESS;
		best[0] = -ENDLESS;
		checked[0] = p.inCheck() ? 1 : 0;
		stage[0] = NextMove;
	}

	function step():Void {
		if (ply == 0) return fromRoot();
		switch (stage[ply] : Stage) {
			case Arrive: arrive();
			case NextMove: tryNext();
			case Passed:
				p.unpass();
				if (-score >= beta[ply]) finish(beta[ply]) else open();
			default: back();
		}
	}

	// --- The moves to choose from ---

	function fromRoot():Void {
		if (stage[0] != NextMove) {
			var now = root[looked], found = -score;
			if (stage[0] == Scout && found > floor[0]) return descend(Full, left[0] - 1, floor[0], ENDLESS);
			p.unmake(now.move);
			now.score = found;
			looked++;
			if (found > best[0]) {
				best[0] = found;
				// The best so far moves to the front, so what's known is right even when time runs out.
				root.splice(looked - 1, 1);
				root.unshift(now);
				ranked = [for (i in 0...looked) {move: root[i].move, score: root[i].score}];
			} else ranked.push({move: now.move, score: found});
			stage[0] = NextMove;
		}
		if (looked < root.length) {
			floor[0] = best[0] - margin < -ENDLESS ? -ENDLESS : best[0] - margin;
			playing[0] = root[looked].move;
			p.make(playing[0]);
			return looked == 0 ? descend(Full, left[0] - 1, -ENDLESS, ENDLESS) : descend(Scout, left[0] - 1, floor[0], floor[0] + 1);
		}
		depth = left[0];
		// Keep the order of the ones it couldn't tell apart.
		var place = [for (i in 0...root.length) root[i].move => i];
		root.sort((a, b) -> a.score != b.score ? b.score - a.score : place[a.move] - place[b.move]);
		ranked = [for (r in root) {move: r.move, score: r.score}];
		var mate = best[0] > MATED ? MATE - best[0] : best[0] < -MATED ? MATE + best[0] : ENDLESS;
		if (depth >= most || root.length == 1 || mate <= depth) done = true else begin(depth + 1);
	}

	/** Has looked at enough: takes back the line it was on, and keeps what it knows. **/
	function stop():Void {
		while (ply >= 0) {
			switch (stage[ply] : Stage) {
				case Arrive, NextMove:
				case Passed: p.unpass();
				default: p.unmake(playing[ply]);
			}
			ply--;
		}
		done = true;
	}

	// --- The positions after them ---

	/** Looks at the position after the move just made, `ahead` half-moves deep, for a score between `low` and `high`. **/
	function descend(how:Stage, ahead:Int, low:Int, high:Int):Void {
		stage[ply] = how;
		ply++;
		stage[ply] = Arrive;
		left[ply] = ahead;
		alpha[ply] = -high;
		beta[ply] = -low;
	}

	/** Hands a position's score back to the one before it. **/
	inline function finish(worth:Int):Void {
		score = worth;
		ply--;
	}

	function arrive():Void {
		nodes++;
		var check = p.inCheck();
		if (p.repeated() || p.deadDrawn() || p.quiet >= 100 && (!check || p.hasLegalMove())) return finish(0);
		if (check) left[ply]++;
		checked[ply] = check ? 1 : 0;
		if (left[ply] <= 0 || ply >= DEEPEST) return finish(capturesFrom(alpha[ply], beta[ply], ply));
		bestMove[ply] = Move.NONE;
		var slot = (p.keyA & mask) << 2;
		if (table[slot] == p.keyA && table[slot + 1] == p.keyB) {
			bestMove[ply] = table[slot + 2];
			var entry = table[slot + 3], bound = entry & 3, known = (entry >> 10) - 32768;
			if ((entry >> 2) & 255 >= left[ply]) {
				if (known > MATED) known -= ply else if (known < -MATED) known += ply;
				if (bound == EXACT || bound == AT_LEAST && known >= beta[ply] || bound == AT_MOST && known <= alpha[ply]) return finish(known);
			}
		}
		if (!check) {
			standing[ply] = eval.of(p);
			// If the other side can move twice and still not be better off, this is good enough. Not with bare pawns, where having to move can hurt.
			if (left[ply] >= 3 && stage[ply - 1] != Passed && beta[ply] - alpha[ply] == 1 && standing[ply] >= beta[ply] && beta[ply] < MATED && p.phase > 2) {
				p.pass();
				first[ply + 1] = first[ply];
				return descend(Passed, left[ply] - 3, beta[ply] - 1, beta[ply]);
			}
		}
		open();
	}

	/** Lists the moves to try. **/
	function open():Void {
		var known:Move = bestMove[ply];
		end[ply] = p.moves(moves, first[ply]);
		next[ply] = first[ply];
		for (i in first[ply]...end[ply]) {
			var m:Move = moves[i];
			promise[i] = m == known ? 1 << 28 : isCapture(m) || m.promotion != 0 ? (1 << 26) + worthTrying(m) : m == killerA[ply] ? (1 << 25) + 1 : m == killerB[ply] ? 1 << 25
				: history[p.board[m.from] << 7 | m.to];
		}
		best[ply] = -ENDLESS;
		floor[ply] = alpha[ply];
		bestMove[ply] = Move.NONE;
		tried[ply] = 0;
		stage[ply] = NextMove;
	}

	function tryNext():Void {
		var from = next[ply], to = end[ply];
		if (from == to) {
			if (tried[ply] == 0) finish(checked[ply] == 1 ? ply - MATE : 0);
			else {
				remember(best[ply] > floor[ply] ? EXACT : AT_MOST);
				finish(best[ply]);
			}
			return;
		}
		var pick = from;
		for (i in from + 1...to) if (promise[i] > promise[pick]) pick = i;
		var m:Move = moves[pick], quiet = promise[pick] < 1 << 25;
		moves[pick] = moves[from];
		promise[pick] = promise[from];
		moves[from] = m;
		next[ply]++;
		p.make(m);
		if (p.leftInCheck()) {
			p.unmake(m);
			return;
		}
		var ahead = left[ply] - 1, low = alpha[ply];
		if (quiet && tried[ply] > 0 && checked[ply] == 0 && best[ply] > -MATED && (ahead == 0 && standing[ply] + 160 <= low || tried[ply] > 3 && ahead >= 2) && !p.inCheck()) {
			// A quiet move can't make up for this much at the last moment.
			if (ahead == 0) {
				p.unmake(m);
				if (standing[ply] + 160 > best[ply]) best[ply] = standing[ply] + 160;
				return;
			}
			tried[ply]++;
			playing[ply] = m;
			first[ply + 1] = to;
			return descend(Reduced, ahead - (tried[ply] > 12 && ahead > 3 ? 2 : 1), low, low + 1);
		}
		tried[ply]++;
		playing[ply] = m;
		first[ply + 1] = to;
		if (tried[ply] == 1) descend(Full, ahead, low, beta[ply]) else descend(Scout, ahead, low, low + 1);
	}

	/** A move's score has come back. **/
	function back():Void {
		var m:Move = playing[ply], found = -score, how:Stage = stage[ply];
		if (how == Reduced && found > alpha[ply]) return descend(Scout, left[ply] - 1, alpha[ply], alpha[ply] + 1);
		if (how == Scout && found > alpha[ply] && found < beta[ply]) return descend(Full, left[ply] - 1, alpha[ply], beta[ply]);
		p.unmake(m);
		stage[ply] = NextMove;
		if (found <= best[ply]) return;
		best[ply] = found;
		if (found <= alpha[ply]) return;
		alpha[ply] = found;
		bestMove[ply] = m;
		if (found < beta[ply]) return;
		if (!isCapture(m) && m.promotion == 0) {
			if (killerA[ply] != m) {
				killerB[ply] = killerA[ply];
				killerA[ply] = m;
			}
			var i = p.board[m.from] << 7 | m.to;
			if (history[i] < 1 << 24) history[i] += left[ply] * left[ply];
		}
		remember(AT_LEAST);
		finish(found);
	}

	// What a remembered score says.
	static inline var EXACT = 0;
	static inline var AT_LEAST = 1;
	static inline var AT_MOST = 2;

	function remember(bound:Int):Void {
		var slot = (p.keyA & mask) << 2, worth = best[ply];
		// Mates are kept as seen from this position.
		if (worth > MATED) worth += ply else if (worth < -MATED) worth -= ply;
		table[slot] = p.keyA;
		table[slot + 1] = p.keyB;
		table[slot + 2] = bestMove[ply];
		table[slot + 3] = (worth + 32768) << 10 | left[ply] << 2 | bound;
	}

	/** Follows captures until the position is quiet. These lines are short, so it may call itself. **/
	function capturesFrom(low:Int, high:Int, ply:Int):Int {
		var worth = eval.of(p);
		if (worth >= high || ply >= LINE - 1) return worth;
		if (worth > low) low = worth;
		var still = worth, from = first[ply], to = p.moves(moves, from, true);
		first[ply + 1] = to;
		for (i in from...to) promise[i] = worthTrying(moves[i]);
		while (from < to) {
			var pick = from;
			for (i in from + 1...to) if (promise[i] > promise[pick]) pick = i;
			var m:Move = moves[pick];
			moves[pick] = moves[from];
			promise[pick] = promise[from];
			from++;
			var victim = Evaluation.VALUE[typeOf(p.board[m.to])], taker = Evaluation.VALUE[typeOf(p.board[m.from])];
			// Not worth following: it can't catch up, or it gives a piece for less to a pawn's guard.
			if (m.promotion == 0 && (still + victim + 180 < low || taker > victim + 50 && guarded(m.to))) continue;
			p.make(m);
			if (p.leftInCheck()) {
				p.unmake(m);
				continue;
			}
			nodes++;
			var found = p.deadDrawn() ? 0 : -capturesFrom(-high, -low, ply + 1);
			p.unmake(m);
			if (found > worth) worth = found;
			if (found > low) low = found;
			if (low >= high) break;
		}
		return worth;
	}

	/** Whether an enemy pawn covers a square. **/
	inline function guarded(at:Int):Bool {
		var pawn = PAWN | (1 - p.side) << 3, ahead = p.side == 0 ? 16 : -16;
		return (at + ahead - 1) & 0x88 == 0 && p.board[at + ahead - 1] == pawn || (at + ahead + 1) & 0x88 == 0 && p.board[at + ahead + 1] == pawn;
	}

	inline function isCapture(m:Move):Bool return p.board[m.to] != 0 || m.kind == Move.EN_PASSANT;

	/** Big catches by small men first. **/
	inline function worthTrying(m:Move):Int
		return (m.kind == Move.EN_PASSANT ? 100 : Evaluation.VALUE[typeOf(p.board[m.to])]) * 16 + Evaluation.VALUE[m.promotion] * 8 - typeOf(p.board[m.from]);
}
