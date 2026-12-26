// SPDX-License-Identifier: AGPL-3.0-or-later
package haxen;

import world.GridMap.Prop;
import world.MapData;

/** How a map uses a picture: its size, whether it lies flat, and its height over the floor. **/
typedef Usual = {
	var w:Float;
	var h:Float;
	var flat:Bool;
	var up:Float;
}

/**
	What Haxen knows about pictures ("decals" in map files): which ones the
	game has, how they lie on the plan, and which prop each belongs to. A piece
	of furniture is often a plain box with its painted front laid on it, so the
	two have to move together.
**/
class Pictures {
	/** The size in pixels of every picture file the game has. **/
	static final SIZES = PictureFiles.list();

	/** Every picture file the game has. **/
	public static final FILES = [for (f in SIZES) f.name];

	/**
		Pictures the game puts on set pieces, so the manor has none on its own:
		their pixels per meter, and whether they lie flat. The others are drawn
		at 96 and hang.
	**/
	static final PARTS = [
		// A wheel, not a table top like the rest.
		{file: ~/^table-big-six/, scale: 160, flat: false},
		{file: ~/^(table-|big-six-layout|register)/, scale: 160, flat: true},
		{file: ~/^puddle/, scale: 96, flat: true},
		{file: ~/^machine-(slots|poker)/, scale: 160, flat: false},
		{file: ~/^machine-side/, scale: 96, flat: false},
		{file: ~/^(welcome-desk|desk-)/, scale: 128, flat: false},
		{file: ~/^front-doors/, scale: 64, flat: false},
	];

	/** Surfaces of set pieces that no texture is named after. **/
	static final SURFACES = ["lift-floor", "globe-map"];

	/** How far off a prop a picture can be and still be on it. **/
	static inline var REACH = .05;

	/** How deep inside a prop a picture can be before it belongs to whatever is behind the prop. **/
	static inline var BURIED = .1;

	/** Picture names to offer: the game's, without the plain surfaces, and any others the map uses. **/
	public static function names(map:MapFile):Array<String> {
		var surfaces = SURFACES.concat([for (t in MapData.TEXTURES) ~/[A-Z]/g.map(t, r -> "-" + r.matched(0).toLowerCase())]);
		var out = [for (f in FILES) if (surfaces.indexOf(f) < 0)
			StringTools.startsWith(f, "sign-") ? "sign:" + f.substr(5).split("-").join(" ").toUpperCase() : f];
		if (map.decals != null) for (d in map.decals) if (out.indexOf(d.art) < 0) out.push(d.art);
		out.sort(Reflect.compare);
		return out;
	}

	public static function exists(art:String):Bool return FILES.indexOf(MapData.pictureFile(art)) >= 0;

	/** The way a wall picture looks, or a floor picture's top points. **/
	public static inline function direction(d:DecalDef):{x:Float, y:Float}
		return {x: Math.cos(d.facing * Math.PI / 180), y: Math.sin(d.facing * Math.PI / 180)};

	/** A picture's corners on the plan: a floor picture's four, or the two ends of a wall picture's line. **/
	public static function corners(d:DecalDef):Array<{x:Float, y:Float}> {
		var n = direction(d), w = Math.abs(d.w) / 2, h = d.flat == true ? Math.abs(d.h) / 2 : 0.;
		inline function at(across:Float, up:Float) return {x: d.x - n.y * across + n.x * up, y: d.y + n.x * across + n.y * up};
		return d.flat == true ? [at(-w, h), at(w, h), at(w, -h), at(-w, -h)] : [at(-w, 0), at(w, 0)];
	}

	/** How far a point on the plan is from a picture, in meters (0 on it). **/
	public static function distance(d:DecalDef, x:Float, y:Float):Float {
		var n = direction(d), dx = x - d.x, dy = y - d.y;
		var across = Math.abs(dy * n.x - dx * n.y) - Math.abs(d.w) / 2, up = Math.abs(dx * n.x + dy * n.y) - (d.flat == true ? Math.abs(d.h) / 2 : 0);
		across = Math.max(0, across);
		up = Math.max(0, up);
		return Math.sqrt(across * across + up * up);
	}

	/** The prop a picture is on, as an index into `map.props`, or -1. Where props meet, it's on the one it faces away from. **/
	public static function owner(map:MapFile, d:DecalDef):Int {
		var best = -1, nearest = Math.POSITIVE_INFINITY;
		for (i in 0...map.props.length) {
			var p = map.props[i];
			if (d.x < p.x0 - REACH || d.x > p.x1 + REACH || d.y < p.y0 - REACH || d.y > p.y1 + REACH) continue;
			if (d.z < (p.baseZ == null ? 0 : p.baseZ) - .001 || d.z > p.height + REACH) continue;
			var depth = depthIn(d, p);
			// A door behind a cabinet or a rug under a table isn't on it. Invisible props are often drawn by a picture inside them, though.
			if (depth > BURIED && d.z < p.height - REACH && p.hidden != true) continue;
			if (Math.abs(depth) < nearest) {
				nearest = Math.abs(depth);
				best = i;
			}
		}
		return best;
	}

	/** How far a prop reaches past a picture on the side the picture faces. Around 0, the picture is on that side. **/
	static function depthIn(d:DecalDef, p:Prop):Float {
		if (d.flat == true) return p.height - d.z;
		var n = direction(d);
		return ((n.x > 0 ? p.x1 : p.x0) - d.x) * n.x + ((n.y > 0 ? p.y1 : p.y0) - d.y) * n.y;
	}

	/** The pictures on a prop, as indexes into `map.decals`, in order. **/
	public static function on(map:MapFile, prop:Int):Array<Int>
		return map.decals == null ? [] : [for (i in 0...map.decals.length) if (owner(map, map.decals[i]) == prop) i];

	/**
		Copies a prop, and the pictures `with` it. A copy with pictures stands
		clear of the original, on a side where they can't be taken for another
		prop's. Returns the pictures' copies, as indexes into `map.decals`.
	**/
	public static function copyProp(map:MapFile, prop:Int, with:Array<Int>):Array<Int> {
		var p = map.props[prop], copy:Prop = Reflect.copy(p), index = map.props.push(copy) - 1;
		var pictures = [for (i in with) map.decals.push(Reflect.copy(map.decals[i])) - 1];
		function move(dx:Float, dy:Float) {
			copy.x0 = Plan.round(p.x0 + dx);
			copy.y0 = Plan.round(p.y0 + dy);
			copy.x1 = Plan.round(p.x1 + dx);
			copy.y1 = Plan.round(p.y1 + dy);
			for (i in 0...with.length) {
				var d = map.decals[pictures[i]], from = map.decals[with[i]];
				d.x = Plan.round(from.x + dx);
				d.y = Plan.round(from.y + dy);
			}
		}
		var w = Math.max(1, Math.ceil(Plan.round(p.x1 - p.x0))), h = Math.max(1, Math.ceil(Plan.round(p.y1 - p.y0)));
		var sides = [{x: w, y: 0.}, {x: -w, y: 0.}], ends = [{x: 0., y: h}, {x: 0., y: -h}];
		var storey = Plan.storeyOf(map, p), home = Plan.roomOf(map, p);
		// The shorter way first, so it stays close by. If the room has no free spot, one among other things will do.
		if (with.length > 0) for (free in [true, false]) for (n in 1...4) for (side in (h < w ? ends.concat(sides) : sides.concat(ends))) {
			move(side.x * n, side.y * n);
			if (Plan.storeyOf(map, copy) != storey || (free && (Plan.roomOf(map, copy) != home || Plan.crowded(map, copy)))) continue;
			if (on(map, index).join(",") == pictures.join(",")) return pictures;
		}
		move(with.length == 0 ? 1 : w, 0);
		return pictures;
	}

	/** Copies a picture 1 m along, and returns the copy's index into `map.decals`. **/
	public static function copy(map:MapFile, picture:Int):Int {
		var d:DecalDef = Reflect.copy(map.decals[picture]);
		if (d.flat == true) {
			d.x = Plan.round(d.x + 1);
			settle(map, d);
		} else {
			// Along the wall it's on, to the right of someone looking at it.
			var n = direction(d);
			d.x = Plan.round(d.x - n.y);
			d.y = Plan.round(d.y + n.x);
		}
		return map.decals.push(d) - 1;
	}

	/**
		Whether a storey shows a picture: a wall picture shows with the room in front of it, and with the one that has
		what it's on, such as a gallery's railing.
	**/
	public static function shows(map:MapFile, storey:Int, d:DecalDef):Bool {
		var n = direction(d), ahead = d.flat == true ? 0 : .1;
		if (Plan.shows(map, storey, d.x + n.x * ahead, d.y + n.y * ahead, d.z)) return true;
		if (d.flat != true && Plan.holding(map, d.x - n.x * .1, d.y - n.y * .1, d.z) == storey) return true;
		return Plan.storeys(map) > 1 && storeyOf(map, d) == storey;
	}

	/** The storey a picture belongs to: that of the prop it's on, or of the room it's seen from. **/
	public static function storeyOf(map:MapFile, d:DecalDef):Int {
		var prop = owner(map, d);
		if (prop >= 0) return Plan.storeyOf(map, map.props[prop]);
		var n = direction(d), ahead = d.flat == true ? 0 : .1;
		return Plan.storeyAt(map, d.x + n.x * ahead, d.y + n.y * ahead, d.z);
	}

	/** How a map uses a picture, where it has it lowest. One it doesn't use is as big as its file makes it. **/
	public static function usual(map:MapFile, art:String):Usual {
		var out:Null<Usual> = null, file = MapData.pictureFile(art);
		if (map.decals != null) for (d in map.decals) if (MapData.pictureFile(d.art) == file) {
			var up = d.z - floorUnder(map, d);
			if (out == null || up < out.up) out = {w: Math.abs(d.w), h: d.h, flat: d.flat == true, up: up};
		}
		if (out != null) return out;
		var size = Lambda.find(SIZES, f -> f.name == file), part = Lambda.find(PARTS, p -> p.file.match(file));
		if (size == null) return {w: 1, h: 1, flat: false, up: 1.2};
		var scale = part == null ? 96 : part.scale;
		return {w: Plan.round(size.w / scale), h: Plan.round(size.h / scale), flat: part != null && part.flat, up: part == null ? 1.2 : 0};
	}

	/** The floor of the room a picture is seen from. **/
	static function floorUnder(map:MapFile, d:DecalDef):Float {
		var n = direction(d), ahead = d.flat == true ? 0 : .3, x = d.x + n.x * ahead, y = d.y + n.y * ahead;
		var storey = Plan.holding(map, x, y, d.z);
		return storey < 0 ? 0 : Plan.room(map, storey, x, y).floorZ;
	}

	/**
		A picture where someone clicked on a storey: on the nearest wall or
		prop's side, or lying flat if it's that sort of picture. `snap` is the
		grid's step.
	**/
	public static function place(map:MapFile, storey:Int, art:String, how:Usual, x:Float, y:Float, snap:Float):DecalDef {
		// Hung as high as the manor has it, if the ceiling allows.
		function hung(room:Null<SectorDef>):Float
			return room == null ? how.up : room.floorZ + Math.max(0, Math.min(how.up, room.ceilZ - room.floorZ - how.h - .1));
		var room = Plan.room(map, storey, x, y);
		var d:DecalDef = {art: art, x: Plan.snapped(x, snap), y: Plan.snapped(y, snap), z: Plan.round(hung(room)), w: how.w, h: how.h, facing: 270};
		if (how.flat) {
			d.flat = true;
			d.facing = 90;
			d.z = Plan.round((room == null ? 0 : room.floorZ) + .012);
			for (p in map.props) if (x >= p.x0 && x <= p.x1 && y >= p.y0 && y <= p.y1 && Plan.showsProp(map, storey, p)) d.z = Math.max(d.z, Plan.round(p.height + .006));
			d.z = clear(map, d);
			return d;
		}
		var best = 1.0;
		// Tries one face, from (x0, y0) to (x1, y1) and looking toward `facing`; a picture stands `off` meters from it.
		function face(x0:Float, y0:Float, x1:Float, y1:Float, facing:Float, off:Float, z:Float) {
			var nx = Math.cos(facing * Math.PI / 180), ny = Math.sin(facing * Math.PI / 180);
			var px = Math.max(x0, Math.min(x1, x)), py = Math.max(y0, Math.min(y1, y));
			var away = Math.sqrt((px - x) * (px - x) + (py - y) * (py - y));
			if (away >= best) return;
			best = away;
			d.x = Plan.round((x0 == x1 ? x0 : Math.max(x0, Math.min(x1, Plan.snapped(px, snap)))) + nx * off);
			d.y = Plan.round((y0 == y1 ? y0 : Math.max(y0, Math.min(y1, Plan.snapped(py, snap)))) + ny * off);
			d.z = Plan.round(z);
			d.facing = facing;
		}
		for (p in map.props) if (p.hidden != true && Plan.showsProp(map, storey, p)) {
			var base = p.baseZ == null ? 0 : p.baseZ, z = hung(Plan.room(map, storey, (p.x0 + p.x1) / 2, (p.y0 + p.y1) / 2));
			// Floors, steps and rails aren't something to hang a picture on.
			if (p.height - base < .3) continue;
			if (z < base || z >= p.height) z = base;
			face(p.x1, p.y0, p.x1, p.y1, 0, .012, z);
			face(p.x0, p.y1, p.x1, p.y1, 90, .012, z);
			face(p.x0, p.y0, p.x0, p.y1, 180, .012, z);
			face(p.x0, p.y0, p.x1, p.y0, 270, .012, z);
		}
		var cx = Math.floor(x), cy = Math.floor(y);
		for (gy in cy - 1...cy + 2) for (gx in cx - 1...cx + 2) {
			// The click may be in the wall itself, so it's the room in front that sets the height.
			var front = Plan.room(map, storey, gx + .5, gy + .5);
			if (front == null) continue;
			var z = hung(front);
			// What's wall on this storey can be the middle of a room on another.
			function solid(wx:Int, wy:Int) return Plan.key(map, storey, wx, wy) == Plan.WALL && Plan.holding(map, wx + .5, wy + .5, z + how.h / 2) < 0;
			if (solid(gx - 1, gy)) face(gx, gy, gx, gy + 1, 0, .06, z);
			if (solid(gx, gy - 1)) face(gx, gy, gx + 1, gy, 90, .06, z);
			if (solid(gx + 1, gy)) face(gx + 1, gy, gx + 1, gy + 1, 180, .06, z);
			if (solid(gx, gy + 1)) face(gx, gy + 1, gx + 1, gy + 1, 270, .06, z);
		}
		return d;
	}

	/** The other flat pictures that a flat one lies over, or just under. **/
	static function overlapped(map:MapFile, d:DecalDef):Array<DecalDef> {
		// Half its size from west to east and from south to north. Turned askew, that's the box around it.
		function reach(d:DecalDef) {
			var n = direction(d), w = Math.abs(d.w) / 2, h = Math.abs(d.h) / 2, x = Math.abs(n.x), y = Math.abs(n.y);
			return {x: y * w + x * h, y: x * w + y * h};
		}
		var a = reach(d);
		return map.decals == null ? [] : [for (o in map.decals) if (o != d && o.flat == true && o.z < d.z + .05) {
			var b = reach(o);
			if (Math.abs(o.x - d.x) < a.x + b.x - .001 && Math.abs(o.y - d.y) < a.y + b.y - .001) o;
		}];
	}

	/** The height at which a flat picture clears those it lies over, so they don't flicker through each other. **/
	static function clear(map:MapFile, d:DecalDef):Float {
		var z = d.z;
		for (o in overlapped(map, d)) z = Math.max(z, Plan.round(o.z + .004));
		return z;
	}

	/** Lifts a flat picture that has come to overlap another at its own height. **/
	public static function settle(map:MapFile, d:DecalDef):Void
		if (d.flat == true && Lambda.exists(overlapped(map, d), o -> Math.abs(o.z - d.z) < .002)) d.z = clear(map, d);

	/**
		Shows another picture in one's place. `was` and `now` are how the manor
		uses the two: a size, a height or a way of hanging that isn't the old
		one's usual was set by hand, so it stays.
	**/
	public static function swap(map:MapFile, storey:Int, d:DecalDef, art:String, was:Usual, now:Usual, snap:Float):Void {
		// How high it hangs where it is, if a picture is usually `up` over the floor.
		function hung(up:Float) return place(map, storey, art, {w: Math.abs(d.w), h: d.h, flat: false, up: up}, d.x, d.y, 0).z;
		var usualHeight = d.flat != true && !was.flat && !now.flat && d.z == hung(was.up);
		if (Math.abs(d.w) == was.w && d.h == was.h) {
			d.w = d.w < 0 ? -now.w : now.w;
			d.h = now.h;
		}
		if (was.flat != now.flat && (d.flat == true) == was.flat) {
			var again = place(map, storey, art, {w: Math.abs(d.w), h: d.h, flat: now.flat, up: now.up}, d.x, d.y, snap);
			d.x = again.x;
			d.y = again.y;
			d.z = again.z;
			d.facing = again.facing;
			if (now.flat) d.flat = true else Reflect.deleteField(d, "flat");
		} else if (usualHeight) d.z = hung(now.up);
		else settle(map, d); // It may be bigger now.
		d.art = art;
	}
}
