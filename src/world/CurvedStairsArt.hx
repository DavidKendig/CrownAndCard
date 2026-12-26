// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import h3d.col.Point;
import h3d.prim.UV;
import render.MeshBuilder;

/**
	The Entrance Hall's twin stairs as they're seen (§4.2): ivory marble treads
	under a deep red carpet, between a panelled string and the damask round
	wall, a marble balustrade with a mahogany rail sweeping from one foot to the
	other, and the landing over the lower door. Collision for all of it is in
	world.CurvedStairs.
**/
class CurvedStairsArt {
	/** The carpet's edges, as distances from the circle's center. **/
	static inline var CARPET0 = 10.15;

	static inline var CARPET1 = 12.35;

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
	function deck(tex:String, r0:Float, r1:Float, a0:Float, a1:Float, z:Float, up = true, bias = 0.0):Void {
		var span = mesh.span(tex);
		inline function uv(p:Point) return new UV(p.x / span[0], -p.y / span[1]);
		var a = at(r0, a0, z), b = at(r1, a0, z), c = at(r1, a1, z), d = at(r0, a1, z);
		face(tex, a, b, c, d, uv(a), uv(b), uv(c), uv(d), new Point(0, 0, up ? 1 : -1), bias);
	}

	/** A piece of the stair carpet: `v0` and `v1` are meters from the foot of the flight. **/
	function carpet(a:Point, b:Point, c:Point, d:Point, v0:Float, v1:Float, n:Point, bias = 0.0):Void {
		var span = mesh.span("carpet"), w = (CARPET1 - CARPET0) / 2 / span[0];
		face("carpet", a, b, c, d, new UV(-w, -v1 / span[1]), new UV(w, -v1 / span[1]), new UV(w, -v0 / span[1]), new UV(-w, -v0 / span[1]), n, bias);
	}

	/**
		An upright piece of a cylinder, its lower and upper edges running from one
		height to another. `drop` tells how far down its texture a height is, in
		meters. A texture goes along the half circle a whole number of times.
	**/
	function skin(tex:String, r:Float, a0:Float, a1:Float, low0:Float, low1:Float, high0:Float, high1:Float, drop:(z:Float, t:Float) -> Float, inward:Bool,
			bias = 0.0):Void {
		var mid = (a0 + a1) / 2, k = inward ? -1 : 1, n = new Point(k * Math.cos(mid), k * Math.sin(mid), 0), span = mesh.span(tex);
		var turns = Math.max(1, Math.round(Math.PI * r / span[0])) / Math.PI, u0 = k * a0 * turns, u1 = k * a1 * turns;
		inline function v(z:Float, t:Float) return drop(z, t) / span[1];
		face(tex, at(r, a0, high0), at(r, a1, high1), at(r, a1, low1), at(r, a0, low0), new UV(u0, v(high0, 0)), new UV(u1, v(high1, 1)), new UV(u1, v(low1, 1)),
			new UV(u0, v(low0, 0)), n, bias + 1 + Math.cos(mid) * (inward ? 1 : -1));
	}

	/** A curved bar of rectangular section following the ramp from `h0` to `h1`. **/
	function bar(tex:String, r0:Float, r1:Float, a0:Float, a1:Float, h0:Float, h1:Float, below:Float, above:Float, bias = 0.0):Void {
		// Mouldings run along the curve.
		var span = mesh.span(tex), run = (r0 + r1) / 2;
		inline function uv(p:Point) {
			var x = p.x - cx, y = p.y - cy;
			return new UV(Math.atan2(y, x) * run / span[0], (Math.sqrt(x * x + y * y) - r0) / span[1]);
		}
		var a = at(r0, a0, h0 + above), b = at(r1, a0, h0 + above), c = at(r1, a1, h1 + above), d = at(r0, a1, h1 + above);
		face(tex, a, b, c, d, uv(a), uv(b), uv(c), uv(d), new Point(0, 0, 1), bias);
		var fall = (z:Float, t:Float) -> (t == 0 ? h0 : h1) + above - z;
		skin(tex, r0, a0, a1, h0 + below, h1 + below, h0 + above, h1 + above, fall, true, bias);
		skin(tex, r1, a0, a1, h0 + below, h1 + below, h0 + above, h1 + above, fall, false, bias);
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
			bar("banisterWood", inner, inner + .24, angle(t0), angle(t1), height(t0), height(t1), CurvedStairs.RAIL - .13, CurvedStairs.RAIL, -1);
			bar("banisterWood", inner - .035, inner + .275, angle(t0), angle(t1), height(t0), height(t1), CurvedStairs.RAIL - .05, CurvedStairs.RAIL - .01, -1);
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
			// Marble either side of the carpet; the pieces also let light fall across a tread.
			var front = new Point(Math.sin(a) * (head > foot ? 1 : -1), -Math.cos(a) * (head > foot ? 1 : -1), 0), lip = foot < head ? .003 : -.003;
			var edges = [inner, CARPET0, (CARPET0 + CARPET1) / 2, CARPET1, outer], stone = mesh.span("stairMarble");
			for (k in 0...edges.length - 1) {
				var r0 = edges[k], r1 = edges[k + 1];
				deck("stairMarble", r0, r1, a, b, z, true, 2);
				face("stairMarble", at(r0, a, z), at(r1, a, z), at(r1, a, below), at(r0, a, below), new UV(r0 / stone[0], i * .37), new UV(r1 / stone[0], i * .37),
					new UV(r1 / stone[0], i * .37 + rise / n / stone[1]), new UV(r0 / stone[0], i * .37 + rise / n / stone[1]), front, 5);
			}
			// The carpet covers tread and riser, held by a brass rod at the back of each step.
			var tread = Math.abs(b - a) * (CARPET0 + CARPET1) / 2, step = rise / n, run = i * (tread + step), over = .012;
			carpet(at(CARPET0, b, z + over), at(CARPET1, b, z + over), at(CARPET1, a - lip, z + over), at(CARPET0, a - lip, z + over), run + step, run + step + tread,
				new Point(0, 0, 1), 1);
			carpet(at(CARPET0, a - lip, z + over), at(CARPET1, a - lip, z + over), at(CARPET1, a - lip, below), at(CARPET0, a - lip, below), run, run + step, front, 4);
			deck("brass", CARPET0 - .08, CARPET1 + .08, a - lip * 1.5, a - lip * 3.5, below + .03, true, 1);
			var rod = a - lip * 3.5;
			face("brass", at(CARPET0 - .08, rod, below + .03), at(CARPET1 + .08, rod, below + .03), at(CARPET1 + .08, rod, below + .004), at(CARPET0 - .08, rod, below + .004),
				new UV(0, 0), new UV(2.4, 0), new UV(2.4, .03), new UV(0, .03), front, 2);
			var lo = Math.min(a, b), hi = Math.max(a, b);
			var z0 = lo == a ? below : z, z1 = lo == a ? z : below;
			// The string below the balustrade: wainscot from the floor, cut off by the slope.
			skin("damask", inner, lo, hi, 0, 0, Math.min(3, z0), Math.min(3, z1), (z, t) -> 3 - z, true);
			if (Math.max(z0, z1) > 3) skin("damaskUpper", inner, lo, hi, Math.min(3, z0), Math.min(3, z1), z0, z1, (z, t) -> 3 - z, true);
			// The round wall: its wainscot climbs with the stairs.
			skin("damask", outer, lo, hi, z0, z1, Math.min(top, z0 + 3), Math.min(top, z1 + 3), (z, t) -> 3 - (z - (t == 0 ? z0 : z1)), true, 1);
			skin("damaskUpper", outer, lo, hi, Math.min(top, z0 + 3), Math.min(top, z1 + 3), top, top, (z, t) -> top - z, true, 1);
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
				for (z in [rise, soffit]) {
					var tex = z == rise ? "marble" : "coffer", span = mesh.span(tex);
					inline function uv(p:Point) return new UV(p.x / span[0], -p.y / span[1]);
					var p = at(r(f, a), a, z), q = at(r(g, a), a, z), s = at(r(g, b), b, z), t = at(r(f, b), b, z);
					face(tex, p, q, s, t, uv(p), uv(q), uv(s), uv(t), new Point(0, 0, z == rise ? 1 : -1), z == rise ? 0 : 2);
				}
			}
			// The carpet carries on along the landing from one flight to the other.
			var span = mesh.span("carpet"), run = (CARPET0 + CARPET1) / 2, c0 = CARPET0, c1 = CARPET1, over = rise + .012;
			face("carpet", at(c0, a, over), at(c1, a, over), at(c1, b, over), at(c0, b, over), new UV(0, a * run / span[1]), new UV((c1 - c0) / span[0], a * run / span[1]),
				new UV((c1 - c0) / span[0], b * run / span[1]), new UV(0, b * run / span[1]), new Point(0, 0, 1), 0);
			skin("creamStone", inner, a, b, soffit - .02, soffit - .02, rise, rise, (z, t) -> rise - z, true, 1);
			bar("creamStone", inner - .1, inner + .1, a, b, soffit, soffit, -.03, .1, 1);
		}
		// The ends of the flights, either side of the passage, and the walls beside the upper door.
		for (a in [east, west]) {
			var away = a == east ? 1 : -1, n = new Point(-Math.sin(a) * away, Math.cos(a) * away, 0), end = back(a);
			var wall = mesh.span("damask"), high = mesh.span("damaskUpper"), cap = mesh.span("creamStone");
			for (k in 0...3) {
				var r0 = inner + (end - inner) * k / 3, r1 = inner + (end - inner) * (k + 1) / 3;
				face("damask", at(r0, a, 3), at(r1, a, 3), at(r1, a, 0), at(r0, a, 0), new UV(r0 / wall[0], 0), new UV(r1 / wall[0], 0), new UV(r1 / wall[0], 1),
					new UV(r0 / wall[0], 1), n, 1);
				face("damaskUpper", at(r0, a, soffit), at(r1, a, soffit), at(r1, a, 3), at(r0, a, 3), new UV(r0 / high[0], (3 - soffit) / high[1]),
					new UV(r1 / high[0], (3 - soffit) / high[1]), new UV(r1 / high[0], 0), new UV(r0 / high[0], 0), n, 1);
			}
			face("creamStone", at(outer, a, top), at(end, a, top), at(end, a, rise), at(outer, a, rise), new UV(0, 0), new UV((end - outer) / cap[0], 0),
				new UV((end - outer) / cap[0], (top - rise) / cap[1]), new UV(0, (top - rise) / cap[1]), n, 1);
		}
		// Posts where the balustrade starts and where it meets the landing.
		for (a in [.012, Math.PI - .012, east, west]) {
			var z = a == east || a == west ? rise : 0., p = at(inner + .12, a, z);
			mesh.box("banisterWood", "banisterWood", p.x - .2, p.y - .2, z, p.x + .2, p.y + .2, z + 1.16, shade - 1);
			mesh.box("banisterWood", "banisterWood", p.x - .25, p.y - .25, z + 1.16, p.x + .25, p.y + .25, z + 1.24, shade - 1);
		}
	}
}
