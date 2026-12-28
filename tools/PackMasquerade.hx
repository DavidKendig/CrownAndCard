// SPDX-License-Identifier: AGPL-3.0-or-later
import hxd.Pixels;
import render.IndexCanvas;
import render.Palette;

/** Pack the generated turnaround sheets onto the game's palette grid.
	haxe -cp src -cp tools -lib heaps -main PackMasquerade -js bin/pack.js
	node bin/pack.js
**/
@:allow(PackStaff)
class PackMasquerade {
	static final palette = new Palette();

	static function source(name:String, folder = "masquerade"):Pixels {
		var path = 'art-source/characters/$folder/$name.png';
		var bytes = haxe.io.Bytes.ofData(js.Syntax.code("new Uint8Array(require('fs').readFileSync({0})).buffer", path));
		return hxd.res.Any.fromBytes(path, bytes).toImage().getPixels();
	}

	static function save(name:String, art:IndexCanvas) {
		// JS has no haxe.zip.Compress. Supply unfiltered RGBA scanlines to Node.
		var w = art.width, h = art.height, pixels = art.toColorPixels(palette);
		var raw = haxe.io.Bytes.alloc((4*w+1)*h);
		for (y in 0...h) raw.blit(y*(4*w+1)+1, pixels.bytes, y*4*w, 4*w);
		var data = haxe.io.Bytes.ofData(js.Syntax.code("new Uint8Array(require('zlib').deflateSync(Buffer.from({0}))).buffer", raw.getData()));
		var png:format.png.Data = new List();
		png.add(CHeader({width:w, height:h, colbits:8, color:ColTrue(true), interlaced:false}));
		png.add(CData(data));
		png.add(CEnd);
		var out = new haxe.io.BytesOutput();
		new format.png.Writer(out).write(png);
		var bytes = out.getBytes();
		js.Syntax.code("require('fs').writeFileSync({0}, Buffer.from({1}, 0, {2}))", 'res/sprites/$name.png', bytes.getData(), bytes.length);
	}

	/** One transparent source cell trimmed to the figure. */
	static function cell(px:Pixels, col:Int, row:Int, lines:Array<Int>, ?columns:Array<Int>) {
		var left = columns == null ? Math.round(col * px.width / 5) : columns[col];
		var right = columns == null ? Math.round((col + 1) * px.width / 5) : columns[col+1];
		var x0 = px.width, y0 = px.height, x1 = 0, y1 = 0;
		for (y in lines[row]...lines[row + 1])
			for (x in left...right)
				if (px.getPixel(x, y) >>> 24 >= 128) {
					if (x < x0) x0 = x;
					if (x > x1) x1 = x;
					if (y < y0) y0 = y;
					if (y > y1) y1 = y;
				}
		if (x1 <= x0 || y1 <= y0) throw 'Empty cell $col, $row';
		return {x:x0, y:y0, w:x1-x0+1, h:y1-y0+1};
	}

	static function main() {
		// Source rows have unequal margins. Cut through the transparent gaps.
		var sheets = [
			{lines:[0,240,490,752,990], heights:[64,74,70,65,67]},
			{lines:[0,240,490,752,990], heights:[64,65,76,66,76]},
			{lines:[0,275,550,840], heights:[65,67,72,66]},
			{lines:[0,302,642], heights:[65,74,67]},
			{lines:[0,310,642], heights:[66,66,66]},
			{lines:[0,318,644], heights:[73,68,66]},
			{lines:[0,281,550,835], heights:[79,66,70,66]}
		];
		var sit = source("sit");
		// Heads share a neck pivot. Leave headroom for the updos and plumes.
		var heads = new IndexCanvas(5 * 96, world.Masquerade.MASKS.length * 96);
		var i = 0;
		for (index => sheet in sheets) {
			var px = source('cast$index');
			sheet.lines.push(px.height);
			for (row => height in sheet.heights) {
				for (v in 0...5) packHead(heads, px, sheet.lines, row, height, i, v);
				i++;
			}
		}
		if (i != world.Masquerade.MASKS.length) throw 'Wrong mask count: $i';
		save("masquerade_heads", heads);
		packSeats(sit, false);
		var gents = new IndexCanvas(5 * 96, world.Masquerade.TUXEDOS.length * 96);
		var men = [
			{lines:[0,244,495,748,992], heights:[65,69,69,63,70]},
			{lines:[0,248,490,739,990], heights:[67,63,66,69,66]},
			{lines:[0,276,556,839], heights:[68,69,68,69]},
			{lines:[0,316,640], heights:[64,70,67]},
			{lines:[0,318,641], heights:[68,66,69]},
			{lines:[0,319,638], heights:[67,66,68]},
			{lines:[0,281,557,841], heights:[69,65,70,67]}
		];
		var index = 0;
		for (sheet => spec in men) {
			var px = source('men$sheet');
			spec.lines.push(px.height);
			for (row => height in spec.heights) {
				for (v in 0...5) packHead(gents, px, spec.lines, row, height, index, v,
					world.Masquerade.TUXEDOS[index] == "crown" && v < 3 ? 19 : 0);
				index++;
			}
		}
		if (index != world.Masquerade.TUXEDOS.length) throw "Wrong tuxedo mask count";
		save("tuxedo_heads", gents);
		packSeats(source("mensit"), true);
		js.Syntax.code("process.exit(0)");
	}

	static function packHead(heads:IndexCanvas, px:Pixels, lines:Array<Int>, row:Int, h:Int, i:Int, v:Int, beard:Int = 0) {
		var b = cell(px, v, row, lines), w = Math.round(b.w * h / b.h);
		var neck = 0., n = 0;
		// The pointed goatee extends below the collar in the crown views.
		var end = b.h - beard;
		for (y in end-10...end) for (x in 0...b.w)
			if (px.getPixel(b.x+x,b.y+y) >>> 24 >= 128) { neck += x+.5; n++; }
		if (n == 0) throw 'Missing neck in head $i, $v';
		var dx = 48 - Math.round(neck / n * w / b.w);
		if (dx < 0 || dx + w > 96) throw 'Head outside its cell $i, $v';
		for (y in 0...h) for (x in 0...w) {
			var c = px.getPixel(b.x+Std.int((x+.5)*b.w/w), b.y+Std.int((y+.5)*b.h/h));
			if (c >>> 24 >= 128) heads.set(v*96+dx+x, i*96+96-h+y, palette.nearestRgb(c));
		}
	}

	static function packSeats(sit:Pixels, tuxedo:Bool) {
		// Hips relative to chair center, positive toward the front. Seat and shoes
		// stay put when the hand moves. The dress sheet's fourth column looks left.
		var lines = tuxedo ? [0,380,710,1056,sit.height] : [0,358,700,1052,sit.height];
		var heights = tuxedo ? [324,324,390,348] : [322,322,386,350];
		var offsets = tuxedo ? [[0,24,39,25,0],[0,24,39,25,0],[0,39,50,38,0],[0,33,48,32,0]]
			: [[0,27,43,24,0],[-2,27,43,24,-4],[-13,57,71,54,0],[-9,38,57,38,0]];
		// The original chin projects past the shirt in the painted angled views.
		// Trim just that corner, leaving the collar and the raised hand intact.
		var jawX = [[0,370,592,820],[0,376,592,820],[0,345,548,781],[0,346,550,781]];
		var jawY = [[0,90,86,90],[0,470,471,472],[0,790,790,791],[0,1135,1136,1136]];
		var seats = new IndexCanvas(5 * 336, 4 * 448);
		for (row in 0...4) for (v in 0...5) {
			var r = [2,3,0,1][row], b = cell(sit, v, r, lines);
			var h = heights[row], w = Math.round(b.w * h / b.h);
			var dx = 168 - (w >> 1) + offsets[row][v];
			if (dx < 2 || dx+w > 334) throw 'Seat outside its cell $row, $v';
			for (y in 0...h) for (x in 0...w) {
				var sx = b.x+Std.int(((!tuxedo && v == 3 ? w-1-x : x)+.5)*b.w/w), sy = b.y+Std.int((y+.5)*b.h/h);
				if (tuxedo && v > 0 && v < 4 && sx >= jawX[r][v] && sy < jawY[r][v] && sy >= jawY[r][v]-26) continue;
				var c = sit.getPixel(sx, sy);
				if (c >>> 24 >= 128) seats.set(v*336+dx+x, row*448+446-h+y, palette.nearestRgb(c));
			}
		}
		save(tuxedo ? "tuxedo_seated" : "masquerade_seated", seats);
	}
}
