// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import h3d.col.Point;
import h3d.prim.UV;
import render.MeshBuilder;

/**
	The Entrance Hall's twin stairs as they're seen (§4.2): dark marble treads
	between a cream string and the round wall, a stone balustrade sweeping from
	one foot to the other, and the landing over the lower door. Collision for
	all of it is in world.CurvedStairs.
**/
class CurvedStairsArt {
	final mesh:WorldMesh;
	final cx:Float;
	final cy:Float;
	final top:Float;
	final shade:Float;

	public static function build(map:GridMap, mesh:WorldMesh, x:Float, y:Float):Void {
		var hall = map.sectorAtWorld(x, y);
		if (hall == null) return;
		mesh.enter(map, hall);
		new CurvedStairsArt(mesh, x, y, hall.ceilZ, hall.shade).draw();
	}

	function new(mesh:WorldMesh, cx:Float, cy:Float, top:Float, shade:Float) {
		this.mesh = mesh;
		this.cx = cx;
		this.cy = cy;
		this.top = top;
		this.shade = shade;
	}

	inline function at(r:Float, a:Float, z:Float):Point return new Point(cx + r * Math.cos(a), cy + r * Math.sin(a), z);

	/** A quad with light read at each corner, a little way along its normal. **/
	function face(tex:String, a:Point, b:Point, c:Point, d:Point, ua:UV, ub:UV, uc:UV, ud:UV, n:Point, bias = 0.0):Void {
		var b0 = mesh.get(tex), s = shade + bias;
		if (b0.light == null) {
			b0.quad(a, b, c, d, ua, ub, uc, ud, n, s);
			return;
		}
		inline function lit(p:Point) return s - b0.light(p.x + n.x * .15, p.y + n.y * .15, p.z + n.z * .15);
		b0.quadLit(a, b, c, d, ua, ub, uc, ud, n, lit(a), lit(b), lit(c), lit(d));
	}

	/** A horizontal piece of ring. **/
	function deck(tex:String, r0:Float, r1:Float, a0:Float, a1:Float, z:Float, span:Float, up = true, bias = 0.0):Void {
		inline function uv(p:Point) return new UV((p.x - cx) / span, -(p.y - cy) / span);
		var a = at(r0, a0, z), b = at(r1, a0, z), c = at(r1, a1, z), d = at(r0, a1, z);
		face(tex, a, b, c, d, uv(a), uv(b), uv(c), uv(d), new Point(0, 0, up ? 1 : -1), bias);
	}

	/** An upright piece of a cylinder, its lower and upper edges running from one height to another. **/
	function skin(tex:String, r:Float, a0:Float, a1:Float, low0:Float, low1:Float, high0:Float, high1:Float, v:(z:Float, t:Float) -> Float, span:Float, inward:Bool,
			bias = 0.0):Void {
		var mid = (a0 + a1) / 2, k = inward ? -1 : 1, n = new Point(k * Math.cos(mid), k * Math.sin(mid), 0);
		var u0 = a0 * r / span, u1 = a1 * r / span;
		face(tex, at(r, a0, high0), at(r, a1, high1), at(r, a1, low1), at(r, a0, low0), new UV(u0, v(high0, 0)), new UV(u1, v(high1, 1)), new UV(u1, v(low1, 1)),
			new UV(u0, v(low0, 0)), n, bias + 1 + Math.cos(mid) * (inward ? 1 : -1));
	}

	/** A curved bar of rectangular section following the ramp from `h0` to `h1`. **/
	function bar(tex:String, r0:Float, r1:Float, a0:Float, a1:Float, h0:Float, h1:Float, below:Float, above:Float, bias = 0.0):Void {
		inline function uv(p:Point) return new UV(p.x - cx, -(p.y - cy));
		var a = at(r0, a0, h0 + above), b = at(r1, a0, h0 + above), c = at(r1, a1, h1 + above), d = at(r0, a1, h1 + above);
		face(tex, a, b, c, d, uv(a), uv(b), uv(c), uv(d), new Point(0, 0, 1), bias);
		var flat = (z:Float, t:Float) -> -z;
		skin(tex, r0, a0, a1, h0 + below, h1 + below, h0 + above, h1 + above, flat, 1, true, bias);
		skin(tex, r1, a0, a1, h0 + below, h1 + below, h0 + above, h1 + above, flat, 1, false, bias);
		var e = at(r0, a0, h0 + below), f = at(r1, a0, h0 + below), g = at(r1, a1, h1 + below), h = at(r0, a1, h1 + below);
		face(tex, e, f, g, h, uv(e), uv(f), uv(g), uv(h), new Point(0, 0, -1), bias + 3);
	}

	/** Everything that repeats along the balustrade between two angles. **/
	function balustrade(a0:Float, a1:Float, z0:Float, z1:Float):Void {
		var inner = CurvedStairs.INNER, pieces = Std.int(Math.ceil((a1 - a0) * inner / .55));
		inline function height(t:Float) return z0 + (z1 - z0) * t;
		inline function angle(t:Float) return a0 + (a1 - a0) * t;
		for (i in 0...pieces) {
			var t0 = i / pieces, t1 = (i + 1) / pieces;
			bar("creamStone", inner - .06, inner + .3, angle(t0), angle(t1), height(t0), height(t1), -.12, .16);
			bar("creamStone", inner, inner + .24, angle(t0), angle(t1), height(t0), height(t1), CurvedStairs.RAIL - .13, CurvedStairs.RAIL, -1);
			bar("creamStone", inner - .035, inner + .275, angle(t0), angle(t1), height(t0), height(t1), CurvedStairs.RAIL - .05, CurvedStairs.RAIL - .01, -1);
		}
		var count = Std.int(Math.round((a1 - a0) * inner / .3));
		for (i in 0...count) {
			var t = (i + .5) / count, p = at(inner + .12, angle(t), height(t));
			PropArt.baluster(mesh, "creamStone", p.x, p.y, p.z + .14, p.z + CurvedStairs.RAIL - .12, shade - 1, 1.25);
		}
	}

	/** One flight, climbing from `foot` to `head` (radians). **/
	function flight(foot:Float, head:Float):Void {
		var inner = CurvedStairs.INNER, outer = CurvedStairs.OUTER, n = CurvedStairs.STEPS, rise = CurvedStairs.RISE;
		inline function angle(i:Float) return foot + (head - foot) * i / n;
		for (i in 0...n) {
			var a = angle(i), b = angle(i + 1), z = rise * (i + 1) / n, below = rise * i / n;
			// Three radial pieces, so light can fall across a tread.
			for (k in 0...3) {
				var r0 = inner + (outer - inner) * k / 3, r1 = inner + (outer - inner) * (k + 1) / 3;
				deck("greenMarble", r0, r1, a, b, z, 2, true, 2);
				var front = new Point(Math.sin(a) * (head > foot ? 1 : -1), -Math.cos(a) * (head > foot ? 1 : -1), 0);
				face("greenMarble", at(r0, a, z), at(r1, a, z), at(r1, a, below), at(r0, a, below), new UV(r0 / 2, 0), new UV(r1 / 2, 0),
					new UV(r1 / 2, .12), new UV(r0 / 2, .12), front, 5);
				// A thin pale nosing keeps the steps countable from below.
				var lip = foot < head ? .003 : -.003;
				deck("creamStone", r0, r1, a, a + lip, z + .004, 1, true, 3);
			}
			var lo = Math.min(a, b), hi = Math.max(a, b);
			var z0 = lo == a ? below : z, z1 = lo == a ? z : below;
			// The string below the balustrade: wainscot from the floor, cut off by the slope.
			var level = (z:Float, t:Float) -> (3 - z) / 3;
			skin("creamWall", inner, lo, hi, 0, 0, Math.min(3, z0), Math.min(3, z1), level, 3, true);
			if (Math.max(z0, z1) > 3) skin("creamUpper", inner, lo, hi, Math.min(3, z0), Math.min(3, z1), z0, z1, level, 3, true);
			// The round wall: its wainscot climbs with the stairs.
			skin("creamWall", outer, lo, hi, z0, z1, Math.min(top, z0 + 3), Math.min(top, z1 + 3), (z, t) -> 1 - (z - (t == 0 ? z0 : z1)) / 3, 3, true, 1);
			skin("creamUpper", outer, lo, hi, Math.min(top, z0 + 3), Math.min(top, z1 + 3), top, top, (z, t) -> (top - z) / 3, 3, true, 1);
		}
	}

	function draw():Void {
		var inner = CurvedStairs.INNER, outer = CurvedStairs.OUTER, rise = CurvedStairs.RISE, soffit = CurvedStairs.SOFFIT;
		var east = CurvedStairs.NORTH - CurvedStairs.LANDING, west = CurvedStairs.NORTH + CurvedStairs.LANDING;
		flight(0, east);
		flight(Math.PI, west);
		balustrade(0, east, 0, rise);
		balustrade(east, west, rise, rise);
		balustrade(west, Math.PI, rise, 0);
		// The landing runs back to the flat wall behind it.
		inline function back(a:Float) return outer / Math.cos(a - CurvedStairs.NORTH);
		var pieces = 12;
		for (i in 0...pieces) {
			var a = east + (west - east) * i / pieces, b = east + (west - east) * (i + 1) / pieces;
			for (k in 0...3) {
				var f = k / 3, g = (k + 1) / 3;
				inline function r(t:Float, angle:Float) return inner + (back(angle) - inner) * t;
				inline function uv(p:Point) return new UV((p.x - cx) / 2, -(p.y - cy) / 2);
				for (z in [rise, soffit]) {
					var p = at(r(f, a), a, z), q = at(r(g, a), a, z), s = at(r(g, b), b, z), t = at(r(f, b), b, z);
					face(z == rise ? "creamFloor" : "creamCoffer", p, q, s, t, uv(p), uv(q), uv(s), uv(t), new Point(0, 0, z == rise ? 1 : -1), z == rise ? 0 : 2);
				}
			}
			skin("creamStone", inner, a, b, soffit - .02, soffit - .02, rise, rise, (z, t) -> -z, 1, true, 1);
			bar("creamStone", inner - .1, inner + .1, a, b, soffit, soffit, -.03, .1, 1);
		}
		// The ends of the flights, either side of the passage, and the walls beside the upper door.
		for (a in [east, west]) {
			var away = a == east ? 1 : -1, n = new Point(-Math.sin(a) * away, Math.cos(a) * away, 0), end = back(a);
			for (k in 0...3) {
				var r0 = inner + (end - inner) * k / 3, r1 = inner + (end - inner) * (k + 1) / 3;
				face("creamWall", at(r0, a, 3), at(r1, a, 3), at(r1, a, 0), at(r0, a, 0), new UV(r0 / 3, 0), new UV(r1 / 3, 0), new UV(r1 / 3, 1), new UV(r0 / 3, 1), n, 1);
				face("creamUpper", at(r0, a, soffit), at(r1, a, soffit), at(r1, a, 3), at(r0, a, 3), new UV(r0 / 3, 0), new UV(r1 / 3, 0), new UV(r1 / 3, .4),
					new UV(r0 / 3, .4), n, 1);
			}
			face("creamStone", at(outer, a, top), at(end, a, top), at(end, a, rise), at(outer, a, rise), new UV(0, 0), new UV(end - outer, 0), new UV(end - outer, top - rise),
				new UV(0, top - rise), n, 1);
		}
		// Posts where the balustrade starts and where it meets the landing.
		for (a in [.012, Math.PI - .012, east, west]) {
			var z = a == east || a == west ? rise : 0., p = at(inner + .12, a, z);
			mesh.box("creamStone", "creamStone", p.x - .2, p.y - .2, z, p.x + .2, p.y + .2, z + 1.16, shade - 1);
			mesh.box("creamStone", "creamStone", p.x - .25, p.y - .25, z + 1.16, p.x + .25, p.y + .25, z + 1.24, shade - 1);
		}
	}
}
