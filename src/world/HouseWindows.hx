// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import world.GridMap.Sector;
import world.MapData.FixtureDef;

/**
	A tall window in an outside wall, on the wall's inner face. `axis` is the way
	it looks (0 = x, 1 = y), `at` where the wall stands on that axis and `inward`
	(1 or -1) the way into the room. It runs from `a0` to `a1` along the wall, on whole
	meters like the cells it opens.
**/
typedef HouseWindow = {
	var axis:Int;
	var at:Int;
	var inward:Int;
	var a0:Int;
	var a1:Int;
	var bottom:Float;
	var top:Float;

	/** How deep the opening is where the wall's outside is drawn too, or 0. **/
	var depth:Float;
}

/** Windows in the house's outside walls. Rendering opens the wall; collision stays solid. **/
class HouseWindows {
	/** The room's height a window needs. **/
	public static inline var TALL = 6.0;

	static inline var BOTTOM = 1.15;
	static inline var TOP = 5.7;

	/** Floors lower than this would have the window looking under the ground. **/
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

	/** Whether a cell is part of some other wall, seen from outdoors. **/
	static function walled(map:GridMap, cx:Int, cy:Int):Bool {
		for (dy in -1...2) for (dx in -1...2) for (s in map.stackAt(cx + dx, cy + dy)) if (s.wallTex != "glass" && s.wallTex != "open") return true;
		return false;
	}

	/** Once all of a map's windows are in: the ones people can see from outside go right through the wall. **/
	public static function settle(map:GridMap):Void {
		var views = outlooks(map);
		for (w in map.windows) {
			var out = w.inward > 0 ? w.at - 1 : w.at;
			w.depth = seen(map, views, w.axis == 0 ? out : w.a0, w.axis == 0 ? w.a0 : out, w.axis == 0 ? -w.inward : 0, w.axis == 0 ? 0 : -w.inward) ? 1 : 0;
		}
	}

	/** The outline of the rooms people can look back at the house from: its glazed and open ones. Null without an open one, when its outside isn't drawn. **/
	public static function outlooks(map:GridMap):Null<{x0:Int, y0:Int, x1:Int, y1:Int}> {
		var r = {x0: map.width, y0: map.height, x1: 0, y1: 0}, open = false;
		for (cy in 0...map.height) for (cx in 0...map.width) for (s in map.stackAt(cx, cy)) if (s.wallTex == "open" || s.wallTex == "glass") {
			if (s.wallTex == "open") open = true;
			if (cx < r.x0) r.x0 = cx;
			if (cy < r.y0) r.y0 = cy;
			if (cx >= r.x1) r.x1 = cx + 1;
			if (cy >= r.y1) r.y1 = cy + 1;
		}
		return open ? r : null;
	}

	/** Whether anyone could see the outside of a wall cell, toward (dx, dy): from the `outlooks`, or through a window. **/
	public static function seen(map:GridMap, views:Null<{x0:Int, y0:Int, x1:Int, y1:Int}>, cx:Int, cy:Int, dx:Int, dy:Int):Bool {
		if (views != null && (dx > 0 ? views.x1 > cx + 1 : dx < 0 ? views.x0 < cx : dy > 0 ? views.y1 > cy + 1 : views.y0 < cy)) return true;
		for (w in map.windows) {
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

	/** The window in one side of a cell, if there is one: (dx, dy) points at the wall. **/
	public static function on(map:GridMap, cx:Int, cy:Int, dx:Int, dy:Int):Null<HouseWindow> {
		for (w in map.windows) {
			if ((w.axis == 0 ? dx : dy) != -w.inward) continue;
			var row = w.axis == 0 ? cx : cy, along = w.axis == 0 ? cy : cx;
			if (row == (w.inward > 0 ? w.at : w.at - 1) && along >= w.a0 && along + 1 <= w.a1) return w;
		}
		return null;
	}

	/** The room a window belongs to. **/
	public static function room(map:GridMap, w:HouseWindow):Null<Sector> {
		var row = w.at + w.inward * .5, along = w.a0 + .5;
		return w.axis == 0 ? map.sectorAtWorld(row, along) : map.sectorAtWorld(along, row);
	}

	/** Whether two windows would overlap. **/
	public static function overlap(a:HouseWindow, b:HouseWindow):Bool
		return a.axis == b.axis && a.at == b.at && a.inward == b.inward && a.a0 < b.a1 && b.a0 < a.a1;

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
