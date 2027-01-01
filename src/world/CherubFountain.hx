// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import h3d.col.Point;
import h3d.prim.UV;
import render.BuildShader;
import render.MeshBuilder;
import render.Palette;

/**
	The fountain in the middle of the drive: a wide basin, a bowl on a stem, and on top of that a stone cherub who relieves
	himself into it, after the Manneken Pis in Brussels. He's carved in the round from balls and tapered limbs, with a cloth
	knotted at his hip, and faces north, toward the front doors.

	Everything is measured from the middle of the basin, with +y the way he faces.
**/
class CherubFountain {
	static inline var SEGMENTS = 48;

	final mesh:WorldMesh;
	final x:Float;
	final y:Float;

	public final shaders:Array<BuildShader> = [];
	public final water:Array<BuildShader> = [];
	public final animate:Float->Void;

	final palette:Palette;
	final lut:h3d.mat.Texture;
	final parent:h3d.scene.Object;

	/** The stone goes into the world's own mesh, lit by the lamps around it. The water moves, so it has meshes of its own. **/
	public function new(mesh:WorldMesh, grounds:GridMap.Sector, palette:Palette, lut:h3d.mat.Texture, parent:h3d.scene.Object, x:Float, y:Float) {
		this.mesh = mesh;
		this.palette = palette;
		this.lut = lut;
		this.parent = parent;
		this.x = x;
		this.y = y;
		mesh.enterOutdoors(grounds);
		basin();
		cherub();
		animate = flow();
	}

	// --- Stone ---

	function stone():MeshBuilder
		return mesh.picture("cherub marble", () -> art.FoyerArt.texture(false, true, "materials/fountain-marble.png", palette, 256, 256));

	/** One face of stone, darker the more it looks away from the light. **/
	function face(a:Point, b:Point, c:Point, d:Point, ua:UV, ub:UV, uc:UV, ud:UV, n:Point, shade:Float):Void {
		inline function at(p:Point) return new Point(x + p.x, y + p.y, p.z);
		WorldMesh.face(stone(), at(a), at(b), at(c), at(d), ua, ub, uc, ud, n, shade + 5 * (.55 - (n.x * -.45 + n.y * .3 + n.z * .8)));
	}

	/** A profile turned round the middle. **/
	function turned(rings:Array<{r:Float, z:Float}>, shade:Float):Void {
		var run = 0.;
		for (j in 1...rings.length) {
			var p = rings[j - 1], q = rings[j], dr = q.r - p.r, dz = q.z - p.z, l = Math.sqrt(dr * dr + dz * dz), next = run + l;
			for (i in 0...SEGMENTS) {
				var a = i * Math.PI * 2 / SEGMENTS, b = (i + 1) * Math.PI * 2 / SEGMENTS, m = (a + b) / 2;
				inline function at(r:Float, z:Float, t:Float) return new Point(r * Math.cos(t), r * Math.sin(t), z);
				// The rings run from the outside at the bottom, up and in.
				var n = new Point(Math.cos(m) * dz / l, Math.sin(m) * dz / l, -dr / l);
				var round = Math.max(1, Math.round(Math.PI * 2 * Math.max(p.r, q.r))) / SEGMENTS;
				face(at(p.r, p.z, a), at(p.r, p.z, b), at(q.r, q.z, b), at(q.r, q.z, a), new UV(i * round, run), new UV((i + 1) * round, run), new UV((i + 1) * round, next),
					new UV(i * round, next), n, shade);
			}
			run = next;
		}
	}

	function basin():Void {
		var r = FrontDrive.BASIN, top = FrontDrive.BASIN_RIM;
		turned([{r: r - .06, z: -.05}, {r: r - .06, z: .14}, {r: r - .2, z: .2}, {r: r - .2, z: top - .16}, {r: r, z: top - .1}, {r: r, z: top}, {r: r - .42, z: top}, {r: r - .42, z: .1}, {r: 0, z: .1}], 7);
		turned([{r: 1.05, z: .08}, {r: 1.05, z: .3}, {r: .62, z: .42}, {r: .42, z: .9}, {r: .48, z: 1.3}, {r: 1.1, z: 1.52}, {r: CherubStream.BOWL, z: 1.78}, {r: CherubStream.BOWL + .06, z: 1.92}, {r: CherubStream.BOWL - .1, z: 1.95},
			{r: CherubStream.BOWL - .16, z: 1.76}, {r: .5, z: 1.7}], 7);
		turned([{r: .5, z: 1.66}, {r: .42, z: 1.95}, {r: .36, z: 2.2}, {r: .5, z: 2.36}, {r: .56, z: 2.42}, {r: .56, z: CherubStream.STAND}, {r: 0, z: CherubStream.STAND}], 7);
	}

	/** A ball, squashed or stretched along each axis. **/
	function ball(cx:Float, cy:Float, cz:Float, rx:Float, ry:Float, rz:Float, shade = 7., around = 10, rows = 7):Void {
		inline function dir(i:Int, j:Int):Point {
			var a = i * Math.PI * 2 / around, b = j * Math.PI / rows;
			return new Point(Math.sin(b) * Math.cos(a), Math.sin(b) * Math.sin(a), Math.cos(b));
		}
		for (j in 0...rows) for (i in 0...around) {
			inline function at(i:Int, j:Int):Point {
				var d = dir(i, j);
				return new Point(cx + d.x * rx, cy + d.y * ry, cz + d.z * rz);
			}
			var a = (i + .5) * Math.PI * 2 / around, b = (j + .5) * Math.PI / rows, n = new Point(Math.sin(b) * Math.cos(a) / rx, Math.sin(b) * Math.sin(a) / ry, Math.cos(b) / rz);
			n.normalize();
			inline function uv(i:Int, j:Int) return new UV(cx + i * .09, cz + j * .09);
			face(at(i, j), at(i + 1, j), at(i + 1, j + 1), at(i, j + 1), uv(i, j), uv(i + 1, j), uv(i + 1, j + 1), uv(i, j + 1), n, shade);
		}
	}

	/** A limb from one joint to the next, thicker at one end. **/
	function limb(a:Point, b:Point, ra:Float, rb:Float, shade = 7.):Void {
		var along = b.sub(a), l = along.length(), sides = 9;
		along.normalize();
		var side = Math.abs(along.z) > .9 ? new Point(1, 0, 0) : new Point(0, 0, 1), u = along.cross(side);
		u.normalize();
		var v = along.cross(u);
		for (i in 0...sides) {
			inline function at(p:Point, r:Float, i:Int):Point {
				var t = i * Math.PI * 2 / sides, c = Math.cos(t) * r, s = Math.sin(t) * r;
				return new Point(p.x + u.x * c + v.x * s, p.y + u.y * c + v.y * s, p.z + u.z * c + v.z * s);
			}
			var t = (i + .5) * Math.PI * 2 / sides, n = new Point(u.x * Math.cos(t) + v.x * Math.sin(t), u.y * Math.cos(t) + v.y * Math.sin(t), u.z * Math.cos(t) + v.z * Math.sin(t));
			face(at(a, ra, i), at(a, ra, i + 1), at(b, rb, i + 1), at(b, rb, i), new UV(i * .1, 0), new UV((i + 1) * .1, 0), new UV((i + 1) * .1, l), new UV(i * .1, l), n, shade);
		}
	}

	/** Chubby, curly and winged, leaning back a little with one hand on his hip. **/
	function cherub():Void {
		var z = CherubStream.STAND;
		inline function p(px:Float, py:Float, pz:Float) return new Point(px, py, z + pz);
		// A rock to stand on.
		ball(0, 0, z + .02, .46, .42, .12, 8, 9, 5);
		for (s in [-1, 1]) {
			// Legs a little apart, knees dimpled, feet turned out.
			var hip = p(s * .13, -.01, .72), knee = p(s * .17, .06, .42), ankle = p(s * .18, 0, .16);
			limb(hip, knee, .15, .105);
			ball(knee.x, knee.y, knee.z, .11, .11, .11);
			limb(knee, ankle, .108, .07);
			ball(knee.x, knee.y - .05, knee.z - .12, .09, .09, .11);
			ball(ankle.x + s * .02, ankle.y + .06, ankle.z - .06, .07, .13, .06);
			ball(s * .1, -.12, z + .74, .14, .13, .14);
			// Wings: three rows of feathers, each a flat blade that sweeps out behind him. They stay clear of his head and darker than it, so that he can be made out from the front doors.
			for (row in 0...3) for (i in 0...5) {
				var t = i / 4, reach = (.86 - row * .2) * (1 - .4 * t), a = .62 - t - row * .08;
				var root = p(s * (.07 + row * .012), -.2 - row * .02, 1.2 - t * .16), tip = p(s * (.1 + Math.cos(a) * reach), -.34 - row * .035 - t * .05, 1.2 - t * .16 + Math.sin(a) * reach);
				feather(root, tip, .1 - row * .012, 10.5 + row * .7);
			}
		}
		// Belly, chest and neck.
		ball(0, .015, z + .82, .235, .205, .2, 7, 12, 8);
		ball(0, .05, z + .9, .215, .2, .19, 7, 12, 8);
		ball(0, -.02, z + 1.09, .205, .165, .2, 7, 12, 8);
		limb(p(0, -.02, 1.22), p(0, 0, 1.36), .085, .08);
		// The cloth round his hips, knotted at his right side, with an end that hangs down.
		for (i in 0...3) torus(z + .71 + i * .055, .262 - Math.abs(i - 1) * .012, .222 - Math.abs(i - 1) * .01, .042, .012 * i);
		ball(0, .2, z + .7, .13, .085, .12, 8);
		ball(-.27, .02, z + .76, .07, .08, .075, 8);
		limb(p(-.28, .02, .74), p(-.31, .05, .44), .055, .075, 8);
		limb(p(-.27, -.03, .74), p(-.33, -.06, .52), .045, .06, 8);
		// His left hand holds the cloth in front; the right one rests on his hip.
		limb(p(.19, -.02, 1.19), p(.33, .05, .99), .082, .07);
		ball(.33, .05, z + .99, .072, .072, .072);
		limb(p(.33, .05, .99), p(.1, .25, .84), .07, .05);
		ball(.075, .265, z + .825, .065, .06, .055);
		limb(p(-.19, -.02, 1.19), p(-.42, -.08, 1.02), .082, .068);
		ball(-.42, -.08, z + 1.02, .07, .07, .07);
		limb(p(-.42, -.08, 1.02), p(-.27, .03, .85), .068, .05);
		ball(-.25, .04, z + .845, .062, .06, .05);
		// Head: round cheeks, a small nose and chin, and curls all over.
		var h = z + 1.53;
		ball(0, .015, h, .19, .195, .205, 7, 14, 10);
		for (s in [-1, 1]) {
			ball(s * .085, .135, h - .06, .075, .065, .065, 6.5);
			ball(s * .185, 0, h - .02, .03, .045, .055);
			// Eyes and brows are shadows in the stone.
			ball(s * .068, .192, h + .022, .026, .014, .018, 15, 7, 5);
			ball(s * .07, .187, h + .062, .045, .016, .012, 8, 7, 5);
		}
		ball(0, .215, h - .02, .028, .034, .032, 6.5);
		ball(0, .2, h - .092, .036, .014, .013, 12, 7, 5);
		ball(0, .165, h - .142, .06, .045, .04);
		for (ring in [{n: 11, r: .175, up: .09, s: .068}, {n: 9, r: .125, up: .165, s: .066}, {n: 5, r: .055, up: .205, s: .062}]) for (i in 0...ring.n) {
			var a = (i + ring.n % 2 * .3) * Math.PI * 2 / ring.n, face = Math.max(0, Math.sin(a));
			ball(Math.cos(a) * ring.r * 1.05, Math.sin(a) * ring.r - .01, h + ring.up + face * .035, ring.s, ring.s, ring.s * .9, 7.5 + i % 2 * .8, 7, 5);
		}
		for (i in 0...8) {
			var a = Math.PI + (i + .5) * Math.PI / 8;
			ball(Math.cos(a) * .18, Math.sin(a) * .17 - .01, h - .02 - i % 2 * .03, .062, .06, .06, 8 + i % 2, 7, 5);
		}
	}

	/** A rolled fold of cloth round his middle. **/
	function torus(cz:Float, rx:Float, ry:Float, thick:Float, sag:Float):Void {
		var around = 18, tube = 6;
		inline function at(i:Int, j:Int):Point {
			var a = i * Math.PI * 2 / around, b = j * Math.PI * 2 / tube, out = 1 + Math.cos(b) * thick / rx;
			return new Point(Math.cos(a) * rx * out, Math.sin(a) * ry * out, cz + Math.sin(b) * thick - Math.cos(a) * sag);
		}
		for (i in 0...around) for (j in 0...tube) {
			var a = (i + .5) * Math.PI * 2 / around, b = (j + .5) * Math.PI * 2 / tube;
			var n = new Point(Math.cos(a) * Math.cos(b), Math.sin(a) * Math.cos(b), Math.sin(b));
			inline function uv(i:Int, j:Int) return new UV(i * .09, cz + j * .05);
			face(at(i, j), at(i + 1, j), at(i + 1, j + 1), at(i, j + 1), uv(i, j), uv(i + 1, j), uv(i + 1, j + 1), uv(i, j + 1), n, 8);
		}
	}

	/** A flat blade with a rounded end, thicker down its middle. **/
	function feather(root:Point, tip:Point, wide:Float, shade:Float):Void {
		var d = tip.sub(root), l = d.length(), side = new Point(-d.z / l * wide, 0, d.x / l * wide);
		inline function at(k:Float, s:Float, out:Float) return new Point(root.x + d.x * k + side.x * s, root.y + d.y * k + out, root.z + d.z * k + side.z * s);
		inline function uv(k:Float, s:Float) return new UV(root.x + s * wide, k * l);
		var cuts = [{k: 0., w: .55}, {k: .45, w: 1.}, {k: .85, w: .85}, {k: 1., w: .25}];
		for (i in 1...cuts.length) for (back in [-1, 1]) for (s in [-1, 1]) {
			var a = cuts[i - 1], b = cuts[i], n = new Point(side.x * s * 4, back, side.z * s * 4);
			n.normalize();
			face(at(a.k, 0, back * .022), at(b.k, 0, back * .022), at(b.k, s * b.w, 0), at(a.k, s * a.w, 0), uv(a.k, 0), uv(b.k, 0), uv(b.k, s * b.w), uv(a.k, s * a.w), n, shade);
		}
	}

	// --- Water ---

	function flow():Float->Void {
		var falls = new MeshBuilder(), spray = new MeshBuilder(), spouts = 16, drop = CherubStream.BOWL + .05, reach = drop + .42;
		// Over the edge of the bowl, all round.
		for (i in 0...spouts) {
			var a = i * Math.PI * 2 / spouts, t1 = FountainFlow.flightTime(CherubStream.BOWL_WATER + .04, CherubStream.POOL), v = (reach - drop) / t1;
			tube(falls, 14, k -> {
				var t = t1 * k;
				{p: new Point(Math.cos(a) * (drop + v * t), Math.sin(a) * (drop + v * t), CherubStream.BOWL_WATER + .04 - .5 * FountainFlow.GRAVITY * t * t), r: .05 * Math.sqrt(v / Math.sqrt(v * v + Math.pow(FountainFlow.GRAVITY * t, 2))) + .008,
					t: t};
			});
			splash(spray, Math.cos(a) * reach, Math.sin(a) * reach, CherubStream.POOL + .01, i, 4, 1);
		}
		// His own contribution.
		var time = CherubStream.flight(), landing = CherubStream.lands(), ahead = CherubStream.FORWARD, rise = CherubStream.UPWARD, start = Math.sqrt(ahead * ahead + rise * rise);
		tube(falls, 30, k -> {
			var t = time * k, vz = rise - FountainFlow.GRAVITY * t;
			{p: new Point(0, CherubStream.out(t), CherubStream.height(t)), r: .034 * Math.sqrt(start / Math.sqrt(ahead * ahead + vz * vz)), t: t};
		});
		for (i in 0...3) splash(spray, (i - 1) * .05, landing, CherubStream.POOL + .01, i * 3, 6, 1.35);

		var tex = art.FoyerArt.texture(false, true, "materials/fountain-water.png", palette, 256, 256);
		for (pool in [{r: FrontDrive.BASIN - .42, z: CherubStream.POOL}, {r: CherubStream.BOWL - .12, z: CherubStream.BOWL_WATER}]) {
			var b = new MeshBuilder();
			disc(b, pool.r, pool.z);
			var sh = add(b, tex, .8);
			sh.waterSurface = true;
			if (pool.z == CherubStream.POOL) {
				// The shader has room for twelve rings: his, and one for every other jet from the bowl.
				sh.waterImpacts[0].set(0, landing, 0, 1.6);
				for (i in 0...8) sh.waterImpacts[i + 1].set(Math.cos(i * Math.PI / 4) * reach, Math.sin(i * Math.PI / 4) * reach, i * .71, .8);
			}
			water.push(sh);
		}
		var stream = add(falls, tex, .62);
		stream.waterStream = true;
		water.push(stream);
		var drops = add(spray, art.FoyerArt.material(Palette.IVORY, 13).toIndexTexture(false, true), .75), motion = new render.FountainSplash();
		drops.shadeOffset = -1;
		@:privateAccess meshes[meshes.length - 1].material.mainPass.addShader(motion);
		return t -> motion.time = t;
	}

	final meshes:Array<h3d.scene.Mesh> = [];

	function add(b:MeshBuilder, tex:h3d.mat.Texture, opacity:Float):BuildShader {
		var mat = h3d.mat.Material.create(), shader = new BuildShader(tex, lut, false);
		mat.mainPass.enableLights = false;
		mat.shadows = false;
		mat.mainPass.culling = None;
		mat.blendMode = Alpha;
		mat.mainPass.depthWrite = false;
		shader.opacity = opacity;
		mat.mainPass.addShader(shader);
		// The pools first, then the water that falls into them.
		mat.mainPass.layer = meshes.length;
		var m = new h3d.scene.Mesh(b.toPrimitive(), mat, parent);
		m.setPosition(x, y, 0);
		meshes.push(m);
		shaders.push(shader);
		return shader;
	}

	/** Running water along a path: `at` gives its middle, its radius and the time it took, for `k` from 0 to 1. The pattern on it runs with the time. **/
	static function tube(b:MeshBuilder, steps:Int, at:Float->{p:Point, r:Float, t:Float}):Void {
		var sides = 6;
		for (i in 0...steps) {
			var a = at(i / steps), c = at((i + 1) / steps), d = c.p.sub(a.p);
			d.normalize();
			var u = new Point(-d.y, d.x, 0);
			if (u.length() < .01) u.set(1, 0, 0);
			u.normalize();
			var v = d.cross(u);
			inline function on(e:{p:Point, r:Float, t:Float}, j:Int):Point {
				var g = j * Math.PI * 2 / sides, s = Math.cos(g) * e.r, w = Math.sin(g) * e.r;
				return new Point(e.p.x + u.x * s + v.x * w, e.p.y + u.y * s + v.y * w, e.p.z + u.z * s + v.z * w);
			}
			for (j in 0...sides) b.quad(on(a, j), on(a, j + 1), on(c, j + 1), on(c, j), new UV(j / sides, a.t * 2.8), new UV((j + 1) / sides, a.t * 2.8), new UV((j + 1) / sides, c.t * 2.8),
				new UV(j / sides, c.t * 2.8), new Point(u.x, u.y, 0), 0);
		}
	}

	static function disc(b:MeshBuilder, radius:Float, z:Float):Void {
		var rings = 14;
		for (j in 0...rings) for (i in 0...SEGMENTS) {
			inline function at(i:Int, j:Int) return new Point(Math.cos(i * Math.PI * 2 / SEGMENTS) * radius * j / rings, Math.sin(i * Math.PI * 2 / SEGMENTS) * radius * j / rings, z);
			var p = at(i, j), q = at(i + 1, j), r = at(i + 1, j + 1), s = at(i, j + 1);
			inline function uv(p:Point) return new UV(p.x * .5, p.y * .5);
			b.quad(p, q, r, s, uv(p), uv(q), uv(r), uv(s), new Point(0, 0, 1), 3);
		}
	}

	/** Drops thrown up where water lands (render.FountainSplash moves them). **/
	static function splash(b:MeshBuilder, px:Float, py:Float, z:Float, seed:Int, count:Int, strength:Float):Void {
		for (i in 0...count) {
			var way = seed * .9 + i * Math.PI * 2 / count, speed = (.26 + i % 3 * .1) * strength, velocity = new Point(Math.cos(way) * speed, Math.sin(way) * speed, (.95 + (i + seed) % 3 * .28) * strength);
			var phase = (seed * .17 + i * .21) % 1, size = .014;
			for (axis in 0...2) {
				var dx = axis == 0 ? size : 0., dy = axis == 1 ? size : 0.;
				b.quad(new Point(px - dx, py - dy, z - size), new Point(px + dx, py + dy, z - size), new Point(px + dx, py + dy, z + size), new Point(px - dx, py - dy, z + size),
					new UV(phase, 0), new UV(phase, 0), new UV(phase, 0), new UV(phase, 0), velocity, 0);
			}
		}
	}
}
