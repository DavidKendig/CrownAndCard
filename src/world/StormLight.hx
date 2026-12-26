// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

/**
	A hole the storm's light comes in by: a window, a glass wall or roof, or an
	open side. It's a rectangle on one face of its room's outline, crossed by
	evenly spaced bars. A row of windows is one opening that repeats along `a`.
**/
typedef StormOpening = {
	/** The name of the room it lights. **/
	var room:String;

	/** The room's outline. **/
	var x0:Float;
	var y0:Float;
	var x1:Float;
	var y1:Float;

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

/** A window, real or painted, with its room and its bars. **/
private typedef Pane = {
	var axis:Int;
	var at:Float;
	var inward:Int;
	var a0:Float;
	var a1:Float;
	var bottom:Float;
	var top:Float;
	var room:GridMap.Sector;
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

	/** Windows farther apart than this light the room one by one, not as a row. **/
	static inline var ROW_GAP = 8;

	/** Meters light can travel across a room for each meter it drops, with the lightning as low as it gets (`Strike.elevation`). **/
	static inline var SLANT = 3.3;

	static var known:Null<{map:GridMap, openings:Array<StormOpening>, reached:Array<GridMap.Sector>}> = null;

	/** Rooms open to the weather, by their wall texture, one per room name (a room can be several sectors). **/
	public static function rooms(map:GridMap, wall:String):Array<{name:String, x0:Float, y0:Float, x1:Float, y1:Float, floor:Float, top:Float}> {
		var found:Array<{name:String, x0:Float, y0:Float, x1:Float, y1:Float, floor:Float, top:Float}> = [];
		for (cy in 0...map.height) for (cx in 0...map.width) {
			var room = map.sectorAt(cx, cy);
			if (room == null || room.wallTex != wall) continue;
			var r = Lambda.find(found, f -> f.name == room.name);
			if (r == null) found.push(r = {name: room.name, x0: cx, y0: cy, x1: cx + 1, y1: cy + 1, floor: room.floorZ, top: 0.});
			r.x0 = Math.min(r.x0, cx);
			r.y0 = Math.min(r.y0, cy);
			r.x1 = Math.max(r.x1, cx + 1);
			r.y1 = Math.max(r.y1, cy + 1);
			r.top = Math.max(r.top, map.roofAt(cx, cy));
		}
		return found;
	}

	/** Where lightning gets into a map: at most MAX_OPENINGS, and rooms left out stay dark. **/
	public static function openings(map:GridMap):Array<StormOpening> {
		return study(map).openings;
	}

	/** The rooms whose glass, open sides or windows didn't fit, by name. **/
	public static function leftOut(map:GridMap):Array<String> return [for (o in find(map).slice(MAX_OPENINGS)) o.room];

	static function study(map:GridMap) {
		if (known != null && known.map == map) return known;
		var openings = find(map).slice(0, MAX_OPENINGS), reached:Array<GridMap.Sector> = [];
		for (o in openings) for (y in Std.int(o.y0)...Std.int(o.y1)) for (x in Std.int(o.x0)...Std.int(o.x1)) for (room in map.stackAt(x, y)) {
			// A balcony has a name of its own, but shares the glass around it.
			if ((room.name == o.room || room.wallTex == "glass" || room.wallTex == "open") && reached.indexOf(room) < 0) reached.push(room);
		}
		return known = {map: map, openings: openings, reached: reached};
	}

	/** Whether lightning reaches a room: through its glass, its open sides or its windows. Outdoors (null) it always does. **/
	public static function reachesRoom(map:GridMap, room:Null<GridMap.Sector>):Bool
		return room == null || study(map).reached.indexOf(room) >= 0;

	/** Columns the light can fall on, the ones deepest in it first. **/
	public static function posts(map:GridMap):Array<{x:Float, y:Float, radius:Float, top:Float}> {
		var found = [];
		for (p in map.props) if (p.kind == "column") {
			var base = p.baseZ == null ? 0 : p.baseZ;
			if (p.height - base < 2) continue; // a stool or a pedestal
			var x = (p.x0 + p.x1) / 2, y = (p.y0 + p.y1) / 2, slack = -1., room = map.roomAt(x, y, base + .1);
			for (o in openings(map)) if (room != null && room.name == o.room && o.axis < 2) slack = Math.max(slack, (o.b1 - base) * SLANT - Math.abs(o.at - (o.axis == 0 ? x : y)));
			if (slack > 0) found.push({slack: slack, post: {x: x, y: y, radius: (p.x1 - p.x0) / 2, top: p.height}});
		}
		haxe.ds.ArraySort.sort(found, (a, b) -> a.slack > b.slack ? -1 : a.slack < b.slack ? 1 : 0);
		return [for (f in found.slice(0, MAX_POSTS)) f.post];
	}

	static function find(map:GridMap):Array<StormOpening> {
		var list:Array<StormOpening> = [];
		// The sides of a room's outline that look out over the grounds.
		function sides(r:{x0:Float, y0:Float, x1:Float, y1:Float}, add:(axis:Int, at:Float, a0:Float, a1:Float) -> Void) {
			var mx = Std.int((r.x0 + r.x1) / 2), my = Std.int((r.y0 + r.y1) / 2);
			if (map.facesOutside(mx, Std.int(r.y0), 0, -1)) add(1, r.y0, r.x0, r.x1);
			if (map.facesOutside(mx, Std.int(r.y1) - 1, 0, 1)) add(1, r.y1, r.x0, r.x1);
			if (map.facesOutside(Std.int(r.x0), my, -1, 0)) add(0, r.x0, r.y0, r.y1);
			if (map.facesOutside(Std.int(r.x1) - 1, my, 1, 0)) add(0, r.x1, r.y0, r.y1);
		}
		for (r in rooms(map, "glass")) {
			// WorldBuilder puts a bar every 2 m, and rails at .35, 3.3 and 6.2 m.
			sides(r, (axis, at, a0, a1) -> list.push({
				room: r.name, x0: r.x0, y0: r.y0, x1: r.x1, y1: r.y1, axis: axis, at: at, a0: a0, a1: a1, b0: r.floor + .35, b1: r.top,
				every: WHOLE, wide: WHOLE, barsA: 2, fromA: 0, barsB: 2.93, fromB: r.floor + .38, barHalf: .075, reach: 15,
			}));
			var roof = glassRoof(map, r);
			if (roof != null) list.push({
				room: r.name, x0: r.x0, y0: r.y0, x1: r.x1, y1: r.y1, axis: 2, at: r.top, a0: roof.x0, a1: roof.x1, b0: roof.y0, b1: roof.y1,
				every: WHOLE, wide: WHOLE, barsA: 2, fromA: 0, barsB: 2, fromB: 0, barHalf: .075, reach: 13,
			});
		}
		for (r in rooms(map, "open")) sides(r, (axis, at, a0, a1) -> list.push({
			room: r.name, x0: r.x0, y0: r.y0, x1: r.x1, y1: r.y1, axis: axis, at: at, a0: a0, a1: a1, b0: r.floor + 1, b1: r.top,
			every: WHOLE, wide: WHOLE, barsA: 1000, fromA: 500, barsB: 1000, fromB: 500, barHalf: 0, reach: 12,
		}));
		for (row in windowRows(map)) {
			var w = row[0], end = row[row.length - 1], wide = w.a1 - w.a0, hall = outline(map, w.room);
			list.push({
				room: w.room.name, x0: hall.x0, y0: hall.y0, x1: hall.x1, y1: hall.y1, axis: w.axis, at: w.at, a0: w.a0, a1: end.a1, b0: w.bottom, b1: w.top,
				every: row.length > 1 ? row[1].a0 - w.a0 : WHOLE, wide: wide,
				barsA: wide / 2, fromA: w.a0, barsB: w.barsB, fromB: w.fromB, barHalf: w.barHalf, reach: w.reach,
			});
		}
		return list;
	}

	/** Longer than any wall: an opening that doesn't repeat. **/
	static inline var WHOLE = 1000.;

	/** The windows gathered into rows, with the ones that are only pictures last, in case there are more than the shader has room for. **/
	static function windowRows(map:GridMap):Array<Array<Pane>> {
		var real:Array<Pane> = [], painted:Array<Pane> = [];
		function add(to:Array<Pane>, w:HouseWindows.PaintedWindow, barsB:Float, fromB:Float, barHalf:Float, reach:Float) {
			var room = HouseWindows.behind(map, w.axis, w.at, w.inward, w.a0);
			if (room != null) to.push({axis: w.axis, at: w.at, inward: w.inward, a0: w.a0, a1: w.a1, bottom: w.bottom, top: w.top, room: room, barsB: barsB, fromB: fromB, barHalf: barHalf, reach: reach});
		}
		for (w in map.windows) add(real, {axis: w.axis, at: w.at, inward: w.inward, a0: w.a0, a1: w.a1, bottom: w.bottom, top: w.top}, 1.6, w.bottom + 1.5, .07, 9);
		for (w in map.paintedWindows) {
			// Its picture has a rail a little above the middle of the glass, and one a good fifth of the way up and down from there.
			var tall = w.top - w.bottom;
			add(painted, w, tall * .227, w.bottom + tall * .517, .04, 7);
		}
		return rows(real).concat(rows(painted));
	}

	/** Gathers windows into evenly spaced rows along one wall, the longest first, so a long row costs no more than one window. **/
	static function rows(windows:Array<Pane>):Array<Array<Pane>> {
		var rows = [], left = windows.copy();
		haxe.ds.ArraySort.sort(left, (a, b) -> Reflect.compare(a.a0, b.a0));
		while (left.length > 0) {
			var row = [left.shift()], w = row[0];
			for (o in left.copy()) {
				if (o.axis != w.axis || o.at != w.at || o.inward != w.inward || o.bottom != w.bottom || o.top != w.top || o.room != w.room || Math.abs(o.a1 - o.a0 - w.a1 + w.a0) > .001) continue;
				var gap = o.a0 - row[row.length - 1].a0;
				if (gap < .001) {
					left.remove(o); // the same picture twice
					continue;
				}
				if (row.length > 1 ? Math.abs(gap - (row[1].a0 - w.a0)) > .001 : gap > ROW_GAP) break;
				row.push(o);
				left.remove(o);
			}
			rows.push(row);
		}
		haxe.ds.ArraySort.sort(rows, (a, b) -> b.length - a.length);
		return rows;
	}

	/** The part of a room's outline with nothing but glass over its ground floor, or null. A balcony in the way would let light through its boards. **/
	static function glassRoof(map:GridMap, r:{x0:Float, y0:Float, x1:Float, y1:Float}):Null<{x0:Float, y0:Float, x1:Float, y1:Float}> {
		var roof = null;
		for (y in Std.int(r.y0)...Std.int(r.y1)) for (x in Std.int(r.x0)...Std.int(r.x1)) {
			var room = map.sectorAt(x, y);
			if (room == null || room.ceilTex != "glass") continue;
			if (roof == null) roof = {x0: x + 0., y0: y + 0., x1: x + 1., y1: y + 1.};
			roof.x0 = Math.min(roof.x0, x);
			roof.y0 = Math.min(roof.y0, y);
			roof.x1 = Math.max(roof.x1, x + 1);
			roof.y1 = Math.max(roof.y1, y + 1);
		}
		return roof;
	}

	/** The outline of a first-storey room. **/
	static function outline(map:GridMap, room:GridMap.Sector):{x0:Float, y0:Float, x1:Float, y1:Float} {
		var r = {x0: map.width + 0., y0: map.height + 0., x1: 0., y1: 0.};
		for (y in 0...map.height) for (x in 0...map.width) if (map.sectorAt(x, y) == room) {
			r.x0 = Math.min(r.x0, x);
			r.y0 = Math.min(r.y0, y);
			r.x1 = Math.max(r.x1, x + 1);
			r.y1 = Math.max(r.y1, y + 1);
		}
		return r;
	}

	/** Whether someone at a point can see the sky in a direction (a unit vector), leaving bars out of it. **/
	public static function reaches(o:StormOpening, x:Float, y:Float, z:Float, dx:Float, dy:Float, dz:Float):Bool {
		if (x < o.x0 || x > o.x1 || y < o.y0 || y > o.y1) return false;
		var along = o.axis == 0 ? dx : o.axis == 1 ? dy : dz, from = o.axis == 0 ? x : o.axis == 1 ? y : z;
		if (Math.abs(along) < .0001) return false;
		var t = (o.at - from) / along;
		if (t < 0) return false;
		var a = o.axis == 0 ? y + dy * t : x + dx * t, b = o.axis == 2 ? y + dy * t : z + dz * t;
		return a > o.a0 && a < o.a1 && (a - o.a0) % o.every < o.wide && b > o.b0 && b < o.b1;
	}
}
