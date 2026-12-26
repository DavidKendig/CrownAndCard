// SPDX-License-Identifier: AGPL-3.0-or-later
package render;

import h3d.col.Point;
import h3d.prim.UV;

/**
	Collects quads for one texture and turns them into a Heaps primitive.
	Each vertex carries its area's base shade in the color channel (read by
	BuildShader as `input.color.x`), then how fast it darkens with distance
	(`y`, relative to the shader's visibility) and its shelter from the storm's
	lightning (`z`, 1 = indoors).
**/
class MeshBuilder {
	final points:Array<Point> = [];
	final normals:Array<Point> = [];
	final uvs:Array<UV> = [];
	final colors:Array<Point> = [];

	/** Distance darkening for the quads added next, relative to the shader's. **/
	public var visibility = 1.0;

	/** 1 while adding surfaces that lightning can't reach. **/
	public var sheltered = 0.0;

	/** Bakes the map's lights into each vertex; null leaves lighting to the shader. **/
	public var light:Null<(x:Float, y:Float, z:Float) -> Float>;

	public function new() {}

	public var isEmpty(get, never):Bool;

	inline function get_isEmpty():Bool {
		return points.length == 0;
	}

	/**
		Adds a quad from four corners in order (a, b, c, d) with matching UVs.
		Winding doesn't matter: world materials draw both sides.
	**/
	public function quad(a:Point, b:Point, c:Point, d:Point, ua:UV, ub:UV, uc:UV, ud:UV, normal:Point, shade:Float):Void {
		vertex(a, ua, normal, shade);
		vertex(b, ub, normal, shade);
		vertex(c, uc, normal, shade);
		vertex(a, ua, normal, shade);
		vertex(c, uc, normal, shade);
		vertex(d, ud, normal, shade);
	}

	/** A quad with its own shade at each corner. **/
	public function quadLit(a:Point, b:Point, c:Point, d:Point, ua:UV, ub:UV, uc:UV, ud:UV, normal:Point, sa:Float, sb:Float, sc:Float, sd:Float):Void {
		vertex(a, ua, normal, sa);
		vertex(b, ub, normal, sb);
		vertex(c, uc, normal, sc);
		vertex(a, ua, normal, sa);
		vertex(c, uc, normal, sc);
		vertex(d, ud, normal, sd);
	}

	inline function vertex(p:Point, uv:UV, normal:Point, shade:Float):Void {
		points.push(p.clone());
		uvs.push(uv);
		normals.push(normal);
		colors.push(new Point(shade, visibility, sheltered));
	}

	/** Light reaching a surface point, read just off the surface so it doesn't sit inside its own wall. **/
	inline function lit(p:Point, n:Point):Float return light(p.x + n.x * .12, p.y + n.y * .12, p.z + n.z * .12);

	/**
		A flat rectangle from corner `o` along `du` and `dv` (its full edges), with
		texture coordinates running from (u0, v0) to (u1, v1). With baked light it's
		cut into pieces of `step` meters at most, so light can vary across it.
	**/
	public function rect(o:Point, du:Point, dv:Point, u0:Float, v0:Float, u1:Float, v1:Float, normal:Point, shade:Float, step = 1.6):Void {
		var nu = 1, nv = 1;
		if (light != null) {
			nu = Std.int(Math.max(1, Math.ceil(du.length() / step - .01)));
			nv = Std.int(Math.max(1, Math.ceil(dv.length() / step - .01)));
		}
		inline function at(i:Int, j:Int):Point {
			var a = i / nu, b = j / nv;
			return new Point(o.x + du.x * a + dv.x * b, o.y + du.y * a + dv.y * b, o.z + du.z * a + dv.z * b);
		}
		inline function uv(i:Int, j:Int):UV return new UV(u0 + (u1 - u0) * i / nu, v0 + (v1 - v0) * j / nv);
		var shades = [for (j in 0...nv + 1) for (i in 0...nu + 1) light == null ? shade : shade - lit(at(i, j), normal)];
		for (j in 0...nv) for (i in 0...nu) {
			var a = at(i, j), b = at(i + 1, j), c = at(i + 1, j + 1), d = at(i, j + 1);
			var ua = uv(i, j), ub = uv(i + 1, j), uc = uv(i + 1, j + 1), ud = uv(i, j + 1);
			var row = j * (nu + 1) + i, sa = shades[row], sb = shades[row + 1], sc = shades[row + nu + 2], sd = shades[row + nu + 1];
			vertex(a, ua, normal, sa);
			vertex(b, ub, normal, sb);
			vertex(c, uc, normal, sc);
			vertex(a, ua, normal, sa);
			vertex(c, uc, normal, sc);
			vertex(d, ud, normal, sd);
		}
	}

	/**
		A box whose texture repeats every `spanU` × `spanV` meters, lit through `rect`.
		With `topGrain` or `sideGrain` the texture turns so that it runs along the longer edge.
	**/
	public static function litBox(top:MeshBuilder, side:MeshBuilder, x0:Float, y0:Float, z0:Float, x1:Float, y1:Float, z1:Float, shade:Float,
			topU = 1., topV = 1., sideU = 1., sideV = 1., topGrain = false, sideGrain = false):Void {
		inline function p(x:Float, y:Float, z:Float) return new Point(x, y, z);
		var w = x1 - x0, d = y1 - y0, h = z1 - z0;
		function level(to:MeshBuilder, z:Float, up:Int, grain:Bool, u:Float, v:Float, shade:Float) {
			if (grain && d > w) to.rect(p(x0, y0, z), p(0, d, 0), p(w, 0, 0), y0 / u, x0 / v, y1 / u, x1 / v, p(0, 0, up), shade);
			else to.rect(p(x0, y1, z), p(w, 0, 0), p(0, -d, 0), x0 / u, -y1 / v, x1 / u, -y0 / v, p(0, 0, up), shade);
		}
		level(top, z1, 1, topGrain, topU, topV, shade);
		if (z0 > .3) level(side, z0, -1, sideGrain, sideU, sideV, shade + 4);
		function face(x:Float, y:Float, dx:Float, dy:Float, normal:Point, shade:Float) {
			var length = Math.abs(dx + dy);
			if (sideGrain && h > length * 1.2) side.rect(p(x + dx, y + dy, z1), p(0, 0, -h), p(-dx, -dy, 0), 0, 0, h / sideU, length / sideV, normal, shade);
			else side.rect(p(x, y, z1), p(dx, dy, 0), p(0, 0, -h), 0, 0, length / sideU, h / sideV, normal, shade);
		}
		face(x0, y0, w, 0, p(0, -1, 0), shade + 2);
		face(x1, y1, -w, 0, p(0, 1, 0), shade + 2);
		face(x0, y1, 0, -d, p(-1, 0, 0), shade + 1);
		face(x1, y0, 0, d, p(1, 0, 0), shade + 3);
	}

	/**
		A straight bar: the texture runs along its longest edge, repeating every
		`span` meters, and fits once across each side however thin that is.
	**/
	public static function bar(to:MeshBuilder, x0:Float, y0:Float, z0:Float, x1:Float, y1:Float, z1:Float, shade:Float, span:Float):Void {
		var w = x1 - x0, d = y1 - y0, h = z1 - z0;
		inline function p(x:Float, y:Float, z:Float) return new Point(x, y, z);
		/** One side: from corner `o`, `du` across and `dv` down. **/
		function side(o:Point, du:Point, dv:Point, normal:Point, shade:Float) {
			var across = du.length(), down = dv.length();
			if (down > across) to.rect(o, dv, du, 0, 0, down / span, 1, normal, shade);
			else to.rect(o, du, dv, 0, 0, across / span, 1, normal, shade);
		}
		side(p(x0, y1, z1), p(w, 0, 0), p(0, -d, 0), p(0, 0, 1), shade);
		if (z0 > .3) side(p(x0, y1, z0), p(w, 0, 0), p(0, -d, 0), p(0, 0, -1), shade + 4);
		side(p(x0, y0, z1), p(w, 0, 0), p(0, 0, -h), p(0, -1, 0), shade + 2);
		side(p(x1, y1, z1), p(-w, 0, 0), p(0, 0, -h), p(0, 1, 0), shade + 2);
		side(p(x0, y1, z1), p(0, -d, 0), p(0, 0, -h), p(-1, 0, 0), shade + 1);
		side(p(x1, y0, z1), p(0, d, 0), p(0, 0, -h), p(1, 0, 0), shade + 3);
	}

	/** Whether a box is long and thin enough to be a bar: a rail, a post, a rod. **/
	public static function thin(x0:Float, y0:Float, z0:Float, x1:Float, y1:Float, z1:Float):Bool {
		var edges = [x1 - x0, y1 - y0, z1 - z0];
		edges.sort((a, b) -> a < b ? -1 : a > b ? 1 : 0);
		return edges[1] <= .16 && edges[2] >= edges[1] * 2;
	}

	/**
		A profile of (radius, height) rings turned round an upright axis: columns,
		balusters, chess pieces. One side is in shadow.
	**/
	public function lathe(x:Float, y:Float, rings:Array<{r:Float, z:Float}>, segments:Int, shade:Float, spanU = 1., spanV = 1.):Void {
		var last = rings.length - 1, mid = (rings[0].z + rings[last].z) / 2, tall = Math.abs(rings[0].z - rings[last].z) > 1, widest = 0.;
		for (r in rings) widest = Math.max(widest, r.r);
		// Tall ones are lit ring by ring, so light fades along them.
		inline function shadeAt(z:Float) return light == null ? shade : shade - light(x, y, z);
		var whole = shadeAt(mid), run = 0.0;
		// Painted surfaces go round a whole number of times, so no seam shows, and stand the right way up whichever end comes first.
		var girth = Math.PI * 2 * widest / spanU, turns = light == null ? girth : Math.max(1, Math.round(girth)), down = light != null && rings[0].z >= rings[last].z ? 1 : -1;
		var shades = [for (r in rings) tall ? shadeAt(r.z) : whole];
		for (j in 0...last) {
			var p = rings[j], q = rings[j + 1];
			var next = run + Math.sqrt((q.r - p.r) * (q.r - p.r) + (q.z - p.z) * (q.z - p.z));
			for (i in 0...segments) {
				var a = i * Math.PI * 2 / segments, b = (i + 1) * Math.PI * 2 / segments;
				var ca = Math.cos(a), sa = Math.sin(a), cb = Math.cos(b), sb = Math.sin(b);
				var ua = i * turns / segments, ub = (i + 1) * turns / segments, face = 1.6 + 1.6 * Math.cos((a + b) / 2 - 2.2);
				var sp = shades[j] + face, sq = shades[j + 1] + face;
				quadLit(new Point(x + ca * p.r, y + sa * p.r, p.z), new Point(x + cb * p.r, y + sb * p.r, p.z), new Point(x + cb * q.r, y + sb * q.r, q.z),
					new Point(x + ca * q.r, y + sa * q.r, q.z), new UV(ua, down * run / spanV), new UV(ub, down * run / spanV), new UV(ub, down * next / spanV),
					new UV(ua, down * next / spanV), new Point(ca, sa, 0), sp, sp, sq, sq);
			}
			run = next;
		}
	}

	/** An axis-aligned box (tables, desks). `top` and `side` builders may be the same. **/
	public static function box(top:MeshBuilder, side:MeshBuilder, x0:Float, y0:Float, z0:Float, x1:Float, y1:Float, z1:Float, shade:Float):Void {
		inline function p(x, y, z)
			return new Point(x, y, z);
		inline function uv(u, v)
			return new UV(u, v);
		top.quad(p(x0, y0, z1), p(x1, y0, z1), p(x1, y1, z1), p(x0, y1, z1), uv(x0, -y0), uv(x1, -y0), uv(x1, -y1), uv(x0, -y1), p(0, 0, 1), shade);
		var h = z1 - z0;
		side.quad(p(x0, y0, z1), p(x1, y0, z1), p(x1, y0, z0), p(x0, y0, z0), uv(0, 0), uv(x1 - x0, 0), uv(x1 - x0, h), uv(0, h), p(0, -1, 0), shade+2);
		side.quad(p(x1, y1, z1), p(x0, y1, z1), p(x0, y1, z0), p(x1, y1, z0), uv(0, 0), uv(x1 - x0, 0), uv(x1 - x0, h), uv(0, h), p(0, 1, 0), shade+2);
		side.quad(p(x0, y1, z1), p(x0, y0, z1), p(x0, y0, z0), p(x0, y1, z0), uv(0, 0), uv(y1 - y0, 0), uv(y1 - y0, h), uv(0, h), p(-1, 0, 0), shade+1);
		side.quad(p(x1, y0, z1), p(x1, y1, z1), p(x1, y1, z0), p(x1, y0, z0), uv(0, 0), uv(y1 - y0, 0), uv(y1 - y0, h), uv(0, h), p(1, 0, 0), shade+3);
	}

	public function toPrimitive():h3d.prim.Polygon {
		var poly = new h3d.prim.Polygon(points);
		poly.normals = normals;
		poly.uvs = uvs;
		poly.colors = colors;
		return poly;
	}
}
