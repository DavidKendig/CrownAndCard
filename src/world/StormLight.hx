// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import world.GridMap.Sector;

/** A hole the storm's light comes in by: a window, or a stretch of glass wall or roof. It's a rectangle crossed by evenly spaced bars. **/
typedef StormOpening = {
	/** The name of the room it lights. **/
	var room:String;

	/** A glass wall or roof, not a window. **/
	var glass:Bool;

	/** The axis the opening faces along (0 = x, 1 = y, 2 = z) and where it sits on it. **/
	var axis:Int;
	var at:Float;

	/** Its extent: `a` runs along x (or y when it faces x), `b` runs up (or along y in a roof). **/
	var a0:Float;
	var a1:Float;
	var b0:Float;
	var b1:Float;

	/** Bars: spacing and one bar's place on each axis, and half a bar's width. **/
	var barsA:Float;
	var fromA:Float;
	var barsB:Float;
	var fromB:Float;
	var barHalf:Float;

	/** How far the sky's scattered light reaches in, in meters. **/
	var reach:Float;
}

/** The outline and heights of a room with glass walls or a glass roof. **/
typedef GlassRoom = {name:String, x0:Float, y0:Float, x1:Float, y1:Float, floor:Float, top:Float}

/** Heights in one cell that lightning shines between, and the openings it comes in by (bit n for opening n). **/
typedef LitSpan = {low:Float, high:Float, openings:Int}

/** Where one cell of one storey is in a map. **/
private typedef Spot = {storey:Int, cell:Int}

/** Works out where lightning can shine into a map. The shader does the same sums for every pixel. **/
class StormLight {
	/** How many openings and columns the shader has room for. **/
	public static inline var MAX_OPENINGS = 12;

	public static inline var MAX_POSTS = 20;

	/** How many lit rooms, one above the other, the shader can tell apart in one cell. Any more stay dark. **/
	public static inline var MAX_SPANS = 2;

	/** Meters light can travel across a room for each meter it drops, with the lightning as low as it gets (`Strike.elevation`). **/
	public static inline var SLANT = 3.3;

	/** How much light climbs for each meter it comes across the grounds, at the lowest a near strike gets. **/
	static inline var CLIMB = .7;

	/** A glass wall's sill (`WorldBuilder`). **/
	static inline var SILL = .35;

	/** The least glass worth counting, in meters, above a lower part of the house. **/
	static inline var LEAST = 1.;

	static var known:Null<{map:GridMap, openings:Array<StormOpening>, glass:Array<GlassRoom>, cells:Array<Array<LitSpan>>}> = null;

	/** Every separate room with glass walls or a glass roof, on any storey. **/
	public static function glassRooms(map:GridMap):Array<GlassRoom> return study(map).glass;

	/** Where lightning gets into a map: at most MAX_OPENINGS, the front windows first and then the largest stretches of glass. **/
	public static function openings(map:GridMap):Array<StormOpening> return study(map).openings;

	/**
		Where lightning shines, cell by cell in rows from the south, lowest first: the rooms it reaches, and the
		walls right around them (where the window frames are). Everything else indoors stays dark.
	**/
	public static function cells(map:GridMap):Array<Array<LitSpan>> return study(map).cells;

	/** The openings whose light can get to a point, as bits. **/
	public static function openingsAt(map:GridMap, x:Float, y:Float, z:Float):Int {
		var s = Lambda.find(spansAt(map, x, y), s -> z > s.low - .01 && z < s.high + .01);
		return s == null ? 0 : s.openings;
	}

	static function spansAt(map:GridMap, x:Float, y:Float):Array<LitSpan> {
		var cx = Math.floor(x), cy = Math.floor(y);
		return cx < 0 || cy < 0 || cx >= map.width || cy >= map.height ? [] : cells(map)[cy * map.width + cx];
	}

	/** Whether someone at a point indoors can see the sky in a direction (a unit vector), leaving bars out of it. **/
	public static function reaches(map:GridMap, x:Float, y:Float, z:Float, dx:Float, dy:Float, dz:Float):Bool {
		var here = Lambda.find(spansAt(map, x, y), s -> z > s.low - .01 && z < s.high + .01), all = openings(map);
		if (here == null || dz < .001) return false;
		// Nothing shines through the ceiling: where the light crosses it, a taller part of the room has to begin.
		var up = (here.high - z) / dz, lid = here.high + .02;
		if (Lambda.exists(spansAt(map, x + dx * up, y + dy * up), s -> s.low < here.high - .05 && s.high > here.high + .05)) lid = 1000;
		for (n in 0...all.length) if (here.openings & 1 << n != 0) {
			var o = all[n], along = o.axis == 0 ? dx : o.axis == 1 ? dy : dz, from = o.axis == 0 ? x : o.axis == 1 ? y : z;
			if (Math.abs(along) < .0001) continue;
			var t = (o.at - from) / along;
			if (t < 0 || z + dz * t > lid) continue;
			var a = o.axis == 0 ? y + dy * t : x + dx * t, b = o.axis == 2 ? y + dy * t : z + dz * t;
			if (a > o.a0 && a < o.a1 && b > o.b0 && b < o.b1) return true;
		}
		return false;
	}

	/** Pillars the light can fall on, the ones deepest in it first. **/
	public static function posts(map:GridMap):Array<{x:Float, y:Float, radius:Float, top:Float}> {
		var found = [], all = openings(map);
		for (p in map.props) if (p.hidden != true) {
			var base = p.baseZ == null ? 0 : p.baseZ, wide = p.x1 - p.x0, deep = p.y1 - p.y0;
			// Tall, slim, about square and standing near the floor: not a table, a shelf or a hanging lamp.
			if (p.height - base < 2 || wide > .8 || deep > .8 || wide > deep * 1.5 || deep > wide * 1.5) continue;
			var x = (p.x0 + p.x1) / 2, y = (p.y0 + p.y1) / 2, slack = -1., room = map.sectorAtWorld(x, y, base + .1);
			if (room == null || base > room.floorZ + .5) continue;
			var bits = openingsAt(map, x, y, base + .1);
			for (n in 0...all.length) if (bits & 1 << n != 0 && all[n].axis < 2)
				slack = Math.max(slack, (all[n].b1 - base) * SLANT - Math.abs(all[n].at - (all[n].axis == 0 ? x : y)));
			if (slack > 0) found.push({slack: slack, post: {x: x, y: y, radius: (wide + deep) / 4, top: p.height}});
		}
		haxe.ds.ArraySort.sort(found, (a, b) -> a.slack > b.slack ? -1 : a.slack < b.slack ? 1 : 0);
		return [for (f in found.slice(0, MAX_POSTS)) f.post];
	}

	static function study(map:GridMap) {
		if (known != null && known.map == map) return known;
		var windows:Array<{opening:StormOpening, room:Array<Spot>}> = [], panes = [], glass:Array<GlassRoom> = [];
		var ground = map.layers.indexOf(map.floor(0));
		for (w in map.windows) {
			var cell = Std.int(w.y) * map.width + Std.int(w.x0), room = map.layers[ground].cells[cell];
			if (room != null) windows.push({
				opening: {room: room.name, glass: false, axis: 1, at: w.y, a0: w.x0, a1: w.x1, b0: w.bottom, b1: w.top,
					barsA: (w.x1 - w.x0) / 2, fromA: w.x0, barsB: 1.6, fromB: 2.65, barHalf: .07, reach: 9},
				room: roomAround(map, {storey: ground, cell: cell}),
			});
		}
		var seen = new Map<Int, Bool>(), size = map.width * map.height;
		for (k in 0...map.layers.length) for (i in 0...size) {
			var s = map.layers[k].cells[i];
			if (s == null || s.wallTex != "glass" && s.ceilTex != "glass" || seen.exists(k * size + i)) continue;
			var room = roomAround(map, {storey: k, cell: i});
			for (at in room) seen.set(at.storey * size + at.cell, true);
			glass.push(outline(map, s.name, room));
			for (o in panesOf(map, s.name, room)) panes.push({opening: o, room: room});
		}
		haxe.ds.ArraySort.sort(panes, (a, b) -> area(a.opening) > area(b.opening) ? -1 : area(a.opening) < area(b.opening) ? 1 : 0);
		var all = windows.concat(panes).slice(0, MAX_OPENINGS);
		var reached = [for (_ in map.layers) [for (_ in 0...size) 0]], sight:Null<Sight> = null, of = null;
		for (n in 0...all.length) {
			if (of != all[n].room) sight = new Sight(map, of = all[n].room);
			for (at in sight.lit(all[n].opening)) reached[at.storey][at.cell] |= 1 << n;
		}
		return known = {map: map, openings: [for (o in all) o.opening], glass: glass, cells: spans(map, reached)};
	}

	static function area(o:StormOpening):Float return (o.a1 - o.a0) * (o.b1 - o.b0);

	/** Whether two cells side by side with no wall between them are one room: all glass, or the same name. **/
	static function together(a:Sector, b:Sector):Bool
		return a.wallTex == "glass" || b.wallTex == "glass" ? a.wallTex == b.wallTex : a.name == b.name;

	/** Every cell of the room a cell is in, with the balconies that look into it from the storeys above. **/
	static function roomAround(map:GridMap, start:Spot):Array<Spot> {
		var size = map.width * map.height, seen = new Map<Int, Bool>(), found = [start], next = 0;
		seen.set(start.storey * size + start.cell, true);
		function join(from:Sector, k:Int, i:Int) {
			var s = map.layers[k].cells[i];
			if (s == null || !together(from, s) || seen.exists(k * size + i)) return;
			seen.set(k * size + i, true);
			found.push({storey: k, cell: i});
		}
		while (next < found.length) {
			var at = found[next++], here = map.layers[at.storey], s = here.cells[at.cell], cx = at.cell % map.width, cy = Std.int(at.cell / map.width);
			for (d in SIDES) {
				var nx = cx + d.x, ny = cy + d.y;
				if (nx < 0 || ny < 0 || nx >= map.width || ny >= map.height) continue;
				var beside = ny * map.width + nx;
				join(s, at.storey, beside);
				// Down over the rail, and up to whoever looks down here.
				var below = map.across(here, s, nx, ny);
				if (below.sector != null) join(s, map.layers.indexOf(map.floor(below.level)), beside);
				for (k in at.storey + 1...map.layers.length) {
					var balcony = map.layers[k].cells[beside];
					if (balcony != null && map.layers[k].open[at.cell] && map.across(map.layers[k], balcony, cx, cy).sector == s) join(s, k, beside);
				}
			}
		}
		haxe.ds.ArraySort.sort(found, (a, b) -> a.storey != b.storey ? a.storey - b.storey : a.cell - b.cell);
		return found;
	}

	static final SIDES = [{x: 0, y: -1}, {x: 0, y: 1}, {x: -1, y: 0}, {x: 1, y: 0}];

	static function outline(map:GridMap, name:String, room:Array<Spot>):GlassRoom {
		var r = {name: name, x0: 1e6, y0: 1e6, x1: -1e6, y1: -1e6, floor: 1e6, top: -1e6};
		for (at in room) {
			var s = map.layers[at.storey].cells[at.cell], cx = at.cell % map.width, cy = Std.int(at.cell / map.width);
			r.x0 = Math.min(r.x0, cx);
			r.y0 = Math.min(r.y0, cy);
			r.x1 = Math.max(r.x1, cx + 1);
			r.y1 = Math.max(r.y1, cy + 1);
			r.floor = Math.min(r.floor, s.floorZ);
			r.top = Math.max(r.top, s.ceilZ);
		}
		return r;
	}

	/** The glass of a room's walls that looks out over the grounds, and of its roof, in as few rectangles as its shape allows. **/
	static function panesOf(map:GridMap, name:String, room:Array<Spot>):Array<StormOpening> {
		var walls = [for (_ in SIDES) new Array<StormOpening>()], roof:Array<StormOpening> = [], strips:Array<StormOpening> = [], open = [];
		for (at in room) {
			var s = map.layers[at.storey].cells[at.cell], cx = at.cell % map.width, cy = Std.int(at.cell / map.width);
			// The cells come in rows from the south-west, so a wall only ever grows at its far end.
			for (d in 0...SIDES.length) {
				// Beside a lower room of the house only the step above its ceiling is wall.
				var beside = map.across(map.layers[at.storey], s, cx + SIDES[d].x, cy + SIDES[d].y).sector;
				if ((beside == null ? s.wallTex : s.upperTex) != "glass") continue;
				var sill = map.clearFrom(cx, cy, SIDES[d].x, SIDES[d].y, s.floorZ + SILL, s.ceilZ, CLIMB);
				if (s.ceilZ - sill < LEAST) continue;
				var axis = SIDES[d].x != 0 ? 0 : 1, place = axis == 0 ? cx + Math.max(0, SIDES[d].x) : cy + Math.max(0, SIDES[d].y), a = axis == 0 ? cy : cx;
				var before = Lambda.find(walls[d], w -> w.at == place && w.a1 == a && w.b0 == sill && w.b1 == s.ceilZ);
				if (before != null) before.a1 = a + 1;
				// WorldBuilder puts a bar every 2 m, and rails at .35 and 3.3 m.
				else walls[d].push({room: name, glass: true, axis: axis, at: place, a0: a, a1: a + 1, b0: sill, b1: s.ceilZ,
					barsA: 2, fromA: 0, barsB: 2.93, fromB: s.floorZ + .38, barHalf: .075, reach: 15});
			}
			if (s.ceilTex == "glass" && !Lambda.exists(map.stackAt(cx, cy), above -> above.floorZ > s.floorZ && above.ceilZ > s.ceilZ)) open.push({at: s.ceilZ, x: cx, y: cy});
		}
		// One roof can cover rooms on several storeys.
		haxe.ds.ArraySort.sort(open, (a, b) -> a.at != b.at ? (a.at < b.at ? -1 : 1) : a.y != b.y ? a.y - b.y : a.x - b.x);
		for (c in open) {
			var before = strips.length > 0 ? strips[strips.length - 1] : null;
			if (before != null && before.at == c.at && before.b0 == c.y && before.a1 == c.x) before.a1 = c.x + 1;
			else strips.push({room: name, glass: true, axis: 2, at: c.at, a0: c.x, a1: c.x + 1, b0: c.y, b1: c.y + 1,
				barsA: 2, fromA: 0, barsB: 2, fromB: 0, barHalf: .075, reach: 13});
		}
		for (r in strips) {
			var south = Lambda.find(roof, o -> o.at == r.at && o.a0 == r.a0 && o.a1 == r.a1 && o.b1 == r.b0);
			if (south != null) south.b1 = r.b1 else roof.push(r);
		}
		return Lambda.flatten([for (w in walls) joined(w)]).concat(roof);
	}

	/** Glass walls in one plane with the ones right above and beside them made one, so a tall house doesn't run out of openings. **/
	static function joined(walls:Array<StormOpening>):Array<StormOpening> {
		var list:Array<StormOpening> = [];
		for (w in walls) {
			var below = Lambda.find(list, o -> o.at == w.at && o.a0 == w.a0 && o.a1 == w.a1 && w.b0 >= o.b1 && w.b0 - o.b1 < 1);
			if (below != null) below.b1 = w.b1 else list.push(w);
		}
		haxe.ds.ArraySort.sort(list, (a, b) -> a.a0 < b.a0 ? -1 : a.a0 > b.a0 ? 1 : 0);
		var out:Array<StormOpening> = [];
		for (w in list) {
			var before = Lambda.find(out, o -> o.at == w.at && o.a1 == w.a0 && o.b0 == w.b0 && o.b1 == w.b1);
			if (before != null) before.a1 = w.a1 else out.push(w);
		}
		return out;
	}

	static function spans(map:GridMap, reached:Array<Array<Int>>):Array<Array<LitSpan>> {
		return [for (cy in 0...map.height) for (cx in 0...map.width) {
			var here = around(map, reached, cx, cy, 0).filter(s -> s.openings != 0);
			if (here.length == 0 && map.sectorAt(cx, cy) == null) {
				var beside = around(map, reached, cx, cy, 1), wall = {low: 1000., high: -1000., openings: 0};
				for (s in beside) if (s.openings != 0) {
					wall.low = Math.min(wall.low, s.low);
					wall.high = Math.max(wall.high, s.high);
					wall.openings |= s.openings;
				}
				// A wall shared with a dark room stays dark, or whatever hangs in it would flash.
				if (wall.openings != 0 && !Lambda.exists(beside, s -> s.openings == 0 && s.low < wall.high && s.high > wall.low)) here = [wall];
			}
			here.slice(0, MAX_SPANS);
		}];
	}

	/** The rooms in a square of cells, lowest first, with the openings that light each. **/
	static function around(map:GridMap, reached:Array<Array<Int>>, cx:Int, cy:Int, by:Int):Array<LitSpan> {
		var list:Array<LitSpan> = [];
		for (k in 0...map.layers.length) for (y in cy - by...cy + by + 1) for (x in cx - by...cx + by + 1) {
			if (x < 0 || y < 0 || x >= map.width || y >= map.height) continue;
			var i = y * map.width + x, s = map.layers[k].cells[i];
			if (s != null) list.push({low: s.floorZ, high: s.ceilZ, openings: reached[k][i]});
		}
		return list;
	}
}

/** Straight lines across the floor plan of one room, to find the cells that see its openings. **/
private class Sight {
	final map:GridMap;
	final room:Array<Spot>;
	final plans = new Map<String, Array<Bool>>();
	final edges = new Map<String, Array<{x:Float, y:Float}>>();
	final near = new Map<Int, Bool>();

	public function new(map:GridMap, room:Array<Spot>) {
		this.map = map;
		this.room = room;
	}

	/** The cells light can get to from an opening: not the ones round a corner, behind a wall or deep under a lower ceiling. **/
	public function lit(o:StormOpening):Array<Spot> {
		var low = o.axis == 2 ? o.at - .5 : o.b0, high = o.axis == 2 ? o.at : o.b1, points = [];
		// Any way under a roof crosses its edge.
		if (o.axis == 2) for (y in Std.int(o.b0)...Std.int(o.b1)) for (x in Std.int(o.a0)...Std.int(o.a1)) {
			if (x == o.a0 || x == o.a1 - 1 || y == o.b0 || y == o.b1 - 1) points.push({x: x + .5, y: y + .5});
		}
		else for (i in 0...Std.int((o.a1 - o.a0) * 2)) {
			var a = o.a0 + .25 + i * .5;
			points.push(o.axis == 0 ? {x: o.at, y: a} : {x: a, y: o.at});
		}
		return room.filter(at -> {
			var cx = at.cell % map.width, cy = Std.int(at.cell / map.width), s = map.layers[at.storey].cells[at.cell];
			if (s.floorZ >= high) return false;
			var way = plan(low, high);
			if (s.ceilZ <= low) {
				// The opening is all above this ceiling, so its light has to slant in from a taller part of the room.
				if (!besideTaller(at, s, cx, cy)) return false;
				way = both(low, high, s.floorZ, s.ceilZ);
			} else if (o.axis == 2 && cx >= o.a0 && cx < o.a1 && cy >= o.b0 && cy < o.b1) return true;
			// From farther off, neither the bolt's light nor the sky's gets here.
			var far = o.glass ? Math.max(o.reach, (high - s.floorZ) * StormLight.SLANT) + 1 : Math.POSITIVE_INFINITY;
			var within = points.filter(p -> distance(p, cx + .5, cy + .5) <= far);
			for (from in [{x: .5, y: .5}, {x: .1, y: .1}, {x: .9, y: .1}, {x: .1, y: .9}, {x: .9, y: .9}])
				for (to in within) if (clear(way, cx + from.x, cy + from.y, to)) return true;
			return false;
		});
	}

	static function distance(p:{x:Float, y:Float}, x:Float, y:Float):Float return Math.sqrt((p.x - x) * (p.x - x) + (p.y - y) * (p.y - y));

	/** Which cells have a room somewhere between two heights. The others are in the way. **/
	function plan(low:Float, high:Float):Array<Bool> {
		var key = '$low,$high', p = plans.get(key);
		if (p == null) plans.set(key, p = [for (cy in 0...map.height) for (cx in 0...map.width)
			Lambda.exists(map.stackAt(cx, cy), s -> s.floorZ < high && s.ceilZ > low)]);
		return p;
	}

	function both(low:Float, high:Float, floor:Float, ceil:Float):Array<Bool> {
		var key = '$low,$high,$floor,$ceil', p = plans.get(key);
		if (p == null) {
			var a = plan(low, high), b = plan(floor, ceil);
			plans.set(key, p = [for (i in 0...a.length) a[i] || b[i]]);
		}
		return p;
	}

	/** Whether a cell is close enough to a part of the room that rises past its ceiling for light to slant in under it. **/
	function besideTaller(at:Spot, s:Sector, cx:Int, cy:Int):Bool {
		var id = at.storey * map.width * map.height + at.cell;
		if (!near.exists(id)) {
			var way = plan(s.floorZ, s.ceilZ), far = (s.ceilZ - s.floorZ) * StormLight.SLANT + 1;
			near.set(id, Lambda.exists(taller(s.ceilZ), p -> distance(p, cx + .5, cy + .5) <= far && clear(way, cx + .5, cy + .5, p)));
		}
		return near.get(id);
	}

	/** The cells round the edge of the parts of the room that rise past a height. **/
	function taller(z:Float):Array<{x:Float, y:Float}> {
		var key = '$z', found = edges.get(key);
		if (found != null) return found;
		var tall = [for (_ in 0...map.width * map.height) false];
		for (at in room) {
			var s = map.layers[at.storey].cells[at.cell];
			if (s.floorZ < z - .05 && s.ceilZ > z + .05) tall[at.cell] = true;
		}
		found = [for (i in 0...tall.length) if (tall[i]) {
			var x = i % map.width, y = Std.int(i / map.width);
			if (x == 0 || y == 0 || x == map.width - 1 || y == map.height - 1 || !tall[i - 1] || !tall[i + 1] || !tall[i - map.width] || !tall[i + map.width]) {x: x + .5, y: y + .5};
		}];
		edges.set(key, found);
		return found;
	}

	function clear(way:Array<Bool>, x:Float, y:Float, to:{x:Float, y:Float}):Bool {
		// Every half meter: walls are at least a meter thick.
		var dx = to.x - x, dy = to.y - y, steps = Math.ceil(Math.sqrt(dx * dx + dy * dy) * 2);
		for (i in 1...steps) if (!way[Math.floor(y + dy * i / steps) * map.width + Math.floor(x + dx * i / steps)]) return false;
		return true;
	}
}
