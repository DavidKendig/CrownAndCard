// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import world.GridMap.Sector;
import world.MapData.DecalDef;
import world.MapData.FixtureDef;

/**
	A tall window in an outside wall, on the wall's inner face. `axis` is the way
	it looks (0 = x, 1 = y), `at` where the wall stands on that axis and `inward`
	(1 or -1) the way into the room. It runs from `a0` to `a1` along the wall: on whole
	meters like the cells it opens, unless it's the hole behind a picture (`HouseWindows.glazed`).
**/
typedef HouseWindow = {
	var axis:Int;
	var at:Int;
	var inward:Int;
	var a0:Float;
	var a1:Float;
	var bottom:Float;
	var top:Float;

	/** How deep the opening is where the wall's outside is drawn too, or 0. **/
	var depth:Float;

	/** How much farther the opening reaches to either side on the wall's outside (`HouseWindows.outside`). None when unset. **/
	@:optional var splay:Float;
}

/**
	A window that's a picture on an outside wall. The storm gets in by it like by
	any other window. Measured like a `HouseWindow`, round the glass between its
	curtains. Where there's something to see behind it, the wall is open there and
	the picture's glass is clear (`GridMap.curtained`).
**/
typedef PaintedWindow = {
	var axis:Int;
	var at:Float;
	var inward:Int;
	var a0:Float;
	var a1:Float;
	var bottom:Float;
	var top:Float;
}

/** Windows in the house's outside walls. Rendering opens the wall; collision stays solid. **/
class HouseWindows {
	/** The room's height a window needs. **/
	public static inline var TALL = 6.0;

	static inline var BOTTOM = 1.15;
	static inline var TOP = 5.7;

	/** Floors lower than this would have a window looking under the ground. **/
	static inline var DEEPEST = -1.;

	/** The four windows beside the front doors at (x, y), overlooking the courtyard. **/
	public static function besideDoors(map:GridMap, x:Float, y:Float):Array<HouseWindow> {
		var result:Array<HouseWindow> = [];
		// Only an exterior south facade can overlook the courtyard.
		if (y != 1 || x != Math.floor(x)) return result;
		for (offset in [-7, -4, 4, 7]) {
			var w = inWall(map, x + offset, y, 90);
			if (w != null) result.push(w);
		}
		return result;
	}

	/**
		A 2 m wide window whose middle is at (x, y) on a wall's inner face, looking
		into the room toward `facing` (degrees). Null unless there's a tall enough
		room there with open ground behind the wall. `settle` works out its depth.
	**/
	public static function inWall(map:GridMap, x:Float, y:Float, facing:Float):Null<HouseWindow> {
		var turn = ((Math.round(facing / 90) % 4) + 4) % 4, axis = turn & 1, inward = turn < 2 ? 1 : -1;
		var at = Math.round(axis == 0 ? x : y), middle = Math.round(axis == 0 ? y : x), floor = 0.;
		var row = inward > 0 ? at : at - 1; // the row of cells just inside the wall
		var dx = axis == 0 ? -inward : 0, dy = axis == 0 ? 0 : -inward;
		for (i in middle - 1...middle + 1) {
			var cx = axis == 0 ? row : i, cy = axis == 0 ? i : row, room = map.sectorAt(cx, cy);
			if (room == null || room.ceilZ - room.floorZ < TALL || room.wallTex == "glass" || room.wallTex == "open") return null;
			if (!map.facesOutside(cx, cy, dx, dy) || walled(map, cx + 2 * dx, cy + 2 * dy) || room.floorZ < DEEPEST) return null;
			if (i > middle - 1 && room.floorZ != floor) return null;
			floor = room.floorZ;
		}
		return {axis: axis, at: at, inward: inward, a0: middle - 1, a1: middle + 1, bottom: floor + BOTTOM, top: floor + TOP, depth: 0};
	}

	/** The picture (res/manor/window.png) that counts as a window. **/
	static inline var PICTURE = "window";

	/** The window a picture shows, or null: only the `window` picture, on a first-storey wall with open ground or an open-sided room behind it. **/
	public static function painted(map:GridMap, d:DecalDef):Null<PaintedWindow> {
		var quarters = d.facing / 90;
		if (d.art != PICTURE || d.flat == true || Math.abs(quarters - Math.round(quarters)) > .01) return null;
		var turn = ((Math.round(quarters) % 4) + 4) % 4, axis = turn & 1, inward = turn < 2 ? 1 : -1;
		var dx = axis == 0 ? inward : 0, dy = axis == 0 ? 0 : inward;
		var x = d.x + dx * .3, y = d.y + dy * .3, room = map.roomAt(x, y, d.z + .05);
		if (room == null || room != map.sectorAtWorld(x, y) || room.wallTex == "glass" || room.wallTex == "open" || room.floorZ < DEEPEST) return null;
		if (!looksOut(map, Math.floor(x), Math.floor(y), -dx, -dy)) return null;
		// The storm comes in just behind the picture, so light from across the house never counts as coming through it.
		var middle = axis == 0 ? d.y : d.x, half = Math.abs(d.w) * .34;
		if (half < .1 || d.h < .2) return null;
		return {axis: axis, at: (axis == 0 ? d.x : d.y) - inward * .1, inward: inward, a0: middle - half, a1: middle + half, bottom: d.z + d.h * .06, top: d.z + d.h * .92};
	}

	/** How far off the wall a picture can hang and still have its glass cut out of the wall behind it. **/
	static inline var CLOSE = .07;

	/** How far a picture stands off the wall once the wall is open behind it: any more, and the hole would show past its edges. **/
	public static inline var STANDS_OFF = .012;

	/**
		The hole behind the glass of a window picture, or null where the wall stays shut: it has to hang right on a wall a
		meter thick, with open ground or an open-sided room behind that, inside one room's wall from floor to ceiling.
		The hole is a little larger than the glass; the painted frame and curtains hide its edges. It widens toward the outside
		where the wall runs on far enough, so that from across the room there's more to see than stone.
	**/
	public static function opening(map:GridMap, d:DecalDef):Null<HouseWindow> {
		var p = painted(map, d);
		if (p == null) return null;
		var middle = p.axis == 0 ? d.y : d.x, half = Math.abs(d.w) * .44, stands = p.axis == 0 ? d.x : d.y;
		var row = Math.floor(stands + p.inward * .3), at = p.inward > 0 ? row : row + 1;
		if (Math.abs(stands - at) > CLOSE) return null;
		var w:HouseWindow = {axis: p.axis, at: at, inward: p.inward, a0: middle - half, a1: middle + half, bottom: d.z + d.h * .03, top: d.z + d.h * .95, depth: 0, splay: SPLAY};
		if (goesThrough(map, w, row, w.a0 - SPLAY, w.a1 + SPLAY)) return w;
		w.splay = 0;
		return goesThrough(map, w, row, w.a0, w.a1) ? w : null;
	}

	/** Whether the wall from `a0` to `a1` can take a window: `row` is the row of cells just inside it. **/
	static function goesThrough(map:GridMap, w:HouseWindow, row:Int, a0:Float, a1:Float):Bool {
		var beyond:Null<Sector> = null, inside:Null<Sector> = null, first = Math.floor(a0);
		for (k in first...Math.ceil(a1)) {
			var cx = w.axis == 0 ? row : k, cy = w.axis == 0 ? k : row, dx = w.axis == 0 ? -w.inward : 0, dy = w.axis == 0 ? 0 : -w.inward;
			var room = map.sectorAt(cx, cy);
			if (room == null || room.wallTex == "glass" || room.wallTex == "open" || room.floorZ > w.bottom || room.ceilZ < w.top) return false;
			if (map.stackAt(cx, cy).length > 1 || map.stackAt(cx + dx, cy + dy).length > 0) return false;
			// Where a glazed or open room meets the end of the wall, its outside isn't drawn in line with the rest (`WorldBuilder.masonry`).
			for (side in [-1, 1]) {
				var sx = w.axis == 0 ? 0 : side, sy = w.axis == 0 ? side : 0;
				if (map.facesOutside(cx + dx, cy + dy, -sx, -sy) && Lambda.exists(map.stackAt(cx + dx + sx, cy + dy + sy), s -> GridMap.airy(s))) return false;
			}
			var out = map.stackAt(cx + 2 * dx, cy + 2 * dy), garden = out.length == 0 ? null : out[0];
			if (k > first && (garden != beyond || room != inside)) return false;
			beyond = garden;
			inside = room;
			if (garden == null ? !map.facesOutside(cx, cy, dx, dy) || walled(map, cx + 2 * dx, cy + 2 * dy)
				: out.length > 1 || garden.wallTex != "open" || garden.floorZ > w.bottom || garden.ceilZ < w.bottom + 1) return false;
		}
		return true;
	}

	/** How much wider the hole behind a picture gets on its way out, to either side. **/
	static inline var SPLAY = .7;

	/** A window's opening in the outside of its wall. **/
	public static function outside(w:HouseWindow):HouseWindow {
		var by = w.splay == null ? 0. : w.splay;
		if (by == 0) return w;
		return {axis: w.axis, at: w.at, inward: w.inward, a0: w.a0 - by, a1: w.a1 + by, bottom: w.bottom - by * .3, top: w.top + by * .6, depth: w.depth};
	}

	/** Where two openings would meet on the outside of a wall, they go straight through instead. **/
	public static function separate(map:GridMap):Void
		for (w in map.curtained) if (Lambda.exists(glazed(map), o -> o != w && overlap(outside(o), outside(w)))) w.splay = 0;

	/** The hole that was made behind a picture, or null if its glass is only painted. **/
	public static function behindPicture(map:GridMap, d:DecalDef):Null<HouseWindow> {
		var w = opening(map, d);
		return w == null ? null : Lambda.find(map.curtained, o -> same(o, w));
	}

	/** Whether two windows are the same one. **/
	public static function same(a:HouseWindow, b:HouseWindow):Bool
		return a.axis == b.axis && a.at == b.at && a.inward == b.inward && a.a0 == b.a0 && a.a1 == b.a1 && a.bottom == b.bottom && a.top == b.top;

	/** Every window people can look out of: the real ones, and the pictures with a hole behind their glass. **/
	public static function glazed(map:GridMap):Array<HouseWindow> return map.windows.concat(map.curtained);

	/** The open-sided room right outside a window, or null when it looks out on open ground. **/
	public static function beyond(map:GridMap, w:HouseWindow):Null<Sector> {
		var row = w.inward > 0 ? w.at - 2 : w.at + 1, along = Math.floor(w.a0);
		return w.axis == 0 ? map.sectorAt(row, along) : map.sectorAt(along, row);
	}

	/** Whether there's a wall next to a cell with the grounds behind it, or a room that's open to them. **/
	static function looksOut(map:GridMap, cx:Int, cy:Int, dx:Int, dy:Int):Bool {
		if (map.stackAt(cx + dx, cy + dy).length > 0) return false;
		if (map.facesOutside(cx, cy, dx, dy)) return true;
		var x = cx + dx, y = cy + dy;
		while (map.stackAt(x, y).length == 0) {
			x += dx;
			y += dy;
		}
		return map.stackAt(x, y)[0].wallTex == "open";
	}

	/** Whether a cell is part of some other wall, seen from outdoors. **/
	static function walled(map:GridMap, cx:Int, cy:Int):Bool {
		for (dy in -1...2) for (dx in -1...2) for (s in map.stackAt(cx + dx, cy + dy)) if (s.wallTex != "glass" && s.wallTex != "open") return true;
		return false;
	}

	/** Once all of a map's windows are in: the ones people can see from outside go right through the wall. **/
	public static function settle(map:GridMap):Void {
		var views = outlooks(map);
		for (w in glazed(map)) {
			var out = w.inward > 0 ? w.at - 1 : w.at, along = Math.floor(w.a0);
			w.depth = seen(map, views, w.axis == 0 ? out : along, w.axis == 0 ? along : out, w.axis == 0 ? -w.inward : 0, w.axis == 0 ? 0 : -w.inward) ? 1 : 0;
		}
	}

	/** The outline of the places people can look back at the house from: its glazed and open rooms, and the drive. Null without an open one, when its outside isn't drawn. **/
	public static function outlooks(map:GridMap):Null<{x0:Int, y0:Int, x1:Int, y1:Int}> {
		var r = {x0: map.width, y0: map.height, x1: 0, y1: 0}, open = false;
		for (cy in 0...map.height) for (cx in 0...map.width) for (s in map.stackAt(cx, cy)) if (s.wallTex == "open" || s.wallTex == "glass") {
			if (s.wallTex == "open") open = true;
			if (cx < r.x0) r.x0 = cx;
			if (cy < r.y0) r.y0 = cy;
			if (cx >= r.x1) r.x1 = cx + 1;
			if (cy >= r.y1) r.y1 = cy + 1;
		}
		var g = map.grounds;
		if (g != null) return {x0: Std.int(Math.min(r.x0, g.x0)), y0: Std.int(Math.min(r.y0, g.y0)), x1: Std.int(Math.max(r.x1, g.x1)), y1: Std.int(Math.max(r.y1, g.y1))};
		return open ? r : null;
	}

	/** Whether anyone could see the outside of a wall cell, toward (dx, dy): from the `outlooks`, or through a window. **/
	public static function seen(map:GridMap, views:Null<{x0:Int, y0:Int, x1:Int, y1:Int}>, cx:Int, cy:Int, dx:Int, dy:Int):Bool {
		if (views != null && (dx > 0 ? views.x1 > cx + 1 : dx < 0 ? views.x0 < cx : dy > 0 ? views.y1 > cy + 1 : views.y0 < cy)) return true;
		for (w in glazed(map)) {
			// Past the window's own wall, everything that faces it shows, and walls to one side show the end toward it.
			var c = w.axis == 0 ? cx : cy, k = w.axis == 0 ? cy : cx;
			if (w.inward > 0 ? c + 1 > w.at - 1 : c < w.at + 1) continue;
			var ahead = w.axis == 0 ? dx : dy, aside = w.axis == 0 ? dy : dx;
			if (ahead != 0 ? ahead == w.inward : aside > 0 ? k + 1 < w.a1 : k > w.a0) return true;
		}
		return false;
	}

	/** The way into the room from a `window` fixture. **/
	public static inline function facing(f:FixtureDef):Float return f.facing == null ? 270 : f.facing;

	/**
		The window in one side of a cell, if there is one: (dx, dy) points at the wall. It can begin or end partway along the cell.
		With `outer`, its opening on the far side of the wall.
	**/
	public static function on(map:GridMap, cx:Int, cy:Int, dx:Int, dy:Int, outer = false):Null<HouseWindow> {
		for (o in glazed(map)) {
			var w = outer ? outside(o) : o;
			if ((w.axis == 0 ? dx : dy) != -w.inward) continue;
			var row = w.axis == 0 ? cx : cy, along = w.axis == 0 ? cy : cx;
			if (row == (w.inward > 0 ? w.at : w.at - 1) && along + 1 > w.a0 && along < w.a1) return w;
		}
		return null;
	}

	/** The same from the other side: the window an open-sided room has in one side of a cell, looking into the house. **/
	public static function into(map:GridMap, cx:Int, cy:Int, dx:Int, dy:Int):Null<HouseWindow> {
		for (o in map.curtained) {
			var w = outside(o);
			if ((w.axis == 0 ? dx : dy) != w.inward) continue;
			var row = w.axis == 0 ? cx : cy, along = w.axis == 0 ? cy : cx;
			if (row == (w.inward > 0 ? w.at - 2 : w.at + 1) && along + 1 > w.a0 && along < w.a1) return w;
		}
		return null;
	}

	/** The room a window belongs to. **/
	public static function room(map:GridMap, w:HouseWindow):Null<Sector> return behind(map, w.axis, w.at, w.inward, w.a0);

	/** The room on the inner side of a stretch of wall that starts at `a0`. **/
	public static function behind(map:GridMap, axis:Int, at:Float, inward:Int, a0:Float):Null<Sector> {
		var row = at + inward * .5, along = Math.floor(a0) + .5;
		return axis == 0 ? map.sectorAtWorld(row, along) : map.sectorAtWorld(along, row);
	}

	/** Whether two windows would share a cell of wall. **/
	public static function overlap(a:HouseWindow, b:HouseWindow):Bool
		return a.axis == b.axis && a.at == b.at && a.inward == b.inward && Math.floor(a.a0) < Math.ceil(b.a1) && Math.floor(b.a0) < Math.ceil(a.a1);

	/** Where on a room's outside walls a window would go nearest to a point, within `reach` meters, or null. `free` can turn places down. **/
	public static function nearest(map:GridMap, x:Float, y:Float, reach:Float, ?free:HouseWindow->Bool):Null<{x:Float, y:Float, facing:Float}> {
		var found = null, best = reach;
		var r = Math.ceil(reach);
		for (turn in 0...4) for (i in -r...r + 1) for (j in -r...r + 1) {
			var px = Math.round(x) + i, py = Math.round(y) + j, d = Math.sqrt((px - x) * (px - x) + (py - y) * (py - y));
			if (d >= best) continue;
			var w = inWall(map, px, py, turn * 90);
			if (w == null || free != null && !free(w)) continue;
			best = d;
			found = {x: px + 0., y: py + 0., facing: turn * 90.};
		}
		return found;
	}
}
