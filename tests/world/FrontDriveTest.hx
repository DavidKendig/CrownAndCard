// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import utest.Assert;
import world.FrontDrive.FrontDoors;
import world.FrontDrive.Parked;
import world.GridMap.Block;
import world.MapData.MapFile;

/** The drive in front of the manor (§4.1): the way out to it, what stands on it, and maps that have none. **/
class FrontDriveTest extends utest.Test {
	static inline var R = GridMap.WALKER;

	static function file(manor = true):MapFile {
		#if sys
		return MapData.parse(sys.io.File.getContent(manor ? "res/maps/manor.json" : "tests/maps/first-manor-0.26.005.json"));
		#else
		return MapData.parse(haxe.Resource.getString(manor ? "manor" : "first-manor"));
		#end
	}

	static var level:Level;
	static var map:GridMap;
	static var drive:FrontDrive;

	function setupClass() {
		level = new Level(file());
		map = level.map;
		drive = level.drive;
	}

	function setup() drive.doors.set(false);

	/** Walks from place to place at a stroll, the front doors opening on the way. Returns where that ends. **/
	static function walk(z:Float, ...stops:{x:Float, y:Float}):{x:Float, y:Float, z:Float} {
		var at = {x: stops[0].x, y: stops[0].y, z: z}, dt = 1 / 60;
		for (i in 1...stops.length) for (_ in 0...1500) {
			var dx = stops[i].x - at.x, dy = stops[i].y - at.y, d = Math.sqrt(dx * dx + dy * dy);
			if (d < .05) break;
			drive.doors.update(dt, at.x, at.y, at.z);
			var step = Math.min(d, 2.2 * dt), p = map.slide(at.x, at.y, dx / d * step, dy / d * step, R, at.z);
			at = {x: p.x, y: p.y, z: map.floorAt(p.x, p.y, at.z)};
		}
		return at;
	}

	static inline function near(want:{x:Float, y:Float}, got:{x:Float, y:Float}, ?what:String)
		Assert.isTrue(Math.abs(want.x - got.x) < .1 && Math.abs(want.y - got.y) < .1, '${what == null ? "" : what + ": "}(${got.x}, ${got.y}) instead of (${want.x}, ${want.y})');

	static function van():Parked return Lambda.find(drive.vehicles, v -> v.type == "van");

	function testTheFrontDoors() {
		var doors = drive.doors, hall = {x: 53., y: 5.}, porch = {x: 53., y: -2.};
		// Shut, they're a wall.
		for (i in 0...15) Assert.isTrue(map.blocked(drive.x - 1.75 + i * .25, FrontDoors.HUNG, R, 0));
		// They open for whoever comes, from either side, and shut behind them.
		near(porch, walk(0, hall, porch), "out");
		Assert.equals(1., doors.open);
		near({x: 53., y: -12.}, walk(0, porch, {x: 53., y: -12.}));
		Assert.equals(0., doors.open);
		near(hall, walk(0, porch, hall), "in");
		// Nobody's in their way while they move, and there's nothing to get stuck on beside them.
		for (x in [51.5, 52.2, 53.8, 54.5]) near({x: x, y: -1.6}, walk(0, {x: x, y: 5.}, {x: x, y: -1.6}), 'at $x');
		// Upstairs they're nobody's business.
		doors.set(false);
		doors.update(1, 53, 3, 4.5);
		Assert.equals(0., doors.open);
		Assert.equals("Front Doors", map.roomAt(53, .5, 0).name);
		Assert.equals("Front Drive", map.roomAt(53, -.5, 0).name);
	}

	/** Whoever comes along the wall while a leaf swings back doesn't get caught behind it. **/
	function testNobodyGetsCaughtBehindTheDoors() {
		var stuck = [], runs = 0;
		for (side in [-1, 1]) for (i in 0...40) for (speed in [2.2, 4.2]) {
			drive.doors.set(false);
			// From beside the doors: along the wall, or up to them at a slant.
			var at = {x: 53 + side * (3.4 + i % 8 * .13), y: 1.3 + (i >> 3) * .55}, yaw = Math.atan2(.9 - at.y + i % 5 * .06, 53 + side * .6 - at.x);
			for (_ in 0...180) {
				drive.doors.update(1 / 60, at.x, at.y, 0);
				at = map.slide(at.x, at.y, Math.cos(yaw) * speed / 60, Math.sin(yaw) * speed / 60, R, 0);
			}
			var free = 0.;
			for (d in 0...16) {
				var p = at;
				for (_ in 0...30) p = map.slide(p.x, p.y, Math.cos(d * Math.PI / 8) * .04, Math.sin(d * Math.PI / 8) * .04, R, 0);
				free = Math.max(free, Math.sqrt((p.x - at.x) * (p.x - at.x) + (p.y - at.y) * (p.y - at.y)));
			}
			runs++;
			if (free < .5) stuck.push('(${at.x}, ${at.y})');
		}
		Assert.equals(160, runs);
		Assert.same([], stuck, 'caught at $stuck');
	}

	/** From the hall up the step, into the hold and out again. **/
	function testTheVanCanBeWalkedInto() {
		var v = van();
		inline function at(forward:Float, left = 0.) return Vehicles.placed(v.x, v.y, v.angle, forward, left);
		var deep = at(Van.HOLD_FRONT - .5), got = walk(0, {x: 53., y: 5.}, {x: 53., y: -1.2}, at(-4), deep);
		near(deep, got, "in the van");
		Assert.floatEquals(Van.HOLD_FLOOR, got.z);
		Assert.isTrue(Van.HOLD_TOP - Van.HOLD_FLOOR > GridMap.HEADROOM);
		Assert.isTrue(map.sheltered(got.x, got.y, got.z));
		// Its walls and its front keep them in.
		for (to in [at(-.5, 5), at(-.5, -5), at(6)]) {
			var p = map.slide(got.x, got.y, to.x - got.x, to.y - got.y, R, got.z);
			Assert.isTrue(GridMap.under(Vehicles.roof(Vehicles.get("van"), v.x, v.y, v.angle), p.x, p.y));
		}
		// Whoever walks out doesn't have to do it straight down the middle.
		var caught = [];
		for (left in [-.5, -.3, 0, .3, .5]) for (turn in [-45, -30, -20, -5, 0, 5, 20, 30, 45]) for (speed in [2.2, 4.2]) for (fps in [60, 144]) {
			var p = at(-.4, left), a = v.angle + Math.PI + turn * Math.PI / 180, z = Van.HOLD_FLOOR, step = speed / fps;
			for (_ in 0...Std.int(12 / step)) if (z > 0) {
				p = map.slide(p.x, p.y, Math.cos(a) * step, Math.sin(a) * step, R, z);
				z = map.floorAt(p.x, p.y, z);
			}
			if (z > 0) caught.push('$left, $turn degrees, $speed m/s, $fps fps');
		}
		Assert.same([], caught, 'caught in the van: $caught');
		// Nobody puts their face into its mirrors, which are as high as their eyes.
		for (s in [1, -1]) for (left in [1.3, 1.45, 1.55]) {
			var p = at(2, s * left);
			Assert.equals(left < 1.5, map.blocked(p.x, p.y, R, 0), '$left m out');
		}
		// Along its sides they're led round them.
		for (s in [1, -1]) for (ahead in [true, false]) for (turn in (ahead ? [0, 8, 15, 30, 40] : [0, 8, 15])) for (fps in [60, 144]) {
			var p = at(ahead ? -1 : 3.8, s * 1.3), a = v.angle + (ahead ? 0 : Math.PI) - (ahead ? s : -s) * turn * Math.PI / 180;
			for (_ in 0...fps * 6) p = map.slide(p.x, p.y, Math.cos(a) * 2.2 / fps, Math.sin(a) * 2.2 / fps, R, 0);
			var along = (p.x - v.x) * Math.cos(v.angle) + (p.y - v.y) * Math.sin(v.angle);
			Assert.isTrue(ahead ? along > 3.5 : along < 1, 'beside the van, $turn degrees toward it, they end at $along');
		}
		var out = walk(got.z, got, at(-4), {x: 53., y: -1.2});
		near({x: 53., y: -1.2}, out, "out again");
		Assert.equals(0., out.z);
		// Its open back looks at the front doors.
		var toward = Math.atan2(0 - v.y, drive.x - v.x) - v.angle;
		Assert.isTrue(Math.cos(toward) < -.999);
	}

	/** The van is as big as Ford's, and its inside stays within its body, which leans in and curves. **/
	function testTheVansShape() {
		var t = Vehicles.get("van"), inch = .0254, faces = Vehicles.faces(t), body = [for (f in faces) if (!f.inside && (f.view == "left" || f.view == "right" || f.view == "top")) f];
		Assert.floatEquals(263.9 * inch, t.length, .01);
		Assert.floatEquals(81.3 * inch, t.width, .01);
		Assert.floatEquals(99.2 * inch, t.height, .01);
		Assert.floatEquals(147.6 * inch, t.axles[0] - t.axles[1], .01);
		Assert.floatEquals(40.3 * inch, t.length / 2 - t.axles[0], .01);
		/** How far from `o` a triangle is along one axis, or null where it's missed. **/
		function hit(o:Array<Float>, axis:Int, dir:Int, a:Vehicles.Spot, b:Vehicles.Spot, c:Vehicles.Spot):Null<Float> {
			var i = (axis + 1) % 3, j = (axis + 2) % 3, q = [for (s in [a, b, c]) [s.x, s.y, s.z]];
			inline function side(k:Int, l:Int) return (q[l][i] - q[k][i]) * (o[j] - q[k][j]) - (q[l][j] - q[k][j]) * (o[i] - q[k][i]);
			var u = side(1, 2), v = side(2, 0), w = side(0, 1), sum = u + v + w;
			if (Math.abs(sum) < 1e-9 || u / sum < -1e-6 || v / sum < -1e-6 || w / sum < -1e-6) return null;
			return dir * ((u * q[0][axis] + v * q[1][axis] + w * q[2][axis]) / sum - o[axis]);
		}
		var bad = [];
		for (f in faces) if (f.inside) for (p in f.points) if (p.x > Van.HOLD_REAR + .01) for (ray in [{axis: 1, dir: p.y > 0 ? 1 : -1}, {axis: 2, dir: 1}]) {
			var nearest = Math.NEGATIVE_INFINITY;
			for (b in body) for (c in [[0, 1, 2], [0, 2, 3]]) {
				var d = hit([p.x, p.y, p.z], ray.axis, ray.dir, b.points[c[0]], b.points[c[1]], b.points[c[2]]);
				if (d != null) nearest = Math.max(nearest, d);
			}
			// Over the rear wheels the inside is next to the arches; anywhere else some body is beyond it.
			if (nearest < .02) bad.push('(${p.x}, ${p.y}, ${p.z}) ${ray.axis == 1 ? "sideways" : "upward"}: $nearest');
		}
		Assert.same([], bad, 'pokes out at $bad');
	}

	/** Pieces look where they should: the doors' insides at each other, and the wheel arches at the wheels. **/
	function testWhichWayPiecesLook() {
		for (f in Vehicles.faces(Vehicles.get("van"))) if (f.view == "doors") {
			var y = (f.points[0].y + f.points[2].y) / 2;
			Assert.isTrue(f.out != null && (Math.abs(y) < .01 || f.out.y * y < 0));
		}
		for (t in Vehicles.TYPES) {
			var arches = 0;
			for (f in Vehicles.faces(t)) if (f.view == "wheel") Assert.notNull(f.out) else if (f.view == null) {
				inline function middle(of:Vehicles.Spot->Float) return (of(f.points[0]) + of(f.points[1]) + of(f.points[2]) + of(f.points[3])) / 4;
				var x = middle(p -> p.x), y = Math.abs(middle(p -> p.y)), z = middle(p -> p.z);
				if (!Lambda.exists(t.axles, a -> Math.abs(x - a) < t.wheel) || y < t.width / 2 - .3 || z < t.wheel || z > t.wheel * 2 + .1) continue;
				arches++;
				Assert.isTrue(f.out != null && f.out.z < 0, '${t.id}: an arch looks up at ($x, $y, $z)');
			}
			Assert.isTrue(arches >= 16, '${t.id}: $arches');
		}
	}

	/** The classic car is as big as the real one, with fins that end higher than its body, and looks the same on both sides. **/
	function testTheClassicsShape() {
		var t = Vehicles.get("classic"), inch = .0254, faces = Vehicles.faces(t);
		Assert.floatEquals(225 * inch, t.length, .01);
		Assert.floatEquals(80.2 * inch, t.width, .01);
		Assert.floatEquals(56.2 * inch, t.height, .01);
		Assert.floatEquals(130 * inch, t.axles[0] - t.axles[1], .01);
		function highest(x0:Float, x1:Float, out:Float) {
			var z = 0.;
			for (f in faces) if (f.view != null) for (p in f.points) if (p.x >= x0 && p.x <= x1 && p.y >= out) z = Math.max(z, p.z);
			return z;
		}
		var half = t.length / 2;
		Assert.isTrue(highest(-half, -half + .3, .9) > highest(0, half, .9) + .1);
		Assert.isTrue(highest(-half, -half + .3, .9) > 1.05);
		// It has a trunk, skirts over its rear wheels, and fins that look inward over the trunk.
		function some(which:Vehicles.Face->Bool) return [for (f in faces) if (which(f)) f].length;
		function all(f:Vehicles.Face, which:Vehicles.Spot->Bool) return !Lambda.exists(f.points, p -> !which(p));
		Assert.isTrue(some(f -> f.view == "top" && all(f, p -> p.x < -1.5 && p.x > -2.7 && Math.abs(p.y) < .65 && p.z > .6)) >= 4);
		Assert.equals(0, some(f -> (f.view == "left" || f.view == "right") && all(f, p -> Math.abs(p.x - t.axles[1]) < t.wheel && p.z > .55 && p.z < .8)));
		Assert.equals(10, some(f -> f.out != null && f.out.z == 1 && all(f, p -> f.out.y * p.y < -.1)));
		var sides = [for (s in [1, -1]) {
			var all = [for (f in faces) for (p in f.points) if (p.y * s > .01) Std.string([for (q in [p.x, p.y * s, p.z]) Math.round(q * 1000)])];
			all.sort(Reflect.compare);
			all.join(" ");
		}];
		Assert.equals(sides[0], sides[1]);
		for (f in faces) for (p in f.points) if (p.z < 1.1) Assert.isTrue(Math.abs(p.x) <= half + .001 && Math.abs(p.y) <= t.width / 2 + .09);
	}

	/** The corners and the middles of a block's sides. **/
	static function outline(b:Block):Array<{x:Float, y:Float}>
		return [for (i in -4...5) for (j in -2...3) if (Math.abs(i) == 4 || Math.abs(j) == 2) Vehicles.placed(b.x, b.y, b.angle, b.long * i / 4, b.wide * j / 2)];

	function testVehiclesStandClear() {
		inline function some(which:Parked->Bool) return [for (v in drive.vehicles) if (which(v)) v].length;
		Assert.equals(3, some(v -> v.type == "limo"));
		Assert.equals(1, some(v -> v.type == "van"));
		Assert.equals(2, some(v -> v.type == "classic"));
		Assert.equals(13, drive.vehicles.length);
		// On both sides of the avenue, with a way between them and room before the gates.
		for (s in [-1, 1]) Assert.isTrue(some(v -> v.y < FrontDrive.CENTER - FrontDrive.OUTER && (v.x - drive.x) * s > 0) >= 2);
		near({x: 53., y: -36.}, walk(0, {x: 53., y: -58.}, {x: 53., y: -36.}), "up the avenue");
		for (x in [50., 51.5, 54.5, 56.]) Assert.isFalse(map.blocked(x, -57.5, R, 0), 'a car at the gates, $x');
		for (v in drive.vehicles) {
			var t = Vehicles.get(v.type), own = {x: v.x, y: v.y, angle: v.angle, long: t.length / 2, wide: t.width / 2, base: 0., top: t.height};
			if (!Vehicles.open(t)) Assert.isTrue(map.blocked(v.x, v.y, R, 0));
			for (p in outline(own)) {
				// On the paving, off the curbs, and clear of everything else.
				var d = Math.sqrt((p.x - drive.x) * (p.x - drive.x) + (p.y - FrontDrive.CENTER) * (p.y - FrontDrive.CENTER));
				var loop = d > FrontDrive.INNER && d < FrontDrive.OUTER, avenue = Math.abs(p.x - drive.x) < FrontDrive.AVENUE && p.y < FrontDrive.CENTER - FrontDrive.INNER;
				var forecourt = Math.abs(p.x - drive.x) < FrontDrive.PAVED && p.y > FrontDrive.PAVED_TO && p.y < -FrontDrive.PORCH_DEEP && d > FrontDrive.INNER;
				Assert.isTrue(loop || avenue || forecourt, '${v.type} at (${p.x}, ${p.y})');
				for (b in map.blocks) if (b.kind != v.type) Assert.isFalse(GridMap.under(b, p.x, p.y), '${v.type} touches a ${b.kind}');
				for (o in drive.vehicles) if (o != v) {
					var s = Vehicles.get(o.type);
					Assert.isFalse(GridMap.under({x: o.x, y: o.y, angle: o.angle, long: s.length / 2 + .5, wide: s.width / 2 + .3, base: 0, top: 2}, p.x, p.y), '${v.type} touches a ${o.type}');
				}
			}
		}
	}

	/** Whoever walks into a parked car's side at a slant goes on along it, however it stands. **/
	function testNobodySticksToACarsSide() {
		for (v in drive.vehicles) if (v.type != "van") for (s in [1, -1]) for (ahead in [1, -1]) for (turn in [10, 30, 45]) {
			var a = v.angle + (ahead > 0 ? 0 : Math.PI) - s * ahead * turn * Math.PI / 180, from = Vehicles.placed(v.x, v.y, v.angle, 0, s * (Vehicles.get(v.type).width / 2 + .3)), p = {x: from.x, y: from.y, z: 0.};
			for (_ in 0...60) p = map.slide(p.x, p.y, Math.cos(a) * 2.2 / 60, Math.sin(a) * 2.2 / 60, R, 0);
			var along = ahead * ((p.x - from.x) * Math.cos(v.angle) + (p.y - from.y) * Math.sin(v.angle));
			Assert.isTrue(along > .8, '${v.type} at ${v.x}, ${v.y}, $turn degrees into it: $along m');
		}
	}

	/** People can walk all of it, and nobody gets off it. **/
	function testTheGrounds() {
		var g = map.grounds, step = .5, across = Std.int((g.x1 - g.x0) / step) + 9, up = Std.int((g.y1 - g.y0) / step) + 8, seen = new haxe.ds.Vector<Bool>(across * up);
		inline function px(i:Int) return g.x0 - 2 + i * step;
		inline function py(j:Int) return g.y0 - 2 + j * step;
		for (i in 0...seen.length) seen[i] = false;
		var todo = [{i: Math.round((drive.x - g.x0 + 2) / step), j: Math.round((-5 - g.y0 + 2) / step)}], area = 0;
		while (todo.length > 0) {
			var c = todo.pop(), x = px(c.i), y = py(c.j);
			if (c.i < 0 || c.j < 0 || c.i >= across || c.j >= up || y > -.2 || seen[c.j * across + c.i]) continue;
			seen[c.j * across + c.i] = true;
			area++;
			Assert.isTrue(x > g.x0 && x < g.x1 && y > g.y0, 'off the grounds at ($x, $y)');
			for (d in [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
				var p = map.slide(x, y, d[0] * step, d[1] * step, R, map.floorAt(x, y, .3));
				if (Math.abs(p.x - x - d[0] * step) + Math.abs(p.y - y - d[1] * step) < .01) todo.push({i: c.i + d[0], j: c.j + d[1]});
			}
		}
		inline function been(x:Float, y:Float) return seen[Math.round((y - g.y0 + 2) / step) * across + Math.round((x - g.x0 + 2) / step)];
		// The gates, the walk round the fountain, the lawns' corners and all round the loop.
		for (at in [[53., -57.], [53., -17.5], [53., -28.5], [47.5, -23.], [58.5, -23.], [24., -59.], [82., -59.], [24., -1.], [82., -1.]]) Assert.isTrue(been(at[0], at[1]), 'no way to (${at[0]}, ${at[1]})');
		for (i in 0...36) Assert.isTrue(been(53 + 9 * Math.cos(i * Math.PI / 18), FrontDrive.CENTER + 9 * Math.sin(i * Math.PI / 18)), 'the loop at ${i * 10} degrees');
		Assert.isTrue(area * step * step > 3000);
		Assert.isFalse(been(53, FrontDrive.CENTER));
		// Out the front door is the only way.
		Assert.isNull(map.roomAt(20, -5, 0));
		Assert.isNull(map.roomAt(53, -61, 0));
		Assert.isNull(map.roomAt(53, -5, -3));
	}

	function testCurbsAreSteps() {
		var y = FrontDrive.CENTER, inner = FrontDrive.INNER - FrontDrive.CURB_WIDE / 2, outer = FrontDrive.OUTER + FrontDrive.CURB_WIDE / 2;
		for (r in [inner, outer]) for (s in [-1, 1]) {
			Assert.equals(FrontDrive.CURB, map.floorAt(drive.x + s * r * Math.cos(.35), y - r * Math.sin(.35), 0));
			Assert.isFalse(map.blocked(drive.x + s * r * Math.cos(.35), y - r * Math.sin(.35), R, 0));
		}
		// Neither the paving nor the avenue has one across it.
		for (at in [[53., -8.6], [53., -37.5], [46., -9.5], [51., -37.5]]) Assert.equals(0., map.floorAt(at[0], at[1], 0));
	}

	/** With a drive, the question comes up at its gates, not at the front doors. **/
	function testTheWayOut() {
		Assert.isFalse(level.atWayOut(53, 1.5));
		Assert.isTrue(level.awayFromWayOut(53, 1.5));
		var gates = walk(0, {x: 53., y: -56.}, {x: 53., y: -62.});
		Assert.isTrue(level.atWayOut(gates.x, gates.y));
		Assert.isFalse(level.awayFromWayOut(gates.x, gates.y));
		Assert.isTrue(gates.y > -FrontDrive.DEPTH);
		Assert.isFalse(level.atWayOut(53, -FrontDrive.DEPTH + 2));
		Assert.isTrue(level.awayFromWayOut(53, -FrontDrive.DEPTH + 3));
		Assert.isFalse(level.atWayOut(60, -FrontDrive.DEPTH + .5));
		// Nor high over them, for a ghost.
		Assert.isTrue(level.atWayOut(53, -FrontDrive.DEPTH + .5, 0));
		Assert.isFalse(level.atWayOut(53, -FrontDrive.DEPTH + .5, 20));
	}

	/** What the cherub does clears the bowl under him and stays in the basin. **/
	function testTheCherub() {
		var out = CherubStream.lands();
		Assert.isTrue(out > CherubStream.BOWL + .3 && out < FrontDrive.BASIN - .8, 'lands $out m out');
		var time = CherubStream.flight(), highest = 0.;
		Assert.floatEquals(CherubStream.POOL, CherubStream.height(time));
		for (i in 0...101) {
			var t = time * i / 100;
			highest = Math.max(highest, CherubStream.height(t));
			if (CherubStream.out(t) <= CherubStream.BOWL + .1) Assert.isTrue(CherubStream.height(t) > CherubStream.BOWL_WATER + .1);
		}
		Assert.isTrue(highest > CherubStream.FROM_Z + .1);
		// Nobody climbs in.
		Assert.isTrue(map.blocked(drive.x, FrontDrive.CENTER + FrontDrive.BASIN, R, 0));
	}

	/** Every piece of a vehicle finds its place on the sheet, inside the view it belongs to, and the views don't overlap. **/
	function testVehicleSheets() {
		for (t in Vehicles.TYPES) {
			var size = Vehicles.sheet(t), views = Vehicles.views(t), used = new Map<String, Bool>();
			for (i => v in views) {
				Assert.isTrue(v.x > 0 && v.y > 0 && v.x + v.w < size.w && v.y + v.h < size.h, '${t.id}: ${v.name}');
				for (o in views.slice(i + 1)) Assert.isTrue(v.x + v.w <= o.x || o.x + o.w <= v.x || v.y + v.h <= o.y || o.y + o.h <= v.y, '${t.id}: ${v.name} over ${o.name}');
			}
			var bad = [], length = 0., top = 0.;
			for (f in Vehicles.faces(t)) {
				for (p in f.points) {
					length = Math.max(length, Math.abs(p.x));
					top = Math.max(top, p.z);
					if (p.z < -.001) bad.push('under the ground');
				}
				if (f.view == null) continue;
				used.set(f.view, true);
				var v = Lambda.find(views, v -> v.name == f.view);
				for (q in f.uv) if (q.u * size.w < v.x - 1e-6 || q.u * size.w > v.x + v.w + 1e-6 || q.v * size.h < v.y - 1e-6 || q.v * size.h > v.y + v.h + 1e-6) bad.push('${f.view}: ${q.u}, ${q.v}');
			}
			Assert.same([], bad, '${t.id}: $bad');
			Assert.same([], [for (v in views) if (!used.exists(v.name)) v.name]);
			Assert.floatEquals(t.height, top);
			Assert.isTrue(length < t.length / 2 + 1.2);
			for (g in Vehicles.marks(t)) {
				var v = Lambda.find(views, v -> v.name == g.view);
				for (p in g.points) Assert.isTrue(p.x >= -1e-6 && p.y >= -1e-6 && p.x <= v.w + 1e-6 && p.y <= v.h + 1e-6, '${t.id}: a ${g.kind} in ${g.view}');
			}
		}
	}

	/** Rain stops at the porch's roof and the van's, and doesn't at anything else out there. **/
	function testShelterFromTheRain() {
		var v = van();
		Assert.isTrue(RainShelter.base(map, drive.x, -1) > FrontDrive.PORCH_TALL);
		Assert.isTrue(RainShelter.base(map, v.x, v.y) > 2);
		Assert.isTrue(RainShelter.base(map, drive.x, -14) < .1);
		var o = StormLight.openings(map), open = StormMix.at(map, o, drive.x, -14, 0), porch = StormMix.at(map, o, drive.x, -1.5, 0), hall = StormMix.at(map, o, drive.x, 14, 0);
		Assert.equals(1., open.open);
		Assert.isTrue(porch.open < open.open && porch.open > hall.open);
	}

	/** The court has light of its own, and none of it gets into the house. **/
	function testLamps() {
		var with = new LightField(map, level.lights(), drive.lights), without = new LightField(map, level.lights());
		for (l in drive.lamps) Assert.isTrue(with.reduce(l.x, l.y + 1, 1) > 3);
		Assert.isTrue(with.reduce(drive.x, -1, 1) > 4);
		for (at in [[53., 3.], [53., 1.01], [33., 6.], [75., 6.]]) Assert.floatEquals(without.reduce(at[0], at[1], 1), with.reduce(at[0], at[1], 1));
		Assert.floatEquals(0, without.reduce(drive.x, -1, 1));
	}

	/** Where there's no place for a drive it's left out, the map says why, and it plays as if it had none. **/
	function testMapsItDoesntFit() {
		function why(change:MapFile->Void):Null<String> {
			var m = file();
			change(m);
			var fixture = Lambda.find(m.fixtures, f -> f.type == "frontDrive"), l = new Level(m), said = FrontDrive.problem(m, fixture);
			Assert.equals(said == null, l.drive != null);
			Assert.equals(said == null, l.map.grounds != null);
			Assert.equals(said == null, !Lambda.exists(MapData.check(m), p -> p.message.indexOf("The front drive is left out") == 0));
			if (said != null) Assert.isTrue(l.atWayOut(53, 1.5) == Lambda.exists(m.fixtures, f -> f.type == "frontDoors"));
			return said;
		}
		function fixture(m:MapFile, type:String) return Lambda.find(m.fixtures, f -> f.type == type);
		Assert.isNull(why(m -> {}));
		Assert.notNull(why(m -> m.fixtures.remove(fixture(m, "frontDoors"))));
		Assert.notNull(why(m -> fixture(m, "frontDrive").x += 1));
		Assert.notNull(why(m -> fixture(m, "frontDrive").z = 4.5));
		Assert.notNull(why(m -> for (s in m.sectors) if (s.name == "Entrance Hall") s.ceilZ = 5));
		Assert.notNull(why(m -> {
			var last = m.rows.length - 1, row = m.rows[last];
			m.rows[last] = row.substr(0, 52) + m.rows[last - 1].charAt(52) + row.substr(53);
		}));
		// A room that reaches the edge beside the doors would be open to the drive. Farther off it doesn't matter.
		function reach(m:MapFile, x:Int) m.rows[m.rows.length - 1] = m.rows[m.rows.length - 1].substr(0, x) + m.rows[m.rows.length - 2].charAt(x) + m.rows[m.rows.length - 1].substr(x + 1);
		Assert.isTrue(why(m -> reach(m, 40)).indexOf("southern edge") >= 0);
		Assert.isNull(why(m -> reach(m, 20)));
		// The hall has to be there for the whole width.
		Assert.isTrue(why(m -> {
			var row = m.rows.length - 2;
			m.rows[row] = m.rows[row].substr(0, 54) + "#" + m.rows[row].substr(55);
		}).indexOf("open hall") >= 0);
		// A second one is left out, and the first one stays.
		var m = file();
		m.fixtures.push({type: "frontDrive", x: 53, y: 1});
		Assert.notNull(new Level(m).drive);
		Assert.equals(1, [for (p in MapData.check(m)) if (p.message.indexOf("another one") >= 0) p].length);
	}

	/** A small house: a hall too narrow for windows of its own, `wide` meters across, with a drive at its doors. **/
	static function small(wide:Int, ?change:MapFile->Void):Level {
		var m = MapData.blank("Small", wide, 20), x = wide >> 1;
		for (s in m.sectors) s.ceilZ = 9;
		m.start = {x: x, y: 6, facing: 90};
		m.fixtures = [{type: "frontDoors", x: x, y: 1}, {type: "frontDrive", x: x, y: 1}];
		if (change != null) change(m);
		return new Level(m);
	}

	function testSmallMaps() {
		var l = small(8);
		Assert.notNull(l.drive);
		Assert.equals(0, l.map.windows.length);
		// There's weather out there all the same.
		Assert.isTrue(l.hasStorm());
		// The grounds go around the drive's own doors, whichever are listed first.
		var two = small(90, m -> {
			m.fixtures.unshift({type: "frontDoors", x: 12, y: 1});
		});
		Assert.equals(45., two.frontX());
		// Someone who starts out on the drive walks in by the front doors.
		var far = small(30, m -> m.start = {x: 15, y: -40, facing: 90});
		Assert.same([], [for (p in MapData.check(far.data)) if (p.message.indexOf("start") >= 0) p.message]);
		var survey = new Survey(far);
		survey.measureWalks();
		var hall = survey.walkTo(15, 10, 0);
		Assert.isTrue(hall != null && hall > 48 && hall < 54, 'the hall is $hall m off');
	}

	/** Maps from before the drive keep their painted doors, with the question right there. **/
	function testMapsWithoutOne() {
		var old = new Level(file(false)), doors = Lambda.find(old.data.fixtures, f -> f.type == "frontDoors");
		Assert.isNull(old.drive);
		Assert.isNull(old.map.grounds);
		Assert.equals(0, old.map.blocks.length);
		Assert.isTrue(old.atWayOut(doors.x, doors.y + .5));
		Assert.isTrue(old.map.blocked(doors.x, doors.y - .5, R, 0));
	}
}
