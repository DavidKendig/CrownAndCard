// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import h3d.col.Point;
import h3d.prim.UV;
import world.GridMap.Prop;

/** The shapes behind props with a `kind`: columns, balustrades, railings, round tables. **/
class PropArt {
	/** A turned shape with its texture at its own scale. **/
	static function turned(mesh:WorldMesh, tex:String, x:Float, y:Float, rings:Array<{r:Float, z:Float}>, segments:Int, shade:Float):Void {
		var s = mesh.span(tex);
		mesh.get(tex).lathe(x, y, rings, segments, shade, s[0], s[1]);
	}

	/** A column with a base and capital; anything under a meter tall is a stool. **/
	public static function column(mesh:WorldMesh, x:Float, y:Float, z0:Float, z1:Float, r:Float, shaft:String, trim:String, shade:Float):Void {
		if (z1 - z0 < 1) {
			turned(mesh, shaft, x, y, [{r: .22 * r, z: z1 - .1}, {r: .22 * r, z: z0 + .06}, {r: .85 * r, z: z0 + .03}, {r: .85 * r, z: z0}], 8, shade);
			turned(mesh, trim, x, y, [{r: 0, z: z1}, {r: r * .85, z: z1}, {r: r, z: z1 - .04}, {r: r * .9, z: z1 - .11}, {r: 0, z: z1 - .11}], 10, shade);
			return;
		}
		var h = z1 - z0;
		// Taller columns are lit in pieces, so the ones by a lamp fade upward.
		var pieces = Std.int(Math.max(2, Math.round(h / 1.5))), foot = z0 + r * 1.3, head = z1 - r * 1.5;
		turned(mesh, shaft, x, y, [for (i in 0...pieces + 1) {r: r * (.86 + .14 * i / pieces), z: head + (foot - head) * i / pieces}], 14, shade);
		turned(mesh, trim, x, y, [{r: r, z: foot + .02}, {r: r * 1.12, z: foot - r * .12}, {r: r * 1.12, z: foot - r * .4}, {r: r * 1.28, z: foot - r * .55},
			{r: r * 1.28, z: z0 + r * .4}], 14, shade);
		mesh.box(trim, trim, x - r * 1.4, y - r * 1.4, z0, x + r * 1.4, y + r * 1.4, z0 + r * .42, shade);
		turned(mesh, trim, x, y, [{r: r * 1.4, z: z1 - r * .35}, {r: r * 1.3, z: z1 - r * .55}, {r: r * .95, z: head + r * .3}, {r: r * 1.02, z: head + r * .12},
			{r: r * .87, z: head - .02}], 14, shade);
		mesh.box(trim, trim, x - r * 1.45, y - r * 1.45, z1 - r * .36, x + r * 1.45, y + r * 1.45, z1, shade);
	}

	/** The rim of a drum on its side, from x0 to x1 around a middle at (y, z). Its two faces are pictures. **/
	public static function drum(mesh:WorldMesh, tex:String, x0:Float, x1:Float, y:Float, z:Float, r:Float, shade:Float):Void {
		var s = mesh.span(tex), b = mesh.get(tex), sides = 20, step = 2 * Math.PI * r / sides;
		for (i in 0...sides) {
			var a = i * Math.PI * 2 / sides, c = (i + 1) * Math.PI * 2 / sides, middle = (a + c) / 2;
			b.rect(new Point(x0, y + r * Math.cos(a), z + r * Math.sin(a)), new Point(0, r * (Math.cos(c) - Math.cos(a)), r * (Math.sin(c) - Math.sin(a))), new Point(x1 - x0, 0, 0),
				i * step / s[0], 0, (i + 1) * step / s[0], (x1 - x0) / s[1], new Point(0, Math.cos(middle), Math.sin(middle)), shade + 2 - 2 * Math.sin(middle));
		}
	}

	/** The turned profile shared by every baluster, from `z0` to `z1`. **/
	public static function baluster(mesh:WorldMesh, tex:String, x:Float, y:Float, z0:Float, z1:Float, shade:Float, k = 1.0):Void {
		var h = z1 - z0;
		inline function p(r:Float, t:Float) return {r: r * k, z: z0 + h * t};
		turned(mesh, tex, x, y, [p(.062, 1), p(.062, .9), p(.032, .84), p(.045, .62), p(.075, .34), p(.06, .2), p(.034, .13), p(.066, .09), p(.066, 0)], 6, shade);
	}

	public static function balustrade(mesh:WorldMesh, p:Prop, base:Float, shade:Float):Void {
		var alongX = p.x1 - p.x0 > p.y1 - p.y0, length = alongX ? p.x1 - p.x0 : p.y1 - p.y0;
		var mx = (p.x0 + p.x1) / 2, my = (p.y0 + p.y1) / 2, top = p.height;
		function bar(half:Float, z0:Float, z1:Float, tex:String)
			if (alongX) mesh.box(tex, tex, p.x0, my - half, z0, p.x1, my + half, z1, shade);
			else mesh.box(tex, tex, mx - half, p.y0, z0, mx + half, p.y1, z1, shade);
		bar(.11, base, base + .1, p.sideTex);
		bar(.1, top - .1, top, p.topTex);
		// A square post every few meters, balusters between.
		var bays = Std.int(Math.max(1, Math.round(length / 3))), each = Std.int(Math.max(1, Math.round(length / bays / .27)));
		for (i in 0...bays * each + 1) {
			var t = i / (bays * each), x = alongX ? p.x0 + length * t : mx, y = alongX ? my : p.y0 + length * t;
			if (i % each == 0) {
				x = Math.max(p.x0 + .02, Math.min(p.x1 - .02, x));
				y = Math.max(p.y0 + .02, Math.min(p.y1 - .02, y));
				mesh.box(p.topTex, p.sideTex, x - .1, y - .1, base, x + .1, y + .1, top + .07, shade);
			} else baluster(mesh, p.sideTex, x, y, base + .1, top - .1, shade);
		}
	}

	public static function ironRail(mesh:WorldMesh, p:Prop, base:Float, shade:Float):Void {
		var alongX = p.x1 - p.x0 > p.y1 - p.y0, length = alongX ? p.x1 - p.x0 : p.y1 - p.y0;
		var mx = (p.x0 + p.x1) / 2, my = (p.y0 + p.y1) / 2, top = p.height;
		function bar(half:Float, z0:Float, z1:Float, tex:String)
			if (alongX) mesh.box(tex, tex, p.x0, my - half, z0, p.x1, my + half, z1, shade);
			else mesh.box(tex, tex, mx - half, p.y0, z0, mx + half, p.y1, z1, shade);
		bar(.045, top - .06, top, p.topTex);
		bar(.018, base + .1, base + .13, p.sideTex);
		bar(.018, top - .2, top - .17, p.sideTex);
		var count = Std.int(Math.max(1, Math.round(length / .15)));
		for (i in 0...count + 1) {
			var t = i / count, x = alongX ? p.x0 + length * t : mx, y = alongX ? my : p.y0 + length * t, r = i % 8 == 0 ? .026 : .013;
			turned(mesh, p.sideTex, x, y, [{r: r, z: top - .05}, {r: r, z: base}], 4, shade);
		}
	}

	public static function roundTable(mesh:WorldMesh, x:Float, y:Float, z0:Float, z1:Float, r:Float, top:String, foot:String, shade:Float):Void {
		turned(mesh, top, x, y, [{r: 0, z: z1}, {r: r - .02, z: z1}, {r: r, z: z1 - .02}, {r: r - .01, z: z1 - .06}, {r: 0, z: z1 - .06}], 20, shade);
		turned(mesh, foot, x, y, [{r: .16, z: z1 - .06}, {r: .06, z: z1 - .16}, {r: .08, z: z0 + (z1 - z0) * .5}, {r: .05, z: z0 + .2}, {r: r * .55, z: z0 + .07},
			{r: r * .6, z: z0}], 10, shade);
	}

	/** Balls, cooking pots and skittles: little things that boxes can't stand in for. **/
	public static function small(mesh:WorldMesh, kind:String, x:Float, y:Float, z0:Float, z1:Float, r:Float, tex:String, shade:Float):Void {
		var h = z1 - z0;
		inline function p(out:Float, up:Float) return {r: r * out, z: z0 + h * up};
		switch kind {
			case "ball": turned(mesh, tex, x, y, [for (i in 0...7) p(Math.sin(Math.PI * i / 6), .5 + .5 * Math.cos(Math.PI * i / 6))], 10, shade);
			case "skittle":
				turned(mesh, tex, x, y, [p(0, 1), p(.45, .97), p(.55, .88), p(.4, .76), p(.42, .7), p(.95, .4), p(1, .28), p(.62, 0)], 10, shade);
			default:
				// A lidded pot with a brass knob and two handles.
				turned(mesh, tex, x, y, [p(.12, .9), p(.95, .8), p(1, .76), p(.96, .7), p(.96, .06), p(.85, 0)], 14, shade);
				turned(mesh, "brass", x, y, [p(0, 1), p(.14, .98), p(.16, .92), p(.08, .88)], 8, shade);
				for (side in [-1, 1]) mesh.box("brass", "brass", x + side * r * 1.08 - .025, y - .05, z0 + h * .55, x + side * r * 1.08 + .025, y + .05, z0 + h * .62, shade);
		}
	}

	/** A wax candle with a run of drips under its rim. **/
	public static function candle(mesh:WorldMesh, x:Float, y:Float, z0:Float, z1:Float, r:Float, tex:String, shade:Float):Void
		turned(mesh, tex, x, y, [{r: 0, z: z1 - .004}, {r: r * .8, z: z1}, {r: r * .92, z: z1 - .012}, {r: r * .8, z: z1 - .05}, {r: r, z: z0}], 7, shade - 1);

	/** A shallow dish on a foot, to catch the wax. **/
	public static function dish(mesh:WorldMesh, x:Float, y:Float, z0:Float, z1:Float, r:Float, tex:String, shade:Float):Void {
		var h = z1 - z0;
		inline function p(out:Float, up:Float) return {r: r * out, z: z0 + h * up};
		turned(mesh, tex, x, y, [p(0, .55), p(.72, .55), p(.94, 1), p(1, .94), p(.78, .32), p(.62, .22), p(.7, 0)], 12, shade);
	}

	/** A three-armed candlestick along the longer side of its box: metal in the top texture, candles in the side texture, flames included. **/
	public static function candelabra(mesh:WorldMesh, p:Prop, base:Float, shade:Float):Void {
		var alongX = p.x1 - p.x0 >= p.y1 - p.y0, reach = (alongX ? p.x1 - p.x0 : p.y1 - p.y0) / 2 - .04, h = p.height - base;
		var x = (p.x0 + p.x1) / 2, y = (p.y0 + p.y1) / 2, metal = p.topTex;
		inline function up(t:Float) return base + h * t;
		turned(mesh, metal, x, y, [{r: .012, z: up(.6)}, {r: .03, z: up(.55)}, {r: .014, z: up(.5)}, {r: .017, z: up(.36)}, {r: .038, z: up(.3)}, {r: .016, z: up(.24)},
			{r: .022, z: up(.12)}, {r: .06, z: up(.07)}, {r: .095, z: up(.035)}, {r: .1, z: base}], 10, shade);
		// The arms dip and rise in three straight pieces each.
		inline function arm(a0:Float, a1:Float, z0:Float, z1:Float) {
			var lo = Math.min(a0, a1), hi = Math.max(a0, a1);
			if (alongX) mesh.box(metal, metal, x + lo, y - .011, z0, x + hi, y + .011, z1, shade);
			else mesh.box(metal, metal, x - .011, y + lo, z0, x + .011, y + hi, z1, shade);
		}
		for (side in [-1, 1]) {
			arm(side * .01, side * reach * .55, up(.42), up(.42) + .022);
			arm(side * reach * .5, side * (reach * .5 + .022), up(.42), up(.5));
			arm(side * reach * .5, side * (reach + .011), up(.5) - .022, up(.5));
			arm(side * (reach - .011), side * (reach + .011), up(.5) - .022, up(.56));
		}
		for (i in -1...2) {
			var cx = alongX ? x + i * reach : x, cy = alongX ? y : y + i * reach, foot = up(i == 0 ? .6 : .56), wax = up(i == 0 ? .9 : .84);
			dish(mesh, cx, cy, foot, foot + .03, .042, metal, shade);
			candle(mesh, cx, cy, foot + .015, wax, .015, p.sideTex, shade);
			flame(mesh, cx, cy, wax, wax + .085, .019);
		}
	}

	/** A candle flame: a pointed bud showing the middle of the painted glow. **/
	public static function flame(mesh:WorldMesh, x:Float, y:Float, z0:Float, z1:Float, r:Float):Void {
		var b = mesh.get("flame"), sides = 6;
		var rings = [{r: .001, up: 1.0, v: .08}, {r: .5, up: .66, v: .26}, {r: 1, up: .3, v: .52}, {r: .7, up: .1, v: .74}, {r: .1, up: 0, v: .93}];
		inline function at(i:Int, j:Int) {
			var a = i * Math.PI * 2 / sides, ring = rings[j];
			return new Point(x + Math.cos(a) * r * ring.r, y + Math.sin(a) * r * ring.r, z0 + (z1 - z0) * ring.up);
		}
		for (j in 0...rings.length - 1) for (i in 0...sides) {
			var u0 = i % 2 == 0 ? .3 : .5, u1 = i % 2 == 0 ? .5 : .7, a = (i + .5) * Math.PI * 2 / sides;
			b.quad(at(i, j), at(i + 1, j), at(i + 1, j + 1), at(i, j + 1), new UV(u0, rings[j].v), new UV(u1, rings[j].v), new UV(u1, rings[j + 1].v),
				new UV(u0, rings[j + 1].v), new Point(Math.cos(a), Math.sin(a), 0), -30);
		}
	}

	/** A library globe: the map goes once round it, pole to pole, turned a little on its axis. **/
	public static function globe(mesh:WorldMesh, x:Float, y:Float, z0:Float, z1:Float, shade:Float):Void {
		var r = .48, c = z1 - r, map = mesh.get("globeMap"), rows = 8, columns = 20;
		inline function at(i:Int, j:Int) {
			var a = i * Math.PI * 2 / columns, b = j * Math.PI / rows;
			return new Point(x + r * Math.sin(b) * Math.cos(a), y + r * Math.sin(b) * Math.sin(a), c + r * Math.cos(b));
		}
		inline function uv(i:Int, j:Int) return new UV(i / columns, j / rows);
		var light = map.light == null ? 0 : map.light(x, y, z1 + .2);
		for (j in 0...rows) for (i in 0...columns) {
			var a = (i + .5) * Math.PI * 2 / columns;
			map.quad(at(i, j), at(i + 1, j), at(i + 1, j + 1), at(i, j + 1), uv(i, j), uv(i + 1, j), uv(i + 1, j + 1), uv(i, j + 1),
				new Point(Math.cos(a), Math.sin(a), 0), shade - light + j * .7);
		}
		turned(mesh, "brass", x, y, [{r: r + .1, z: c + .03}, {r: r + .1, z: c - .03}, {r: r + .02, z: c - .03}], 16, shade);
		turned(mesh, "banisterWood", x, y, [{r: .1, z: c - r + .03}, {r: .05, z: c - r - .1}, {r: .08, z: z0 + .15}, {r: .38, z: z0 + .06}, {r: .4, z: z0}], 10, shade);
	}
}
