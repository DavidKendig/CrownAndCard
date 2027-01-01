// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import world.GridMap.Sector;

/** What kind of hole an opening is. **/
enum abstract OpeningKind(Int) {
	/** A window, or a row of them. **/
	var Window = 0;

	/** A stretch of glass wall or roof. **/
	var Glass = 1;

	/** A side with no wall. **/
	var Open = 2;
}

/**
	A hole the storm's light comes in by: a window, a stretch of glass wall or
	roof, or an open side. It's a rectangle crossed by evenly spaced bars. A row
	of windows is one opening that repeats along `a`.
**/
typedef StormOpening = {
	/** The name of the room it lights. **/
	var room:String;

	var kind:OpeningKind;

	/** The axis the opening faces along (0 = x, 1 = y, 2 = z) and where it sits on it. **/
	var axis:Int;
	var at:Float;

	/** Its extent: `a` runs along x (or y when it faces x), `b` runs up (or along y in a roof). **/
	var a0:Float;
	var a1:Float;
	var b0:Float;
	var b1:Float;

	/** A row of windows: how far apart they start, and how wide each one is. **/
	var every:Float;
	var wide:Float;

	/** Bars: spacing and one bar's place on each axis, and half a bar's width. **/
	var barsA:Float;
	var fromA:Float;
	var barsB:Float;
	var fromB:Float;
	var barHalf:Float;

	/** How far the sky's scattered light reaches in, in meters. **/
	var reach:Float;
}

/** The outline and heights of a room with glass walls, a glass roof or open sides. **/
typedef AiryRoom = {name:String, x0:Float, y0:Float, x1:Float, y1:Float, floor:Float, top:Float}

/** Heights in one cell that lightning shines between, and the openings it comes in by (bit n for opening n). **/
typedef LitSpan = {low:Float, high:Float, openings:Int}

/** One cell of a room: the cell, and which of the rooms stacked in it. **/
private typedef Spot = {storey:Int, cell:Int}

/** An opening and what it's really made of: one hole, or more where they had to be put together. **/
private typedef Found = {opening:StormOpening, holes:Array<Hole>}

/** A hole with every cell of its room, and where the inside of its wall is. **/
private typedef Hole = {opening:StormOpening, room:Array<Spot>, face:Float}

/** Openings as they are, and put together into fewer. **/
private typedef Choice = {fine:Array<Found>, rough:Array<Found>}

/** A window, real or painted, with its room and its bars. **/
private typedef Pane = {
	var axis:Int;
	var at:Float;
	var inward:Int;
	var a0:Float;
	var a1:Float;
	var bottom:Float;
	var top:Float;
	var name:String;
	var room:Array<Spot>;
	var barsB:Float;
	var fromB:Float;
	var barHalf:Float;
	var reach:Float;
}

/** Works out where lightning can shine into a map. The shader does the same sums for every pixel. **/
class StormLight {
	/** How many openings and columns the shader has room for. **/
	public static inline var MAX_OPENINGS = 12;

	public static inline var MAX_POSTS = 28;

	/** How many lit rooms, one above the other, the shader can tell apart in one cell. Any more stay dark. **/
	public static inline var MAX_SPANS = 2;

	/** Meters light can travel across a room for each meter it drops, with the lightning as low as it gets (`Strike.elevation`). **/
	public static inline var SLANT = 3.3;

	/** Windows farther apart than this light the room one by one, not as a row. **/
	static inline var ROW_GAP = 8;

	/** How much light climbs for each meter it comes across the grounds, at the lowest a near strike gets. **/
	static inline var CLIMB = .7;

	/** The curb of a glass wall (`WorldBuilder`), and the balustrade of an open side. **/
	static inline var SILL = .35;

	static inline var RAIL = 1.;

	/** The least glass worth counting, in meters, above a lower part of the house. **/
	static inline var LEAST = 1.;

	/** Longer than any wall: an opening that doesn't repeat. **/
	static inline var WHOLE = 1000.;

	static final SIDES = [{x: 0, y: -1}, {x: 0, y: 1}, {x: -1, y: 0}, {x: 1, y: 0}];

	static var known:Null<Study> = null;

	static function study(map:GridMap):Study {
		if (known == null || known.map != map) known = new Study(map);
		return known;
	}

	/** Every separate room with glass walls or a glass roof, on any storey. **/
	public static function glassRooms(map:GridMap):Array<AiryRoom> return study(map).glass;

	/** Every separate room open to the grounds. **/
	public static function openRooms(map:GridMap):Array<AiryRoom> return study(map).open;

	/** Where lightning gets into a map: at most MAX_OPENINGS. What's left out stays dark. **/
	public static function openings(map:GridMap):Array<StormOpening> return study(map).openings;

	/** The rooms whose glass, open sides or windows didn't fit, by name. **/
	public static function leftOut(map:GridMap):Array<String> {
		var names:Array<String> = [];
		for (f in study(map).found.slice(MAX_OPENINGS)) {
			var own:Array<String> = [];
			for (h in f.holes) if (own.indexOf(h.opening.room) < 0) own.push(h.opening.room);
			names = names.concat(own);
		}
		return names;
	}

	/**
		Where lightning shines, cell by cell in rows from the south, lowest first: the rooms it reaches, and the
		walls right around them (where the window frames are). Everything else indoors stays dark.
	**/
	public static function cells(map:GridMap):Array<Array<LitSpan>> return study(map).cells();

	/** The height each cell is outdoors from: the roof over it, or far below the ground where nothing is built. **/
	public static function roofs(map:GridMap):Array<Float> {
		var high = [for (cy in 0...map.height) for (cx in 0...map.width) standing(map, cx, cy)];
		for (w in throughWindows(map)) for (cell in wallOf(map, w)) high[cell] = HouseWindows.outside(w).bottom - .25;
		return high;
	}

	/** The windows that go right through their wall and are open to the sky, not to a roofed terrace. **/
	static function throughWindows(map:GridMap):Array<HouseWindows.HouseWindow>
		return [for (w in HouseWindows.glazed(map)) if (w.depth > 0 && HouseWindows.beyond(map, w) == null) w];

	/** The wall cells a window is in. **/
	static function wallOf(map:GridMap, w:HouseWindows.HouseWindow):Array<Int> {
		var out = w.inward > 0 ? w.at - 1 : w.at, wide = HouseWindows.outside(w);
		return [for (a in Math.floor(wide.a0)...Math.ceil(wide.a1)) w.axis == 0 ? a * map.width + out : out * map.width + a];
	}

	static function standing(map:GridMap, cx:Int, cy:Int):Float {
		var roof = map.roofAt(cx, cy), high = roof == null ? -WHOLE : roof;
		// The strip outside a glass wall or an open side is open ground.
		if (roof == null) for (d in SIDES) if (Lambda.exists(map.stackAt(cx + d.x, cy + d.y), airy) && map.facesOutside(cx, cy, -d.x, -d.y)) return high;
		// Beside a taller room, over a low one too, is the back of that room's own wall. The outside of the house stands a cell farther out.
		for (dy in -1...2) for (dx in -1...2) {
			var beside = map.houseAt(cx + dx, cy + dy);
			if (beside != null && beside > high) high = beside;
		}
		return high;
	}

	static inline function airy(s:Sector):Bool return GridMap.airy(s);

	/** The openings whose light can get to a point, as bits. **/
	public static function openingsAt(map:GridMap, x:Float, y:Float, z:Float):Int {
		var s = spanAt(map, x, y, z);
		return s == null ? 0 : s.openings;
	}

	static function spanAt(map:GridMap, x:Float, y:Float, z:Float):Null<LitSpan>
		return Lambda.find(spansAt(map, x, y), s -> z > s.low - .01 && z < s.high + .01);

	static function spansAt(map:GridMap, x:Float, y:Float):Array<LitSpan> {
		var cx = Math.floor(x), cy = Math.floor(y);
		return cx < 0 || cy < 0 || cx >= map.width || cy >= map.height ? [] : cells(map)[cy * map.width + cx];
	}

	/** Whether lightning reaches any part of a room. Outdoors (null) it always does. **/
	public static function reachesRoom(map:GridMap, room:Null<Sector>):Bool
		return room == null || map.grounds != null && room == map.grounds.room || study(map).reached().indexOf(room) >= 0;

	/** Whether someone at a point indoors can see the sky in a direction (a unit vector), leaving bars out of it. **/
	public static function reaches(map:GridMap, x:Float, y:Float, z:Float, dx:Float, dy:Float, dz:Float):Bool {
		var here = spanAt(map, x, y, z), all = openings(map);
		if (here == null || dz < .001) return false;
		// Nothing shines through the ceiling: where the light crosses it, a taller part of the room has to begin.
		var up = (here.high - z) / dz, lid = here.high + .02;
		if (Lambda.exists(spansAt(map, x + dx * up, y + dy * up), s -> s.low < here.high - .05 && s.high > here.high + .05)) lid = WHOLE;
		for (n in 0...all.length) if (here.openings & 1 << n != 0) {
			var o = all[n], along = o.axis == 0 ? dx : o.axis == 1 ? dy : dz, from = o.axis == 0 ? x : o.axis == 1 ? y : z;
			if (Math.abs(along) < .0001) continue;
			var t = (o.at - from) / along;
			if (t < 0 || z + dz * t > lid) continue;
			var a = o.axis == 0 ? y + dy * t : x + dx * t, b = o.axis == 2 ? y + dy * t : z + dz * t;
			if (a > o.a0 && a < o.a1 && (a - o.a0) % o.every < o.wide && b > o.b0 && b < o.b1) return true;
		}
		return false;
	}

	/** Columns and pillars the light can fall on, the ones deepest in it first. **/
	public static function posts(map:GridMap):Array<{x:Float, y:Float, radius:Float, top:Float}> {
		var found = [], all = openings(map);
		for (p in map.props) if (p.hidden != true) {
			var base = p.baseZ == null ? 0. : p.baseZ, wide = p.x1 - p.x0, deep = p.y1 - p.y0;
			if (p.height - base < 2) continue; // a stool or a pedestal
			var x = (p.x0 + p.x1) / 2, y = (p.y0 + p.y1) / 2, slack = -1., room = map.roomAt(x, y, base + .1);
			if (p.kind != "column") {
				// Anything slim, about square and standing near the floor is a pillar too, but not a table, a shelf, a lamppost or a hanging lamp.
				var thin = Math.min(wide, deep), thick = Math.max(wide, deep);
				if (thin < .2 || thick > .8 || thick > thin * 1.5 || room == null || base > room.floorZ + .5) continue;
			}
			var bits = openingsAt(map, x, y, base + .1);
			for (n in 0...all.length) if (bits & 1 << n != 0 && all[n].axis < 2)
				slack = Math.max(slack, (all[n].b1 - base) * SLANT - Math.abs(all[n].at - (all[n].axis == 0 ? x : y)));
			if (slack > 0) found.push({slack: slack, post: {x: x, y: y, radius: (wide + deep) / 4, top: p.height}});
		}
		haxe.ds.ArraySort.sort(found, (a, b) -> order(b.slack, a.slack));
		return [for (f in found.slice(0, MAX_POSTS)) f.post];
	}

	static inline function order(a:Float, b:Float):Int return a < b ? -1 : a > b ? 1 : 0;

	/** The windows gathered into rows: the real ones, and the ones that are pictures. `rough` rows can run on through several rooms. **/
	static function windows(map:GridMap, roomOf:Spot -> Array<Spot>):{real:Choice, painted:Choice} {
		var real:Array<Pane> = [], painted:Array<Pane> = [];
		function add(to:Array<Pane>, w:HouseWindows.PaintedWindow, barsB:Float, fromB:Float, barHalf:Float, reach:Float) {
			var row = Math.floor(w.at + w.inward * .5), along = Math.floor(w.a0 + .5);
			var cx = w.axis == 0 ? row : along, cy = w.axis == 0 ? along : row, stack = map.stackAt(cx, cy);
			for (k => s in stack) if (s.floorZ < w.top && s.ceilZ > w.bottom) {
				to.push({axis: w.axis, at: w.at, inward: w.inward, a0: w.a0, a1: w.a1, bottom: w.bottom, top: w.top, name: s.name,
					room: roomOf({storey: k, cell: cy * map.width + cx}), barsB: barsB, fromB: fromB, barHalf: barHalf, reach: reach});
				return;
			}
		}
		for (w in map.windows) add(real, {axis: w.axis, at: w.at, inward: w.inward, a0: w.a0, a1: w.a1, bottom: w.bottom, top: w.top}, 1.6, w.bottom + 1.5, .07, 9);
		for (w in map.paintedWindows) {
			// Its picture has a rail a little above the middle of the glass, and one a good fifth of the way up and down from there.
			var tall = w.top - w.bottom;
			add(painted, w, tall * .227, w.bottom + tall * .517, .04, 7);
		}
		return {real: {fine: rows(real, false), rough: rows(real, true)}, painted: {fine: rows(painted, false), rough: rows(painted, true)}};
	}

	/** Gathers windows into evenly spaced rows along one wall, so a long row costs no more than one window. **/
	static function rows(windows:Array<Pane>, through:Bool):Array<Found> {
		var out:Array<Found> = [], left = windows.copy();
		haxe.ds.ArraySort.sort(left, (a, b) -> order(a.a0, b.a0));
		while (left.length > 0) {
			var row = [left.shift()], w = row[0], wide = w.a1 - w.a0;
			for (o in left.copy()) {
				if (o.axis != w.axis || o.at != w.at || o.inward != w.inward || o.bottom != w.bottom || o.top != w.top || !through && o.room != w.room || Math.abs(o.a1 - o.a0 - wide) > .001) continue;
				var gap = o.a0 - row[row.length - 1].a0;
				if (gap < .001) {
					left.remove(o); // the same picture twice
					continue;
				}
				if (row.length > 1 ? Math.abs(gap - (row[1].a0 - w.a0)) > .001 : gap > ROW_GAP) break;
				row.push(o);
				left.remove(o);
			}
			function opening(first:Pane, last:Pane, every:Float):StormOpening return {
				room: first.name, kind: Window, axis: w.axis, at: w.at, a0: first.a0, a1: last.a1, b0: w.bottom, b1: w.top, every: every, wide: wide,
				barsA: wide / 2, fromA: w.a0, barsB: w.barsB, fromB: w.fromB, barHalf: w.barHalf, reach: w.reach,
			};
			out.push({
				opening: opening(w, row[row.length - 1], row.length > 1 ? row[1].a0 - w.a0 : WHOLE),
				holes: [for (o in row) {opening: opening(o, o, WHOLE), room: o.room, face: w.inward > 0 ? Math.floor(w.at + .5) : Math.floor(w.at - .5) + 1}],
			});
		}
		return out;
	}

	/** How much of an opening there is, in square meters. **/
	static function area(o:StormOpening):Float {
		var across = o.a1 - o.a0;
		if (o.every < WHOLE) across = Math.round((across - o.wide) / o.every + 1) * o.wide;
		return across * (o.b1 - o.b0);
	}

	/** Every room's largest opening comes before any room's second, so no room goes dark while another has some to spare. **/
	static function fairly(list:Array<Found>):Array<Found> {
		haxe.ds.ArraySort.sort(list, (a, b) -> order(area(b.opening), area(a.opening)));
		var seen:Array<{room:Array<Spot>, times:Int}> = [], ranked = [];
		for (f in list) {
			var rank = list.length, rooms:Array<Array<Spot>> = [];
			for (h in f.holes) if (rooms.indexOf(h.room) < 0) rooms.push(h.room);
			for (room in rooms) {
				var s = Lambda.find(seen, s -> s.room == room);
				if (s == null) seen.push(s = {room: room, times: 0});
				if (s.times < rank) rank = s.times;
				s.times++;
			}
			ranked.push({found: f, rank: rank});
		}
		haxe.ds.ArraySort.sort(ranked, (a, b) -> a.rank - b.rank);
		return [for (r in ranked) r.found];
	}

	/** Whether two cells side by side with no wall between them are one room: all glass, all open, or the same name. **/
	static function together(a:Sector, b:Sector):Bool return airy(a) || airy(b) ? a.wallTex == b.wallTex : a.name == b.name;

	/** Whether two rooms side by side meet at any height. **/
	static inline function meet(a:Sector, b:Sector):Bool return a.ceilZ > b.floorZ && a.floorZ < b.ceilZ;

	/** Every cell of the room a cell is in, with the balconies that look into it. **/
	static function roomAround(map:GridMap, start:Spot):Array<Spot> {
		var size = map.width * map.height, seen = new Map<Int, Bool>(), found = [start], next = 0;
		seen.set(start.storey * size + start.cell, true);
		while (next < found.length) {
			var at = found[next++], cx = at.cell % map.width, cy = Std.int(at.cell / map.width), s = map.stackAt(cx, cy)[at.storey];
			for (d in SIDES) for (k => beside in map.stackAt(cx + d.x, cy + d.y)) {
				var cell = (cy + d.y) * map.width + cx + d.x;
				if (!meet(s, beside) || !together(s, beside) || seen.exists(k * size + cell)) continue;
				seen.set(k * size + cell, true);
				found.push({storey: k, cell: cell});
			}
		}
		haxe.ds.ArraySort.sort(found, (a, b) -> a.storey != b.storey ? a.storey - b.storey : a.cell - b.cell);
		return found;
	}

	static function outline(map:GridMap, name:String, room:Array<Spot>):AiryRoom {
		var r = {name: name, x0: 1e6, y0: 1e6, x1: -1e6, y1: -1e6, floor: 1e6, top: -1e6};
		for (at in room) {
			var cx = at.cell % map.width, cy = Std.int(at.cell / map.width), s = map.stackAt(cx, cy)[at.storey];
			r.x0 = Math.min(r.x0, cx);
			r.y0 = Math.min(r.y0, cy);
			r.x1 = Math.max(r.x1, cx + 1);
			r.y1 = Math.max(r.y1, cy + 1);
			r.floor = Math.min(r.floor, s.floorZ);
			r.top = Math.max(r.top, s.ceilZ);
		}
		return r;
	}

	/**
		The glass or open sides of a room that look out over the grounds, and the glass of its roof: `fine` in as few
		rectangles as its shape allows, and `rough` with everything that faces one way made one.
	**/
	static function sidesOf(map:GridMap, name:String, room:Array<Spot>):Choice {
		var walls = [for (_ in SIDES) new Array<StormOpening>()], roof:Array<StormOpening> = [], strips:Array<StormOpening> = [], open = [];
		for (at in room) {
			var cx = at.cell % map.width, cy = Std.int(at.cell / map.width), s = map.stackAt(cx, cy)[at.storey], glass = s.wallTex != "open";
			// The cells come in rows from the south-west, so a wall only ever grows at its far end.
			for (d => side in SIDES) {
				// Beside a lower room of the house only the step above its ceiling is wall.
				var step = Lambda.exists(map.stackAt(cx + side.x, cy + side.y), n -> meet(s, n));
				if (glass && (step ? s.upperTex : s.wallTex) != "glass") continue;
				// The side toward the house can be a wall like any other.
				if (airy(s) && s.innerTex != null && !map.facesOutside(cx, cy, side.x, side.y)) continue;
				var sill = map.clearFrom(cx, cy, side.x, side.y, s.floorZ + (glass ? SILL : RAIL), s.ceilZ, CLIMB);
				if (s.ceilZ - sill < LEAST) continue;
				var axis = side.x != 0 ? 0 : 1, place = axis == 0 ? cx + Math.max(0, side.x) : cy + Math.max(0, side.y), a = axis == 0 ? cy : cx;
				var before = Lambda.find(walls[d], w -> w.at == place && w.a1 == a && w.b0 == sill && w.b1 == s.ceilZ);
				if (before != null) before.a1 = a + 1;
				// WorldBuilder puts a bar every 2 m, and rails at .35, 3.3 and 6.2 m.
				else if (glass) walls[d].push({room: name, kind: Glass, axis: axis, at: place, a0: a, a1: a + 1, b0: sill, b1: s.ceilZ, every: WHOLE, wide: WHOLE,
					barsA: 2, fromA: 0, barsB: 2.93, fromB: s.floorZ + .38, barHalf: .075, reach: 15});
				else walls[d].push({room: name, kind: Open, axis: axis, at: place, a0: a, a1: a + 1, b0: sill, b1: s.ceilZ, every: WHOLE, wide: WHOLE,
					barsA: WHOLE, fromA: WHOLE / 2, barsB: WHOLE, fromB: WHOLE / 2, barHalf: 0, reach: 12});
			}
			if (s.ceilTex == "glass" && !Lambda.exists(map.stackAt(cx, cy), above -> above.floorZ > s.floorZ && above.ceilZ > s.ceilZ)) open.push({at: s.ceilZ, x: cx, y: cy});
		}
		// One roof can cover rooms on several storeys.
		haxe.ds.ArraySort.sort(open, (a, b) -> a.at != b.at ? order(a.at, b.at) : a.y != b.y ? a.y - b.y : a.x - b.x);
		for (c in open) {
			var before = strips.length > 0 ? strips[strips.length - 1] : null;
			if (before != null && before.at == c.at && before.b0 == c.y && before.a1 == c.x) before.a1 = c.x + 1;
			else strips.push({room: name, kind: Glass, axis: 2, at: c.at, a0: c.x, a1: c.x + 1, b0: c.y, b1: c.y + 1, every: WHOLE, wide: WHOLE,
				barsA: 2, fromA: 0, barsB: 2, fromB: 0, barHalf: .075, reach: 13});
		}
		for (r in strips) {
			var south = Lambda.find(roof, o -> o.at == r.at && o.a0 == r.a0 && o.a1 == r.a1 && o.b1 == r.b0);
			if (south != null) south.b1 = r.b1 else roof.push(r);
		}
		var fine:Array<Found> = [], rough:Array<Found> = [], ways = [for (d => side in SIDES) {list: joined(walls[d]), out: side.x + side.y}].concat([{list: roof, out: 1}]);
		for (way in ways) if (way.list.length > 0) {
			var holes = [for (o in way.list) {opening: o, room: room, face: o.at}], all = Reflect.copy(way.list[0]);
			for (h in holes) {
				var o = h.opening;
				fine.push({opening: o, holes: [h]});
				all.at = way.out > 0 ? Math.max(all.at, o.at) : Math.min(all.at, o.at);
				all.a0 = Math.min(all.a0, o.a0);
				all.a1 = Math.max(all.a1, o.a1);
				all.b0 = Math.min(all.b0, o.b0);
				all.b1 = Math.max(all.b1, o.b1);
			}
			rough.push({opening: all, holes: holes});
		}
		return {fine: fine, rough: rough};
	}

	/** Walls in one plane with the ones right above and beside them made one, so a tall house doesn't run out of openings. **/
	static function joined(walls:Array<StormOpening>):Array<StormOpening> {
		var stacked:Array<StormOpening> = [];
		for (w in sideways(walls)) {
			var below = Lambda.find(stacked, o -> o.at == w.at && o.a0 == w.a0 && o.a1 == w.a1 && w.b0 >= o.b1 && w.b0 - o.b1 < 1);
			if (below != null) below.b1 = w.b1 else stacked.push(w);
		}
		return sideways(stacked);
	}

	static function sideways(walls:Array<StormOpening>):Array<StormOpening> {
		var list = walls.copy(), out:Array<StormOpening> = [];
		haxe.ds.ArraySort.sort(list, (a, b) -> a.a0 != b.a0 ? order(a.a0, b.a0) : order(a.b0, b.b0));
		for (w in list) {
			var before = Lambda.find(out, o -> o.at == w.at && o.a1 == w.a0 && o.b0 == w.b0 && o.b1 == w.b1);
			if (before != null) before.a1 = w.a1 else out.push(w);
		}
		return out;
	}
}

/** What's been worked out about one map. The slow part, which cells the light gets to, waits until it's asked for. **/
@:access(world.StormLight)
private class Study {
	public final map:GridMap;
	public final glass:Array<AiryRoom> = [];
	public final open:Array<AiryRoom> = [];

	/** Every opening there is, the ones that matter most first. **/
	public final found:Array<Found>;

	public final openings:Array<StormOpening>;

	/** The most rooms stacked in any cell. **/
	final storeys:Int;

	final size:Int;

	/** The room each spot belongs to, as far as they've been asked for. **/
	final rooms = new Map<Int, Array<Spot>>();

	var lit:Null<{cells:Array<Array<LitSpan>>, reached:Array<Sector>}> = null;

	public function new(map:GridMap) {
		this.map = map;
		size = map.width * map.height;
		var deepest = 0, choices:Array<Choice> = [], studied:Array<Array<Spot>> = [];
		for (cy in 0...map.height) for (cx in 0...map.width) {
			var stack = map.stackAt(cx, cy);
			if (stack.length > deepest) deepest = stack.length;
			for (k => s in stack) {
				if (!StormLight.airy(s) && s.ceilTex != "glass") continue;
				var room = roomOf({storey: k, cell: cy * map.width + cx});
				if (studied.indexOf(room) >= 0) continue;
				studied.push(room);
				(s.wallTex == "open" ? open : glass).push(StormLight.outline(map, s.name, room));
				choices.push(StormLight.sidesOf(map, s.name, room));
			}
		}
		storeys = deepest;
		var windows = StormLight.windows(map, roomOf), real:Array<Found> = [], painted = windows.painted.fine;
		choices.push(windows.real);
		choices.push(windows.painted);
		// A round or ragged glass room has dozens of little sides, and a long corridor a window for every bedroom.
		// Where that's too many they're put together, beginning with what saves the most.
		var count = Lambda.fold(choices, (c, sum) -> sum + c.fine.length, 0);
		haxe.ds.ArraySort.sort(choices, (a, b) -> (b.fine.length - b.rough.length) - (a.fine.length - a.rough.length));
		for (c in choices) {
			var rough = count > StormLight.MAX_OPENINGS;
			if (rough) count -= c.fine.length - c.rough.length;
			if (c == windows.painted) painted = rough ? c.rough : c.fine else real = real.concat(rough ? c.rough : c.fine);
		}
		found = StormLight.fairly(real).concat(StormLight.fairly(painted));
		openings = [for (f in found.slice(0, StormLight.MAX_OPENINGS)) f.opening];
	}

	function roomOf(spot:Spot):Array<Spot> {
		var room = rooms.get(spot.storey * size + spot.cell);
		if (room == null) {
			room = StormLight.roomAround(map, spot);
			for (at in room) rooms.set(at.storey * size + at.cell, room);
		}
		return room;
	}

	public function cells():Array<Array<LitSpan>> return light().cells;

	/** Every room with a lit cell. **/
	public function reached():Array<Sector> return light().reached;

	function light() {
		if (lit != null) return lit;
		var bits = [for (_ in 0...storeys) [for (_ in 0...size) 0]], rooms:Array<Sector> = [], sights:Array<{room:Array<Spot>, sight:Sight}> = [];
		for (n in 0...openings.length) {
			for (hole in found[n].holes) {
				var s = Lambda.find(sights, s -> s.room == hole.room);
				if (s == null) sights.push(s = {room: hole.room, sight: new Sight(map, hole.room)});
				for (at in s.sight.lit(hole)) {
					bits[at.storey][at.cell] |= 1 << n;
					var room = map.stackAt(at.cell % map.width, Std.int(at.cell / map.width))[at.storey];
					if (rooms.indexOf(room) < 0) rooms.push(room);
				}
			}
		}
		return lit = {cells: spans(bits), reached: rooms};
	}

	function spans(bits:Array<Array<Int>>):Array<Array<LitSpan>> {
		var out = [for (cy in 0...map.height) for (cx in 0...map.width) {
			var here = around(bits, cx, cy, 0).filter(s -> s.openings != 0);
			if (here.length == 0) {
				var beside = around(bits, cx, cy, 1), wall = {low: 1000., high: -1000., openings: 0};
				for (s in beside) if (s.openings != 0) {
					wall.low = Math.min(wall.low, s.low);
					wall.high = Math.max(wall.high, s.high);
					wall.openings |= s.openings;
				}
				// A wall shared with a dark room stays dark, or whatever hangs in it would flash.
				if (wall.openings != 0 && !Lambda.exists(beside, s -> s.openings == 0 && s.low < wall.high && s.high > wall.low)) here = [wall];
			}
			here.slice(0, StormLight.MAX_SPANS);
		}];
		for (w in StormLight.throughWindows(map)) for (cell in StormLight.wallOf(map, w)) out[cell] = [];
		return out;
	}

	/** The rooms in a square of cells, lowest first, with the openings that light each. **/
	function around(bits:Array<Array<Int>>, cx:Int, cy:Int, by:Int):Array<LitSpan> {
		var list:Array<LitSpan> = [];
		for (k in 0...storeys) for (y in cy - by...cy + by + 1) for (x in cx - by...cx + by + 1) {
			var s = map.stackAt(x, y)[k];
			if (s != null) list.push({low: s.floorZ, high: s.ceilZ, openings: bits[k][y * map.width + x]});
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
	public function lit(hole:Hole):Array<Spot> {
		var o = hole.opening, low = o.axis == 2 ? o.at - .5 : o.b0, high = o.axis == 2 ? o.at : o.b1, points = [];
		// Any way under a roof crosses its edge.
		if (o.axis == 2) for (y in Std.int(o.b0)...Std.int(o.b1)) for (x in Std.int(o.a0)...Std.int(o.a1)) {
			if (x == o.a0 || x == o.a1 - 1 || y == o.b0 || y == o.b1 - 1) points.push({x: x + .5, y: y + .5});
		}
		else {
			var count = Std.int(Math.max(1, (o.a1 - o.a0) * 2));
			for (i in 0...count) {
				var a = o.a0 + (i + .5) * (o.a1 - o.a0) / count;
				points.push(o.axis == 0 ? {x: hole.face, y: a} : {x: a, y: hole.face});
			}
		}
		// All of them lie in this rectangle.
		var x0 = o.axis == 0 ? hole.face : o.a0, x1 = o.axis == 0 ? hole.face : o.a1, y0 = o.axis == 0 ? o.a0 : o.axis == 1 ? hole.face : o.b0, y1 = o.axis == 0 ? o.a1 : o.axis == 1 ? hole.face : o.b1;
		function sees(at:Spot, from:Array<{x:Float, y:Float}>):Bool {
			var cx = at.cell % map.width, cy = Std.int(at.cell / map.width), s = map.stackAt(cx, cy)[at.storey];
			if (s.floorZ >= high) return false;
			// From farther off, neither the bolt's light nor the sky's gets here.
			var far = o.kind != Window ? Math.max(o.reach, (high - s.floorZ) * StormLight.SLANT) + 1 : Math.POSITIVE_INFINITY;
			if (Math.max(Math.abs(cx + .5 - (x0 + x1) / 2) - (x1 - x0) / 2, Math.abs(cy + .5 - (y0 + y1) / 2) - (y1 - y0) / 2) > far) return false;
			var way = plan(low, high);
			if (s.ceilZ <= low) {
				// The opening is all above this ceiling, so its light has to slant in from a taller part of the room.
				if (!besideTaller(at, s, cx, cy)) return false;
				way = both(low, high, s.floorZ, s.ceilZ);
			} else if (o.axis == 2 && cx >= o.a0 && cx < o.a1 && cy >= o.b0 && cy < o.b1) return true;
			for (to in points) if (distance(to, cx + .5, cy + .5) <= far) for (f in from) if (clear(way, cx + f.x, cy + f.y, to)) return true;
			return false;
		}
		var found:Array<Spot> = [], dark = new Map<Int, Array<Spot>>(), next = 0;
		for (at in room) {
			if (sees(at, MIDDLE)) found.push(at);
			else if (dark.exists(at.cell)) dark.get(at.cell).push(at);
			else dark.set(at.cell, [at]);
		}
		// Then the ones where it only gets to a corner, which are always next to another.
		while (next < found.length) {
			var cell = found[next++].cell, cx = cell % map.width;
			for (dy in -1...2) for (dx in -1...2) {
				var beside = cell + dy * map.width + dx, spots = dark.get(beside);
				if (spots == null || cx + dx < 0 || cx + dx >= map.width) continue;
				dark.remove(beside);
				for (at in spots) if (sees(at, CORNERS)) found.push(at);
			}
		}
		return found;
	}

	static final MIDDLE = [{x: .5, y: .5}];
	static final CORNERS = [{x: .1, y: .1}, {x: .9, y: .1}, {x: .1, y: .9}, {x: .9, y: .9}];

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
			var s = map.stackAt(at.cell % map.width, Std.int(at.cell / map.width))[at.storey];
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
