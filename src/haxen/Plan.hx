// SPDX-License-Identifier: AGPL-3.0-or-later
package haxen;

import world.Fixtures;
import world.GameTables;
import world.GridMap.Prop;
import world.HouseWindows;
import world.MapData;

/** Reads a map's plan: what stands where on each storey. Storey 0 is `map.rows`, then `map.storeys` in order. **/
class Plan {
	public static inline var WALL = "#";

	public static inline function storeys(map:MapFile):Int return map.storeys == null ? 1 : map.storeys.length + 1;

	/** One storey's rows. **/
	public static inline function rows(map:MapFile, storey:Int):Array<String> return storey == 0 ? map.rows : map.storeys[storey - 1].rows;

	/** A cell's room key. Off the map it's all wall. **/
	public static function key(map:MapFile, storey:Int, cx:Int, cy:Int):String {
		if (cx < 0 || cy < 0 || cx >= map.rows[0].length || cy >= map.rows.length) return WALL;
		return rows(map, storey)[map.rows.length - 1 - cy].charAt(cx);
	}

	public static function room(map:MapFile, storey:Int, x:Float, y:Float):Null<SectorDef> {
		var key = key(map, storey, Math.floor(x), Math.floor(y));
		if (key == WALL) return null;
		for (s in map.sectors) if (s.key == key) return s;
		return null;
	}

	/** The storey whose room holds a point, or -1 when it's in a wall, a floor or the open air. **/
	public static function holding(map:MapFile, x:Float, y:Float, z:Float):Int {
		for (i in 0...storeys(map)) {
			var room = room(map, i, x, y);
			if (room != null && z >= room.floorZ - .3 && z < room.ceilZ) return i;
		}
		return -1;
	}

	/** Whether something at this height belongs to a storey. What no room holds shows with the first. **/
	public static function shows(map:MapFile, storey:Int, x:Float, y:Float, z:Float):Bool return Math.max(0, holding(map, x, y, z)) == storey;

	public static function showsProp(map:MapFile, storey:Int, p:Prop):Bool return Math.max(0, storeyOf(map, p)) == storey;

	/** The storey whose room a prop stands in, or -1. **/
	public static function storeyOf(map:MapFile, p:Prop):Int return holding(map, (p.x0 + p.x1) / 2, (p.y0 + p.y1) / 2, p.baseZ == null ? 0 : p.baseZ);

	/** The room a prop stands in. **/
	public static function roomOf(map:MapFile, p:Prop):Null<SectorDef> return room(map, Std.int(Math.max(0, storeyOf(map, p))), (p.x0 + p.x1) / 2, (p.y0 + p.y1) / 2);

	/** A fixture's outline; a game table's is its game's. Tables and windows turn the way they face. **/
	public static function outline(f:FixtureDef):Null<{x0:Float, y0:Float, x1:Float, y1:Float, label:String, round:Bool}> {
		var k = Fixtures.get(f.type);
		if (k == null) return null;
		if (f.type == "window") {
			// From the wall's outer side to a little way into the room, on the whole meters the game puts it on.
			var x = Math.round(f.x), y = Math.round(f.y);
			var a = GameTables.turn(k.x0, k.y0, GameTables.turns(HouseWindows.facing(f)) + 2), b = GameTables.turn(k.x1, k.y1, GameTables.turns(HouseWindows.facing(f)) + 2);
			return {x0: x + Math.min(a.x, b.x), y0: y + Math.min(a.y, b.y), x1: x + Math.max(a.x, b.x), y1: y + Math.max(a.y, b.y), label: k.label, round: false};
		}
		var station = f.type == "gameTable" ? GameTables.get(f.game) : null;
		if (station == null) return {x0: f.x + k.x0, y0: f.y + k.y0, x1: f.x + k.x1, y1: f.y + k.y1, label: k.label, round: k.round};
		var sideways = GameTables.turns(f.facing) & 1 == 1;
		var w = (sideways ? station.d : station.w) / 2, d = (sideways ? station.w : station.d) / 2;
		return {x0: f.x - w, y0: f.y - d, x1: f.x + w, y1: f.y + d, label: station.label, round: station.shape == Round};
	}

	/** Fixtures stand on the first storey; the curved stairs and the lift join storeys, so they show on each. **/
	public static function showsFixture(storey:Int, f:FixtureDef):Bool return storey == 0 || f.type == "curvedStairs" || f.type == "lift";

	/** Whether a click on a prop could pick something else there: a fixture, or a prop that's no bigger. **/
	public static function crowded(map:MapFile, p:Prop):Bool {
		function meets(o:{x0:Float, y0:Float, x1:Float, y1:Float}) return p.x0 < o.x1 && p.x1 > o.x0 && p.y0 < o.y1 && p.y1 > o.y0;
		function area(o:Prop) return (o.x1 - o.x0) * (o.y1 - o.y0);
		var storey = Std.int(Math.max(0, storeyOf(map, p)));
		for (f in map.fixtures) if (showsFixture(storey, f)) {
			var o = outline(f);
			if (o != null && meets(o)) return true;
		}
		return Lambda.exists(map.props, o -> o != p && meets(o) && area(o) <= area(p) + .001 && showsProp(map, storey, o));
	}

	/** To the nearest step of a grid, or just to the millimeter when it has none. **/
	public static function snapped(v:Float, step:Float):Float return step <= 0 ? round(v) : round(Math.round(v / step) * step);

	public static function round(v:Float):Float return Math.round(v * 1000) / 1000;
}
