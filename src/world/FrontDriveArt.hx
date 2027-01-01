// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import art.FoyerArt;
import h3d.col.Point;
import h3d.prim.UV;
import render.BuildShader;
import render.IndexCanvas;
import render.MeshBuilder;
import render.Palette;
import world.FrontDrive.FrontDoors;
import world.Vehicles.VehicleType;

/**
	What the front drive looks like (world.FrontDrive lays it out): paving, lawns, curbs and hedges, the porch, the gates,
	lamps and the vehicles. All of it goes into the world's own meshes, lit by the drive's lamps. The front doors move, so
	they have meshes of their own.
**/
class FrontDriveArt {
	final drive:FrontDrive;
	final mesh:WorldMesh;
	final palette:Palette;
	final x:Float;

	/** The front doors' leaves, which turn on their hinges. **/
	final leaves:Array<h3d.scene.Object> = [];

	/** The shaders of the front doors' leaves. **/
	public final shaders:Array<BuildShader> = [];

	public function new(map:GridMap, drive:FrontDrive, palette:Palette, lut:h3d.mat.Texture, parent:h3d.scene.Object, mesh:WorldMesh) {
		this.drive = drive;
		this.mesh = mesh;
		this.palette = palette;
		x = drive.x;
		mesh.enterOutdoors(drive.grounds.room);
		paving();
		planting(map);
		porch();
		gates();
		for (l in drive.lamps) lamp(l.x, l.y);
		for (v in drive.vehicles) vehicle(Vehicles.get(v.type), v.x, v.y, v.angle);
		doorway(-.03, -1, 9);
		mesh.enter(map, map.roomAt(x, 2, 0));
		doorway(1.025, 1, 4);
		for (i in 0...2) leaves.push(leaf(i, lut, parent));
		update();
	}

	/** Hangs the front doors as far open as they are. **/
	public function update():Void for (i => o in leaves) {
		var l = drive.doors.leaf(i);
		o.setPosition(l.x, l.y, 0);
		o.setRotation(0, 0, l.angle);
	}

	// --- The ground ---

	/** A flat piece of ground, its texture running on from piece to piece. **/
	function flat(tex:String, a:Point, b:Point, c:Point, d:Point, shade:Float):Void {
		var s = mesh.span(tex);
		inline function uv(p:Point) return new UV(p.x / s[0], -p.y / s[1]);
		WorldMesh.face(mesh.get(tex), a, b, c, d, uv(a), uv(b), uv(c), uv(d), new Point(0, 0, 1), shade);
	}

	/** Ground between two lines that both run from west to east, in pieces small enough for lamplight to show on. **/
	function strip(tex:String, x0:Float, x1:Float, south:Float->Float, north:Float->Float, z:Float, shade:Float, wide = 1.):Void {
		var n = Std.int(Math.max(1, Math.ceil((x1 - x0) / wide - .01)));
		for (i in 0...n) {
			var a = x0 + (x1 - x0) * i / n, b = x0 + (x1 - x0) * (i + 1) / n, sa = south(a - x), sb = south(b - x), na = north(a - x), nb = north(b - x);
			var m = Std.int(Math.max(1, Math.ceil(Math.max(na - sa, nb - sb) / 1.6)));
			for (j in 0...m) {
				inline function at(px:Float, s:Float, n:Float, k:Float) return new Point(px, s + (n - s) * k, z);
				flat(tex, at(a, sa, na, j / m), at(b, sb, nb, j / m), at(b, sb, nb, (j + 1) / m), at(a, sa, na, (j + 1) / m), shade);
			}
		}
	}

	function paving():Void {
		var g = drive.grounds, lawn = mesh.span("lawn"), low = -.03;
		mesh.get("lawn").rect(new Point(g.x0, g.y0, low), new Point(g.x1 - g.x0, 0, 0), new Point(0, g.y1 - g.y0, 0), g.x0 / lawn[0], -g.y0 / lawn[1], g.x1 / lawn[0],
			-g.y1 / lawn[1], new Point(0, 0, 1), 8, 1);
		// The loop.
		var around = 72, across = 5, c = FrontDrive.CENTER;
		for (i in 0...around) for (j in 0...across) {
			inline function at(i:Int, j:Int):Point {
				// Its outer corners lie a little outside the circle, so that no lawn shows where the paving and the avenue meet it.
				var a = i * Math.PI * 2 / around, r = j == across ? FrontDrive.OUTER / Math.cos(Math.PI / around) : FrontDrive.INNER + (FrontDrive.OUTER - FrontDrive.INNER) * j / across;
				return new Point(x + r * Math.cos(a), c + r * Math.sin(a), 0);
			}
			flat("gravel", at(i, j), at(i, j + 1), at(i + 1, j + 1), at(i + 1, j), 7);
		}
		// A paved walk round the fountain, with four ways to it through the hedge.
		for (i in 0...48) {
			inline function at(i:Int, r:Float):Point return new Point(x + r * Math.cos(i * Math.PI / 24), c + r * Math.sin(i * Math.PI / 24), .005);
			flat("slate", at(i, 4), at(i, 5.7), at(i + 1, 5.7), at(i + 1, 4), 7);
		}
		for (s in [-1, 1]) {
			var a = c + s * 5.6, b = c + s * (FrontDrive.INNER - .1);
			strip("slate", x - .8, x + .8, _ -> Math.min(a, b), _ -> Math.max(a, b), 0, 7);
			strip("slate", Math.min(x + s * 5.6, x + s * 7.9), Math.max(x + s * 5.6, x + s * 7.9), _ -> c - .8, _ -> c + .8, 0, 7);
		}
		var rim = FrontDrive.OUTER;
		inline function near(d:Float) return Math.abs(d) >= rim ? -1e9 : FrontDrive.edge(d, true);
		strip("gravel", x - FrontDrive.AVENUE, x + FrontDrive.AVENUE, _ -> g.y0, d -> FrontDrive.edge(d), 0, 7);
		var wide = FrontDrive.PAVED, deep = FrontDrive.PORCH_DEEP, mid = FrontDrive.PORCH;
		// Where the loop's edge crosses the end of the paving, so that a piece ends there.
		var meets = Math.sqrt(rim * rim - Math.pow(FrontDrive.PAVED_TO - c, 2));
		for (s in [-1, 1]) {
			var a = x + s * wide, b = x + s * meets;
			strip("slate", Math.min(a, b), Math.max(a, b), _ -> FrontDrive.PAVED_TO, _ -> 0, 0, 6);
			a = x + s * mid;
			strip("slate", Math.min(a, b), Math.max(a, b), d -> Math.max(FrontDrive.PAVED_TO, near(d)), _ -> 0, 0, 6);
		}
		strip("slate", x - mid, x + mid, d -> Math.max(FrontDrive.PAVED_TO, near(d)), _ -> -deep, 0, 6);
		strip("stairMarble", x - mid, x + mid, _ -> -deep, _ -> 0, 0, 7);

		// Edging stones.
		ring("ivory", FrontDrive.INNER - FrontDrive.CURB_WIDE, FrontDrive.INNER, 0, Math.PI * 2, -.05, FrontDrive.CURB, 7);
		for (e in FrontDrive.curbs()) ring("ivory", rim, rim + FrontDrive.CURB_WIDE, e.a0, e.a1, -.05, FrontDrive.CURB, 7);
		for (s in [-1, 1]) {
			var a = x + s * FrontDrive.AVENUE, b = a + s * FrontDrive.CURB_WIDE;
			mesh.box("ivory", "ivory", Math.min(a, b), g.y0 + FrontDrive.PIER_HALF * 2, -.05, Math.max(a, b), FrontDrive.edge(FrontDrive.AVENUE + FrontDrive.CURB_WIDE), FrontDrive.CURB, 7);
		}
	}

	/** A low wall that follows part of a circle round the fountain. **/
	function ring(tex:String, r0:Float, r1:Float, a0:Float, a1:Float, z0:Float, z1:Float, shade:Float):Void {
		var n = Std.int(Math.max(2, Math.ceil((a1 - a0) * r1 / 1.1))), s = mesh.span(tex), b = mesh.get(tex), c = FrontDrive.CENTER;
		inline function at(r:Float, a:Float, z:Float) return new Point(x + r * Math.cos(a), c + r * Math.sin(a), z);
		for (i in 0...n) {
			var a = a0 + (a1 - a0) * i / n, e = a0 + (a1 - a0) * (i + 1) / n, m = (a + e) / 2;
			for (side in [{r: r1, out: 1.}, {r: r0, out: -1.}]) {
				var u0 = a * side.r / s[0], u1 = e * side.r / s[0], n = new Point(Math.cos(m) * side.out, Math.sin(m) * side.out, 0);
				WorldMesh.face(b, at(side.r, a, z1), at(side.r, e, z1), at(side.r, e, z0), at(side.r, a, z0), new UV(u0, 0), new UV(u1, 0), new UV(u1, (z1 - z0) / s[1]),
					new UV(u0, (z1 - z0) / s[1]), n, shade + lean(n));
			}
			var p = [at(r0, a, z1), at(r1, a, z1), at(r1, e, z1), at(r0, e, z1)];
			inline function uv(p:Point) return new UV(p.x / s[0], -p.y / s[1]);
			WorldMesh.face(b, p[0], p[1], p[2], p[3], uv(p[0]), uv(p[1]), uv(p[2]), uv(p[3]), new Point(0, 0, 1), shade);
		}
		if (a1 - a0 < Math.PI * 2 - .01) for (end in [{a: a0, s: -1.}, {a: a1, s: 1.}]) {
			var n = new Point(-Math.sin(end.a) * end.s, Math.cos(end.a) * end.s, 0), w = (r1 - r0) / s[0], h = (z1 - z0) / s[1];
			WorldMesh.face(b, at(r0, end.a, z1), at(r1, end.a, z1), at(r1, end.a, z0), at(r0, end.a, z0), new UV(0, 0), new UV(w, 0), new UV(w, h), new UV(0, h), n, shade + lean(n));
		}
	}

	/** How much darker a face is than one that looks up: the night's light comes from high in the southwest. **/
	static function lean(n:Point):Float return 5 * (.62 - (n.x * -.4 + n.y * -.36 + n.z * .84)) - .2;

	// --- Hedges, trees and lamps ---

	function planting(map:GridMap):Void {
		var g = drive.grounds;
		for (h in FrontDrive.hedges()) ring("hedge", FrontDrive.HEDGE_IN, FrontDrive.HEDGE_OUT, h.a0, h.a1, -.05, FrontDrive.HEDGE_TOP, 8);
		// The court ends at a tall hedge on both sides.
		for (s in [-1, 1]) {
			var a = s < 0 ? g.x0 - 1.4 : g.x1 + 0., b = s < 0 ? g.x0 + 0. : g.x1 + 1.4;
			mesh.box("hedge", "hedge", a, g.y0, -.1, b, -.4, 2.2, 8);
		}
		// A bed along glass walls, which stand a meter back from the edge of the grounds.
		var from = -1;
		for (cx in g.x0...g.x1 + 1) {
			var bed = cx < g.x1 && map.sectorAt(cx, 0) == null && map.sectorAt(cx, 1) != null && map.sectorAt(cx, 1).wallTex == "glass";
			if (bed && from < 0) from = cx;
			if (bed || from < 0) continue;
			mesh.box("hedge", "hedge", from + .1, .12, -.05, cx - .1, .8, .5, 8);
			from = -1;
		}
		var s = mesh.span("hedge");
		for (c in drive.cones) {
			mesh.box("planterCeramic", "planterCeramic", c.x - .4, c.y - .4, 0, c.x + .4, c.y + .4, .55, 8);
			mesh.get("hedge").lathe(c.x, c.y, [{r: 0, z: 2.6}, {r: .16, z: 2.35}, {r: .46, z: .7}, {r: .36, z: .5}], 10, 8, s[0], s[1]);
		}
	}

	function lamp(lx:Float, ly:Float):Void {
		var iron = mesh.span("iron"), z = FrontDrive.LAMP - .28;
		mesh.get("iron").lathe(lx, ly, [{r: .05, z: z}, {r: .05, z: 1.1}, {r: .09, z: .95}, {r: .09, z: .3}, {r: .16, z: .22}, {r: .17, z: -.02}], 8, 8, iron[0], iron[1]);
		lantern(lx, ly, z);
	}

	/** A square lantern standing at height `z`. **/
	function lantern(lx:Float, ly:Float, z:Float, k = 1.):Void {
		inline function box(tex:String, x0:Float, y0:Float, z0:Float, x1:Float, y1:Float, z1:Float, shade:Float)
			mesh.box(tex, tex, lx + x0 * k, ly + y0 * k, z + z0 * k, lx + x1 * k, ly + y1 * k, z + z1 * k, shade);
		box("brass", -.17, -.17, 0, .17, .17, .06, 8);
		box("lampGlass", -.12, -.12, .06, .12, .12, .5, -4);
		for (dx in [-.15, .15]) for (dy in [-.15, .15]) box("brass", dx - .02, dy - .02, .06, dx + .02, dy + .02, .54, 9);
		box("brass", -.21, -.21, .54, .21, .21, .6, 8);
		box("brass", -.09, -.09, .6, .09, .09, .74, 8);
	}

	// --- The porch, the doorway and the gates ---

	/** Four columns, an entablature and a pediment over the front doors. **/
	function porch():Void {
		var tall = FrontDrive.PORCH_TALL, front = -FrontDrive.PORCH_DEEP, half = FrontDrive.PORCH, r = FrontDrive.COLUMN;
		for (s in [-1, 1]) for (c in FrontDrive.COLUMNS) PropArt.column(mesh, x + s * c, front + .5, 0, tall, r, "pillarMarble", "ivory", 7);
		mesh.box("ivory", "ivory", x - half, front, tall, x + half, 0, tall + .8, 7);
		mesh.box("ivory", "ivory", x - half - .2, front - .2, tall + .8, x + half + .2, 0, tall + .98, 7);
		// The pediment, and the roof behind it down to the wall.
		var foot = tall + .98, top = FrontDrive.PORCH_TOP, wide = half + .2, y = front - .06;
		var stone = mesh.get("ivory"), si = mesh.span("ivory"), slate = mesh.get("slate"), ss = mesh.span("slate");
		inline function uv(px:Float, pz:Float) return new UV(px / si[0], (top - pz) / si[1]);
		for (s in [-1, 1]) {
			for (i in 0...4) {
				var a = i / 4, b = (i + 1) / 4, xa = s * wide * (1 - a), xb = s * wide * (1 - b), za = foot + (top - foot) * a, zb = foot + (top - foot) * b;
				WorldMesh.face(stone, new Point(x + xa, y, za), new Point(x + xb, y, zb), new Point(x + xb, y, foot), new Point(x + xa, y, foot),
					uv(xa, za), uv(xb, zb), uv(xb, foot), uv(xa, foot), new Point(0, -1, 0), 8);
				var n = new Point(s * .2, 0, .98);
				WorldMesh.face(slate, new Point(x + xa, front - .3, za + .06), new Point(x + xb, front - .3, zb + .06), new Point(x + xb, 0, zb + .06), new Point(x + xa, 0, za + .06),
					new UV(0, xa / ss[1]), new UV(0, xb / ss[1]), new UV(3.6 / ss[0], xb / ss[1]), new UV(3.6 / ss[0], xa / ss[1]), n, 10);
				// The sloping cornice along its edge.
				WorldMesh.face(stone, new Point(x + xa, front - .3, za + .06), new Point(x + xb, front - .3, zb + .06), new Point(x + xb, front - .3, zb - .14),
					new Point(x + xa, front - .3, za - .14), uv(xa, 0), uv(xb, 0), uv(xb, -.2), uv(xa, -.2), new Point(0, -1, 0), 6);
				WorldMesh.face(stone, new Point(x + xa, front - .3, za - .14), new Point(x + xb, front - .3, zb - .14), new Point(x + xb, y, zb - .14),
					new Point(x + xa, y, za - .14), uv(xa, 0), uv(xb, 0), uv(xb, .2), uv(xa, .2), new Point(0, 0, -1), 12);
			}
		}
		// A lantern on a chain.
		mesh.box("brass", "brass", x - .02, -1.72, 5.5, x + .02, -1.68, tall, 9);
		lantern(x, -1.7, 4.4, 1.5);
	}

	/** The picture of the front doors, and where its doorway is: the edges of its leaves, their middle and their top, in its pixels. **/
	static inline var DOORS = "manor/front-doors.png";

	static inline var ACROSS = 290;
	static inline var DOWN = 435;
	static inline var LEFT = 28;
	static inline var RIGHT = 262;
	static inline var MIDDLE = 145;
	static inline var HEAD = 97;

	/** Its size on the wall. **/
	static inline var WIDE = 4.53;

	static inline var TALL = 6.8;

	/** The stone frame and the fanlight round the doorway, on a wall that looks toward `ny`. **/
	function doorway(y:Float, ny:Int, shade:Float):Void {
		var b = mesh.picture("front doors", () -> FoyerArt.texture(false, false, DOORS, palette, ACROSS, DOWN)), n = new Point(0, ny, 0);
		function part(x0:Int, y0:Int, x1:Int, y1:Int) {
			// Read the right way round from the side it faces.
			inline function px(p:Int) return x - ny * (p / ACROSS - .5) * WIDE;
			inline function pz(p:Int) return TALL * (1 - p / DOWN);
			var cuts = Std.int(Math.max(1, Math.round((y1 - y0) / 90)));
			for (i in 0...cuts) {
				var a = y0 + (y1 - y0) * i / cuts, e = y0 + (y1 - y0) * (i + 1) / cuts;
				WorldMesh.face(b, new Point(px(x0), y, TALL * (1 - a / DOWN)), new Point(px(x1), y, TALL * (1 - a / DOWN)), new Point(px(x1), y, TALL * (1 - e / DOWN)),
					new Point(px(x0), y, TALL * (1 - e / DOWN)), new UV(x0 / ACROSS, a / DOWN), new UV(x1 / ACROSS, a / DOWN), new UV(x1 / ACROSS, e / DOWN), new UV(x0 / ACROSS, e / DOWN), n, shade);
			}
		}
		part(0, 0, ACROSS, HEAD);
		part(0, HEAD, LEFT, DOWN);
		part(RIGHT, HEAD, ACROSS, DOWN);
	}

	/** One leaf of the front doors, from its hinge along x, with the same picture on both faces. **/
	function leaf(i:Int, lut:h3d.mat.Texture, parent:h3d.scene.Object):h3d.scene.Object {
		var root = new h3d.scene.Object(parent), b = new MeshBuilder(), w = FrontDoors.LEAF, h = FrontDoors.TALL, t = FrontDoors.THICK / 2;
		// From the hinge to the edge that meets the other leaf.
		var u0 = (i == 0 ? LEFT : RIGHT) / ACROSS, u1 = MIDDLE / ACROSS, v0 = HEAD / DOWN;
		for (s in [-1, 1]) b.quad(new Point(0, s * t, h), new Point(w, s * t, h), new Point(w, s * t, 0), new Point(0, s * t, 0),
			new UV(u0, v0), new UV(u1, v0), new UV(u1, 1), new UV(u0, 1), new Point(0, s, 0), 4);
		// Its edges are the plain wood along the hinge.
		var wood = (u1 - u0) * .03;
		for (e in [0., w]) b.quad(new Point(e, -t, h), new Point(e, t, h), new Point(e, t, 0), new Point(e, -t, 0),
			new UV(u0 + wood, v0 + .05), new UV(u0 + 2 * wood, v0 + .05), new UV(u0 + 2 * wood, 1), new UV(u0 + wood, 1), new Point(1, 0, 0), 7);
		var mat = h3d.mat.Material.create();
		mat.mainPass.enableLights = false;
		mat.shadows = false;
		mat.mainPass.culling = None;
		var shader = new BuildShader(FoyerArt.texture(false, false, DOORS, palette, ACROSS, DOWN), lut, false);
		mat.mainPass.addShader(shader);
		new h3d.scene.Mesh(b.toPrimitive(), mat, root);
		shaders.push(shader);
		return root;
	}

	/** Two stone piers with lanterns, and iron gates between them, shut. **/
	function gates():Void {
		var y = drive.grounds.y0 + .0, h = FrontDrive.PIER_HALF, inner = FrontDrive.PIER - h;
		for (s in [-1, 1]) {
			var px = x + s * FrontDrive.PIER, py = y + h;
			mesh.box("ivory", "ivory", px - h - .1, py - h - .1, -.1, px + h + .1, py + h + .1, .35, 8);
			mesh.box("ivory", "ivory", px - h, py - h, .35, px + h, py + h, 3.4, 8);
			mesh.box("ivory", "ivory", px - h - .14, py - h - .14, 3.4, px + h + .14, py + h + .14, 3.6, 7);
			lantern(px, py, 3.6, 1.35);
			// A leaf: rails, bars that rise toward the middle, and brass points.
			inline function bar(a:Float, z0:Float, b:Float, z1:Float, thick:Float)
				mesh.box("iron", "iron", x + Math.min(s * a, s * b), y + .1 - thick, z0, x + Math.max(s * a, s * b), y + .1 + thick, z1, 7);
			bar(.03, .12, inner, .2, .035);
			bar(.03, 1.05, inner, 1.13, .035);
			bar(.03, 2.35, inner, 2.43, .035);
			var n = 24;
			for (i in 0...n + 1) {
				var a = .06 + (inner - .1) * i / n, top = 2.7 + 1.25 * Math.pow(Math.cos(a / inner * Math.PI / 2), 1.4), thick = i % 6 == 0 ? .035 : .018;
				bar(a - thick, .06, a + thick, top, thick);
				mesh.box("brass", "brass", x + s * a - .035, y + .065, top, x + s * a + .035, y + .135, top + .16, 6);
			}
			mesh.box("brass", "brass", x + s * .5 - .2, y + .05, 1.5, x + s * .5 + .2, y + .15, 1.9, 6);
		}
	}

	// --- The vehicles ---

	/** Pixels to a meter on a vehicle's sheet, at 480 lines. **/
	static inline var DENSITY = 96;

	/** The picture that a vehicle type wears, if someone has made one: the whole of its sheet, at any size. **/
	public static inline function skin(t:VehicleType):String return 'vehicles/${t.id}.png';

	function vehicle(t:VehicleType, vx:Float, vy:Float, angle:Float):Void {
		var body = mesh.picture("vehicle " + t.id, () -> texture(t, palette)), bare = mesh.picture("vehicle bare", () -> FoyerArt.material(Palette.STONE, 1).toIndexTexture(false, true));
		var c = Math.cos(angle), s = Math.sin(angle), lamp:Null<Point> = null;
		if (Vehicles.open(t)) {
			// On the ceiling of the hold. It lights nothing outside.
			var at = Vehicles.placed(vx, vy, angle, (Van.HOLD_REAR + Van.HOLD_FRONT) / 2, 0);
			lamp = new Point(at.x, at.y, Van.HOLD_TOP - .15);
		}
		for (f in Vehicles.faces(t)) {
			var p = [for (q in f.points) new Point(vx + q.x * c - q.y * s, vy + q.x * s + q.y * c, q.z)], n = normal(p);
			if (f.out != null) {
				if ((f.out.x * c - f.out.y * s) * n.x + (f.out.x * s + f.out.y * c) * n.y + f.out.z * n.z < 0) n = new Point(-n.x, -n.y, -n.z);
			} else {
				// Away from the middle of the vehicle or, in the hold, toward the middle of that.
				var mx = (p[0].x + p[1].x + p[2].x + p[3].x) / 4, my = (p[0].y + p[1].y + p[2].y + p[3].y) / 4, mz = (p[0].z + p[1].z + p[2].z + p[3].z) / 4;
				var from = f.inside ? (Van.HOLD_REAR + Van.HOLD_FRONT) / 2 : Math.max(-t.length / 2 + .8, Math.min(t.length / 2 - .8, (mx - vx) * c + (my - vy) * s));
				var away = (mx - vx - from * c) * n.x + (my - vy - from * s) * n.y + (mz - (f.inside ? (Van.HOLD_FLOOR + Van.HOLD_TOP) / 2 : .5)) * n.z;
				if (away < 0 != f.inside) n = new Point(-n.x, -n.y, -n.z);
			}
			var b = f.view == null ? bare : body;
			// Lightning finds its way into the hold by the open doors only.
			if (f.inside) b.sheltered = .7;
			patches(b, p, f.uv, n, (f.inside ? 12 : 7) + lean(n), f.inside ? lamp : null);
			if (f.inside) b.sheltered = 0;
		}
		if (lamp != null) mesh.get("lampGlass").lathe(lamp.x, lamp.y, [{r: .13, z: Van.HOLD_TOP}, {r: .11, z: Van.HOLD_TOP - .05}, {r: 0, z: Van.HOLD_TOP - .07}], 8, -4, 1, 1);
	}

	/** A flat piece in patches of half a meter at most, so that lamplight spreads evenly over it. `lamp` is one that only it can see. **/
	static function patches(b:MeshBuilder, p:Array<Point>, uv:Array<{u:Float, v:Float}>, n:Point, shade:Float, ?lamp:Point):Void {
		function lit(q:Point):Float {
			var out = shade;
			if (b.light != null) out -= b.light(q.x + n.x * .15, q.y + n.y * .15, q.z + n.z * .15);
			return lamp == null ? out : out - 9 * Math.max(0, 1 - lamp.sub(q).length() / 4.2);
		}
		inline function long(i:Int, j:Int) return p[j].sub(p[i]).length();
		var across = Std.int(Math.max(1, Math.ceil(Math.max(long(0, 1), long(3, 2)) / .5))), down = Std.int(Math.max(1, Math.ceil(Math.max(long(0, 3), long(1, 2)) / .5)));
		inline function mix(a:Float, b:Float, c:Float, d:Float, s:Float, t:Float) return (a + (b - a) * s) * (1 - t) + (d + (c - d) * s) * t;
		for (j in 0...down) for (i in 0...across) {
			inline function at(i:Int, j:Int):Point {
				var s = i / across, t = j / down;
				return new Point(mix(p[0].x, p[1].x, p[2].x, p[3].x, s, t), mix(p[0].y, p[1].y, p[2].y, p[3].y, s, t), mix(p[0].z, p[1].z, p[2].z, p[3].z, s, t));
			}
			inline function on(i:Int, j:Int):UV {
				var s = i / across, t = j / down;
				return new UV(mix(uv[0].u, uv[1].u, uv[2].u, uv[3].u, s, t), mix(uv[0].v, uv[1].v, uv[2].v, uv[3].v, s, t));
			}
			var q = [at(i, j), at(i + 1, j), at(i + 1, j + 1), at(i, j + 1)];
			b.quadLit(q[0], q[1], q[2], q[3], on(i, j), on(i + 1, j), on(i + 1, j + 1), on(i, j + 1), n, lit(q[0]), lit(q[1]), lit(q[2]), lit(q[3]));
		}
	}

	/** The normal of a piece whose corners may lie on top of each other. **/
	static function normal(p:Array<Point>):Point {
		var a = p[2].sub(p[0]), b = p[3].sub(p[1]), n = a.cross(b);
		var l = n.length();
		return l < 1e-9 ? new Point(0, 0, 1) : new Point(n.x / l, n.y / l, n.z / l);
	}

	/** A type's skin or, until there is one, its bare sheet. **/
	static function texture(t:VehicleType, palette:Palette):h3d.mat.Texture {
		var size = Vehicles.sheet(t), w = Math.ceil(size.w * DENSITY), h = Math.ceil(size.h * DENSITY);
		if (hxd.Res.loader.exists(skin(t))) return FoyerArt.texture(false, false, skin(t), palette, w, h);
		return bare(t).toIndexTexture(false, false);
	}

	/** How light the parts of a bare vehicle are that aren't body. **/
	static final TONES = ["glass" => 5, "trim" => 7, "seam" => 8, "grille" => 4, "lamp" => 14, "tail" => 6, "chrome" => 13];

	/** Flat primer all over, with plain gray glass, lamps, plastic and tires. **/
	static function bare(t:VehicleType):IndexCanvas {
		var size = Vehicles.sheet(t), k = DENSITY, out = new IndexCanvas(Math.ceil(size.w * k), Math.ceil(size.h * k)), views = [for (v in Vehicles.views(t)) v.name => v];
		// The sheet's edge rarely falls on a whole texel, and the pieces find their places by its size.
		var kx = out.width / size.w, ky = out.height / size.h;
		for (y in 0...out.height) for (x in 0...out.width) out.set(x, y, Palette.index(Palette.STONE, 11));
		/** Goes over the texels of a part of a view, in meters from its corner. **/
		function each(view:String, x0:Float, y0:Float, x1:Float, y1:Float, tone:(Float, Float)->Null<Int>):Void {
			var v = views.get(view);
			for (y in Std.int((v.y + Math.max(0, y0)) * ky)...Std.int((v.y + Math.min(v.h, y1)) * ky) + 1) for (x in Std.int((v.x + Math.max(0, x0)) * kx)...Std.int((v.x + Math.min(v.w, x1)) * kx) + 1) {
				var to = tone((x + .5) / kx - v.x, (y + .5) / ky - v.y);
				if (to != null) out.set(x, y, Palette.index(Palette.STONE, to));
			}
		}
		var r = t.wheel;
		each("wheel", 0, 0, r * 2, r * 2, (x, y) -> Math.sqrt((x - r) * (x - r) + (y - r) * (y - r)) > r * .66 ? 3 : 9);
		for (m in Vehicles.marks(t)) {
			var xs = [for (p in m.points) p.x], ys = [for (p in m.points) p.y], tone = TONES.get(m.kind);
			each(m.view, Lambda.fold(xs, Math.min, xs[0]), Lambda.fold(ys, Math.min, ys[0]), Lambda.fold(xs, Math.max, xs[0]), Lambda.fold(ys, Math.max, ys[0]), (x, y) -> within(m.points, x, y) ? tone : null);
		}
		return out;
	}

	/** Whether a point is inside an outline. **/
	static function within(points:Array<{x:Float, y:Float}>, x:Float, y:Float):Bool {
		var odd = false, q = points[points.length - 1];
		for (p in points) {
			if ((p.y > y) != (q.y > y) && x < (q.x - p.x) * (y - p.y) / (q.y - p.y) + p.x) odd = !odd;
			q = p;
		}
		return odd;
	}
}
