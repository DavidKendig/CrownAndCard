// SPDX-License-Identifier: AGPL-3.0-or-later
package games.chess;

import games.PlayLog;
import games.chess.Position.*;

/** How a game ended. Sides are 0 for White and 1 for Black. **/
enum Ending {
	Checkmate(winner:Int);
	Resigned(loser:Int);
	Stalemate;

	/** The same position for the third time. **/
	Repetition;

	/** Fifty moves by each side without a capture or a pawn move. **/
	FiftyMoves;

	/** Neither side has enough left to give mate. **/
	DeadPosition;

	/** Agreed between the players. **/
	Agreed;
}

/**
	A game of chess from its first move to its result (FIDE Laws of Chess).
	The draws a player would have to claim, for the third repetition and after
	fifty moves, are given as soon as they come up: there's no arbiter in the
	garden to claim them from. Mate on the fiftieth move still wins.
**/
class ChessGame {
	public final position:Position;

	/** The moves so far, and how they're written. **/
	public final moves:Array<Move> = [];

	public final written:Array<String> = [];

	/** The men taken so far, by the side they belonged to, in the order they fell. **/
	public final taken:Array<Array<Int>> = [[], []];

	/** Who plays White and who plays Black, for the play log. **/
	public var names = ["White", "Black"];

	public var ending(default, null):Null<Ending> = null;

	/** The moves allowed now: none once the game is over. **/
	public var legal(default, null):Array<Move>;

	/** The position it began with, the number of its first move, and the side that made it. **/
	final from:String;

	public final firstNumber:Int;
	public final firstSide:Int;

	/** How often each position has come up. **/
	final seen = new Map<String, Int>();

	public function new(fen = Position.START) {
		position = new Position(fen);
		from = position.fen();
		firstNumber = position.number;
		firstSide = position.side;
		settle();
	}

	/** The game left standing on the garden board: a quiet Italian with five moves played, and Black to move. **/
	public static function unfinished():ChessGame {
		return PlayLog.quietly(() -> {
			var g = new ChessGame();
			for (m in ["e4", "e5", "Nf3", "Nc6", "Bc4", "Bc5", "c3", "Nf6", "d3"]) g.play(Notation.read(g.position, m));
			g;
		});
	}

	/** The side to move. **/
	public var side(get, never):Int;

	inline function get_side():Int return position.side;

	public var over(get, never):Bool;

	inline function get_over():Bool return ending != null;

	/** The number and side of the move about to be made, as a score sheet has it: "12." or "12...". **/
	public function count():String return position.number + (side == 0 ? "." : "...");

	/** Plays a legal move for the side to move. **/
	public function play(m:Move):Void {
		if (legal.indexOf(m) < 0) throw 'Not a legal move: ${name(m.from)}${name(m.to)} in ${position.fen()}';
		var text = Notation.write(position, m), at = count(), by = side;
		var victim = m.kind == Move.EN_PASSANT ? PAWN | (1 - by) << 3 : position.board[m.to];
		if (victim != 0) taken[1 - by].push(victim);
		position.make(m);
		moves.push(m);
		written.push(text);
		PlayLog.by(names[by], 'plays $at$text');
		settle();
		if (over) PlayLog.note(describe());
	}

	public function resign(loser:Int):Void {
		PlayLog.by(names[loser], "resigns");
		finish(Resigned(loser));
	}

	public function agreeDraw():Void finish(Agreed);

	function finish(how:Ending):Void {
		if (over) return;
		ending = how;
		legal = [];
		PlayLog.note(describe());
	}

	/** Lists the moves, and sees whether the game is over. **/
	function settle():Void {
		legal = position.legalMoves();
		var now = position.sameness(), times = (seen.exists(now) ? seen.get(now) : 0) + 1;
		seen.set(now, times);
		ending = legal.length == 0 ? position.inCheck() ? Checkmate(1 - side) : Stalemate
			: position.deadDrawn() ? DeadPosition
			: times >= 3 ? Repetition
			: position.quiet >= 100 ? FiftyMoves : null;
		if (over) legal = [];
	}

	/** The same game on a board of its own, for the thinking player. **/
	public function replay():Position {
		var p = new Position(from);
		for (m in moves) p.make(m);
		return p;
	}

	/** The winning side, or -1 for a draw or a game still going. **/
	public function winner():Int
		return switch ending {
			case Checkmate(w): w;
			case Resigned(l): 1 - l;
			default: -1;
		}

	/** "1-0", "0-1", "1/2-1/2", or "*" while it's going. **/
	public function result():String
		return !over ? "*" : winner() == 0 ? "1-0" : winner() == 1 ? "0-1" : "1/2-1/2";

	/** The result in words, with the score. **/
	public function describe():String
		return reason() + (over ? ', ${result()}' : "");

	public function reason():String
		return switch ending {
			case null: "Still being played";
			case Checkmate(w): 'Checkmate by ${w == 0 ? "White" : "Black"}';
			case Resigned(l): '${l == 0 ? "White" : "Black"} resigns';
			case Stalemate: "Draw by stalemate";
			case Repetition: "Draw by repetition";
			case FiftyMoves: "Draw by the fifty-move rule";
			case DeadPosition: "Draw: neither side can give mate";
			case Agreed: "Draw agreed";
		}
}
