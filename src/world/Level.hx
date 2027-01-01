// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import world.GridMap.Sector;
import world.MapData.FixtureDef;
import world.MapData.MapFile;
import world.SecretRooms.SecretRoom;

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
	public final chessboards:Array<GardenChess> = [];
	public final dumbwaiters:Array<Dumbwaiter> = [];
	public final secretRooms:Array<SecretRoom> = [];

	/** The secret rooms' walls are glass that people walk through (`MapFile.secretWalls`). **/
	public final secretsShow:Bool;

	/** The drive in front of the house, or null when the map has none. The front doors open onto it. **/
	public final drive:Null<FrontDrive>;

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
		secretsShow = data.secretWalls == SecretRooms.CLEAR;
		var plans = [data.rows].concat(data.storeys == null ? [] : [for (s in data.storeys) s.rows]), openings = openSecretWalls(sectors, plans);
		var driveway = FrontDrive.on(data);
		if (driveway != null) FrontDrive.openWall(driveway, sectors, plans);
		map = new GridMap(plans[0], sectors, plans.length > 1 ? plans.slice(1) : null);
		drive = driveway == null ? null : new FrontDrive(map, driveway.x);
		for (p in data.props) map.props.push(Reflect.copy(p));
		if (data.secretRooms != null) for (i => s in data.secretRooms) if (sectors.exists(s.key) && MapData.secretStorey(data, s) >= 0) {
			secretRooms.push(new SecretRoom(map, s, sectors.get(s.key), openings[i]));
			if (openings[i] != null) glaze(s.wall, openings[i]);
		}
		for (f in data.fixtures) switch f.type {
			case "gameTable":
				var station = GameTables.get(f.game);
				if (station != null) GameTables.furnish(map, station, f.x, f.y, f.facing, floorOf(f));
			case "lift":
				var floors = [for (s in map.stackAt(Math.floor(f.x + Lift.HALF + .5), Math.floor(f.y))) s.floorZ], bottom = floorOf(f);
				lifts.push(new Lift(map, f.x, f.y, bottom, floors.length > 1 ? Math.max(bottom, floors[floors.length - 1]) : bottom));
			case "gardenChess": chessboards.push(new GardenChess(map, f.x, f.y, floorOf(f)));
			case "dumbwaiter":
				var d = new Dumbwaiter(map, f.x, f.y, floorOf(f), isSecret);
				if (d.landings.length > 0) dumbwaiters.push(d);
			default: Fixtures.furnish(map, f.type, f.x, f.y, floorOf(f));
		}
		// Secret rooms are furnished around their hatches, which are only known now.
		for (r in secretRooms) {
			for (d in dumbwaiters) for (l in d.landings) {
				var p = d.before(l, .5);
				if (r.sectors.indexOf(map.roomAt(p.x, p.y, l.floor + .05)) >= 0) r.space.hatches.push(p);
			}
			if (r.space.hatches.length > 0) r.fill(r.type);
		}
		Conservatory.furnish(map);
		for (f in frontDoors()) for (w in HouseWindows.besideDoors(map, f.x, f.y)) map.windows.push(w);
		// Windows only go into the first storey's walls.
		for (f in fixtures("window")) if (floorOf(f) == 0) {
			var w = HouseWindows.inWall(map, f.x, f.y, HouseWindows.facing(f));
			if (w != null) if (takes(w)) map.windows.push(w) else crowded.push(f);
		}
		if (data.decals != null) for (d in data.decals) {
			var w = HouseWindows.painted(map, d), hole = HouseWindows.opening(map, d);
			if (w != null) map.paintedWindows.push(w);
			// One that would share a meter of wall with another window keeps its painted glass, and so does one that hangs on a panel.
			if (hole != null && takes(hole) && !backed(d, hole)) map.curtained.push(hole);
		}
		HouseWindows.separate(map);
		HouseWindows.settle(map);
	}

	/**
		Gives each secret room its name, and while they show, cuts an opening through its wall: a doorway 3 m high at most, in a
		copy of that storey's plan. Returns each room's opening, or null for the ones that stay shut.
	**/
	function openSecretWalls(sectors:Map<String, Sector>, plans:Array<Array<String>>):Array<Null<Sector>> {
		if (data.secretRooms == null) return [];
		return [for (s in data.secretRooms) {
			var room = sectors.get(s.key), storey = MapData.secretStorey(data, s), opening:Null<Sector> = null;
			if (room != null && storey >= 0) {
				room.name = s.name;
				if (secretsShow && MapData.secretWallStands(data, s)) {
					opening = Reflect.copy(room);
					opening.ceilZ = Math.min(room.ceilZ, room.floorZ + 3);
					var key = MapData.freeKey([for (k in sectors.keys()) k]), rows = plans[storey].copy();
					sectors.set(key, opening);
					for (cy in s.wall.y0...s.wall.y1) {
						var row = rows.length - 1 - cy;
						rows[row] = [for (cx in 0...rows[row].length) cx >= s.wall.x0 && cx < s.wall.x1 ? key : rows[row].charAt(cx)].join("");
					}
					plans[storey] = rows;
				}
			}
			opening;
		}];
	}

	/** Panes in a brass frame on both faces of a secret room's opened wall. Nobody bumps into them. **/
	function glaze(w:{x0:Int, y0:Int, x1:Int, y1:Int}, opening:Sector):Void {
		var along = w.x1 - w.x0 > w.y1 - w.y0, low = opening.floorZ, high = opening.ceilZ;
		function pane(from:Float, to:Float, out0:Float, out1:Float, z0:Float, z1:Float, tex:String) {
			var a = along ? w.x0 : w.y0, d = along ? w.y0 : w.x0;
			map.props.push({
				x0: along ? a + from : d + out0, y0: along ? d + out0 : a + from, x1: along ? a + to : d + out1, y1: along ? d + out1 : a + to,
				baseZ: z0, height: z1, topTex: tex, sideTex: tex, solid: false, kind: "secretWall"
			});
		}
		var long = along ? w.x1 - w.x0 : w.y1 - w.y0, deep = along ? w.y1 - w.y0 : w.x1 - w.x0, t = .05;
		for (at in [t, deep - t]) {
			pane(t, long - t, at - .01, at + .01, low + t, high - t, "glass");
			for (end in [0., long - t]) pane(end, end + t, at - .03, at + .03, low, high, "brass");
			pane(t, long - t, at - .03, at + .03, high - t, high, "brass");
			pane(t, long - t, at - .03, at + .03, low, low + .02, "brass");
		}
	}

	/** Whether a room is one of the secret ones, or the opening into one. **/
	public function isSecret(s:Sector):Bool return Lambda.exists(secretRooms, r -> r.sectors.indexOf(s) >= 0);

	/** Whether a room mustn't be given away, on the floor plan for example. **/
	public inline function hides(s:Sector):Bool return !secretsShow && isSecret(s);

	/** Whether a room is a dumbwaiter's shaft. **/
	public function isShaft(s:Sector):Bool return Lambda.exists(dumbwaiters, d -> map.roomAt(d.x, d.y, d.landings[0].floor + .1) == s);

	/** The map's lights and the ones its secret rooms brought. The drive has its own (`FrontDrive.lights`). **/
	public function lights():Array<MapData.LightDef> {
		var all = data.lights.copy();
		for (r in secretRooms) all = all.concat(r.lights);
		return all;
	}

	/** Whether a picture hangs in front of something that stands between it and the wall. **/
	function backed(d:MapData.DecalDef, w:HouseWindows.HouseWindow):Bool {
		var off = Math.abs((w.axis == 0 ? d.x : d.y) - w.at), along = w.axis == 0 ? d.y : d.x, half = Math.abs(d.w) / 2;
		return Lambda.exists(map.props, p -> {
			var out = w.axis == 0 ? (w.inward > 0 ? p.x1 - w.at : w.at - p.x0) : (w.inward > 0 ? p.y1 - w.at : w.at - p.y0);
			var a0 = w.axis == 0 ? p.y0 : p.x0, a1 = w.axis == 0 ? p.y1 : p.x1;
			p.hidden != true && out > .001 && out <= off && a0 < along + half && a1 > along - half && p.height > d.z && (p.baseZ == null ? 0. : p.baseZ) < d.z + d.h;
		});
	}

	/** Whether there's room for one more window, clear of the others and of the front doors. **/
	public function takes(w:HouseWindows.HouseWindow):Bool {
		for (f in frontDoors()) if (w.axis == 1 && w.at == f.y && w.inward > 0 && w.a0 < f.x + 3 && w.a1 > f.x - 3) return false;
		return !Lambda.exists(HouseWindows.glazed(map), o -> HouseWindows.overlap(o, w));
	}

	/** Whether anyone can see the storm: out on the drive, or from inside through a window or the picture of one, a glass wall or roof, or an open side. Without any there's no storm. **/
	public function hasStorm():Bool return drive != null || map.windows.length > 0 || map.paintedWindows.length > 0 || StormLight.openings(map).length > 0;

	/** The middle of the grounds in front of the house: the drive, the front doors, or the windows when there are none. **/
	public function frontX():Float {
		if (drive != null) return drive.x;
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

	/**
		Whether friends can sit down at the Private Party (§13.13). Until multiplayer is finished its table is
		closed, on every map. When it opens, take the manor's velvet rope out of tools/manor/build_manor.py too.
	**/
	public static inline var MULTIPLAYER_OPEN = false;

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

	/** At the way out of the game: the gates at the end of the drive or, without one, the front doors. **/
	public function atWayOut(x:Float, y:Float, ?z:Float):Bool return drive != null ? drive.atGates(x, y) && (z == null || Math.abs(z) < SAME_FLOOR) : atDoor(x, y, z);

	public function awayFromWayOut(x:Float, y:Float, ?z:Float):Bool return drive != null ? drive.awayFromGates(x, y) : awayFromDoors(x, y, z);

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

	/** The velvet rope across a doorway that someone is up against and facing. **/
	public function ropeAt(x:Float, y:Float, yaw:Float, ?z:Float):Null<FixtureDef>
		return Lambda.find(reachable("velvetRope", x, y, z), f -> Fixtures.atRope(f.x, f.y, x, y, yaw));

	/** Whether a rope keeps people from the table for friends until that's open (§13.13), and not just from any room. **/
	public function closesParty(rope:FixtureDef):Bool {
		if (MULTIPLAYER_OPEN) return false;
		for (t in fixtures("privateTable")) {
			var party = roomOf(t);
			// It hangs in the doorway, or a step in front of it.
			if (party != null) for (dy in -2...3) {
				var room = map.roomAt(rope.x, rope.y + dy, floorOf(rope));
				if (room != null && room.name == party.name && Math.abs(floorOf(rope) - floorOf(t)) < SAME_FLOOR) return true;
			}
		}
		return false;
	}

	/** At the Private Party table's empty chair, facing the table: where multiplayer starts (§13.13). **/
	public function atPrivateTable(x:Float, y:Float, yaw:Float, ?z:Float):Bool {
		for (f in reachable("privateTable", x, y, z)) if (Fixtures.atPrivateSeat(f.x, f.y, x, y, yaw)) return true;
		return false;
	}

	/** The garden chess board someone is standing at and facing. **/
	public function chessAt(x:Float, y:Float, yaw:Float, ?z:Float):Null<GardenChess> {
		for (b in chessboards) if ((z == null || Math.abs(z - b.floor) < SAME_FLOOR) && b.near(x, y, yaw)) return b;
		return null;
	}

	/** Whoever stands at a garden chess board to play: the nearest guest, or null when nobody's there. **/
	public function chessPartner(b:GardenChess):Null<MapData.GuestDef> {
		var found = null, least = GardenChess.HALF + 2.2;
		for (g in data.guests) {
			var dx = g.x - b.x, dy = g.y - b.y, away = Math.sqrt(dx * dx + dy * dy);
			if (away >= least || Math.abs(guestZ(g) - b.floor) >= SAME_FLOOR || g.art == "party_chair" || StringTools.startsWith(g.art, "statue_")) continue;
			least = away;
			found = g;
		}
		return found;
	}

	/** Start facing, in radians. **/
	public var startYaw(get, never):Float;

	inline function get_startYaw():Float return data.start.facing * Math.PI / 180;
}
