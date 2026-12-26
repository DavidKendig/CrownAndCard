// SPDX-License-Identifier: AGPL-3.0-or-later
package haxen;

import world.GridMap.Prop;
import world.MapData;

/** Things to move or remove together. **/
typedef Things = {
	var props:Array<Prop>;
	var fixtures:Array<FixtureDef>;
	var guests:Array<GuestDef>;
	var lights:Array<LightDef>;
	var chandeliers:Array<ChandelierDef>;
	var pictures:Array<DecalDef>;
	var start:Bool;
}

/** The heights of a map's storeys, and what they were worked out from. **/
private typedef Heights = {
	var map:MapFile;
	var heights:Array<Float>;
	var plans:Array<Array<String>>;
	var rooms:Array<{key:String, floor:Float}>;
}

/**
	The floors of a house as Haxen lists them. In the file they are `storeys`:
	a name and a plan each, but no height, because every room has its own (only
	a floor without rooms has its height written down). So a floor is as high as
	most of its rooms, and changing that moves its rooms and everything on it.
	What is on it, `Plan` says.
**/
class Floors {
	/** The map being edited. A floor without rooms keeps the height it was given or had last. **/
	static var edited:Null<Heights> = null;

	/** The last floor moved and what went with it. Moving it on takes the same things, not also what it passes on the way. **/
	static var moved:Null<{map:MapFile, storey:Int, things:Things, after:String}> = null;

	/** Starts remembering a map's heights, with the ones it had before if there are any. **/
	public static function edit(map:MapFile, ?heights:Array<Float>):Void
		edited = {map: map, heights: heights == null ? [] : heights.copy(), plans: [], rooms: []};

	/** Every storey's height, in the order of `Plan.rows`. The ground floor's is always 0. **/
	public static function heights(map:MapFile):Array<Float> {
		var known = edited != null && edited.map == map ? edited : null;
		if (known != null && upToDate(known)) return known.heights;
		var out = [0.], n = Plan.storeys(map), empty = [];
		for (i in 1...n) {
			var h = usualFloor(map, i);
			if (h == null) h = known != null && i < known.heights.length ? known.heights[i] : map.storeys[i - 1].z;
			out.push(h == null ? 0 : h);
			if (h == null) empty.push(i);
		}
		for (i in empty) {
			var others = [for (j in 0...n) if (empty.indexOf(j) < 0 || j < i) out[j]];
			others.sort(Reflect.compare);
			// A file from 0.26.012 doesn't say how high an empty floor is. Only its name tells which way it goes.
			out[i] = Plan.round(~/basement|cellar/i.match(name(map, i)) ? others[0] - MapData.STOREY : others[others.length - 1] + MapData.STOREY);
		}
		if (known != null) {
			known.heights = out;
			known.plans = [for (i in 0...n) Plan.rows(map, i).copy()];
			known.rooms = [for (s in map.sectors) {key: s.key, floor: s.floorZ}];
		}
		return out;
	}

	public static inline function height(map:MapFile, storey:Int):Float return heights(map)[storey];

	/** Writes down how high the floors without rooms are, before the map is saved. The others' rooms say it. **/
	public static function record(map:MapFile):Void {
		var h = heights(map);
		if (map.storeys != null) for (i => s in map.storeys)
			if (usualFloor(map, i + 1) == null) s.z = h[i + 1] else Reflect.deleteField(s, "z");
	}

	static function upToDate(known:Heights):Bool {
		var map = known.map;
		if (known.plans.length != Plan.storeys(map) || known.rooms.length != map.sectors.length) return false;
		for (i => r in known.rooms) if (map.sectors[i].key != r.key || map.sectors[i].floorZ != r.floor) return false;
		for (i => plan in known.plans) {
			var rows = Plan.rows(map, i);
			if (rows.length != plan.length) return false;
			for (r in 0...plan.length) if (rows[r] != plan[r]) return false;
		}
		return true;
	}

	/** The floor height most cells of a storey have, the lower one of two as common, or null when it has no rooms. **/
	static function usualFloor(map:MapFile, storey:Int):Null<Float> {
		var cells = new Map<String, Int>();
		for (row in Plan.rows(map, storey)) for (i in 0...row.length) {
			var key = row.charAt(i), n = cells.get(key);
			cells.set(key, n == null ? 1 : n + 1);
		}
		var floors:Array<{z:Float, n:Int}> = [];
		for (s in map.sectors) {
			var n = cells.get(s.key), known = Lambda.find(floors, f -> f.z == s.floorZ);
			if (n == null || s.key == Plan.WALL) continue;
			if (known == null) floors.push({z: s.floorZ, n: n}) else known.n += n;
		}
		var best = null;
		for (f in floors) if (best == null || f.n > best.n || f.n == best.n && f.z < best.z) best = f;
		return best == null ? null : best.z;
	}

	/** The storeys from the highest to the lowest. **/
	public static function order(map:MapFile):Array<Int> {
		var h = heights(map), out = [for (i in 0...h.length) i];
		out.sort((a, b) -> h[a] == h[b] ? b - a : h[a] < h[b] ? 1 : -1);
		return out;
	}

	/** The next storey up (1) or down (-1), or -1 when there's none. **/
	public static function next(map:MapFile, storey:Int, way:Int):Int {
		var all = order(map), i = all.indexOf(storey) - way;
		return i < 0 || i >= all.length ? -1 : all[i];
	}

	/** The storey a height belongs to where there are no rooms: the highest that isn't over it, or the lowest. **/
	public static function at(map:MapFile, z:Float):Int {
		var h = heights(map), best = -1, lowest = 0;
		for (i in 0...h.length) {
			if (h[i] < h[lowest]) lowest = i;
			if (h[i] <= z + Plan.SUNK && (best < 0 || h[i] > h[best])) best = i;
		}
		return best < 0 ? lowest : best;
	}

	public static function name(map:MapFile, storey:Int):String return storey == 0 ? "Ground floor" : map.storeys[storey - 1].name;

	/** A floor's number on a lift: G, 1, 2 and so on, or B1 for a basement. **/
	public static function number(map:MapFile, storey:Int):String {
		var all = order(map), up = all.indexOf(0) - all.indexOf(storey);
		return up == 0 ? "G" : up > 0 ? Std.string(up) : 'B${-up}';
	}

	/** What a new floor is called, so many floors above the ground floor (below it when negative). **/
	static function newName(map:MapFile, level:Int):String {
		var way = level > 0 ? 1 : -1;
		while (true) {
			var name = switch level {
				case 1: "First floor";
				case 2: "Second floor";
				case 3: "Third floor";
				case -1: "Basement";
				case -2: "Sub-basement";
				case n if (n > 0): 'Floor $n';
				case n: 'Basement ${-n}';
			}
			if (map.storeys == null || !Lambda.exists(map.storeys, s -> s.name == name)) return name;
			level += way;
		}
	}

	/** Adds an empty floor over the highest one or under the lowest, and returns its storey. **/
	public static function add(map:MapFile, above:Bool):Int {
		var all = order(map), h = heights(map).copy(), ground = all.indexOf(0);
		var name = newName(map, above ? ground + 1 : ground - all.length);
		h.push(Plan.round(above ? h[all[0]] + MapData.STOREY : h[all[all.length - 1]] - MapData.STOREY));
		if (map.storeys == null) map.storeys = [];
		map.storeys.push({name: name, rows: [for (r in map.rows) StringTools.rpad("", Plan.WALL, r.length)]});
		edit(map, h);
		return map.storeys.length;
	}

	/** Removes a floor and everything on it. Its rooms stay in the room list. A start there goes to the ground floor. **/
	public static function remove(map:MapFile, storey:Int):Void {
		var gone = things(map, storey), h = heights(map).copy();
		map.props = map.props.filter(p -> gone.props.indexOf(p) < 0);
		map.fixtures = map.fixtures.filter(f -> gone.fixtures.indexOf(f) < 0);
		map.guests = map.guests.filter(g -> gone.guests.indexOf(g) < 0);
		map.lights = map.lights.filter(l -> gone.lights.indexOf(l) < 0);
		map.chandeliers = map.chandeliers.filter(c -> gone.chandeliers.indexOf(c) < 0);
		if (map.decals != null) map.decals = map.decals.filter(d -> gone.pictures.indexOf(d) < 0);
		if (map.decals != null && map.decals.length == 0) Reflect.deleteField(map, "decals");
		if (gone.start) Reflect.deleteField(map.start, "z");
		map.storeys.splice(storey - 1, 1);
		if (map.storeys.length == 0) Reflect.deleteField(map, "storeys");
		h.splice(storey, 1);
		edit(map, h);
	}

	/** Puts a floor at another height, with its rooms and everything on it. The ground floor stays at 0. **/
	public static function move(map:MapFile, storey:Int, to:Float):Void {
		var h = heights(map).copy(), up = to - h[storey];
		if (storey == 0 || up == 0) return;
		var again = moved != null && moved.map == map && moved.storey == storey && moved.after == MapData.stringify(map);
		var on = again ? moved.things : things(map, storey);
		for (key in Plan.keys(map, storey)) {
			var room = own(map, key, storey);
			if (room != null) raiseRoom(room, up);
		}
		raise(map, on, up);
		h[storey] = sum(to);
		edit(map, h);
		moved = {map: map, storey: storey, things: on, after: MapData.stringify(map)};
	}

	// --- Things ---

	public static function nothing():Things return {props: [], fixtures: [], guests: [], lights: [], chandeliers: [], pictures: [], start: false};

	/** Everything on a storey. A picture on a prop goes where the prop does. **/
	public static function things(map:MapFile, storey:Int):Things {
		return {
			props: map.props.filter(p -> Plan.showsProp(map, storey, p)),
			fixtures: map.fixtures.filter(f -> Plan.storeyOfFixture(map, f) == storey),
			guests: map.guests.filter(g -> Plan.showsGuest(map, storey, g)),
			lights: map.lights.filter(l -> Plan.shows(map, storey, l.x, l.y, l.z)),
			chandeliers: map.chandeliers.filter(c -> Plan.shows(map, storey, c.x, c.y, c.z)),
			pictures: map.decals == null ? [] : map.decals.filter(d -> Pictures.storeyOf(map, d) == storey),
			start: Plan.showsStart(map, storey)
		};
	}

	/** How many things there are, without the start. **/
	public static function count(t:Things):Int
		return t.props.length + t.fixtures.length + t.guests.length + t.lights.length + t.chandeliers.length + t.pictures.length;

	/** Moves things up, or down. **/
	public static function raise(map:MapFile, t:Things, up:Float):Void {
		for (p in t.props) {
			p.baseZ = sum((p.baseZ == null ? 0 : p.baseZ) + up);
			p.height = sum(p.height + up);
		}
		for (f in t.fixtures) stand(f, foot(f) + up);
		for (g in t.guests) stand(g, foot(g) + up);
		for (l in t.lights) l.z = sum(l.z + up);
		for (c in t.chandeliers) c.z = sum(c.z + up);
		for (d in t.pictures) d.z = sum(d.z + up);
		if (t.start) stand(map.start, foot(map.start) + up);
	}

	/** A sum of heights without the last digits' noise. **/
	static inline function sum(z:Float):Float return Math.round(z * 1e6) / 1e6;

	/** The height a guest, a fixture or the start stands at: 0 when the map doesn't say. **/
	public static inline function foot(o:{?z:Float}):Float return o.z == null ? 0 : o.z;

	/** Stands one of those at a height. Map files leave out 0. **/
	public static function stand(o:{?z:Float}, z:Float):Void {
		z = sum(z);
		if (z == 0) Reflect.deleteField(o, "z") else o.z = z;
	}

	// --- Rooms ---

	/** The storeys each room is painted on. **/
	public static function uses(map:MapFile):Map<String, Array<Int>> {
		var out = new Map<String, Array<Int>>();
		for (i in 0...Plan.storeys(map)) for (key in Plan.keys(map, i)) {
			if (!out.exists(key)) out.set(key, []);
			out.get(key).push(i);
		}
		return out;
	}

	static function raiseRoom(room:SectorDef, up:Float):Void {
		room.floorZ = sum(room.floorZ + up);
		room.ceilZ = sum(room.ceilZ + up);
	}

	public static function freeKey(map:MapFile):String {
		var taken = [for (s in map.sectors) s.key];
		for (i in 0...Plan.storeys(map)) taken = taken.concat(Plan.keys(map, i));
		return MapData.freeKey(taken);
	}

	static function copyRoom(map:MapFile, room:SectorDef, up:Float):SectorDef {
		var copy:SectorDef = Reflect.copy(room);
		copy.key = freeKey(map);
		raiseRoom(copy, up);
		map.sectors.push(copy);
		return copy;
	}

	/** A room for one storey alone. If others have it too, this storey gets a copy under a new key, so they stay as they are. **/
	public static function own(map:MapFile, key:String, storey:Int):Null<SectorDef> {
		var room = Lambda.find(map.sectors, s -> s.key == key), on = uses(map).get(key);
		if (room == null || on == null || on.length < 2 || on.indexOf(storey) < 0) return room;
		var copy = copyRoom(map, room, 0), rows = Plan.rows(map, storey);
		for (r in 0...rows.length) rows[r] = rows[r].split(key).join(copy.key);
		return copy;
	}

	/**
		The room to paint with on a storey when `key` is picked. A room has one
		height, so one from another floor is copied, as high over this floor as
		it was over its own. A room nobody has painted yet just moves there;
		`home` is the storey its heights were set for, where that's known.
	**/
	public static function roomFor(map:MapFile, key:String, storey:Int, ?home:Int):String {
		var room = Lambda.find(map.sectors, s -> s.key == key), h = heights(map);
		if (room == null || room.floorZ == h[storey]) return key;
		var used = uses(map), on = used.get(key);
		if (on != null && on.indexOf(storey) >= 0) return key;
		if (on != null || home == null) {
			// Of the floors it could be from, the highest that isn't over it.
			var from = on == null ? [for (i in 0...h.length) i] : on;
			home = from[0];
			for (i in from) if (h[i] <= room.floorZ + Plan.SUNK ? h[home] > room.floorZ + Plan.SUNK || h[i] > h[home] : h[i] < h[home]) home = i;
		}
		var up = h[storey] - h[home];
		if (on == null) {
			raiseRoom(room, up);
			return key;
		}
		if (up == 0) return key;
		var want = look(room, up);
		for (s in map.sectors) if (s != room && look(s, 0) == want) {
			var at = used.get(s.key);
			if (at == null || at.length == 1 && at[0] == storey) return s.key;
		}
		return copyRoom(map, room, up).key;
	}

	/** Everything about a room but its key, for telling whether two are alike. **/
	static function look(room:SectorDef, up:Float):String
		return '${room.name}/${sum(room.floorZ + up)}/${sum(room.ceilZ + up)}/${room.floorTex}/${room.ceilTex}/${room.wallTex}/${room.upperTex}/${room.shade}/${room.visibility}/${room.innerTex}/${room.edgeTex}';
}
