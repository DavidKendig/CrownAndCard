// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import world.GridMap.Prop;
import world.GridMap.Sector;
import world.MapData.DecalDef;
import world.MapData.LightDef;
import world.MapData.SecretRoomDef;

/** What a type of secret room puts in it. Everything is in world meters. **/
typedef SecretFurnishing = {
	var props:Array<Prop>;
	var lights:Array<LightDef>;
	var pictures:Array<DecalDef>;
}

/**
	The space a type has to fill: the room's outline, its floor and its ceiling, and the ways in, which it has to keep clear:
	the middle of its glass wall, and a point just inside each hatch.
**/
typedef SecretSpace = {x0:Int, y0:Int, x1:Int, y1:Int, floor:Float, top:Float, glass:{x:Float, y:Float}, hatches:Array<{x:Float, y:Float}>}

/** One kind of secret room. **/
typedef SecretRoomType = {
	/** What maps call it. **/
	var id:String;

	var label:String;
	var floorTex:String;
	var ceilTex:String;
	var wallTex:String;
	var upperTex:String;

	/** 0 brightest .. 31 black. **/
	var shade:Float;

	var furnish:SecretSpace->SecretFurnishing;
}

/** A secret room of a map, and what's in it now. **/
class SecretRoom {
	public final def:SecretRoomDef;
	public final space:SecretSpace;

	/** The room itself, and while its wall is glass the opening through that wall. **/
	public final sectors:Array<Sector>;

	public var type(default, null):SecretRoomType;
	public var props(default, null):Array<Prop> = [];
	public var lights(default, null):Array<LightDef> = [];
	public var pictures(default, null):Array<DecalDef> = [];

	final map:GridMap;

	public function new(map:GridMap, def:SecretRoomDef, room:Sector, ?opening:Sector) {
		this.map = map;
		this.def = def;
		sectors = opening == null ? [room] : [room, opening];
		var x0 = map.width, y0 = map.height, x1 = 0, y1 = 0;
		for (cy in 0...map.height) for (cx in 0...map.width) if (map.stackAt(cx, cy).indexOf(room) >= 0) {
			x0 = Std.int(Math.min(x0, cx));
			y0 = Std.int(Math.min(y0, cy));
			x1 = Std.int(Math.max(x1, cx + 1));
			y1 = Std.int(Math.max(y1, cy + 1));
		}
		space = {x0: x0, y0: y0, x1: x1, y1: y1, floor: room.floorZ, top: room.ceilZ, glass: {x: (def.wall.x0 + def.wall.x1) / 2, y: (def.wall.y0 + def.wall.y1) / 2}, hatches: []};
		fill(SecretRooms.get(def.type));
	}

	/**
		Takes out what's in the room and puts another type in. Its size, its hatch and its wall stay as they are.
		This is the room itself, not the picture of it: in a running game use `Main.swapSecretRoom`, which does both.
	**/
	public function fill(next:SecretRoomType):Void {
		type = next;
		for (s in sectors) {
			s.floorTex = next.floorTex;
			s.ceilTex = next.ceilTex;
			s.wallTex = next.wallTex;
			s.upperTex = next.upperTex;
			s.shade = next.shade;
		}
		var things = next.furnish(space);
		map.swapProps(props, things.props);
		props = things.props;
		lights = things.lights;
		pictures = things.pictures;
	}

	/** Whether someone is in the room or within `reach` meters of its outline, on its floor. **/
	public function near(x:Float, y:Float, z:Float, reach:Float):Bool
		return x > space.x0 - reach && x < space.x1 + reach && y > space.y0 - reach && y < space.y1 + reach && Math.abs(z - space.floor) < 1.5;
}

/**
	Secret rooms (§4.5). A map marks some of its rooms as secret and names a type
	for each (`MapData.SecretRoomDef`). A type is a full set of surfaces,
	furniture, lights and pictures, made to fit whatever size the room is, so any
	type can go into any secret room, and be swapped for another while the game
	runs (`Main.swapSecretRoom`).

	To add a type, add it to `TYPES`. Keep about 2 m clear in front of the
	room's hatches and its glass wall: `SecretSpace` says where they are, and
	`awayFromDoors` picks the best of several places. Props can be any box or shape that
	`WorldBuilder` draws; painted kinds (the kitchen's, the library's) aren't
	drawn here, so hang their pictures on plain boxes instead.
**/
class SecretRooms {
	/** `MapFile.secretWalls`: glass anyone can see and walk through, to try the rooms out. **/
	public static inline var CLEAR = "clear";

	/** `MapFile.secretWalls`: a wall like any other. The rooms can't be seen, and aren't on the floor plan. **/
	public static inline var SOLID = "solid";

	public static inline var BLANK = "blank";

	public static final TYPES:Array<SecretRoomType> = [
		{
			id: BLANK, label: "Blank", floorTex: "parquet", ceilTex: "plankCeiling", wallTex: "planks", upperTex: "planksUpper", shade: 11,
			furnish: r -> {props: [], lights: lit(r), pictures: []}
		},
		{
			id: "study", label: "Hidden study", floorTex: "parquet", ceilTex: "coffer", wallTex: "books", upperTex: "booksUpper", shade: 11, furnish: study
		},
	];

	/** A type by its id, or the blank one when there's no such type. **/
	public static function get(id:String):SecretRoomType {
		for (t in TYPES) if (t.id == id) return t;
		return TYPES[0];
	}

	public static function exists(id:String):Bool return Lambda.exists(TYPES, t -> t.id == id);

	/** The type after this one, round and round. **/
	public static function after(type:SecretRoomType):SecretRoomType return TYPES[(TYPES.indexOf(type) + 1) % TYPES.length];

	/** Lights evenly over a room, about one for every 5 m. **/
	static function lit(r:SecretSpace):Array<LightDef> {
		var nx = Std.int(Math.max(1, Math.round((r.x1 - r.x0) / 5))), ny = Std.int(Math.max(1, Math.round((r.y1 - r.y0) / 5)));
		return [for (i in 0...nx) for (j in 0...ny) {
			x: r.x0 + (r.x1 - r.x0) * (i + .5) / nx, y: r.y0 + (r.y1 - r.y0) * (j + .5) / ny, z: r.floor + Math.min(3, r.top - r.floor - .3), radius: 7., power: 8.
		}];
	}

	/** The place farthest from every way into the room, or the first of those as far. **/
	static function awayFromDoors(r:SecretSpace, places:Array<{x:Float, y:Float}>):{x:Float, y:Float} {
		var best = places[0], most = -1.;
		for (p in places) {
			var near = 1e9;
			for (way in [r.glass].concat(r.hatches)) near = Math.min(near, Math.sqrt((p.x - way.x) * (p.x - way.x) + (p.y - way.y) * (p.y - way.y)));
			if (near > most + .001) {
				most = near;
				best = p;
			}
		}
		return best;
	}

	/** A desk on a rug in the middle, and a globe and a reading bench away from the ways in. **/
	static function study(r:SecretSpace):SecretFurnishing {
		var x = (r.x0 + r.x1) / 2, y = (r.y0 + r.y1) / 2, props:Array<Prop> = [];
		function box(x0:Float, y0:Float, x1:Float, y1:Float, low:Float, high:Float, tex:String, solid = true, ?kind:String) {
			var p:Prop = {x0: x0, y0: y0, x1: x1, y1: y1, baseZ: r.floor + low, height: r.floor + high, topTex: tex, sideTex: tex, solid: solid};
			if (kind != null) p.kind = kind;
			props.push(p);
			return p;
		}
		box(x - 1, y - .48, x + 1, y + .48, 0, .74, "tableWood");
		box(x - 1.06, y - .54, x + 1.06, y + .54, .74, .8, "tableWood", false);
		box(x - .45, y - .3, x + .45, y + .3, .8, .806, "leather", false);
		box(x + .74, y + .16, x + .9, y + .32, .8, .84, "brass", false);
		box(x + .8, y + .22, x + .84, y + .26, .84, 1.12, "brass", false);
		box(x + .7, y + .12, x + .94, y + .36, 1.12, 1.32, "lampGlass", false);
		var corner = awayFromDoors(r, [for (cx in [r.x0 + 1.5, r.x1 - 1.5]) for (cy in [r.y0 + 1.5, r.y1 - 1.5]) {x: cx, y: cy}]);
		var globe = box(corner.x - .6, corner.y - .6, corner.x + .6, corner.y + .6, 0, 1.3, "banisterWood", true, "globe");
		globe.collisionRadius = .6;
		var seat = awayFromDoors(r, [{x: r.x0 + .35, y: y}, {x: r.x1 - .35, y: y}, {x: x, y: r.y0 + .35}, {x: x, y: r.y1 - .35}]);
		var w = seat.x == x ? 1. : .25, h = seat.x == x ? .25 : 1.;
		box(seat.x - w, seat.y - h, seat.x + w, seat.y + h, .1, .46, "leather");
		box(seat.x - w, seat.y - h, seat.x + w, seat.y + h, 0, .1, "tableWood", false);
		var lights = lit(r);
		lights.push({x: x + .82, y: y + .24, z: r.floor + 1.5, radius: 4, power: 6});
		return {
			props: props, lights: lights,
			pictures: [{art: "rug", x: x, y: y, z: r.floor + .014, w: 3.8, h: 3.8, facing: 90, flat: true}]
		};
	}
}
