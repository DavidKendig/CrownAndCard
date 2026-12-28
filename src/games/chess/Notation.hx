// SPDX-License-Identifier: AGPL-3.0-or-later
package games.chess;

import games.chess.Position.*;

/** Standard algebraic notation: "Nbd7", "exd6", "O-O", "e8=Q#". **/
class Notation {
	/** Names a legal move before it's played. **/
	public static function write(p:Position, m:Move):String {
		var text;
		if (m.kind == Move.CASTLE) text = m.to > m.from ? "O-O" : "O-O-O";
		else {
			var type = typeOf(p.board[m.from]), takes = p.board[m.to] != 0 || m.kind == Move.EN_PASSANT, from = name(m.from);
			if (type == PAWN) text = takes ? from.charAt(0) : "";
			else {
				text = LETTERS.charAt(type).toUpperCase();
				// Others of its kind that could go there: tell them apart by file, else by rank, else by both.
				var others = [for (o in p.legalMoves()) if (o.to == m.to && o.from != m.from && p.board[o.from] == p.board[m.from]) (o.from : Int)];
				if (others.length > 0) text += !Lambda.exists(others, o -> file(o) == file(m.from)) ? from.charAt(0)
					: !Lambda.exists(others, o -> rank(o) == rank(m.from)) ? from.charAt(1) : from;
			}
			text += (takes ? "x" : "") + name(m.to);
			if (m.promotion != 0) text += "=" + LETTERS.charAt(m.promotion).toUpperCase();
		}
		p.make(m);
		if (p.inCheck()) text += p.hasLegalMove() ? "+" : "#";
		p.unmake(m);
		return text;
	}

	/** Finds the legal move that some notation names, or NONE when there isn't exactly one. **/
	public static function read(p:Position, text:String):Move {
		text = ~/[+#x=!?]/g.replace(text, "");
		var found = Move.NONE, count = 0;
		for (m in p.legalMoves()) if (names(p, m, text)) {
			found = m;
			count++;
		}
		return count == 1 ? found : Move.NONE;
	}

	/** Whether `text`, without its marks, can mean `m`. **/
	static function names(p:Position, m:Move, text:String):Bool {
		if (m.kind == Move.CASTLE) return text == (m.to > m.from ? "O-O" : "O-O-O");
		var type = typeOf(p.board[m.from]);
		if (type != PAWN) {
			if (text.charAt(0) != LETTERS.charAt(type).toUpperCase()) return false;
			text = text.substr(1);
		}
		if (m.promotion != 0) {
			if (text.charAt(text.length - 1) != LETTERS.charAt(m.promotion).toUpperCase()) return false;
			text = text.substr(0, text.length - 1);
		}
		var from = text.substr(0, text.length - 2), at = name(m.from);
		return text.substr(text.length - 2) == name(m.to) && (from == "" || from == at.charAt(0) || from == at.charAt(1) || from == at);
	}
}
