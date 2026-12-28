// SPDX-License-Identifier: AGPL-3.0-or-later
package ui;

import art.FoyerArt;
import render.Palette;
import render.Resolution;

/**
	A leather dice cup and the ivory dice under it, for a table where dice are
	hidden and shown again. Both are drawn for the frame's own pixels, so the
	pips stay even and can be told apart at 480 lines. The cup is
	res/dice/cup.png (tools/manor/compose_cups.py).
**/
class DiceCup {
	/** Pictures of the cup, from mouth down to lying on its side. **/
	public static inline var TURNS = 9;

	/** The cup's picture in grid units, and how far below its middle the cup stands on the cloth. **/
	static inline var CELL = 64;

	static inline var BASE = 13;

	/** How tall a die's front is, as a share of its face: the player looks down on it from a chair. **/
	static inline var FRONT = .16;

	static final cups = new Map<Int, h2d.Tile>();
	static final dice = new Map<Int, h2d.Tile>();
	static final numbers = new Map<String, h2d.Tile>();

	/** The cup standing at the bitmap's place: `turn` 0 is mouth down, TURNS - 1 lies on its side, mouth to the right (or the left). **/
	public static function cup(turn:Int, left = false):h2d.Tile {
		var key = turn * 2 + (left ? 1 : 0), t = cups.get(key);
		if (t != null) return t;
		if (left) {
			t = cup(turn).clone();
			t.flipX();
		} else t = Resolution.tile(CELL, CELL, (pw, ph) -> {
			var sheet = FoyerArt.source("dice/cup.png"), side = sheet.height;
			return FoyerArt.resized(sheet.sub(turn * side, 0, side, side), Palette.standard(), pw, ph);
		});
		t.dx = -CELL / 2;
		t.dy = -CELL / 2 - BASE;
		cups.set(key, t);
		return t;
	}

	/** A die `size` grid units wide, its top left corner at the bitmap's place. A one's pip is red and bigger: it's wild. **/
	public static function die(value:Int, size:Int):h2d.Tile {
		var key = size * 8 + value, t = dice.get(key);
		if (t == null) {
			t = Resolution.tile(size, Math.ceil(size * (1 + FRONT)), (pw, ph) -> diePixels(value, pw, ph));
			dice.set(key, t);
		}
		return t;
	}

	/** The light behind a die that counts, `die`'s size and `glowRim` more on every side. **/
	public static function glow(size:Int):h2d.Tile {
		var key = size * 8 + 7, t = dice.get(key);
		if (t == null) {
			t = Resolution.tile(size + 4, Math.ceil(size * (1 + FRONT)) + 4, (pw, ph) -> {
				var px = hxd.Pixels.alloc(pw, ph, hxd.PixelFormat.RGBA), c = corner(pw);
				for (y in 0...ph) for (x in 0...pw) px.setPixel(x, y, cut(x, y, pw, ph, c + 1) ? 0 : color(Palette.GOLD, 12));
				px;
			});
			t.dx = t.dy = -2;
			dice.set(key, t);
		}
		return t;
	}

	/** A number in the card indices' numerals, `height` grid units tall. **/
	public static function number(n:String, height:Int, rgb:Int):h2d.Tile {
		var key = '$n/$height/$rgb', t = numbers.get(key);
		if (t == null) {
			var wide = PixelGlyphs.width(n) + 1, tall = PixelGlyphs.CHAR_H + 1;
			t = Resolution.tile(height * wide / tall, height, (pw, ph) -> {
				var small = hxd.Pixels.alloc(wide, tall, hxd.PixelFormat.RGBA), px = hxd.Pixels.alloc(pw, ph, hxd.PixelFormat.RGBA);
				PixelGlyphs.drawText(small, n, 1, 1, 0xFF05060C);
				PixelGlyphs.drawText(small, n, 0, 0, 0xFF000000 | rgb);
				for (y in 0...ph) for (x in 0...pw) px.setPixel(x, y, small.getPixel(Std.int(x * wide / pw), Std.int(y * tall / ph)));
				px;
			});
			numbers.set(key, t);
		}
		return t;
	}

	static inline function color(ramp:Int, step:Int):Int return 0xFF000000 | Palette.standard().colors[Palette.index(ramp, step)];

	static inline function corner(pw:Int):Int return pw < 14 ? 1 : Std.int(Math.round(pw * .12));

	/** Whether a pixel is outside a rounded rectangle. **/
	static function cut(x:Int, y:Int, w:Int, h:Int, c:Int):Bool {
		var dx = Math.max(0, Math.max(c - x - .5, x + .5 - (w - c))), dy = Math.max(0, Math.max(c - y - .5, y + .5 - (h - c)));
		return dx * dx + dy * dy > c * c;
	}

	static function diePixels(value:Int, pw:Int, ph:Int):hxd.Pixels {
		var px = hxd.Pixels.alloc(pw, ph, hxd.PixelFormat.RGBA), c = corner(pw);
		// The face, square, over the front below it.
		for (y in 0...ph) for (x in 0...pw) {
			if (cut(x, y, pw, ph, c)) continue;
			var face = y < pw && !cut(x, y, pw, pw, c);
			var step = !face ? (y > ph - 2 ? 5 : 8) : x == 0 || y == 0 ? 15 : x == pw - 1 || y == pw - 1 ? 11 : 13;
			px.setPixel(x, y, color(Palette.IVORY, step));
		}
		// Pips of whole pixels, set evenly from both sides: the middle one only fits if die and pip are both odd or both even.
		var d = Std.int(Math.max(2, Math.round(pw * (value == 1 ? .3 : .19))));
		if ((pw - d) & 1 == 1) d += value == 1 || d < 3 ? 1 : -1;
		var near = Std.int(Math.round((pw - 3 * d) / 4 + (pw < 14 ? 0 : .1))), mid = (pw - d) >> 1, far = pw - near - d;
		var spots = switch value {
			case 1: [[mid, mid]];
			case 2: [[near, near], [far, far]];
			case 3: [[near, near], [mid, mid], [far, far]];
			case 4: [[near, near], [far, near], [near, far], [far, far]];
			case 5: [[near, near], [far, near], [mid, mid], [near, far], [far, far]];
			case 6: [[near, near], [far, near], [near, mid], [far, mid], [near, far], [far, far]];
			default: [];
		}
		var ink = value == 1 ? color(Palette.RED, 7) : color(Palette.NIGHT, 1);
		for (s in spots) for (y in 0...d) for (x in 0...d) if (d < 4 || !cut(x, y, d, d, d >> 1)) px.setPixel(s[0] + x, s[1] + y, ink);
		return px;
	}
}
