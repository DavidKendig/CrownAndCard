// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import world.GridMap.Block;
import world.GridMap.Grounds;
import world.GridMap.Sector;
import world.MapData.FixtureDef;
import world.MapData.LightDef;
import world.MapData.MapFile;

/** A vehicle standing in the drive: its type, the middle of its footprint and where its nose points (radians). **/
typedef Parked = {type:String, x:Float, y:Float, angle:Float}

/**
	The drive in front of the house (§4.1), the `frontDrive` fixture: the front doors open onto a paved forecourt, and a
	circular drive runs from there round a fountain and down an avenue to the gates. It turns the ground there into a part of
	the map that people can walk on (`GridMap.grounds`), with everything on it solid.

	All of it is laid out from the front doors: `x` is their middle and y = 0 the outer face of the house, so the drive
	runs down to negative y. Pure logic: the drawing is in world.FrontDriveArt, the fountain in world.CherubFountain.
**/
class FrontDrive {
	/** The court: half its width, and how far it runs from the house. **/
	public static inline var HALF = 30;

	public static inline var DEPTH = 60;

	/** The loop round the fountain. **/
	public static inline var CENTER = -23.;

	public static inline var OUTER = 14.5;
	public static inline var INNER = 8.;

	/** The paving before the doors: half its width, and where it ends. **/
	public static inline var PAVED = 13.;

	public static inline var PAVED_TO = -10.5;

	/** Half the width of the avenue from the gates to the loop. **/
	public static inline var AVENUE = 3.5;

	/** The porch over the doors: half its width, its depth, and the height of its columns. **/
	public static inline var PORCH = 6.1;

	public static inline var PORCH_DEEP = 3.3;
	public static inline var PORCH_TALL = 7.;
	public static inline var PORCH_TOP = 9.3;

	/** Its columns, to either side of the doors, and how thick they are. **/
	public static final COLUMNS = [2.9, 5.6];

	public static inline var COLUMN = .34;

	/** Edging stones. **/
	public static inline var CURB = .12;

	public static inline var CURB_WIDE = .26;

	/** The fountain in the middle: its outer rim, and how high that is. **/
	public static inline var BASIN = 4.3;

	public static inline var BASIN_RIM = .66;

	/** The clipped hedge round the fountain, in four pieces. **/
	public static inline var HEDGE_IN = 6.;

	public static inline var HEDGE_OUT = 6.8;
	public static inline var HEDGE_TOP = .62;

	/** Half the opening between two pieces, in radians. **/
	public static inline var HEDGE_GAP = .2;

	/** The gate piers stand this far to either side of the avenue's middle, and are this thick. **/
	public static inline var PIER = 4.6;

	public static inline var PIER_HALF = .55;

	/** Half the width of the opening the front doors stand in, and its height. **/
	public static inline var OPENING = 2;

	public static inline var OPENING_TALL = 5.3;

	/** The height of the picture of the front doors, which has to fit the hall. **/
	static inline var DOORS_TALL = 6.8;

	/** The middle of the front doors. **/
	public final x:Float;

	public final grounds:Grounds;
	public final vehicles:Array<Parked>;

	/** Lamp posts, by where they stand. **/
	public final lamps:Array<{x:Float, y:Float}> = [];

	/** Trees on the lawns, with their heights. **/
	public final trees:Array<{x:Float, y:Float, tall:Float}> = [];

	/** Clipped cones beside the paving. **/
	public final cones:Array<{x:Float, y:Float}> = [];

	/** What lights the court at night. **/
	public final lights:Array<LightDef> = [];

	public final doors:FrontDoors;

	/** The height of a lamp's flame. **/
	public static inline var LAMP = 3.3;

	/** Lays out the drive and puts everything solid into the map. **/
	public function new(map:GridMap, x:Float) {
		this.x = x;
		var cx = Std.int(x);
		grounds = {
			room: {name: "Front Drive", floorZ: 0, ceilZ: 40, floorTex: "gravel", ceilTex: "open", wallTex: "open", upperTex: "open", shade: 8, visibility: VISIBILITY},
			x0: cx - HALF, y0: -DEPTH, x1: cx + HALF, y1: 0
		};
		map.grounds = grounds;
		vehicles = [for (v in PARKED) {type: v.type, x: x + v.x, y: v.y, angle: v.facing * Math.PI / 180}];
		vehicles.push(van(x));
		for (v in vehicles) {
			var type = Vehicles.get(v.type);
			for (b in Vehicles.solids(type, v.x, v.y, v.angle)) map.blocks.push(b);
			if (Vehicles.open(type)) map.shelters.push(Vehicles.roof(type, v.x, v.y, v.angle));
		}

		function post(px:Float, py:Float, half:Float, top:Float, kind:String)
			map.blocks.push({x: px, y: py, angle: 0, long: half, wide: half, base: 0, top: top, kind: kind});
		inline function round(degrees:Float, r:Float) return {x: x + r * Math.cos(degrees * Math.PI / 180), y: CENTER + r * Math.sin(degrees * Math.PI / 180)};
		for (a in [42, 0, -45, 138, 180, 225]) lamps.push(round(a, OUTER + 1.3));
		for (s in [-1, 1]) for (y in [-42.5, -51.5]) lamps.push({x: x + s * (AVENUE + 1.2), y: y});
		for (l in lamps) {
			post(l.x, l.y, .14, LAMP, "lamp");
			lights.push({x: l.x, y: l.y, z: LAMP, radius: 12, power: 9});
		}
		for (s in [-1, 1]) {
			for (at in [[21.5, -14.], [24., -23.], [20.5, -36.], [11.5, -44.], [25., -46.], [12.5, -53.5], [21., -55.]]) trees.push({x: x + s * at[0], y: at[1] - (s > 0 ? 1.3 : 0), tall: 9 + (at[0] * 7 + s * 3) % 4});
			for (at in [9.2, 12.4]) cones.push({x: x + s * at, y: -1.6});
			// The porch, with a lantern between its columns.
			for (c in COLUMNS) post(x + s * c, -PORCH_DEEP + .5, COLUMN * 1.3, PORCH_TALL, "column");
			post(x + s * PIER, -DEPTH + PIER_HALF, PIER_HALF, 3.8, "pier");
			lights.push({x: x + s * PIER, y: -DEPTH + 1.6, z: 4., radius: 11, power: 9});
			lights.push({x: x + s * 2.6, y: CENTER + 5.2, z: .8, radius: 9, power: 6});
			lights.push({x: x + s * 2.6, y: CENTER - 5.2, z: .8, radius: 9, power: 6});
		}
		for (t in trees) post(t.x, t.y, .3, t.tall, "trunk");
		for (c in cones) post(c.x, c.y, .42, 2.3, "cone");
		lights.push({x: x, y: -1.7, z: 4.9, radius: 13, power: 9});
		map.shelters.push({x: x, y: -PORCH_DEEP / 2, angle: 0, long: PORCH, wide: PORCH_DEEP / 2, base: PORCH_TALL, top: PORCH_TOP, kind: "porch"});

		function ring(r0:Float, r1:Float, a0:Float, a1:Float, top:Float, kind:String, walkable = false)
			map.arcs.push({cx: x, cy: CENTER, r0: r0, r1: r1, a0: a0, a1: a1, z0: top, z1: top, walkable: walkable, kind: kind});
		ring(0, BASIN, 0, Math.PI * 2, BASIN_RIM, "fountain");
		for (h in hedges()) ring(HEDGE_IN, HEDGE_OUT, h.a0, h.a1, HEDGE_TOP, "hedge");
		ring(INNER - CURB_WIDE, INNER, 0, Math.PI * 2, CURB, "curb", true);
		for (c in curbs()) ring(OUTER, OUTER + CURB_WIDE, c.a0, c.a1, CURB, "curb", true);
		for (s in [-1, 1]) {
			var y1 = edge(AVENUE + CURB_WIDE), y0 = -DEPTH + PIER_HALF * 2;
			map.blocks.push({x: x + s * (AVENUE + CURB_WIDE / 2), y: (y0 + y1) / 2, angle: Math.PI / 2, long: (y1 - y0) / 2, wide: CURB_WIDE / 2, base: 0, top: CURB, walkable: true, kind: "curb"});
		}
		doors = new FrontDoors(map, x);
	}

	/** How fast the grounds darken with distance. **/
	public static inline var VISIBILITY = .12;

	/** Where the vehicles stand, from the doors, and which way they face (degrees). Traffic goes round counter-clockwise. **/
	static final PARKED = [
		// Along the outside of the loop, nose to tail.
		round("limo", 131), round("classic", 168), round("limo", 208), round("coupe", 241), round("sedan", 305), round("sedan", 336), round("coupe", 8),
		// Down both sides of the avenue: on the right on their way up, on the left headed for the gates.
		up("limo", -42.9), up("classic", -50.8), down("sedan", -41.4), down("coupe", -47.5), down("sedan", -53.6),
	];

	static function up(type:String, y:Float) return {type: type, x: LANE, y: y, facing: 90.};

	static function down(type:String, y:Float) return {type: type, x: -LANE, y: y, facing: -90.};

	/** How far from the middle of the avenue cars stand on it: close to the curb, with room to walk between them. **/
	static inline var LANE = 2.35;

	/** Parked at the loop's outer edge, headed counter-clockwise. **/
	static function round(type:String, at:Float):{type:String, x:Float, y:Float, facing:Float} {
		var a = at * Math.PI / 180, r = OUTER - 1.75;
		return {type: type, x: r * Math.cos(a), y: CENTER + r * Math.sin(a), facing: at + 90};
	}

	/** The end of the van's rear bumper, from the doors. **/
	static final TAIL = {x: 3.3, y: -6.};

	/** The delivery van stands with its open back to the front doors, squarely, so that people walk straight from the one into the other. **/
	static function van(x:Float):Parked {
		var far = Math.sqrt(TAIL.x * TAIL.x + TAIL.y * TAIL.y), half = Vehicles.get("van").length / 2;
		return {type: "van", x: x + TAIL.x * (1 + half / far), y: TAIL.y * (1 + half / far), angle: Math.atan2(TAIL.y, TAIL.x)};
	}

	/** The outer edge of the loop on the side of the gates, `across` from its middle. With `near`, on the side of the house. **/
	public static function edge(across:Float, near = false):Float {
		var d = Math.sqrt(Math.max(0, OUTER * OUTER - across * across));
		return CENTER + (near ? d : -d);
	}

	/** Where the loop's outer curb runs: on both sides, between the paving and the avenue. **/
	public static function curbs():Array<{a0:Float, a1:Float}> {
		var north = Math.asin((PAVED_TO - CENTER) / OUTER), south = Math.asin((AVENUE + CURB_WIDE) / OUTER);
		return [{a0: -Math.PI / 2 + south, a1: north}, {a0: Math.PI - north, a1: Math.PI * 3 / 2 - south}];
	}

	/** The four pieces of the hedge round the fountain, open toward the doors, the gates and both sides. **/
	public static function hedges():Array<{a0:Float, a1:Float}>
		return [for (i in 0...4) {a0: i * Math.PI / 2 + HEDGE_GAP, a1: (i + 1) * Math.PI / 2 - HEDGE_GAP}];

	// --- The way out ---

	/** Up against the closed gates, at the end of the drive: the way out of the game. **/
	public function atGates(px:Float, py:Float):Bool return Math.abs(px - x) < AVENUE + .4 && py < -DEPTH + 1.5;

	/** Far enough from them that walking back up asks again. **/
	public function awayFromGates(px:Float, py:Float):Bool return Math.abs(px - x) > AVENUE + 1 || py > -DEPTH + 2.4;

	// --- On the map ---

	/** What keeps a drive from being laid out on a map, or null when it can be. **/
	public static function problem(data:MapFile, f:FixtureDef):Null<String> {
		if (f.z != null && f.z != 0) return "it only goes on the ground floor.";
		if (first(data) != f) return "there's another one.";
		if (!Lambda.exists(data.fixtures, d -> d.type == "frontDoors" && d.x == f.x && d.y == f.y && (d.z == null || d.z == 0)))
			return "it needs front doors at the same spot.";
		if (f.y != 1 || f.x != Math.floor(f.x)) return "the front doors have to stand on a whole meter in the map's southernmost wall.";
		if (data.rows.length < 2) return "there's no hall behind the front doors.";
		var h = data.rows.length, wall = data.rows[h - 1], inside = data.rows[h - 2], x = Std.int(f.x), plans = [data.rows].concat(data.storeys == null ? [] : [for (s in data.storeys) s.rows]);
		for (cx in x - OPENING...x + OPENING) {
			if (cx < 0 || cx >= wall.length || wall.charAt(cx) != "#") return "the wall at the front doors has to be 4 m wide and solid.";
			if (data.storeys != null) for (s in data.storeys) if (s.rows[h - 1].charAt(cx) != "#") return "another floor has a room in the wall at the front doors.";
			var hall = Lambda.find(data.sectors, s -> s.key == inside.charAt(cx));
			if (hall == null) return "there have to be 4 m of open hall right behind the front doors.";
			if (hall.floorZ != 0 || hall.ceilZ < DOORS_TALL || hall.wallTex == "glass" || hall.wallTex == "open")
				return 'the front doors have to open from a hall at ground level, at least $DOORS_TALL m high, with walls.';
		}
		// Anything else that reached the drive would be open to it.
		for (rows in plans) for (cx in x - HALF...x + HALF) if (cx >= 0 && cx < rows[h - 1].length && rows[h - 1].charAt(cx) != "#")
			return "another room beside the front doors reaches the map's southern edge. It has to stop a meter short, behind a wall.";
		return null;
	}

	static function first(data:MapFile):Null<FixtureDef> return Lambda.find(data.fixtures, f -> f.type == "frontDrive");

	/** The map's drive, or null when it has none or there's no place for it. **/
	public static function on(data:MapFile):Null<FixtureDef> {
		var f = first(data);
		return f == null || problem(data, f) != null ? null : f;
	}

	/** Cuts the opening for the front doors through the south wall, in a copy of the ground floor's plan. **/
	public static function openWall(f:FixtureDef, sectors:Map<String, Sector>, plans:Array<Array<String>>):Void {
		var key = MapData.freeKey([for (k in sectors.keys()) k]), rows = plans[0].copy(), last = rows.length - 1, x = Std.int(f.x);
		var hall = sectors.get(rows[last - 1].charAt(x));
		sectors.set(key, {
			name: "Front Doors", floorZ: 0, ceilZ: OPENING_TALL, floorTex: "stairMarble", ceilTex: "ivory", wallTex: "ivory", upperTex: "ivory",
			shade: hall.shade, visibility: hall.visibility
		});
		rows[last] = [for (cx in 0...rows[last].length) cx >= x - OPENING && cx < x + OPENING ? key : rows[last].charAt(cx)].join("");
		plans[0] = rows;
	}
}

/**
	The front doors of a house with a drive: two leaves that swing in by themselves when someone comes up to them from either
	side, and shut again behind them.
**/
class FrontDoors {
	/** Half the width of the doorway, which is the width of a leaf. **/
	public static inline var LEAF = 1.828;

	public static inline var TALL = 5.284;
	public static inline var THICK = .09;

	/** The plane they hang in: just inside the hall. **/
	public static inline var HUNG = .94;

	/** How far off someone sets them going, and how far off they shut. **/
	static inline var NEAR = 4.4;

	static inline var FAR = 6.5;

	/** Seconds to open. **/
	static inline var TAKES = .85;

	/** How far they open, in radians. Past a right angle, someone could get caught between a leaf and the wall behind it. **/
	static inline var WIDE = 1.56;

	/** 0 shut, 1 wide open. **/
	public var open(default, null) = 0.;

	var wanted = false;

	final x:Float;
	final leaves:Array<Block>;

	public function new(map:GridMap, x:Float) {
		this.x = x;
		leaves = [for (s in [-1, 1]) {x: 0., y: 0., angle: 0., long: LEAF / 2, wide: THICK / 2, base: 0., top: TALL, kind: "door"}];
		for (l in leaves) map.blocks.push(l);
		hang();
	}

	/** How far a leaf is turned from shut, in radians. They start and stop gently. **/
	public function swing():Float return WIDE * open * open * (3 - 2 * open);

	/** The hinge of the western (0) or eastern (1) leaf, and where it points from there. **/
	public function leaf(i:Int):{x:Float, y:Float, angle:Float}
		return i == 0 ? {x: x - LEAF, y: HUNG, angle: swing()} : {x: x + LEAF, y: HUNG, angle: Math.PI - swing()};

	function hang():Void for (i => b in leaves) {
		var l = leaf(i);
		b.angle = l.angle;
		b.x = l.x + Math.cos(l.angle) * LEAF / 2;
		b.y = l.y + Math.sin(l.angle) * LEAF / 2;
	}

	/** Moves them for someone at (px, py) with their feet at `z`. **/
	public function update(dt:Float, px:Float, py:Float, z:Float):Void {
		var away = z > 2 ? 1e9 : Math.sqrt((px - x) * (px - x) + (py - .5) * (py - .5));
		if (away < NEAR) wanted = true else if (away > FAR) wanted = false;
		var to = wanted ? 1. : 0.;
		if (open == to) return;
		open = to > open ? Math.min(1, open + dt / TAKES) : Math.max(0, open - dt / TAKES);
		hang();
	}

	/** Shut or wide open at once. **/
	public function set(wide:Bool):Void {
		wanted = wide;
		open = wide ? 1 : 0;
		hang();
	}
}
