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
}

typedef GuestDef = {
	var name:String;
	var x:Float;
	var y:Float;

	/** Degrees, 0 = east, counter-clockwise (90 = north). **/
	var facing:Float;

	/** A character sheet from art.SpriteArt. **/
	var art:String;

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
	var start:{x:Float, y:Float, facing:Float};
	var guests:Array<GuestDef>;
	var lights:Array<LightDef>;
	var chandeliers:Array<ChandelierDef>;
	@:optional var storeys:Array<StoreyDef>;
	@:optional var decals:Array<DecalDef>;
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
}

/**
	The map file format shared by the game and the Haxen editor (§13.6):
	versioned JSON. The manor itself ships as res/maps/manor.json; custom maps
	use the same format.
**/
class MapData {
	public static inline var FORMAT = "crown-and-card-map";
	/** 2 added storeys, decals, turned game tables and guest heights. Version 1 files still load. **/
	public static inline var VERSION = 2;

	/** The maps that ship with the game. Custom maps can't use their names. **/
	public static final BUILT_IN = ["manor"];

	/** The wall "texture" of open-air rooms: nothing is drawn. **/
	public static inline var OPEN = "open";

	public static inline var MAX_SIZE = 128;

	/** Wall and surface textures the renderer provides. **/
	public static final TEXTURES = [
		"partyFloor", "partyWall", "partyCeiling",
		"marble", "parquet", "carpet", "coffer", "dome", "damask", "damaskUpper", "deco", "decoUpper", "green", "greenUpper", "felt",
		"tableWood", "stone", "ivory", "pillarMarble", "stairMarble", "brass", "brassBar", "velvet", "flame", "glass", "banisterWood", "ropeBraid", "grateMetal", "planterCeramic", "soil",
		"creamWall", "creamUpper", "creamFloor", "creamCoffer", "creamStone", "greenMarble", "books", "tileWall", "tileFloor", "planks", "planksUpper", "brick", "facade", "plaster",
		"casinoCarpet", "lawn", "gravel", "slate", "hedge", "iron", "sand", "enamel", "copper", "leather", "open",
		"navyMarble", "booksUpper", "booksHigh", "tileUpper", "plankCeiling", "tinCeiling", "kitchenTile", "bathroomTile", "basementWall", "basementFloor", "basementCeiling",
		"sandbags", "tableApron", "fascia", "flutedWood", "linen", "crapsRubber", "lampGlass"
	];

	/** Names from older maps for surfaces that share another's picture (art.WorldTextures.SAME). They still load; new maps don't need them. **/
	public static final OLD_TEXTURES = [
		"stone", "creamWall", "creamUpper", "creamFloor", "creamCoffer", "creamStone", "greenMarble", "tileFloor", "plaster"
	];

	/** Every shape world.WorldBuilder draws. Any other `kind` is only a label: "stair" and "bookcase" draw as boxes. **/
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
	];

	/** Character sheets a guest can use (art.SpriteArt.CHARACTERS). **/
	public static final ARTS = [
		"security_black", "security_white", "party_chair",
		"masked_guest", "female_guest", "male_staff", "female_staff", "male_guest_seated", "female_guest_seated", "male_guest_walk",
		"female_guest_walk", "hooded_keeper", "player", "legionnaire", "legionnaire_seated", "legionnaire_walk", "statue_lady",
		"statue_gentleman", "statue_keeper"
	];

	/** The art that can go round `stops`: it has a sheet for standing, walking and sitting (art.SpriteArt.sheetFor). **/
	public static final ROUNDS = ["legionnaire"];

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
			case "column", "roundTable": p.collisionRadius = Math.round((p.x1 - p.x0) * 500) / 1000;
			case "globe": p.collisionRadius = .48;
			default: Reflect.deleteField(p, "collisionRadius");
		}
	}

	/** Legal map names: also the file name, so letters, digits, spaces, dashes and underscores. **/
	public static function validName(name:String):Bool {
		return name != null && name.length >= 1 && name.length <= 40 && ~/^[A-Za-z0-9 _-]+$/.match(name) && StringTools.trim(name) == name;
	}

	/** Parses a map file, filling defaults for optional lists. Throws with a readable message on bad input. **/
	public static function parse(text:String):MapFile {
		var raw:Dynamic;
		try raw = haxe.Json.parse(text) catch (e:Dynamic) throw 'Not valid JSON: $e';
		if (raw == null || Reflect.field(raw, "format") != FORMAT) throw 'Not a Crown & Card map file';
		var version:Dynamic = Reflect.field(raw, "version");
		if (!Std.isOfType(version, Int) || version > VERSION) throw 'Map format version $version is newer than this game understands';
		// Release 0.26.005 keeps a map's other floors in a list this format doesn't have; opening one here and saving it would lose them.
		if (list(raw, "floors").length > 0) throw "This map has floors made in version 0.26.005, which this version can't read";
		var map:MapFile = {
			format: FORMAT,
			version: VERSION,
			name: str(raw, "name", "Untitled"),
			rows: [for (r in list(raw, "rows")) Std.string(r)],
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
		// Optional lists stay out of maps that don't use them.
		if (Reflect.hasField(raw, "storeys")) map.storeys = [for (s in list(raw, "storeys")) {
			name: str(s, "name", "Storey"),
			rows: [for (r in list(s, "rows")) Std.string(r)]
		}];
		if (Reflect.hasField(raw, "decals")) map.decals = [for (d in list(raw, "decals")) decal(d)];
		return map;
	}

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
		function error(m:String, ?x:Float, ?y:Float) out.push({error: true, message: m, x: x, y: y});
		function warn(m:String, ?x:Float, ?y:Float) out.push({error: false, message: m, x: x, y: y});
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
		for (storey in (map.storeys == null ? [] : map.storeys)) {
			if (storey.rows.length != h) {
				error('Storey "${storey.name}" has ${storey.rows.length} rows; the first has $h.');
				continue;
			}
			for (row in 0...h) {
				if (storey.rows[row].length != w) error('Storey "${storey.name}", row ${row + 1} is ${storey.rows[row].length} cells wide; the map is $w.');
				for (i in 0...storey.rows[row].length) {
					var c = storey.rows[row].charAt(i);
					if (c != "#" && !keys.exists(c) && !unknown.exists(c)) {
						unknown.set(c, true);
						error('Storey "${storey.name}" uses "$c", which isn\'t any room\'s key.', i + .5, h - row - .5);
					}
				}
			}
		}
		if (out.length > 0) return out;
		// Build the level to check positions against the real collision.
		var level = new Level(map);
		var s = map.start;
		if (level.map.sectorAtWorld(s.x, s.y) == null) error("The player starts inside a wall or outside the map.", s.x, s.y);
		else if (level.map.blocked(s.x, s.y, 0.25)) error("The player starts inside a prop or fixture.", s.x, s.y);
		for (f in map.fixtures) {
			var kind = Fixtures.get(f.type);
			if (kind == null) error('Unknown fixture "${f.type}".', f.x, f.y);
			else if (f.type == "window") {
				if (level.crowded.indexOf(f) >= 0) warn("A window won't show: another window or the front doors are in the way.", f.x, f.y);
				else if (HouseWindows.inWall(level.map, f.x, f.y, HouseWindows.facing(f)) == null)
					warn("A window won't show: it needs an outside wall with open ground behind it, and a room at least 6 m high whose walls aren't glass or open and whose floor isn't more than 1 m below the ground.", f.x, f.y);
			}
			else if (level.map.sectorAtWorld(f.x, f.y) == null) warn('${kind.label} sits in a wall.', f.x, f.y);
			if (f.type == "gameTable" && GameTables.get(f.game) == null) error('A game table has no known game ("${f.game}").', f.x, f.y);
		}
		for (g in map.guests) {
			if (ARTS.indexOf(g.art) < 0) error('${g.name} uses unknown art "${g.art}".', g.x, g.y);
			if (level.map.roomAt(g.x, g.y, g.z == null ? 0 : g.z) == null) warn('${g.name} stands in a wall.', g.x, g.y);
			else if (g.stops != null) {
				if (ROUNDS.indexOf(g.art) < 0) warn('${g.name} stays put: only this art can go on rounds: ${ROUNDS.join(", ")}.', g.x, g.y);
				else {
					var p = GuestRounds.problem(level.map, g);
					if (p != null) warn(p.text, p.x, p.y);
				}
			}
		}
		for (p in map.props) if (p.x1 <= p.x0 || p.y1 <= p.y0 || p.height <= (p.baseZ == null ? 0 : p.baseZ))
			error("A prop has no size (its far corner must be beyond its near corner, and its top above its base).", p.x0, p.y0);
		for (p in map.props) for (t in [p.topTex, p.sideTex]) if (TEXTURES.indexOf(t) < 0) {
			error('A prop uses an unknown texture "$t".', p.x0, p.y0);
			break;
		}
		for (p in map.props) if (p.topTex == OPEN || p.sideTex == OPEN)
			error('A prop uses "$OPEN", which only works for the walls of an open-air room.', p.x0, p.y0);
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

	static function list(o:Dynamic, field:String):Array<Dynamic> {
		var v:Dynamic = o == null ? null : Reflect.field(o, field);
		return Std.isOfType(v, Array) ? v : [];
	}

	static function str(o:Dynamic, field:String, fallback:String):String {
		var v:Dynamic = o == null ? null : Reflect.field(o, field);
		return v == null ? fallback : Std.string(v);
	}

	static function num(o:Dynamic, field:String, fallback:Float):Float {
		var v:Dynamic = o == null ? null : Reflect.field(o, field);
		return Std.isOfType(v, Float) || Std.isOfType(v, Int) ? v : fallback;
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
		return out;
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
