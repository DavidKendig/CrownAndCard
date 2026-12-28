// SPDX-License-Identifier: AGPL-3.0-or-later
package haxen;

import world.CurvedStairs;
import world.Dumbwaiter;
import world.Fixtures;
import world.GameTables;
import world.GridMap.Prop;
import world.HouseWindows;
import world.Lift;
import world.MapData;

/**
	Reads a map's plan: what stands where on each storey. Storey 0 is `map.rows`, then `map.storeys` in order.
	Files don't say which storey a thing is on. Its height does, and the rooms it's in or beside.
**/
class Plan {
	public static inline var WALL = "#";

	/** How far under a room's floor something still counts as in it. **/
	public static inline var SUNK = .3;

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

	/** The keys of the rooms on a storey. **/
	public static function keys(map:MapFile, storey:Int):Array<String> {
		var out = [], last = WALL;
		for (row in rows(map, storey)) for (i in 0...row.length) {
			var key = row.charAt(i);
			if (key != last && key != WALL && out.indexOf(key) < 0) out.push(key);
			last = key;
		}
		return out;
	}

	/** The floor at a point of a storey: its room's, or the storey's own height where it has no room. **/
	public static function floor(map:MapFile, storey:Int, x:Float, y:Float):Float {
		var room = room(map, storey, x, y);
		return room == null ? Floors.height(map, storey) : room.floorZ;
	}

	/** The storey whose room holds a point, or -1 when it's in a wall, a floor or the open air. **/
	public static function holding(map:MapFile, x:Float, y:Float, z:Float):Int {
		for (i in 0...storeys(map)) {
			var room = room(map, i, x, y);
			if (room != null && z >= room.floorZ - SUNK && z < room.ceilZ) return i;
		}
		return -1;
	}

	/**
		The storey a point belongs to: the one whose room holds it. In a floor or a ceiling that's the nearest room
		over or under it, in a wall a room beside it, and with nothing around, the floor it's at the height of.
	**/
	public static function storeyAt(map:MapFile, x:Float, y:Float, z:Float):Int {
		var held = holding(map, x, y, z);
		if (held >= 0 || storeys(map) == 1) return Std.int(Math.max(0, held));
		var nearest = Math.POSITIVE_INFINITY;
		for (i in 0...storeys(map)) {
			var room = room(map, i, x, y);
			if (room == null) continue;
			var away = z < room.floorZ ? room.floorZ - z : z - room.ceilZ;
			if (away < nearest) {
				nearest = away;
				held = i;
			}
		}
		for (d in [{x: 0, y: 1}, {x: 0, y: -1}, {x: 1, y: 0}, {x: -1, y: 0}]) if (held < 0) held = holding(map, x + d.x, y + d.y, z);
		return held < 0 ? Floors.at(map, z) : held;
	}

	/** The storey of something that stands at `z`. The floor under it counts before the room it's in, which can be a hall that rises past that floor. **/
	public static function storeyUnder(map:MapFile, x:Float, y:Float, z:Float):Int {
		if (storeys(map) == 1) return 0;
		for (i in 0...storeys(map)) {
			var room = room(map, i, x, y);
			if (room != null && Math.abs(room.floorZ - z) <= SUNK) return i;
		}
		for (i => height in Floors.heights(map)) if (Math.abs(height - z) < .01) return i;
		return storeyAt(map, x, y, z);
	}

	/** Whether something at this height belongs to a storey. **/
	public static function shows(map:MapFile, storey:Int, x:Float, y:Float, z:Float):Bool return storeyAt(map, x, y, z) == storey;

	public static function showsProp(map:MapFile, storey:Int, p:Prop):Bool return storeyOf(map, p) == storey;

	public static function showsGuest(map:MapFile, storey:Int, g:GuestDef):Bool return storeyUnder(map, g.x, g.y, Floors.foot(g)) == storey;

	public static function showsStart(map:MapFile, storey:Int):Bool return storeyUnder(map, map.start.x, map.start.y, Floors.foot(map.start)) == storey;

	/** The storey a prop stands on. **/
	public static function storeyOf(map:MapFile, p:Prop):Int return storeyUnder(map, (p.x0 + p.x1) / 2, (p.y0 + p.y1) / 2, p.baseZ == null ? 0 : p.baseZ);

	/** The room a prop stands in. **/
	public static function roomOf(map:MapFile, p:Prop):Null<SectorDef> return room(map, storeyOf(map, p), (p.x0 + p.x1) / 2, (p.y0 + p.y1) / 2);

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

	/** The storey a fixture stands on. A window goes with the room it opens into. **/
	public static function storeyOfFixture(map:MapFile, f:FixtureDef):Int {
		var x = f.x, y = f.y;
		if (f.type == "window") {
			var way = GameTables.turn(0, .5, GameTables.turns(HouseWindows.facing(f)) + 2);
			x = Math.round(x) + way.x;
			y = Math.round(y) + way.y;
		}
		return storeyUnder(map, x, y, Floors.foot(f));
	}

	/** Whether a storey shows a fixture: the one it stands on, and those that stairs or a lift lead to from there. **/
	public static function showsFixture(map:MapFile, storey:Int, f:FixtureDef):Bool {
		if (storeyOfFixture(map, f) == storey) return true;
		if (f.type == "dumbwaiter") return room(map, storey, f.x + Dumbwaiter.HALF + .5, f.y) != null || room(map, storey, f.x, f.y - Dumbwaiter.HALF - .5) != null;
		if (f.type == "lift") return room(map, storey, f.x + Lift.HALF + .5, f.y) != null;
		var rise = switch f.type {
			case "curvedStairs": CurvedStairs.RISE;
			case "grandStairs": 3.6;
			case "basementStairs": -3.6;
			default: 0.;
		}
		return rise != 0 && Math.abs(Floors.height(map, storey) - Floors.foot(f) - rise) < .5;
	}

	/** The height a new fixture stands at. Basement stairs start at the storey's floor and go down into the stairwell they're put in. **/
	public static function footing(map:MapFile, storey:Int, type:String, x:Float, y:Float):Float
		return type == "basementStairs" ? Floors.height(map, storey) : floor(map, storey, x, y);

	/** After a guest, a fixture (with its `type`) or the start was moved from (x, y): one that stood on the floor there stands on the floor where it is now. **/
	public static function restand(map:MapFile, storey:Int, o:{x:Float, y:Float, ?z:Float}, x:Float, y:Float, type = ""):Void
		if (Floors.foot(o) == footing(map, storey, type, x, y)) Floors.stand(o, footing(map, storey, type, o.x, o.y));

	/** Whether a click on a prop could pick something else there: a fixture, or a prop that's no bigger. **/
	public static function crowded(map:MapFile, p:Prop):Bool {
		function meets(o:{x0:Float, y0:Float, x1:Float, y1:Float}) return p.x0 < o.x1 && p.x1 > o.x0 && p.y0 < o.y1 && p.y1 > o.y0;
		function area(o:Prop) return (o.x1 - o.x0) * (o.y1 - o.y0);
		var storey = storeyOf(map, p);
		for (f in map.fixtures) if (showsFixture(map, storey, f)) {
			var o = outline(f);
			if (o != null && meets(o)) return true;
		}
		return Lambda.exists(map.props, o -> o != p && meets(o) && area(o) <= area(p) + .001 && showsProp(map, storey, o));
	}

	/** To the nearest step of a grid, or just to the millimeter when it has none. **/
	public static function snapped(v:Float, step:Float):Float return step <= 0 ? round(v) : round(Math.round(v / step) * step);

	public static function round(v:Float):Float return Math.round(v * 1000) / 1000;
}
