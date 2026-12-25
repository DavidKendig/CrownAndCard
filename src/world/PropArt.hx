// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import art.WorldTextures;
import world.GridMap.Prop;

/** The shapes behind props with a `kind`: columns, balustrades, railings, round tables. **/
class PropArt {
	/** A column with a base and capital; anything under a meter tall is a stool. **/
	public static function column(mesh:WorldMesh, x:Float, y:Float, z0:Float, z1:Float, r:Float, shaft:String, trim:String, shade:Float):Void {
		if (z1 - z0 < 1) {
			mesh.get(shaft).lathe(x, y, [{r: .22 * r, z: z1 - .1}, {r: .22 * r, z: z0 + .06}, {r: .85 * r, z: z0 + .03}, {r: .85 * r, z: z0}], 8, shade);
			mesh.get(trim).lathe(x, y, [{r: 0, z: z1}, {r: r * .85, z: z1}, {r: r, z: z1 - .04}, {r: r * .9, z: z1 - .11}, {r: 0, z: z1 - .11}], 10, shade);
			return;
		}
		var s = WorldTextures.span(shaft), h = z1 - z0;
		// Taller columns are lit in pieces, so the ones by a lamp fade upward.
		var pieces = Std.int(Math.max(2, Math.round(h / 1.5))), foot = z0 + r * 1.3, head = z1 - r * 1.5;
		mesh.get(shaft).lathe(x, y, [for (i in 0...pieces + 1) {r: r * (.86 + .14 * i / pieces), z: head + (foot - head) * i / pieces}], 14, shade, s[0], s[1]);
		mesh.get(trim).lathe(x, y, [{r: r, z: foot + .02}, {r: r * 1.12, z: foot - r * .12}, {r: r * 1.12, z: foot - r * .4}, {r: r * 1.28, z: foot - r * .55},
			{r: r * 1.28, z: z0 + r * .4}], 14, shade);
		mesh.box(trim, trim, x - r * 1.4, y - r * 1.4, z0, x + r * 1.4, y + r * 1.4, z0 + r * .42, shade);
		mesh.get(trim).lathe(x, y, [{r: r * 1.4, z: z1 - r * .35}, {r: r * 1.3, z: z1 - r * .55}, {r: r * .95, z: head + r * .3}, {r: r * 1.02, z: head + r * .12},
			{r: r * .87, z: head - .02}], 14, shade);
		mesh.box(trim, trim, x - r * 1.45, y - r * 1.45, z1 - r * .36, x + r * 1.45, y + r * 1.45, z1, shade);
	}

	/** The turned profile shared by every baluster, from `z0` to `z1`. **/
	public static function baluster(mesh:WorldMesh, tex:String, x:Float, y:Float, z0:Float, z1:Float, shade:Float, k = 1.0):Void {
		var h = z1 - z0;
		inline function p(r:Float, t:Float) return {r: r * k, z: z0 + h * t};
		mesh.get(tex).lathe(x, y, [p(.062, 1), p(.062, .9), p(.032, .84), p(.045, .62), p(.075, .34), p(.06, .2), p(.034, .13), p(.066, .09), p(.066, 0)], 6, shade);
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
			mesh.get(p.sideTex).lathe(x, y, [{r: r, z: top - .05}, {r: r, z: base}], 4, shade);
		}
	}

	public static function roundTable(mesh:WorldMesh, x:Float, y:Float, z0:Float, z1:Float, r:Float, top:String, foot:String, shade:Float):Void {
		mesh.get(top).lathe(x, y, [{r: 0, z: z1}, {r: r - .02, z: z1}, {r: r, z: z1 - .02}, {r: r - .01, z: z1 - .06}, {r: 0, z: z1 - .06}], 20, shade);
		mesh.get(foot).lathe(x, y, [{r: .16, z: z1 - .06}, {r: .06, z: z1 - .16}, {r: .08, z: z0 + (z1 - z0) * .5}, {r: .05, z: z0 + .2}, {r: r * .55, z: z0 + .07},
			{r: r * .6, z: z0}], 10, shade);
	}

	public static function globe(mesh:WorldMesh, x:Float, y:Float, z0:Float, z1:Float, shade:Float):Void {
		var r = .48, c = z1 - r, rings = [for (i in 0...9) {r: r * Math.sin(Math.PI * i / 8), z: c + r * Math.cos(Math.PI * i / 8)}];
		mesh.get("greenMarble").lathe(x, y, rings, 16, shade, 2, 2);
		mesh.get("brass").lathe(x, y, [{r: r + .1, z: c + .03}, {r: r + .1, z: c - .03}, {r: r + .02, z: c - .03}], 16, shade);
		mesh.get("banisterWood").lathe(x, y, [{r: .1, z: c - r + .03}, {r: .05, z: c - r - .1}, {r: .08, z: z0 + .15}, {r: .38, z: z0 + .06}, {r: .4, z: z0}], 10, shade);
	}
}
