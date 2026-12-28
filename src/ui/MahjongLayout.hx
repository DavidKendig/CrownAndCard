// SPDX-License-Identifier: AGPL-3.0-or-later
package ui;

import games.mahjong.MahjongGame;
import games.mahjong.TileLayout;

/** The sizes tiles are drawn at. **/
enum abstract TileSize(Int) {
	/** The player's own hand. **/
	var Hand;

	/** Ponds, melds and dora. **/
	var Table;

	/** The same where there's less room. **/
	var Compact;

	/** Flowers and seasons beside a player's name. **/
	var Flower;

	/** Every side is a multiple of 1.5 grid units, so a whole number of pixels at 480 and at 720 lines. **/
	public var width(get, never):Float;

	public var height(get, never):Float;

	function get_width():Float return [30, 21, 18, 13.5][this];

	function get_height():Float return [40.5, 28.5, 24, 18][this];
}

/** A tile's box on the screen and how many quarter turns to the left it lies. **/
typedef PlacedTile = {kind:Int, faceUp:Bool, x:Float, y:Float, w:Float, h:Float, turn:Int};

/**
	Where the tiles of a seated Mahjong table go (§6.4), in grid units for a
	screen `w` wide. Ponds lie in front of their players but upright for the
	reader. Melds are turned to face the player who made them and start in that
	player's right-hand corner, the first one made nearest to it (WRC 8.12), so
	yours end beside your hand, the right player's run down the right edge, the
	player across has theirs top left and the left player's run up the left edge.

	Three melds and a pond of 24 for everyone fit next to each other at every
	width from 4:3 to 21:9.
**/
class MahjongLayout {
	/** Narrower screens use the compact tiles. **/
	static inline var ROOMY = 600;

	static inline var POND_ROWS = 4;
	static inline var POND_GAP = 1.5;

	/** Where a side column has to end to stay above your hand, and the room there under a compact pond. **/
	static inline var BELOW = 290.0;

	static inline var UNDER_POND = 90;

	/** The top of your hand, and how far the tile under the cursor rises. **/
	public static inline var HAND_Y = 299.5;

	public static inline var LIFT = 6;

	/** Between the tiles of your hand, and before the one just drawn. **/
	static inline var HAND_GAP = 1.5;

	static inline var DRAWN_GAP = 6;

	public final size:TileSize;

	/** The felt's left edge, and its right one. **/
	public final left:Float;

	public final right:Float;

	/** Whether the compact tiles and shorter texts are used. **/
	public final compact:Bool;

	final center:Float;

	public function new(w:Float) {
		center = w / 2;
		compact = w < ROOMY;
		size = compact ? Compact : Table;
		left = compact ? 19.5 : center - 294;
		right = w - left;
	}

	// --- Ponds ---

	/** The top left corner of a seat's pond. **/
	public function pondX(seat:Int):Float return center + (compact ? [-60, 63, -60, -183] : [-68, 82, -68, -222])[seat];

	public function pondY(seat:Int):Float return (compact ? [150, 104, 26, 104] : [146, 113, 26, 113])[seat];

	/** A row of six upright tiles. **/
	public function pondWidth():Float return TileLayout.ROW * (size.width + POND_GAP) - POND_GAP;

	/** Discards in rows of six; the fourth row takes any that are left. A sideways tile keeps to the bottom of its row. **/
	public function pond(seat:Int, tiles:Array<LaidTile>):Array<PlacedTile> {
		var x = 0.0, row = 0;
		return [for (i in 0...tiles.length) {
			if (i > 0 && i % TileLayout.ROW == 0 && row < POND_ROWS - 1) {
				row++;
				x = 0;
			}
			var t = tiles[i], w = t.sideways ? size.height : size.width, h = t.sideways ? size.width : size.height;
			var at = x;
			x += w + POND_GAP;
			{kind: t.kind, faceUp: t.faceUp, x: pondX(seat) + at, y: pondY(seat) + (row + 1) * size.height - h, w: w, h: h, turn: t.sideways ? 1 : 0};
		}];
	}

	/** The left edge of the `i`th dora indicator; they lie in line with the pond across. **/
	public function doraX(i:Int):Float return pondX(1) + 31.5 + i * (size.width + POND_GAP);

	// --- Melds ---

	/** A seat's melds in its corner; yours end at `yours`, the right end of your row. **/
	public function melds(seat:Int, variant:Variant, melds:Array<Meld>, yours = 0.0):Array<PlacedTile> {
		var rows = [for (m in melds) TileLayout.meld(variant, m, seat)];
		// The right column starts under the dora on a compact table; the left one stops short of two lines of melds from the player across.
		var top = compact && seat == 1 ? 50.0 : 27.0, bottom = compact ? BELOW : 334.0;
		var rooms = compact ? [bottom - top, UNDER_POND] : [bottom - top, 200];
		return switch seat {
			case 0: place(rows, size, 0, yours, HAND_Y + Hand.height, [Math.POSITIVE_INFINITY]);
			case 1: place(rows, size, 1, right, top, rooms, bottom - BELOW);
			case 2: place(rows, size, 2, left, top, [pondX(2) - left]);
			default: place(rows, size, 3, left, bottom, [compact ? 189 : 221, rooms[1]], bottom - BELOW);
		}
	}

	/** Melds in one row that read upright, ending at (`right`, `bottom`). **/
	public static function row(variant:Variant, seat:Int, melds:Array<Meld>, size:TileSize, right:Float, bottom:Float):Array<PlacedTile>
		return place([for (m in melds) TileLayout.meld(variant, m, seat)], size, 0, right, bottom, [Math.POSITIVE_INFINITY]);

	/** How far the melds of one row run. **/
	public static function rowLength(variant:Variant, seat:Int, melds:Array<Meld>, size:TileSize):Float {
		var total = 0.0;
		for (m in melds) total += length(TileLayout.meld(variant, m, seat), size) + meldGap(size);
		return Math.max(0, total - meldGap(size));
	}

	/**
		Lays melds from a player's right-hand corner (`x0`, `y0`) toward their left.
		`side` is where that player sits: 0 at the bottom, 1 right, 2 across, 3 left.
		Melds that don't fit in the first of `rooms` start another line further into
		the table, with the last of `rooms` to fill; in the columns at the sides it
		ends `above` the bottom, clear of your hand.
	**/
	static function place(rows:Array<Array<LaidTile>>, size:TileSize, side:Int, x0:Float, y0:Float, rooms:Array<Float>, above = 0.0):Array<PlacedTile> {
		var out:Array<PlacedTile> = [], i = 0, inward = 0.0, gap = meldGap(size);
		while (i < rows.length) {
			var room = inward == 0 ? rooms[0] : rooms[rooms.length - 1];
			var n = 1, run = length(rows[i], size);
			while (i + n < rows.length && run + gap + length(rows[i + n], size) <= room) run += gap + length(rows[i + n++], size);
			var along = inward == 0 ? 0.0 : side == 1 ? rooms[0] - above - run : above, depth = 0.0;
			for (row in rows.slice(i, i + n)) {
				var u = along + length(row, size), turnedAt = 0.0;
				along = u + gap;
				for (t in row) {
					var du = t.sideways ? size.height : size.width, dv = t.sideways ? size.width : size.height;
					var v = inward;
					if (t.stacked) v += dv;
					else {
						u -= du;
						turnedAt = u;
					}
					depth = Math.max(depth, v - inward + dv);
					out.push(turned(t, side, x0, y0, t.stacked ? turnedAt : u, v, du, dv));
				}
			}
			inward += depth + POND_GAP;
			i += n;
		}
		return out;
	}

	/** A box `u` along the player's edge from their right corner and `v` into the table, as it lies on the screen. **/
	static function turned(t:LaidTile, side:Int, x0:Float, y0:Float, u:Float, v:Float, du:Float, dv:Float):PlacedTile {
		var upright = side % 2 == 0;
		return {
			kind: t.kind,
			faceUp: t.faceUp,
			x: [x0 - u - du, x0 - v - dv, x0 + u, x0 + v][side],
			y: [y0 - v - dv, y0 + u, y0 + v, y0 - u - du][side],
			w: upright ? du : dv,
			h: upright ? dv : du,
			turn: (side + (t.sideways ? 1 : 0)) % 4,
		};
	}

	static function meldGap(size:TileSize):Float return size == Compact ? 3 : 4.5;

	static function length(row:Array<LaidTile>, size:TileSize):Float {
		var n = 0.0;
		for (t in row) if (!t.stacked) n += t.sideways ? size.height : size.width;
		return n;
	}

	// --- Your hand ---

	/** The left edge of each of your `count` tiles (the last set apart when just drawn) and, at the end, of your row's right corner: hand and melds are centered together. **/
	public function hand(count:Int, drawn:Bool, variant:Variant, melds:Array<Meld>):{x:Array<Float>, corner:Float} {
		var step = Hand.width + HAND_GAP;
		var tiles = count * step - HAND_GAP + (drawn ? DRAWN_GAP : 0);
		var corner = tiles + (melds.length > 0 ? 2 * DRAWN_GAP + rowLength(variant, 0, melds, size) : 0);
		var x0 = center - corner / 2;
		return {x: [for (i in 0...count) x0 + i * step + (drawn && i == count - 1 ? DRAWN_GAP : 0)], corner: x0 + corner};
	}

	// --- The result ---

	/** Lines set two to a row, `between` them, wherever `fits` says that isn't too long. **/
	public static function paired(lines:Array<String>, between:String, fits:String->Bool):Array<String> {
		var rows = [], i = 0;
		while (i < lines.length) {
			var two = lines.slice(i, i + 2);
			if (two.length > 1 && !fits(two.join(between))) two.pop();
			rows.push(two.join(between));
			i += two.length;
		}
		return rows;
	}
}
