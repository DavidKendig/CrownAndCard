// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import world.GridMap.Sector;

/** One room as the walkthrough measures it: connected cells of the same name on the same storey. **/
typedef SurveyedRoom = {
	var name:String;

	/** Below ground, ground floor or above: -1, 0 or 1. **/
	var storey:Int;

	/** Outline of its cells. **/
	var x0:Int;

	var y0:Int;
	var x1:Int;
	var y1:Int;

	/** Floor area in square meters (one per cell). **/
	var area:Int;

	/** Highest ceiling over its floor. **/
	var tall:Float;

	/** Somewhere open to stand near the middle. **/
	var spot:Null<{x:Float, y:Float, z:Float, yaw:Float}>;

	var stations:Array<{label:String, x0:Float, y0:Float, x1:Float, y1:Float}>;

	/** The narrowest gap between two of its game stations, in meters. **/
	var gap:Null<Float>;

	/** Meters on foot from the map's start, or null if you can't walk there. **/
	var walk:Null<Float>;
}

/**
	Measures a map for the walkthrough (§4.8): how big each room is, how far
	apart its tables stand and how long it takes to walk there.
**/
class Survey {
	public final rooms:Array<SurveyedRoom> = [];

	final level:Level;
	final map:GridMap;

	/** The room of each cell, per storey (index `(storey + 1) * cells + cell`), or null. **/
	final owner:Array<Null<SurveyedRoom>>;

	/** Meters on foot to each cell of each storey, once `measureWalks` has run. **/
	var far:Array<Float> = [];

	public static function storeyOf(floorZ:Float):Int return floorZ < -1 ? -1 : floorZ > 2 ? 1 : 0;

	public static function storeyName(storey:Int):String return storey < 0 ? "Cellar" : storey > 0 ? "Upper floor" : "Ground floor";

	public function new(level:Level) {
		this.level = level;
		map = level.map;
		owner = [for (_ in 0...map.width * map.height * 3) null];
		for (storey in [0, 1, -1]) for (cy in 0...map.height) for (cx in 0...map.width) {
			var s = sectorOn(cx, cy, storey);
			if (s != null && owner[key(cx, cy, storey)] == null) flood(cx, cy, storey, s.name);
		}
		for (f in level.data.fixtures) if (f.type == "gameTable") {
			var s = GameTables.get(f.game), room = at(f.x, f.y, f.z == null ? 0 : f.z);
			if (s == null || room == null) continue;
			var size = GameTables.turn(s.w / 2, s.d / 2, GameTables.turns(f.facing)), w = Math.abs(size.x), d = Math.abs(size.y);
			room.stations.push({label: s.label, x0: f.x - w, y0: f.y - d, x1: f.x + w, y1: f.y + d});
		}
		for (r in rooms) {
			for (i in 0...r.stations.length) for (j in 0...i) {
				var a = r.stations[i], b = r.stations[j];
				var dx = Math.max(0, Math.max(a.x0 - b.x1, b.x0 - a.x1)), dy = Math.max(0, Math.max(a.y0 - b.y1, b.y0 - a.y1));
				var gap = Math.sqrt(dx * dx + dy * dy);
				if (r.gap == null || gap < r.gap) r.gap = gap;
			}
			r.spot = findSpot(r);
		}
	}

	inline function key(cx:Int, cy:Int, storey:Int):Int return ((storey + 1) * map.height + cy) * map.width + cx;

	public function sectorOn(cx:Int, cy:Int, storey:Int):Null<Sector> {
		for (s in map.stackAt(cx, cy)) if (storeyOf(s.floorZ) == storey) return s;
		return null;
	}

	/** The room at a point, by the height of someone's feet. Doorways belong to no room. **/
	public function at(x:Float, y:Float, z:Float):Null<SurveyedRoom> {
		var s = map.roomAt(x, y, z);
		return s == null ? null : on(Math.floor(x), Math.floor(y), storeyOf(s.floorZ));
	}

	/** The room holding a cell on a storey. **/
	public function on(cx:Int, cy:Int, storey:Int):Null<SurveyedRoom> {
		if (cx < 0 || cy < 0 || cx >= map.width || cy >= map.height) return null;
		var r = owner[key(cx, cy, storey)];
		return r != null && isRoom(r) ? r : null;
	}

	/** Doorways and archways are one cell deep. **/
	static inline function isRoom(r:SurveyedRoom):Bool return r.x1 - r.x0 > 1 && r.y1 - r.y0 > 1;

	function flood(cx:Int, cy:Int, storey:Int, name:String):Void {
		var room:SurveyedRoom = {
			name: name, storey: storey, x0: cx, y0: cy, x1: cx + 1, y1: cy + 1, area: 0, tall: 0, spot: null, stations: [], gap: null, walk: null
		};
		var open = [{x: cx, y: cy}];
		owner[key(cx, cy, storey)] = room;
		while (open.length > 0) {
			var c = open.pop(), s = sectorOn(c.x, c.y, storey);
			room.area++;
			room.tall = Math.max(room.tall, s.ceilZ - s.floorZ);
			room.x0 = Std.int(Math.min(room.x0, c.x));
			room.y0 = Std.int(Math.min(room.y0, c.y));
			room.x1 = Std.int(Math.max(room.x1, c.x + 1));
			room.y1 = Std.int(Math.max(room.y1, c.y + 1));
			for (d in [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
				var x = c.x + d[0], y = c.y + d[1], n = sectorOn(x, y, storey);
				if (n == null || n.name != name || owner[key(x, y, storey)] != null) continue;
				owner[key(x, y, storey)] = room;
				open.push({x: x, y: y});
			}
		}
		if (isRoom(room)) rooms.push(room);
	}

	/**
		Where to stand to look a room over: the start in the hall that has it,
		otherwise the spot nearest the middle with room around it, facing the
		longest open view.
	**/
	function findSpot(r:SurveyedRoom):Null<{x:Float, y:Float, z:Float, yaw:Float}> {
		var start = level.data.start, startZ = level.startFeetZ();
		if (at(start.x, start.y, startZ) == r) return {x: start.x, y: start.y, z: startZ, yaw: start.facing * Math.PI / 180};
		var spot = nearestClear(r, 1.2);
		if (spot == null) spot = nearestClear(r, .4);
		if (spot == null) return null;
		var yaw = 0.0, longest = -1.0;
		for (i in 0...16) {
			var a = i * Math.PI / 8, d = 0.0;
			while (d < 60 && !map.blocked(spot.x + Math.cos(a) * (d + .5), spot.y + Math.sin(a) * (d + .5), .25, spot.z)) d += .5;
			if (d > longest + .01) {
				longest = d;
				yaw = a;
			}
		}
		return {x: spot.x, y: spot.y, z: spot.z, yaw: yaw};
	}

	/** The cell nearest a room's middle that has nothing standing within `room` meters. **/
	function nearestClear(r:SurveyedRoom, room:Float):Null<{x:Float, y:Float, z:Float}> {
		var mx = (r.x0 + r.x1) / 2, my = (r.y0 + r.y1) / 2, best = null, nearest = Math.POSITIVE_INFINITY;
		for (cy in r.y0...r.y1) for (cx in r.x0...r.x1) {
			if (owner[key(cx, cy, r.storey)] != r) continue;
			var x = cx + .5, y = cy + .5, d = (x - mx) * (x - mx) + (y - my) * (y - my);
			if (d >= nearest) continue;
			var z = map.floorAt(x, y, sectorOn(cx, cy, r.storey).floorZ);
			if (map.blocked(x, y, room, z)) continue;
			nearest = d;
			best = {x: x, y: y, z: z};
		}
		return best;
	}

	/**
		Walks out from the start in every direction and records how far each room
		is on foot. Steps go from cell to cell with the player's own collision,
		so locked-off rooms stay null.
	**/
	public function measureWalks():Void {
		far = [for (_ in 0...map.width * map.height * 3) Math.POSITIVE_INFINITY];
		var sx = Math.floor(level.data.start.x) + .5, sy = Math.floor(level.data.start.y) + .5;
		var queue = [{x: sx, y: sy, z: map.floorAt(sx, sy, level.startFeetZ()), d: 0.}], next = 0;
		far[slot(sx, sy, queue[0].z)] = 0;
		while (next < queue.length) {
			var p = queue[next++];
			if (p.d > far[slot(p.x, p.y, p.z)]) continue;
			var room = at(p.x, p.y, p.z);
			if (room != null && Math.abs(p.z - (room.spot == null ? p.z : room.spot.z)) < .6 && (room.walk == null || p.d < room.walk)) room.walk = p.d;
			for (dy in -1...2) for (dx in -1...2) {
				if (dx == 0 && dy == 0) continue;
				var tx = p.x + dx, ty = p.y + dy;
				if (tx < 0 || ty < 0 || tx >= map.width || ty >= map.height || map.stackAt(Math.floor(tx), Math.floor(ty)).length == 0) continue;
				var d = p.d + (dx != 0 && dy != 0 ? 1.414 : 1);
				var m = map.slide(p.x, p.y, dx, dy, GridMap.WALKER, p.z);
				if (Math.abs(m.x - tx) > .02 || Math.abs(m.y - ty) > .02) continue;
				var k = slot(tx, ty, m.z);
				if (d >= far[k] - .001) continue;
				far[k] = d;
				queue.push({x: tx, y: ty, z: m.z, d: d});
			}
		}
	}

	/** Which storey a height belongs to for walking. Stairs pass from one to the other half way up. **/
	inline function slot(x:Float, y:Float, z:Float):Int return key(Math.floor(x), Math.floor(y), z < -1.6 ? -1 : z > 2.4 ? 1 : 0);

	/** Meters on foot from the start to a cell, or null if it can't be walked to. Needs `measureWalks`. **/
	public function walkTo(x:Float, y:Float, z:Float):Null<Float> {
		if (far.length == 0 || x < 0 || y < 0 || x >= map.width || y >= map.height) return null;
		var d = far[slot(x, y, z)];
		return d == Math.POSITIVE_INFINITY ? null : d;
	}

	/** How far it is to this room's wall (or a door in it) along a direction, up to 120 m, for eyes at `eyeZ`. **/
	public function wallAhead(x:Float, y:Float, eyeZ:Float, yaw:Float):Float {
		var here = map.roomAt(x, y, eyeZ), dx = Math.cos(yaw), dy = Math.sin(yaw), d = 0.0;
		if (here == null) return 0;
		while (d < 120) {
			var s = map.roomAt(x + dx * d, y + dy * d, eyeZ);
			if (s == null || s.name != here.name) break;
			d += .05;
		}
		return d;
	}
}
