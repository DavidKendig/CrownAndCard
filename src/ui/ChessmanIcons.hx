// SPDX-License-Identifier: AGPL-3.0-or-later
package ui;

import games.chess.Position;
import render.IndexCanvas;
import render.Palette;
import render.Resolution;

/** Small pictures of the chessmen, for the ones taken. Hand-drawn in grid pixels, like the button prompts (ButtonGlyph). **/
class ChessmanIcons {
	public static inline var W = 11;
	public static inline var H = 12;

	/** By type, from the pawn to the king. **/
	static final SHAPES = [
		["", "...###...", "..#####..", "..#####..", "...###...", "....#....", "...###...", "...###...", "..#####..", ".#######."],
		["....##...", "...####..", "..######.", ".###.###.", ".#######.", "..#.####.", "...####..", "..#####..", "..#####..", ".#######."],
		["....#....", "...###...", "..###.#..", "..##.##..", "..#####..", "...###...", "....#....", "...###...", "..#####..", ".#######."],
		["", ".##.#.##.", ".#######.", "..#####..", "..#####..", "..#####..", "..#####..", "..#####..", ".#######.", ".#######."],
		["#...#...#", "#..###..#", "##.###.##", "#########", ".#######.", ".#######.", "..#####..", "..#####..", ".#######.", ".#######."],
		["....#....", "...###...", "....#....", ".##.#.##.", "####.####", "#########", ".#######.", "..#####..", ".#######.", ".#######."],
	];

	static final cache = new Map<Int, h2d.Tile>();

	/** The picture of a man (his type, plus Position.BLACK), `W` by `H` grid units. **/
	public static function tile(man:Int):h2d.Tile {
		var scale = Resolution.pixelScale(), key = man << 2 | scale, t = cache.get(key);
		if (t == null) {
			var c = new IndexCanvas(W, H), shape = SHAPES[Position.typeOf(man) - 1], white = Position.sideOf(man) == 0;
			inline function filled(x:Int, y:Int):Bool return y >= 0 && y < shape.length && shape[y].charAt(x) == "#";
			var edge = white ? Palette.index(Palette.STONE, 3) : Palette.index(Palette.WOOD, 13);
			for (y in 0...H) for (x in 0...W) {
				var sx = x - 1, sy = y - 1;
				if (filled(sx, sy)) c.set(x, y, white ? Palette.index(Palette.IVORY, sx < 4 ? 14 : 11) : Palette.index(Palette.WOOD, sx < 4 ? 6 : 4));
				else if (filled(sx - 1, sy) || filled(sx + 1, sy) || filled(sx, sy - 1) || filled(sx, sy + 1)) c.set(x, y, edge);
			}
			t = c.enlarged(scale).toColorTile(Palette.standard());
			t.scaleToSize(W, H);
			cache.set(key, t);
		}
		return t;
	}
}
