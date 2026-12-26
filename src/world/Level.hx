// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import world.GridMap.Sector;
import world.MapData.FixtureDef;
import world.MapData.MapFile;

/**
	A map file turned into something playable (§13.6): the collision grid with
	its props and fixture geometry, plus the interactions the fixtures bring.
	Pure logic, shared by the game, Haxen's checks and the tests.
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
				if (station != null) GameTables.furnish(map, station, f.x, f.y, f.facing);
			case "lift":
				var floors = [for (s in map.stackAt(Math.floor(f.x + Lift.HALF + .5), Math.floor(f.y))) s.floorZ];
				lifts.push(new Lift(map, f.x, f.y, 0, floors.length > 1 ? floors[floors.length - 1] : 0));
			default: Fixtures.furnish(map, f.type, f.x, f.y);
		}
		Conservatory.furnish(map);
		for (f in fixtures("frontDoors")) for (w in HouseWindows.besideDoors(map, f.x, f.y)) map.windows.push(w);
		for (f in fixtures("window")) {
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
		for (f in fixtures("frontDoors")) if (w.axis == 1 && w.at == f.y && w.inward > 0 && w.a0 < f.x + 3 && w.a1 > f.x - 3) return false;
		return !Lambda.exists(map.windows, o -> HouseWindows.overlap(o, w));
	}

	/** Whether anyone can see the storm from inside, through a window or the picture of one. Without that there's no storm. **/
	public function hasStorm():Bool return map.windows.length > 0 || map.paintedWindows.length > 0;

	/** The middle of the grounds in front of the house: the front doors, or the windows when there are none. **/
	public function frontX():Float {
		for (f in fixtures("frontDoors")) return f.x;
		var south = [for (w in map.windows) if (w.axis == 1 && w.inward > 0) (w.a0 + w.a1) / 2];
		return south.length == 0 ? map.width / 2 : Lambda.fold(south, (x, sum:Float) -> sum + x, 0.) / south.length;
	}

	public function has(type:String):Bool {
		for (f in data.fixtures) if (f.type == type) return true;
		return false;
	}

	public function fixtures(type:String):Array<FixtureDef> return [for (f in data.fixtures) if (f.type == type) f];

	public function atDesk(x:Float, y:Float, yaw:Float):Bool {
		for (f in fixtures("frontDesk")) if (Fixtures.atDesk(f.x, f.y, x, y, yaw)) return true;
		return false;
	}

	public function atDoor(x:Float, y:Float):Bool {
		for (f in fixtures("frontDoors")) if (Fixtures.atDoor(f.x, f.y, x, y)) return true;
		return false;
	}

	public function awayFromDoors(x:Float, y:Float):Bool {
		for (f in fixtures("frontDoors")) if (!Fixtures.awayFromDoor(f.x, f.y, x, y)) return false;
		return true;
	}

	public function belowStairs(x:Float, y:Float):Bool {
		for (f in fixtures("grandStairs")) if (Fixtures.belowStairs(f.x, f.y, x, y)) return true;
		return false;
	}

	/** The game station someone is standing at and facing, on the first storey. **/
	public function stationAt(x:Float, y:Float, yaw:Float):Null<GameTables.Station> {
		for (f in data.fixtures) if (f.type == "gameTable") {
			var s = GameTables.get(f.game);
			if (s != null && GameTables.at(s, f.x, f.y, f.facing, x, y, yaw)) return s;
		}
		return null;
	}

	public function atTable(x:Float, y:Float, yaw:Float):Bool {
		for (f in fixtures("cardTable")) if (Fixtures.atTable(f.x, f.y, x, y, yaw)) return true;
		for (f in fixtures("rouletteTable")) if (Fixtures.atTable(f.x, f.y, x, y, yaw)) return true;
		return false;
	}

	/** At the Private Party table's empty chair, facing the table: where multiplayer starts (§13.13). **/
	public function atPrivateTable(x:Float, y:Float, yaw:Float):Bool {
		for (f in fixtures("privateTable")) if (Fixtures.atPrivateSeat(f.x, f.y, x, y, yaw)) return true;
		return false;
	}

	/** Start facing, in radians. **/
	public var startYaw(get, never):Float;

	inline function get_startYaw():Float return data.start.facing * Math.PI / 180;
}
