// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

typedef Chessman = {file:Int, rank:Int, piece:String, white:Bool};

/** The conservatory's big chess set (§4.2), standing in an Italian Game after a few moves. **/
class GardenChess {
	public static inline var SQUARE = 0.75;

	/** Ranks 8 to 1; capitals are White's. **/
	static final POSITION = [
		"r.bqk..r",
		"pppp.ppp",
		"..n..n..",
		"..b.p...",
		"..B.P...",
		"..PP.N..",
		"PP...PPP",
		"RNBQK..R",
	];

	public static final PIECES:Array<Chessman> = {
		var all = [];
		for (row in 0...8) for (file in 0...8) {
			var ch = POSITION[row].charAt(file);
			if (ch != ".") all.push({file: file, rank: 7 - row, piece: ch.toLowerCase(), white: ch != ch.toLowerCase()});
		}
		all;
	}

	public static function place(m:Chessman, ax:Float, ay:Float):{x:Float, y:Float}
		return {x: ax + (m.file - 3.5) * SQUARE, y: ay + (m.rank - 3.5) * SQUARE};

	public static function height(piece:String):Float return switch piece {
		case "p": .5;
		case "r": .56;
		case "n": .64;
		case "b": .7;
		case "q": .82;
		default: .92;
	}
}
