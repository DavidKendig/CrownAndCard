// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import world.GridMap.Sector;
import world.MapData.FixtureDef;
import world.MapData.MapFile;

/**
	A map file turned into something playable (§13.6): the collision grid with
	its props and fixture geometry, plus the interactions the fixtures bring.
	Pure logic, shared by the game, Haxen's checks and the tests. All heights,
	in the map file too, are measured from the ground.

	The `at...` checks take where someone stands and, in `z`, the height of their
	feet: with it, only the fixtures on their floor answer.
**/
class Level {
	public final data:MapFile;
	public final map:GridMap;
	public final lifts:Array<Lift> = [];

	/** Window fixtures left out because another window or the front doors are in the way. **/
	public final crowded:Array<FixtureDef> = [];

	public function new(data:MapFile) {
		this.data = data;
		var sectors = new Map<String, Sector>();
		for (s in data.sectors)
			sectors.set(s.key, {
				name: s.name,
				floorZ: s.floorZ,
				ceilZ: s.ceilZ,
				floorTex: s.floorTex,
				ceilTex: s.ceilTex,
				wallTex: s.wallTex,
				upperTex: s.upperTex,
				shade: s.shade,
				visibility: s.visibility,
				innerTex: s.innerTex,
				edgeTex: s.edgeTex,
			});
		map = new GridMap(data.rows, sectors, data.storeys == null ? null : [for (s in data.storeys) s.rows]);
		for (p in data.props) map.props.push(Reflect.copy(p));
		for (f in data.fixtures) switch f.type {
			case "gameTable":
				var station = GameTables.get(f.game);
				if (station != null) GameTables.furnish(map, station, f.x, f.y, f.facing, floorOf(f));
			case "lift":
				var floors = [for (s in map.stackAt(Math.floor(f.x + Lift.HALF + .5), Math.floor(f.y))) s.floorZ], bottom = floorOf(f);
				lifts.push(new Lift(map, f.x, f.y, bottom, floors.length > 1 ? Math.max(bottom, floors[floors.length - 1]) : bottom));
			default: Fixtures.furnish(map, f.type, f.x, f.y, floorOf(f));
		}
		Conservatory.furnish(map);
		for (f in frontDoors()) for (w in HouseWindows.besideDoors(map, f.x, f.y)) map.windows.push(w);
		// Windows only go into the first storey's walls.
		for (f in fixtures("window")) if (floorOf(f) == 0) {
			var w = HouseWindows.inWall(map, f.x, f.y, HouseWindows.facing(f));
			if (w != null) if (takes(w)) map.windows.push(w) else crowded.push(f);
		}
		HouseWindows.settle(map);
		if (data.decals != null) for (d in data.decals) {
			var w = HouseWindows.painted(map, d);
			if (w != null) map.paintedWindows.push(w);
		}
	}

	/** Whether there's room for one more window, clear of the others and of the front doors. **/
	public function takes(w:HouseWindows.HouseWindow):Bool {
		for (f in frontDoors()) if (w.axis == 1 && w.at == f.y && w.inward > 0 && w.a0 < f.x + 3 && w.a1 > f.x - 3) return false;
		return !Lambda.exists(map.windows, o -> HouseWindows.overlap(o, w));
	}

	/** Whether anyone can see the storm from inside: through a window or the picture of one, a glass wall or roof, or an open side. Without any there's no storm. **/
	public function hasStorm():Bool return map.windows.length > 0 || map.paintedWindows.length > 0 || StormLight.openings(map).length > 0;

	/** The middle of the grounds in front of the house: the front doors, or the windows when there are none. **/
	public function frontX():Float {
		for (f in frontDoors()) return f.x;
		var south = [for (w in map.windows) if (w.axis == 1 && w.inward > 0) (w.a0 + w.a1) / 2];
		return south.length == 0 ? map.width / 2 : Lambda.fold(south, (x, sum:Float) -> sum + x, 0.) / south.length;
	}

	public function has(type:String):Bool {
		for (f in data.fixtures) if (f.type == type) return true;
		return false;
	}

	public function fixtures(type:String):Array<FixtureDef> return [for (f in data.fixtures) if (f.type == type) f];

	/** The front doors on the first storey, which have windows beside them. **/
	inline function frontDoors():Array<FixtureDef> return [for (f in fixtures("frontDoors")) if (floorOf(f) == 0) f];

	static inline function floorOf(f:FixtureDef):Float return f.z == null ? 0 : f.z;

	/** Where the player's feet start: on the floor there, or on any step or stage under the start point. **/
	public function startFeetZ():Float {
		var s = data.start, z = s.z == null ? 0 : s.z, first = map.sectorAtWorld(s.x, s.y);
		if (z != 0 || first == null) return map.floorAt(s.x, s.y, z);
		z = map.floorAt(s.x, s.y);
		// A stage on the storey above is over their head, not under their feet.
		return z < first.ceilZ ? z : map.floorAt(s.x, s.y, first.floorZ);
	}

	/** The room the player starts in, or null when the start is in a wall. **/
	public function startRoom():Null<Sector> {
		var s = data.start, z = s.z == null ? 0 : s.z, first = map.sectorAtWorld(s.x, s.y);
		return z == 0 && first != null ? first : map.roomAt(s.x, s.y, z);
	}

	/** The height a guest stands at. **/
	public function guestZ(g:MapData.GuestDef):Float return g.z == null ? 0 : g.z;

	/** The room a fixture stands in, or null when it's in a wall. **/
	public function roomOf(f:FixtureDef):Null<Sector> {
		var z = floorOf(f), first = map.sectorAtWorld(f.x, f.y);
		if (z == 0 && first != null) return first;
		var room = map.roomAt(f.x, f.y, z);
		if (room == null) for (s in map.stackAt(Math.floor(f.x), Math.floor(f.y))) if (Math.abs(s.floorZ - z) < SAME_FLOOR) room = s;
		return room;
	}

	/** How far above or below a floor still counts as being on it. Two floors are at least 1.8 m apart. **/
	public static inline var SAME_FLOOR = 1.5;

	/** The fixtures of a type on the floor of someone at (x, y) with their feet at `z`. Without `z`, all of them. **/
	function reachable(type:String, x:Float, y:Float, z:Null<Float>):Array<FixtureDef>
		return [for (f in data.fixtures) if (f.type == type && (z == null || onFloor(f, x, y, z))) f];

	function onFloor(f:FixtureDef, x:Float, y:Float, z:Float):Bool {
		var stands = floorOf(f);
		if (Math.abs(z - stands) < SAME_FLOOR) return true;
		// A room's own floor can lie deeper or higher than its storey. But under a gallery without rooms, the hall's floor is another one.
		var room = roomOf(f);
		if (room == null || Math.abs(room.floorZ - stands) >= SAME_FLOOR && (stands != 0 || room != map.sectorAtWorld(f.x, f.y))) return false;
		return Math.abs(z - room.floorZ) < SAME_FLOOR && map.roomAt(x, y, z) == room;
	}

	public function atDesk(x:Float, y:Float, yaw:Float, ?z:Float):Bool {
		for (f in reachable("frontDesk", x, y, z)) if (Fixtures.atDesk(f.x, f.y, x, y, yaw)) return true;
		return false;
	}

	public function atDoor(x:Float, y:Float, ?z:Float):Bool {
		for (f in reachable("frontDoors", x, y, z)) if (Fixtures.atDoor(f.x, f.y, x, y)) return true;
		return false;
	}

	public function awayFromDoors(x:Float, y:Float, ?z:Float):Bool {
		for (f in reachable("frontDoors", x, y, z)) if (!Fixtures.awayFromDoor(f.x, f.y, x, y)) return false;
		return true;
	}

	public function belowStairs(x:Float, y:Float, ?z:Float):Bool {
		for (f in reachable("grandStairs", x, y, z)) if (Fixtures.belowStairs(f.x, f.y, x, y)) return true;
		return false;
	}

	/** The game station someone is standing at and facing. **/
	public function stationAt(x:Float, y:Float, yaw:Float, ?z:Float):Null<GameTables.Station> {
		for (f in reachable("gameTable", x, y, z)) {
			var s = GameTables.get(f.game);
			if (s != null && GameTables.at(s, f.x, f.y, f.facing, x, y, yaw)) return s;
		}
		return null;
	}

	public function atTable(x:Float, y:Float, yaw:Float, ?z:Float):Bool {
		for (f in reachable("cardTable", x, y, z)) if (Fixtures.atTable(f.x, f.y, x, y, yaw)) return true;
		for (f in reachable("rouletteTable", x, y, z)) if (Fixtures.atTable(f.x, f.y, x, y, yaw)) return true;
		return false;
	}

	/** At the Private Party table's empty chair, facing the table: where multiplayer starts (§13.13). **/
	public function atPrivateTable(x:Float, y:Float, yaw:Float, ?z:Float):Bool {
		for (f in reachable("privateTable", x, y, z)) if (Fixtures.atPrivateSeat(f.x, f.y, x, y, yaw)) return true;
		return false;
	}

	/** Start facing, in radians. **/
	public var startYaw(get, never):Float;

	inline function get_startYaw():Float return data.start.facing * Math.PI / 180;
}
