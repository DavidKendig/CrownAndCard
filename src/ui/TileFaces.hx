// SPDX-License-Identifier: AGPL-3.0-or-later
package ui;

import games.mahjong.Tiles;
import render.Palette;
import ui.MahjongLayout;

/**
	Mahjong tiles for the seated view (§5.7), reduced from the 144 × 192 art
	kit in res/mahjong/ with an area filter and snapped to the master palette.
	They're drawn at the render resolution (render.Resolution); every size is a
	whole number of pixels at 480 and at 720 lines.

	A tile can lie turned by quarter turns. Its picture turns with it, but the
	light and the thickness of the edge nearest the player don't, so the tile
	is put together from the picture's inside, turned, and its rim, which stays
	as it is.
**/
class TileFaces {
	/** The rim around the painted inside of the art, in its own pixels: the brass line, the enamel and (at the bottom) the jade edge. **/
	static inline var RIM = 13;

	static inline var RIM_BOTTOM = 23;

	final palette:Palette;
	final cache = new Map<String, h2d.Tile>();
	final sources = new Map<String, hxd.Pixels>();
	final snapped = new Map<Int, Int>();

	public function new(palette:Palette) {
		this.palette = palette;
	}

	/** A tile's face, `turn` quarter turns to the left; an odd turn lies on its side, as wide as an upright one is tall. **/
	public function face(kind:Int, size:TileSize = Hand, turn = 0):h2d.Tile return load('faces/${Tiles.art(kind)}.png', size, turn);

	public function back(size:TileSize = Hand, turn = 0):h2d.Tile return load("back.png", size, turn);

	/** The gold line around the tile everyone is looking at: the latest discard, or the one that won. **/
	public static function outline(g:h2d.Graphics, x:Float, y:Float, w:Float, h:Float):Void {
		g.lineStyle(1.5, TableKit.GOLD, 1);
		g.drawRect(x - .75, y - .75, w + 1.5, h + 1.5);
		g.lineStyle();
	}

	function load(file:String, size:TileSize, turn:Int):h2d.Tile {
		var key = '$file/$size/$turn@${render.Resolution.lines}';
		var t = cache.get(key);
		if (t != null) return t;
		var src = sources.get(file);
		if (src == null) sources.set(file, src = hxd.Res.load('mahjong/$file').toImage().getPixels(hxd.PixelFormat.RGBA));
		var side = turn % 2 == 1;
		var gw = side ? size.height : size.width, gh = side ? size.width : size.height;
		var w = render.Resolution.px(gw), h = render.Resolution.px(gh);
		var px = hxd.Pixels.alloc(w, h, hxd.PixelFormat.RGBA);
		var sx = (side ? src.height : src.width) / w, sy = (side ? src.width : src.height) / h;
		for (y in 0...h) for (x in 0...w) {
			var r = 0.0, g = 0.0, b = 0.0, a = 0.0, n = 0;
			for (yy in Std.int(y * sy)...Std.int((y + 1) * sy)) for (xx in Std.int(x * sx)...Std.int((x + 1) * sx)) {
				var c = turned(src, xx, yy, turn);
				var ca = (c >>> 24) / 255;
				r += ((c >> 16) & 255) * ca;
				g += ((c >> 8) & 255) * ca;
				b += (c & 255) * ca;
				a += ca;
				n++;
			}
			if (n == 0 || a / n < .5) continue;
			px.setPixel(x, y, snap((Std.int(r / a) << 16) | (Std.int(g / a) << 8) | Std.int(b / a)));
		}
		var tex = h3d.mat.Texture.fromPixels(px);
		tex.filter = Nearest;
		t = h2d.Tile.fromTexture(tex);
		t.scaleToSize(gw, gh);
		cache.set(key, t);
		return t;
	}

	/** The art's pixel at (x, y) of the tile turned `turn` quarter turns to the left. **/
	static function turned(src:hxd.Pixels, x:Int, y:Int, turn:Int):Int {
		if (turn == 0) return src.getPixel(x, y);
		var side = turn % 2 == 1;
		var w = side ? src.height : src.width, h = side ? src.width : src.height;
		var right = w - RIM, bottom = h - RIM_BOTTOM;
		// Where the inside lies in the art, and how far across and down it (0-1) this pixel is.
		var iw = src.width - 2 * RIM, ih = src.height - RIM - RIM_BOTTOM;
		var u = (x + .5 - RIM) / (right - RIM), v = (y + .5 - RIM) / (bottom - RIM);
		if (u > 0 && u < 1 && v > 0 && v < 1) {
			var across = turn == 1 ? 1 - v : turn == 2 ? 1 - u : v, down = turn == 1 ? u : turn == 2 ? 1 - v : 1 - u;
			return src.getPixel(RIM + Std.int(across * iw), RIM + Std.int(down * ih));
		}
		// The rim: its corners as they are, its straight parts stretched to the new length.
		var rx = u <= 0 ? x : u >= 1 ? x - w + src.width : RIM + Std.int(u * iw);
		var ry = v <= 0 ? y : v >= 1 ? y - h + src.height : RIM + Std.int(v * ih);
		return src.getPixel(rx, ry);
	}

	function snap(rgb:Int):Int {
		var key = rgb & 0xFCFCFC;
		var c = snapped.get(key);
		if (c == null) {
			c = 0xFF000000 | palette.colors[palette.nearest((rgb >> 16) & 255, (rgb >> 8) & 255, rgb & 255, 1)];
			snapped.set(key, c);
		}
		return c;
	}
}
