// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import world.GridMap.Prop;
import world.GridMap.Sector;

/** One room type: every cell painted with its key belongs to it (§13.6). **/
typedef SectorDef = {
	/** A single character, anything but `#` (solid wall). **/
	var key:String;

	var name:String;
	var floorZ:Float;
	var ceilZ:Float;
	var floorTex:String;
	var ceilTex:String;
	var wallTex:String;
	var upperTex:String;

	/** 0 brightest .. 31 black. **/
	var shade:Float;

	/** Shade levels added per meter of distance (0.55 when unset): lower for big rooms. **/
	@:optional var visibility:Float;

	/** Glazed (`glass`) and open-air (`open`) rooms: the texture of walls shared with the rest of the house. **/
	@:optional var innerTex:String;

	/** The front of a gallery or floor slab seen from this room; `upperTex` when unset. **/
	@:optional var edgeTex:String;
}

/** Another floor of the house: a plan the same size as `rows`, using the same room keys. **/
typedef StoreyDef = {
	var name:String;

	/** `#` means no room on this storey: whatever is above or below shows instead. **/
	var rows:Array<String>;

	/** How high the floor is, only while it has no rooms to say so. The game doesn't need it. Haxen does, to list the floors in order. **/
	@:optional var z:Float;
}

/** A room that hides behind a wall, and what's in it (world.SecretRooms). **/
typedef SecretRoomDef = {
	/** What it's called, in place of its room's own name. **/
	var name:String;

	/** The key of the room. Its size and heights come from there; the type brings its surfaces. **/
	var key:String;

	/** What's in it: one of `SecretRooms.TYPES`. **/
	var type:String;

	/** The stretch of wall between it and the rest of the house, in whole cells, solid in the plan. While `secretWalls` is "clear" there's an opening here with glass in it. **/
	var wall:{x0:Int, y0:Int, x1:Int, y1:Int};
}

/** A flat picture on a wall or the floor (art.DecalArt lists the art). **/
typedef DecalDef = {
	var art:String;

	/** The middle of its bottom edge on a wall, or its center on the floor. A negative width mirrors the picture. **/
	var x:Float;

	var y:Float;
	var z:Float;
	var w:Float;
	var h:Float;

	/** The way a wall picture faces, or the way a floor picture's top points. **/
	var facing:Float;

	@:optional var flat:Bool;
}

/** A built set piece placed by its anchor point (see Fixtures for the catalog). **/
typedef FixtureDef = {
	var type:String;
	var x:Float;
	var y:Float;

	/** `gameTable`: which game (GameTables). **/
	@:optional var game:String;

	/** In quarter turns, 270 (south) when unset. `gameTable`: the way the guests' side faces. `window`: the way into the room. **/
	@:optional var facing:Float;

	/** The height of the floor it stands on, for fixtures on other storeys (0 when unset). **/
	@:optional var z:Float;
}

typedef GuestDef = {
	var name:String;
	var x:Float;
	var y:Float;

	/** Degrees, 0 = east, counter-clockwise (90 = north). **/
	var facing:Float;

	/** A character sheet from art.SpriteArt. **/
	var art:String;

	/** Unnamed role in the built-in manor. The authored art supplies the pose. **/
	@:optional var randomGuest:Bool;

	/** Turns to face the player. Without this or `spins`, holds `facing`. **/
	@:optional var turns:Bool;

	/** Turns slowly in place. **/
	@:optional var spins:Bool;

	@:optional var walkTo:{x:Float, y:Float};

	/** Places the guest goes to, one after another, over and over (world.GuestRounds). Only for the art in `ROUNDS`. **/
	@:optional var stops:Array<StopDef>;

	/** Floor height, for guests on other storeys or pedestals. **/
	@:optional var z:Float;
}

/** One of the places a guest stands or sits at on their rounds. **/
typedef StopDef = {
	var x:Float;
	var y:Float;

	/** Degrees, as for a guest. A chair faces this way too. **/
	var facing:Float;

	/** How long they stay. 0 only passes by. **/
	var seconds:Float;

	/** There's a chair here, and they sit down on it. **/
	@:optional var sits:Bool;
}

typedef LightDef = {
	var x:Float;
	var y:Float;
	var z:Float;
	var radius:Float;
	var power:Float;
}

/** A candle chandelier sprite (its width in meters; height is three quarters of it). **/
typedef ChandelierDef = {
	var x:Float;
	var y:Float;
	var z:Float;
	var width:Float;
}

typedef MapFile = {
	var format:String;
	var version:Int;
	var name:String;

	/** Floor plan, one character per 1 m cell; the first row is the north edge. `#` is solid. **/
	var rows:Array<String>;

	var sectors:Array<SectorDef>;
	var props:Array<Prop>;
	var fixtures:Array<FixtureDef>;

	/** Where the player comes in. `z`: the height of the floor there, for a start on another storey (0 when unset). **/
	var start:{x:Float, y:Float, facing:Float, ?z:Float};

	var guests:Array<GuestDef>;
	var lights:Array<LightDef>;
	var chandeliers:Array<ChandelierDef>;
	@:optional var storeys:Array<StoreyDef>;
	@:optional var decals:Array<DecalDef>;
	@:optional var secretRooms:Array<SecretRoomDef>;

	/** "clear": the secret rooms' walls are glass that people walk through, for trying them out. "solid" (also when unset): nobody can tell they're there. **/
	@:optional var secretWalls:String;
}

/** A prop's shape, as Haxen offers it. **/
typedef KindDef = {
	/** The name maps use; empty for a box, which needs none. **/
	var kind:String;

	var label:String;
	var note:String;

	/** What the top and side textures cover on this shape, where that isn't its top and its sides. **/
	@:optional var top:String;

	@:optional var side:String;
}

typedef Problem = {
	var error:Bool;
	var message:String;
	@:optional var x:Float;
	@:optional var y:Float;

	/** Which of `storeys` the place is on, counting from 1, when it isn't on the first plan (`rows`). **/
	@:optional var storey:Int;
}

/**
	The map file format shared by the game and the Haxen editor (§13.6):
	versioned JSON. The manor itself ships as res/maps/manor.json; custom maps
	use the same format.
**/
class MapData {
	public static inline var FORMAT = "crown-and-card-map";

	/**
		Two releases wrote different files called version 2: 0.26.012's has storeys,
		decals, turned game tables and guest heights, and 0.26.005's keeps its other
		floors in `floors`. Version 3 is the first of those with the heights of
		fixtures and the start. All of them still load (see `fromFloors`).
	**/
	public static inline var VERSION = 3;

	/** The maps that ship with the game. Custom maps can't use their names. **/
	public static final BUILT_IN = ["manor"];

	/** The wall "texture" of open-air rooms: nothing is drawn. **/
	public static inline var OPEN = "open";

	public static inline var MAX_SIZE = 128;

	/** Cells with no room of this storey. **/
	public static inline var WALL = "#";

	/** The usual height from one storey's floor to the next. **/
	public static inline var STOREY = 3.6;

	/** Wall and surface textures the renderer provides. **/
	public static final TEXTURES = [
		"partyFloor", "partyWall", "partyCeiling",
		"marble", "parquet", "carpet", "coffer", "dome", "damask", "damaskUpper", "deco", "decoUpper", "green", "greenUpper", "felt",
		"tableWood", "stone", "ivory", "pillarMarble", "stairMarble", "brass", "brassBar", "velvet", "flame", "glass", "banisterWood", "ropeBraid", "grateMetal", "planterCeramic", "soil",
		"creamWall", "creamUpper", "creamFloor", "creamCoffer", "creamStone", "greenMarble", "books", "tileWall", "tileFloor", "planks", "planksUpper", "brick", "facade", "plaster",
		"casinoCarpet", "lawn", "gravel", "slate", "hedge", "iron", "sand", "enamel", "copper", "leather", "open",
		"navyMarble", "booksUpper", "booksHigh", "tileUpper", "plankCeiling", "tinCeiling", "kitchenTile", "bathroomTile", "basementWall", "basementFloor", "basementCeiling",
		"sandbags", "tableApron", "fascia", "flutedWood", "linen", "crapsRubber", "lampGlass",
		"bedroomCarpet", "basementMetal", "basementStair", "clubPurple", "clubTeal"
	];

	/** Names from older maps for surfaces that share another's picture (art.WorldTextures.SAME). They still load; new maps don't need them. **/
	public static final OLD_TEXTURES = [
		"stone", "creamWall", "creamUpper", "creamFloor", "creamCoffer", "creamStone", "greenMarble", "tileFloor", "plaster"
	];

	/**
		Every shape and painted front the game draws on props (world.WorldBuilder, world.FixtureArt, world.BathroomArt).
		Any other `kind` is only a label: "stair" and "bookcase" draw as boxes.
	**/
	public static final KINDS:Array<KindDef> = [
		{kind: "", label: "Box", note: "A plain box."},
		{kind: "column", label: "Column", top: "Base, capital", side: "Shaft",
			note: "The top texture is its base and capital, and the side texture its shaft. Under 1 m tall it's a stool."},
		{kind: "balustrade", label: "Balustrade", top: "Rail", side: "Balusters", note: "Posts and turned balusters under a rail, along its longer side."},
		{kind: "ironRail", label: "Iron railing", top: "Handrail", side: "Bars", note: "Thin bars under a handrail, along its longer side."},
		{kind: "roundTable", label: "Round table", top: "Table top", side: "Foot", note: "As wide as the box is from west to east."},
		{kind: "globe", label: "Globe", note: "A library globe on a wooden stand, always 0.96 m across. It has its own textures."},
		{kind: "candelabra", label: "Candelabra", top: "Metal", side: "Candles", note: "Three lit candles on a stand, along its longer side."},
		{kind: "candle", label: "Candle", note: "An unlit candle in the side texture. A box in maps with 8 lights or fewer."},
		{kind: "flame", label: "Candle flame", note: "It has its own texture. A box in maps with 8 lights or fewer."},
		{kind: "dish", label: "Dish", note: "A shallow dish on a foot, in the side texture. A box in maps with 8 lights or fewer."},
		{kind: "pot", label: "Cooking pot", note: "A lidded pot in the side texture, with brass handles."},
		{kind: "ball", label: "Ball", note: "In the side texture."},
		{kind: "skittle", label: "Skittle", note: "In the side texture."},
		{kind: "galleryDeck", label: "Steel grating", note: "Open bars you can see through, at the top height. It has its own texture."},
		{kind: "kitchenRange", label: "Kitchen range", note: "A box with a range painted on its east side."},
		{kind: "kitchenCounter", label: "Kitchen counter", note: "A box with food laid out on its top."},
		{kind: "kitchenSink", label: "Kitchen sink", note: "A box with a sink in its top, used from the north."},
		{kind: "kitchenShelves", label: "Kitchen shelves", note: "A box with stocked shelves painted on its south side."},
		{kind: "kitchenFreezer", label: "Kitchen freezer", note: "A box with freezer doors painted on its east side."},
		{kind: "salonTable", label: "Cocktail table", note: "A round table with a brass foot, as wide as the box. It has its own textures. Hide the box so only the table shows."},
		{kind: "libraryShelf", label: "Bookcase", note: "A box with books painted on its south side."},
		{kind: "libraryShelfDouble", label: "Double bookcase", note: "A box with books painted on its north and south sides."},
		{kind: "securityMonitors", label: "Security monitors", note: "A box with lit screens painted on its south side."},
		{kind: "securityVhs", label: "Tape recorders", note: "A box with video recorders painted on its south side."},
		{kind: "basementBoiler", label: "Boiler", note: "A box with a boiler painted on its south side."},
		{kind: "bathroomSink", label: "Bathroom sink", note: "A picture as tall as the box, facing south. Hide the box so only the picture shows."},
		{kind: "bathroomToilet", label: "Toilet", note: "A picture as tall as the box, facing south. Hide the box so only the picture shows."},
		{kind: "bathroomRoll", label: "Paper roll stand", note: "A picture as tall as the box, facing south. Hide the box so only the picture shows."},
	];

	/** Character sheets a guest can use (art.SpriteArt.CHARACTERS). **/
	public static final ARTS = [
		"security_black", "security_white", "party_chair", "chef", "bartender", "salon-singer",
		"masked_guest", "female_guest", "male_staff", "female_staff", "male_guest_seated", "female_guest_seated", "male_guest_walk",
		"female_guest_walk", "hooded_keeper", "player", "legionnaire", "legionnaire_seated", "legionnaire_walk", "legionnaire_talk", "statue_lady",
		"statue_gentleman", "statue_keeper"
	].concat(Masquerade.SHEETS).concat(Staff.SHEETS);

	/** Art with standing, walking and seated sheets (art.SpriteArt.sheetFor). **/
	public static final ROUNDS = ["legionnaire"].concat(Masquerade.GUESTS).concat(Staff.ALL);

	/** The file under res/manor, without ".png", for a picture's name. **/
	public static function pictureFile(art:String):String {
		// The new manor's first draft had one picture behind the bar.
		if (art == "backbar") return "backbar-1";
		return StringTools.startsWith(art, "sign:") ? "sign-" + art.substr(5).toLowerCase().split(" ").join("-") : art;
	}

	/** Makes the round footprint of a prop as wide as it's drawn, after its size or shape changed. Only round shapes keep one. **/
	public static function refit(p:Prop):Void {
		if (p.collisionRadius == null) return;
		switch p.kind {
			case "column", "roundTable", "salonTable": p.collisionRadius = Math.round((p.x1 - p.x0) * 500) / 1000;
			case "globe": p.collisionRadius = .48;
			default: Reflect.deleteField(p, "collisionRadius");
		}
	}

	/** Legal map names: also the file name, so letters, digits, spaces, dashes and underscores. **/
	public static function validName(name:String):Bool {
		return name != null && name.length >= 1 && name.length <= 40 && ~/^[A-Za-z0-9 _-]+$/.match(name) && StringTools.trim(name) == name
			&& !~/^(con|prn|aux|nul|com[1-9]|lpt[1-9])$/i.match(name);
	}

	/** Parses a map file, filling defaults for optional lists. Throws with a readable message on bad input. **/
	public static function parse(text:String):MapFile {
		var raw:Dynamic;
		try raw = haxe.Json.parse(text) catch (e:Dynamic) throw 'Not valid JSON: $e';
		if (raw == null || Reflect.field(raw, "format") != FORMAT) throw 'Not a Crown & Card map file';
		var version:Dynamic = Reflect.field(raw, "version");
		if (!Std.isOfType(version, Int) || version > VERSION) throw 'Map format version $version is newer than this game understands';
		var map:MapFile = {
			format: FORMAT,
			version: VERSION,
			name: str(raw, "name", "Untitled"),
			rows: rowsOf(raw),
			sectors: [for (s in list(raw, "sectors")) sector(s)],
			props: [for (p in list(raw, "props")) prop(p)],
			fixtures: [for (f in list(raw, "fixtures")) fixture(f)],
			start: {
				x: num(Reflect.field(raw, "start"), "x", 1.5),
				y: num(Reflect.field(raw, "start"), "y", 1.5),
				facing: num(Reflect.field(raw, "start"), "facing", 90)
			},
			guests: [for (g in list(raw, "guests")) guest(g)],
			lights: [for (l in list(raw, "lights")) {
				x: num(l, "x", 0),
				y: num(l, "y", 0),
				z: num(l, "z", 3),
				radius: num(l, "radius", 6),
				power: num(l, "power", 8)
			}],
			chandeliers: [for (c in list(raw, "chandeliers")) {x: num(c, "x", 0), y: num(c, "y", 0), z: num(c, "z", 3), width: num(c, "width", 1.5)}],
		};
		var startZ = num(Reflect.field(raw, "start"), "z", 0);
		if (startZ != 0) map.start.z = startZ;
		// Optional lists stay out of maps that don't use them.
		if (Reflect.hasField(raw, "storeys")) map.storeys = [for (s in list(raw, "storeys")) {
			var storey:StoreyDef = {name: str(s, "name", "Storey"), rows: rowsOf(s)};
			if (Reflect.hasField(s, "z")) storey.z = num(s, "z", 0);
			storey;
		}];
		if (Reflect.hasField(raw, "decals")) map.decals = [for (d in list(raw, "decals")) decal(d)];
		if (Reflect.hasField(raw, "secretRooms")) map.secretRooms = [for (s in list(raw, "secretRooms")) secretRoom(s)];
		if (Reflect.hasField(raw, "secretWalls")) map.secretWalls = str(raw, "secretWalls", SecretRooms.SOLID);
		var floors = list(raw, "floors");
		if (floors.length > 0) fromFloors(raw, floors, map);
		// Its one-floor maps can have cells open to a floor below that isn't there, which are walls. In other maps "." can be a room.
		else if (map.storeys == null && (version : Int) < VERSION && !Lambda.exists(map.sectors, s -> s.key == OPEN_BELOW))
			map.rows = [for (r in map.rows) r.split(OPEN_BELOW).join(WALL)];
		return map;
	}

	/** Release 0.26.005's mark for cells that are open to the floor below. A storey says so with `#`. **/
	static inline var OPEN_BELOW = ".";

	/**
		Turns the floors of a map from release 0.26.005 into storeys. There each
		floor had an elevation, and everything with that floor's number was measured
		from it: rooms, props, lights, guests, fixtures and the start. A room could
		be painted on any number of floors. Here everything is in world heights, so
		such a room becomes one room for each height it's at.
	**/
	static function fromFloors(raw:Dynamic, floors:Array<Dynamic>, map:MapFile):Void {
		var levels = new Map<Int, {elevation:Float, rows:Array<String>}>();
		var plans = [{elevation: 0., rows: map.rows}], names = [];
		for (f in floors) {
			var plan = {elevation: num(f, "elevation", 0), rows: rowsOf(f)}, level = Std.int(num(f, "level", 0));
			plans.push(plan);
			names.push(str(f, "name", "Floor"));
			if (!levels.exists(level)) levels.set(level, plan);
		}
		levels.set(0, plans[0]);
		// What says it's on a floor the map doesn't have was drawn on the ground floor.
		function floorOf(o:Dynamic) {
			var plan = levels.get(Std.int(num(o, "floor", 0)));
			return plan == null ? plans[0] : plan;
		}
		var rooms = [for (s in map.sectors) s.key => s];
		// The floor under someone's feet: their room's, or the storey's own when they stand in a wall.
		function feet(o:Dynamic, x:Float, y:Float):Float {
			var plan = floorOf(o), row = plan.rows[plan.rows.length - 1 - Math.floor(y)];
			var room = row == null ? null : rooms.get(row.charAt(Math.floor(x)));
			return clean(plan.elevation + (room == null ? 0 : room.floorZ));
		}
		for (i => o in list(raw, "props")) {
			var up = floorOf(o).elevation, p = map.props[i];
			if (up == 0) continue;
			p.baseZ = clean((p.baseZ == null ? 0 : p.baseZ) + up);
			p.height = clean(p.height + up);
			map.props[i] = prop(p); // its fields in the usual order
		}
		for (i => o in list(raw, "lights")) map.lights[i].z = clean(map.lights[i].z + floorOf(o).elevation);
		for (i => o in list(raw, "chandeliers")) map.chandeliers[i].z = clean(map.chandeliers[i].z + floorOf(o).elevation);
		for (i => o in list(raw, "fixtures")) if (floorOf(o).elevation != 0) map.fixtures[i].z = floorOf(o).elevation;
		for (i => o in list(raw, "guests")) if (floorOf(o) != plans[0]) map.guests[i].z = feet(o, map.guests[i].x, map.guests[i].y);
		var start:Dynamic = Reflect.field(raw, "start");
		if (floorOf(start) != plans[0]) map.start.z = feet(start, map.start.x, map.start.y);

		// A room keeps its key on the first floor it's painted on, the ground floor before the others.
		var raised = new Map<String, Array<{up:Float, key:String}>>(), taken = [for (s in map.sectors) s.key => true], tried = 0;
		for (p in plans) for (r in p.rows) for (i in 0...r.length) taken.set(r.charAt(i), true);
		var drawn = [for (key => s in rooms) key => {floorZ: s.floorZ, ceilZ: s.ceilZ}];
		function keyAt(key:String, up:Float):String {
			var known = raised.get(key);
			if (known == null) raised.set(key, known = []);
			for (k in known) if (k.up == up) return k.key;
			var room = rooms.get(key);
			if (known.length > 0) {
				room = Reflect.copy(room);
				while (taken.exists(anyKey(tried))) tried++;
				room.key = anyKey(tried++);
				map.sectors.push(room);
			}
			known.push({up: up, key: room.key});
			room.floorZ = clean(drawn.get(key).floorZ + up);
			room.ceilZ = clean(drawn.get(key).ceilZ + up);
			return room.key;
		}
		for (p in plans) p.rows = [for (r in p.rows) {
			var line = new StringBuf();
			for (i in 0...r.length) {
				var key = r.charAt(i);
				line.add(key == WALL || key == OPEN_BELOW ? WALL : rooms.exists(key) ? keyAt(key, p.elevation) : key);
			}
			line.toString();
		}];
		map.rows = plans[0].rows;
		if (map.storeys == null) map.storeys = [];
		for (i => name in names) {
			var p = plans[i + 1], storey:StoreyDef = {name: name, rows: p.rows};
			// Its rooms say how high it is. Without any, only this does.
			if (!Lambda.exists(p.rows, r -> r.split(WALL).join("") != "")) storey.z = p.elevation;
			map.storeys.push(storey);
		}
	}

	/** Sums of heights without the last digits' noise. (Not `Math.round`: its whole numbers end at 2147 m in the game.) **/
	static inline function clean(z:Float):Float return Math.fround(z * 1e6) / 1e6;

	/** A key no room has yet: a letter or digit if there's one left. **/
	public static function freeKey(taken:Array<String>):String {
		var i = 0;
		while (taken.indexOf(anyKey(i)) >= 0) i++;
		return anyKey(i);
	}

	/** Every key there is, one after another. Past the letters and digits come accented letters, then Chinese characters: each is one character on every platform. **/
	static function anyKey(i:Int):String {
		if (i < KEY_CHARS.length) return KEY_CHARS.charAt(i);
		i += 0xC0 - KEY_CHARS.length;
		return String.fromCharCode(i <= 0x24F ? i : i - 0x250 + 0x4E00);
	}

	static final KEY_CHARS = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789";

	public static function stringify(map:MapFile):String {
		return haxe.Json.stringify(map, null, "\t");
	}

	/** A fresh map: one 10 × 8 m room inside a wall border, with a start point and a light. **/
	public static function blank(name:String, width = 16, height = 12):MapFile {
		var rows = [];
		for (y in 0...height) {
			var line = "";
			for (x in 0...width) line += (x == 0 || y == 0 || x == width - 1 || y == height - 1) ? "#" : "a";
			rows.push(line);
		}
		return {
			format: FORMAT,
			version: VERSION,
			name: name,
			rows: rows,
			sectors: [{key: "a", name: "Parlour", floorZ: 0, ceilZ: 3.5, floorTex: "parquet", ceilTex: "coffer", wallTex: "damask", upperTex: "damaskUpper", shade: 7}],
			props: [],
			fixtures: [],
			start: {x: width / 2, y: 2, facing: 90},
			guests: [],
			lights: [{x: width / 2, y: height / 2, z: 3, radius: 8, power: 9}],
			chandeliers: [],
		};
	}

	/**
		Everything that would stop the map loading (errors) or leave it lacking
		(warnings). `pictures` is the list of picture files the game has, for
		whoever knows it: with it, names that aren't there get a warning.
	**/
	public static function check(map:MapFile, ?pictures:Array<String>):Array<Problem> {
		var out:Array<Problem> = [];
		function add(bad:Bool, m:String, x:Null<Float>, y:Null<Float>, storey:Int) {
			var p:Problem = {error: bad, message: m, x: x, y: y};
			if (storey > 0) p.storey = storey;
			out.push(p);
		}
		function error(m:String, ?x:Float, ?y:Float, storey = 0) add(true, m, x, y, storey);
		function warn(m:String, ?x:Float, ?y:Float, storey = 0) add(false, m, x, y, storey);
		if (!validName(map.name)) error('The map name must be 1-40 letters, digits, spaces, dashes or underscores.');
		else if (BUILT_IN.indexOf(map.name.toLowerCase()) >= 0) error('"${map.name}" is reserved for a built-in map; choose another name.');
		if (map.rows.length == 0 || map.rows[0].length == 0) {
			error("The map has no cells.");
			return out;
		}
		var w = map.rows[0].length, h = map.rows.length;
		if (w > MAX_SIZE || h > MAX_SIZE) error('The map is ${w} × ${h}; the most is $MAX_SIZE × $MAX_SIZE.');
		var keys = new Map<String, Bool>();
		for (s in map.sectors) {
			if (s.key.length != 1 || s.key == "#") error('Room "${s.name}" needs a single-character key other than #.');
			else if (keys.exists(s.key)) error('Two rooms use the key "${s.key}".');
			keys.set(s.key, true);
			if (s.ceilZ <= s.floorZ + 1.8) error('Room "${s.name}": the ceiling must be at least 1.8 m above the floor.');
			for (t in [s.floorTex, s.ceilTex, s.wallTex, s.upperTex, s.innerTex, s.edgeTex])
				if (t != null && TEXTURES.indexOf(t) < 0) error('Room "${s.name}" uses an unknown texture "$t".');
			// There's no picture called "open": the game stops if anything but an open room's walls asks for it.
			var misplaced = [for (u in [{t: s.floorTex, on: "floor"}, {t: s.ceilTex, on: "ceiling"}, {t: s.edgeTex, on: "edge"}, {t: s.innerTex, on: "inner walls"}])
				if (u.t == OPEN) u.on];
			if (s.upperTex == OPEN && s.wallTex != OPEN) misplaced.push("upper walls");
			for (on in misplaced) error('Room "${s.name}" uses "$OPEN" for its $on. It only works for the walls of an open-air room.');
		}
		var unknown = new Map<String, Bool>();
		for (row in 0...h) {
			if (map.rows[row].length != w) error('Row ${row + 1} is ${map.rows[row].length} cells wide; the first row is $w.');
			for (i in 0...map.rows[row].length) {
				var c = map.rows[row].charAt(i);
				if (c != "#" && !keys.exists(c) && !unknown.exists(c)) {
					unknown.set(c, true);
					error('Cells use "$c", which isn\'t any room\'s key.', i + .5, h - row - .5);
				}
			}
		}
		for (i => storey in (map.storeys == null ? [] : map.storeys)) {
			var on = i + 1;
			if (storey.rows.length != h) {
				error('Floor "${storey.name}" has ${storey.rows.length} rows; the ground floor has $h.');
				continue;
			}
			for (row in 0...h) {
				if (storey.rows[row].length != w) error('Floor "${storey.name}", row ${row + 1} is ${storey.rows[row].length} cells wide; the map is $w.');
				for (i in 0...storey.rows[row].length) {
					var c = storey.rows[row].charAt(i);
					if (c != "#" && !keys.exists(c) && !unknown.exists(c)) {
						unknown.set(c, true);
						error('Floor "${storey.name}" uses "$c", which isn\'t any room\'s key.', i + .5, h - row - .5, on);
					}
				}
			}
		}
		checkSecretRooms(map, error, warn);
		if (out.length > 0 && hasErrors(out)) return out;
		// Build the level to check positions against the real collision.
		var level = new Level(map);
		function on(x:Float, y:Float, z:Null<Float>) return storeyOf(map, x, y, z == null ? 0 : z);
		var s = map.start;
		// What stands on another storey isn't in the way. Neither is a step or a raised room beside a start on the first one: only
		// the height of the feet makes those solid, and the player can walk away from them.
		function crowded() return level.map.blocked(s.x, s.y, 0.25, level.startFeetZ());
		if (level.startRoom() == null) error("The player starts inside a wall or outside the map.", s.x, s.y, on(s.x, s.y, s.z));
		// Someone who's all the way inside something, such as stairs under a low ceiling, could walk on through every wall.
		else if (s.z != null && s.z != 0 ? crowded() : level.map.blocked(s.x, s.y, 0.25) && (map.storeys == null || crowded())
			|| level.map.penetration(s.x, s.y, 0.25, level.startFeetZ()) >= 0.25)
			error("The player starts inside a prop or fixture.", s.x, s.y, on(s.x, s.y, s.z));
		for (f in map.fixtures) {
			var kind = Fixtures.get(f.type), storey = on(f.x, f.y, f.z);
			if (kind == null) error('Unknown fixture "${f.type}".', f.x, f.y, storey);
			else if (f.type == "window") {
				if (level.crowded.indexOf(f) >= 0) warn("A window won't show: another window or the front doors are in the way.", f.x, f.y);
				else if (f.z != null && f.z != 0) warn("A window won't show: windows only go into the walls of the ground floor.", f.x, f.y, storey);
				else if (HouseWindows.inWall(level.map, f.x, f.y, HouseWindows.facing(f)) == null)
					warn("A window won't show: it needs an outside wall with open ground behind it, and a room at least 6 m high whose walls aren't glass or open and whose floor isn't more than 1 m below the ground.", f.x, f.y);
			}
			else if (f.type == "frontDrive") {
				var why = FrontDrive.problem(map, f);
				if (why != null) warn('The front drive is left out: $why', f.x, f.y, storey);
			}
			else if (level.roomOf(f) == null) warn('${kind.label} sits in a wall.', f.x, f.y, storey);
			else if (f.type == "dumbwaiter") for (w in shaftProblems(level, f)) warn(w, f.x, f.y, storey);
			if (f.type == "gameTable" && GameTables.get(f.game) == null) error('A game table has no known game ("${f.game}").', f.x, f.y, storey);
		}
		for (g in map.guests) {
			var storey = on(g.x, g.y, g.z);
			if (ARTS.indexOf(g.art) < 0) error('${g.name} uses unknown art "${g.art}".', g.x, g.y, storey);
			if (level.map.roomAt(g.x, g.y, g.z == null ? 0 : g.z) == null) warn('${g.name} stands in a wall.', g.x, g.y, storey);
			else if (g.stops != null) {
				if (ROUNDS.indexOf(g.art) < 0) warn('${g.name} stays put. Choose legionnaire, a standing masquerade guest or a staff variant for rounds.', g.x, g.y, storey);
				else {
					var p = GuestRounds.problem(level.map, g);
					if (p != null) warn(p.text, p.x, p.y, storey);
				}
			}
		}
		for (p in map.props) {
			var storey = on((p.x0 + p.x1) / 2, (p.y0 + p.y1) / 2, p.baseZ);
			if (p.x1 <= p.x0 || p.y1 <= p.y0 || p.height <= (p.baseZ == null ? 0 : p.baseZ))
				error("A prop has no size (its far corner must be beyond its near corner, and its top above its base).", p.x0, p.y0, storey);
			for (t in [p.topTex, p.sideTex]) if (TEXTURES.indexOf(t) < 0) {
				error('A prop uses an unknown texture "$t".', p.x0, p.y0, storey);
				break;
			}
			if (p.topTex == OPEN || p.sideTex == OPEN) error('A prop uses "$OPEN", which only works for the walls of an open-air room.', p.x0, p.y0, storey);
		}
		checkStacking(map, warn);
		var told = [];
		for (cy in 0...h) for (cx in 0...w) for (s in level.map.stackAt(cx, cy))
			if (s.edgeTex == null && s.upperTex == OPEN && told.indexOf(s) < 0 && seesFloorEdge(level.map, s, cx, cy)) {
				told.push(s);
				error('Room "${s.name}" looks onto the edge of an upper floor, so its upper walls need a texture other than "$OPEN".', cx + .5, cy + .5);
			}
		if (pictures != null && map.decals != null) {
			var missing:Array<{art:String, at:DecalDef, count:Int}> = [];
			for (d in map.decals) if (pictures.indexOf(pictureFile(d.art)) < 0) {
				var known = Lambda.find(missing, m -> m.art == d.art);
				if (known == null) missing.push({art: d.art, at: d, count: 1}) else known.count++;
			}
			for (m in missing) warn('The game has no picture called "${m.art}", so it won\'t show' + (m.count > 1 ? ' (${m.count} places).' : "."), m.at.x, m.at.y);
		}
		if (!level.has("frontDesk")) warn("No front desk: nobody can check in (save) on this map.");
		if (map.lights.length == 0) warn("No lights: rooms will be lit only by their shade.");
		var dark = StormLight.leftOut(level.map);
		if (dark.length > 0) warn('Lightning shines in through ${StormLight.MAX_OPENINGS} glass walls, open sides and rows of windows at most. Left out: ${dark.join(", ")}.');
		return out;
	}

	/** What's wrong with a dumbwaiter's shaft (world.Dumbwaiter). **/
	static function shaftProblems(level:Level, f:FixtureDef):Array<String> {
		var car = Lambda.find(level.dumbwaiters, d -> d.x == f.x && d.y == f.y), map = level.map, out = [];
		if (car == null) return ["The dumbwaiter has nowhere to stop: it needs a shaft 2 x 2 m, with rooms right against its south or east side."];
		if (f.x != Math.round(f.x) || f.y != Math.round(f.y)) out.push("The dumbwaiter stands crooked in its shaft: its anchor has to be on whole meters.");
		var x = Math.round(f.x), y = Math.round(f.y), shaft = map.roomAt(f.x, f.y, car.landings[0].floor + .1);
		function say(text:String) if (out.indexOf(text) < 0) out.push(text);
		// The car moves in one room: riders would walk out of it anywhere else.
		var whole = shaft.ceilZ >= car.landings[car.landings.length - 1].floor + Dumbwaiter.TALL - .001;
		for (i in [-1, 0]) for (j in [-2, -1, 0, 1]) for (c in [{x: x + i, y: y + j}, {x: x + j, y: y + i}])
			if ((map.stackAt(c.x, c.y).indexOf(shaft) >= 0) != (j == -1 || j == 0)) whole = false;
		if (!whole) say("The dumbwaiter's shaft has to be one room, 2 x 2 m and as tall as the whole ride, painted on the lowest floor only.");
		for (i in [-1, 0]) for (side in [{x: x + i, y: y - 2, name: "south"}, {x: x + 1, y: y + i, name: "east"}, {x: x + i, y: y + 1, name: "north"}, {x: x - 2, y: y + i, name: "west"}])
			for (s in map.stackAt(side.x, side.y)) if (s != shaft && s.floorZ < shaft.ceilZ && s.ceilZ > shaft.floorZ) {
				if (side.name == "north" || side.name == "west") say('The dumbwaiter\'s shaft is open to ${s.name}: it needs a wall on its ${side.name} side.');
				else if (!Lambda.exists(car.landings, l -> (l.side == South) == (side.name == "south") && l.floor == s.floorZ)) {
					var low = s.ceilZ - s.floorZ < Dumbwaiter.TALL - .001 || shaft.ceilZ - s.floorZ < Dumbwaiter.TALL - .001 || shaft.floorZ > s.floorZ;
					say('The dumbwaiter doesn\'t stop at ${s.name}: ' + (low ? 'its shaft and that room both have to reach ${Dumbwaiter.TALL} m above the floor there.'
						: "the opening has to be 2 m wide, like the shaft."));
				}
			}
		for (l in car.landings) for (far in [.35, .7, 1.05]) for (along in [-.5, 0, .5]) {
			var p = car.before(l, far, along);
			if (map.blocked(p.x, p.y, GridMap.WALKER, l.floor)) say('Something is in the way at ${l.room}: keep 1 m clear in front of the dumbwaiter\'s hatch, as wide as the shaft.');
		}
		for (l in car.landings) if (l.secret && !Lambda.exists(car.landings, o -> !o.secret && Math.abs(o.floor - l.floor) < GridMap.STEP))
			say('The dumbwaiter can\'t open ${l.room}: riders only find a secret hatch on a floor where it stops at an ordinary room too.');
		return out;
	}

	/** Secret rooms need a room, a known type, and a wall that's solid on their storey. Without those the map still loads: the room is left out, blank or shut. **/
	static function checkSecretRooms(map:MapFile, error:(String, ?Float, ?Float, ?Int) -> Void, warn:(String, ?Float, ?Float, ?Int) -> Void):Void {
		if (map.secretWalls != null && map.secretWalls != SecretRooms.CLEAR && map.secretWalls != SecretRooms.SOLID)
			error('The secret rooms\' walls are "${map.secretWalls}". They can be "${SecretRooms.CLEAR}" or "${SecretRooms.SOLID}".');
		if (map.secretRooms == null) return;
		var seen = [];
		for (s in map.secretRooms) {
			var storey = secretStorey(map, s), w = s.wall;
			if (seen.indexOf(s.key) >= 0) error('${s.name}: another secret room already uses the room "${s.key}".');
			seen.push(s.key);
			if (storey < 0) {
				warn('${s.name} is left out: nothing is painted with its room, "${s.key}".');
				continue;
			}
			if (!SecretRooms.exists(s.type)) warn('${s.name} is of an unknown type ("${s.type}"), so it\'s left blank.', w.x0 + .5, w.y0 + .5, storey);
			if (!secretWallStands(map, s)) warn('${s.name} has no glass wall: the cells for it have to be wall on its own floor.', w.x0 + .5, w.y0 + .5, storey);
			else secretWallPlace(map, s, storey, text -> warn(text, w.x0 + .5, w.y0 + .5, storey));
		}
	}

	/** A glass wall opens into its room, and nothing from another floor rises through it. **/
	static function secretWallPlace(map:MapFile, s:SecretRoomDef, storey:Int, warn:String->Void):Void {
		var plans = [map.rows].concat(map.storeys == null ? [] : [for (p in map.storeys) p.rows]), w = s.wall, beside = false;
		var rooms = [for (r in map.sectors) r.key => r], own = rooms.get(s.key), through:Null<SectorDef> = null;
		function keyAt(plan:Array<String>, cx:Int, cy:Int) return cy < 0 || cy >= plan.length ? WALL : plan[plan.length - 1 - cy].charAt(cx);
		for (cy in w.y0...w.y1) for (cx in w.x0...w.x1) {
			for (d in [[1, 0], [-1, 0], [0, 1], [0, -1]]) if (keyAt(plans[storey], cx + d[0], cy + d[1]) == s.key) beside = true;
			for (i => plan in plans) if (i != storey) {
				var r = rooms.get(keyAt(plan, cx, cy));
				if (r != null && own != null && r.floorZ < Math.min(own.ceilZ, own.floorZ + 3) && r.ceilZ > own.floorZ) through = r;
			}
		}
		if (!beside) warn('The glass wall of ${s.name} isn\'t beside its room.');
		if (through != null) warn('The glass wall of ${s.name} stands in ${through.name}, which rises through its floor there.');
	}

	/** Whether the cells of a secret room's wall are all wall on its storey, so that they can become glass. **/
	public static function secretWallStands(map:MapFile, s:SecretRoomDef):Bool {
		var storey = secretStorey(map, s), w = s.wall;
		if (storey < 0) return false;
		var rows = storey == 0 ? map.rows : map.storeys[storey - 1].rows;
		if (w.x1 <= w.x0 || w.y1 <= w.y0 || w.x0 < 0 || w.y0 < 0 || w.x1 > rows[0].length || w.y1 > rows.length) return false;
		for (cy in w.y0...w.y1) for (cx in w.x0...w.x1) if (rows[rows.length - 1 - cy].charAt(cx) != WALL) return false;
		return true;
	}

	/** The storey a secret room is on: 0 for `rows`, then `storeys` counting from 1, or -1 when it isn't painted anywhere. **/
	public static function secretStorey(map:MapFile, s:SecretRoomDef):Int {
		var plans = [map.rows].concat(map.storeys == null ? [] : [for (p in map.storeys) p.rows]);
		for (i => rows in plans) for (r in rows) if (r.indexOf(s.key) >= 0) return i;
		return -1;
	}

	/** Where rooms on two storeys fill the same space. Each pair of rooms is named once. **/
	static function checkStacking(map:MapFile, warn:(String, ?Float, ?Float, ?Int) -> Void):Void {
		if (map.storeys == null) return;
		var plans = [{name: "the ground floor", rows: map.rows}].concat([for (s in map.storeys) {name: s.name, rows: s.rows}]);
		var rooms = [for (s in map.sectors) s.key => s], told = new Map<String, Bool>();
		for (row in 0...map.rows.length) for (i in 0...map.rows[0].length) for (b in 1...plans.length) {
			var upper = rooms.get(plans[b].rows[row].charAt(i));
			if (upper == null) continue;
			for (a in 0...b) {
				var lower = rooms.get(plans[a].rows[row].charAt(i));
				if (lower == null || upper.floorZ >= lower.ceilZ - 1e-6 || lower.floorZ >= upper.ceilZ - 1e-6) continue;
				var pair = '$a ${lower.key} $b ${upper.key}';
				if (told.exists(pair)) continue;
				told.set(pair, true);
				warn('${lower.name} (${plans[a].name}) and ${upper.name} (${plans[b].name}) fill the same space. Lower the ceiling below, raise the floor above, or leave these cells out of one of the floors.',
					i + .5, map.rows.length - row - .5, b);
			}
		}
	}

	/** The storey whose room holds a height at (x, y): 0 for `rows`, then `storeys` counting from 1. What no room holds counts as the first. **/
	public static function storeyOf(map:MapFile, x:Float, y:Float, z:Float):Int {
		var cx = Math.floor(x), row = map.rows.length - 1 - Math.floor(y);
		if (map.storeys == null || row < 0 || row >= map.rows.length || cx < 0) return 0;
		for (i in 0...map.storeys.length + 1) {
			var key = (i == 0 ? map.rows : map.storeys[i - 1].rows)[row].charAt(cx);
			for (s in map.sectors) if (s.key == key && z >= s.floorZ - .3 && z < s.ceilZ) return i;
		}
		return 0;
	}

	/** Whether a room sees, from this cell, the front of the floor between two rooms next door (WorldBuilder.addEdge draws it). **/
	static function seesFloorEdge(grid:GridMap, s:Sector, cx:Int, cy:Int):Bool {
		for (d in [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
			var from = s.floorZ, below = false;
			for (n in grid.stackAt(cx + d[0], cy + d[1])) {
				if (n.ceilZ <= s.floorZ || n.floorZ >= s.ceilZ) continue;
				if (below && n.floorZ > from + .001) return true;
				from = Math.max(from, n.ceilZ);
				below = true;
			}
		}
		return false;
	}

	public static function hasErrors(problems:Array<Problem>):Bool {
		for (p in problems) if (p.error) return true;
		return false;
	}

	/** A deep copy (maps are edited in place by Haxen). **/
	public static function copy(map:MapFile):MapFile return parse(stringify(map));

	/** Check before converting legacy floors or letting the editor index the first row. **/
	static function rowsOf(o:Dynamic):Array<String> {
		var rows = list(o, "rows");
		if (rows.length == 0 || rows.length > MAX_SIZE) throw 'A floor must have 1 to $MAX_SIZE rows';
		for (r in rows) if (!(r is String) || r.length == 0 || r.length > MAX_SIZE)
			throw 'A row must be a string of 1 to $MAX_SIZE cells';
		return cast rows;
	}

	static function list(o:Dynamic, field:String):Array<Dynamic> {
		var v:Dynamic = o == null ? null : Reflect.field(o, field);
		if (!(v is Array)) return [];
		var items:Array<Dynamic> = v;
		if (field != "rows") for (item in items) if (!Reflect.isObject(item) || item is String || item is Array)
			throw 'Invalid entry in "$field"';
		return items;
	}

	static function str(o:Dynamic, field:String, fallback:String):String {
		var v:Dynamic = o == null ? null : Reflect.field(o, field);
		return v == null ? fallback : Std.string(v);
	}

	static function num(o:Dynamic, field:String, fallback:Float):Float {
		var v:Dynamic = o == null ? null : Reflect.field(o, field);
		if (!(v is Float) && !(v is Int)) return fallback;
		var n:Float = v;
		if (!Math.isFinite(n)) throw 'Invalid number for "$field"';
		// Geometry is built in small steps (for example the bars of a gallery).
		// Allow scenery beyond the edge, but never unbounded runs of geometry.
		switch field {
			case "x", "y", "x0", "x1", "y0", "y1", "width", "w", "h", "radius", "collisionRadius":
				if (Math.abs(n) > MAX_SIZE * 2) throw 'Map dimension "$field" is out of range';
			default:
		}
		return n;
	}

	static function sector(s:Dynamic):SectorDef {
		var out:SectorDef = {
			key: str(s, "key", "?"),
			name: str(s, "name", "Room"),
			floorZ: num(s, "floorZ", 0),
			ceilZ: num(s, "ceilZ", 3),
			floorTex: str(s, "floorTex", "parquet"),
			ceilTex: str(s, "ceilTex", "coffer"),
			wallTex: str(s, "wallTex", "damask"),
			upperTex: str(s, "upperTex", "damaskUpper"),
			shade: num(s, "shade", 8),
		};
		if (Reflect.hasField(s, "visibility")) out.visibility = num(s, "visibility", .55);
		if (Reflect.hasField(s, "innerTex")) out.innerTex = str(s, "innerTex", "plaster");
		if (Reflect.hasField(s, "edgeTex")) out.edgeTex = str(s, "edgeTex", "ivory");
		return out;
	}

	static function fixture(f:Dynamic):FixtureDef {
		var out:FixtureDef = {type: str(f, "type", ""), x: num(f, "x", 0), y: num(f, "y", 0)};
		if (Reflect.hasField(f, "game")) out.game = str(f, "game", "");
		if (Reflect.hasField(f, "facing")) out.facing = num(f, "facing", 270);
		var z = num(f, "z", 0);
		if (z != 0) out.z = z;
		return out;
	}

	static function secretRoom(s:Dynamic):SecretRoomDef {
		var w = Reflect.field(s, "wall");
		inline function cell(field:String) return Std.int(num(w, field, 0));
		return {
			name: str(s, "name", "Secret Room"),
			key: str(s, "key", "?"),
			type: str(s, "type", SecretRooms.BLANK),
			wall: {x0: cell("x0"), y0: cell("y0"), x1: cell("x1"), y1: cell("y1")},
		};
	}

	static function decal(d:Dynamic):DecalDef {
		var out:DecalDef = {
			art: str(d, "art", ""),
			x: num(d, "x", 0),
			y: num(d, "y", 0),
			z: num(d, "z", 0),
			w: num(d, "w", 1),
			h: num(d, "h", 1),
			facing: num(d, "facing", 270),
		};
		if (Reflect.field(d, "flat") == true) out.flat = true;
		return out;
	}

	static function prop(p:Dynamic):Prop {
		var out:Prop = {
			x0: num(p, "x0", 0),
			y0: num(p, "y0", 0),
			x1: num(p, "x1", 1),
			y1: num(p, "y1", 1),
			height: num(p, "height", 1),
			topTex: str(p, "topTex", "tableWood"),
			sideTex: str(p, "sideTex", "tableWood"),
		};
		for (f in ["baseZ", "collisionRadius", "shade"]) if (Reflect.hasField(p, f)) Reflect.setField(out, f, num(p, f, 0));
		for (f in ["solid", "walkable", "hidden"]) if (Reflect.hasField(p, f)) Reflect.setField(out, f, Reflect.field(p, f) == true);
		if (Reflect.hasField(p, "kind")) out.kind = str(p, "kind", "");
		return out;
	}

	static function guest(g:Dynamic):GuestDef {
		var out:GuestDef = {
			name: str(g, "name", "Guest"),
			x: num(g, "x", 0),
			y: num(g, "y", 0),
			facing: num(g, "facing", 0),
			art: str(g, "art", "masked_guest"),
		};
		if (Reflect.field(g, "randomGuest") == true) out.randomGuest = true;
		if (Reflect.field(g, "turns") == true) out.turns = true;
		else if (Reflect.field(g, "spins") == true) out.spins = true;
		var w:Dynamic = Reflect.field(g, "walkTo");
		if (w != null) out.walkTo = {x: num(w, "x", out.x), y: num(w, "y", out.y)};
		var stops = list(g, "stops");
		if (stops.length > 0) out.stops = [for (s in stops) {
			var stop:StopDef = {x: num(s, "x", out.x), y: num(s, "y", out.y), facing: num(s, "facing", 0), seconds: num(s, "seconds", 0)};
			if (Reflect.field(s, "sits") == true) stop.sits = true;
			stop;
		}];
		if (Reflect.hasField(g, "z")) out.z = num(g, "z", 0);
		return out;
	}
}
