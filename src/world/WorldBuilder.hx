// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import h3d.col.Point;
import world.GridMap.Prop;
import world.GridMap.Sector;

/** Where a paneled ceiling's first panel starts, and how much the panels stretch each way. **/
typedef CeilingLayout = {
	var x:Int;
	var y:Int;
	var stretchX:Float;
	var stretchY:Float;
}

/**
	Bakes a GridMap into meshes (§13.6): floors, ceilings, walls, the steps
	between high and low ceilings, the edges of upper floors, and props.
**/
class WorldBuilder {
	/** Height of the lower wall texture (wainscot to crown molding). **/
	static inline var WALL_TEX_HEIGHT = 3.0;

	/** How far masonry stands above the ceilings inside it, seen from outdoors. **/
	static inline var PARAPET = .5;

	static inline var EPS = .001;

	/** Paneled ceilings and how wide one panel is. **/
	static final PANELS:Map<String, Float> = [
		"coffer" => 2, "creamCoffer" => 2, "tinCeiling" => 1, "plaster" => 1, "plankCeiling" => 2, "partyCeiling" => 2
	];

	/** The whole house, except for the secret rooms in `apart`: they have meshes of their own (`buildRoom`), so that they can change. **/
	public static function build(map:GridMap, mesh:WorldMesh, ?apart:Array<world.SecretRooms.SecretRoom>):Void {
		var rooms:Array<Sector> = [], things:Array<Prop> = [];
		if (apart != null) for (r in apart) {
			rooms = rooms.concat(r.sectors);
			things = things.concat(r.props);
		}
		addRooms(map, mesh, s -> rooms.indexOf(s) < 0);
		for (p in map.props) if (things.indexOf(p) < 0) addProp(map, mesh, p);
		addFacade(map, mesh);
	}

	/** One secret room: its surfaces and what stands in it. **/
	public static function buildRoom(map:GridMap, mesh:WorldMesh, room:world.SecretRooms.SecretRoom):Void {
		addRooms(map, mesh, s -> room.sectors.indexOf(s) >= 0);
		for (p in room.props) addProp(map, mesh, p);
	}

	static function addRooms(map:GridMap, mesh:WorldMesh, wanted:Sector->Bool):Void {
		var ceilings = mesh.baked ? ceilingLayouts(map) : new Map<Int, CeilingLayout>();
		for (cy in 0...map.height)
			for (cx in 0...map.width)
				for (i => s in map.stackAt(cx, cy)) if (wanted(s)) {
					mesh.enter(map, s);
					addFloorAndCeiling(mesh, s, cx, cy, ceilings.get(cell(map, cx, cy, i)));
					addEdge(map, mesh, s, cx, cy, 1, 0, new Point(cx + 1, cy, 0), new Point(cx + 1, cy + 1, 0), cy, 1);
					addEdge(map, mesh, s, cx, cy, -1, 0, new Point(cx, cy + 1, 0), new Point(cx, cy, 0), cy, 1);
					addEdge(map, mesh, s, cx, cy, 0, 1, new Point(cx + 1, cy + 1, 0), new Point(cx, cy + 1, 0), cx, 0);
					addEdge(map, mesh, s, cx, cy, 0, -1, new Point(cx, cy, 0), new Point(cx + 1, cy, 0), cx, 0);
				}
	}

	/** A number for room `i` of the stack in a cell. **/
	static inline function cell(map:GridMap, cx:Int, cy:Int, i:Int):Int return (i * map.height + cy) * map.width + cx;

	/**
		Where the panels of each paneled ceiling start and how much they stretch,
		so that a whole number of them fits the room. Rooms that share a ceiling
		share its layout.
	**/
	static function ceilingLayouts(map:GridMap):Map<Int, CeilingLayout> {
		var layouts = new Map<Int, CeilingLayout>();
		for (cy in 0...map.height) for (cx in 0...map.width) for (i => s in map.stackAt(cx, cy)) {
			var panel = PANELS.get(s.ceilTex);
			if (panel == null || layouts.exists(cell(map, cx, cy, i))) continue;
			var layout:CeilingLayout = {x: cx, y: cy, stretchX: 1, stretchY: 1}, x1 = cx + 1, y1 = cy + 1, open = [{x: cx, y: cy}];
			layouts.set(cell(map, cx, cy, i), layout);
			while (open.length > 0) {
				var c = open.pop();
				if (c.x < layout.x) layout.x = c.x;
				if (c.y < layout.y) layout.y = c.y;
				if (c.x >= x1) x1 = c.x + 1;
				if (c.y >= y1) y1 = c.y + 1;
				for (d in [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
					var x = c.x + d[0], y = c.y + d[1];
					for (j => n in map.stackAt(x, y)) {
						if (n.ceilTex != s.ceilTex || Math.abs(n.ceilZ - s.ceilZ) > EPS || layouts.exists(cell(map, x, y, j))) continue;
						layouts.set(cell(map, x, y, j), layout);
						open.push({x: x, y: y});
					}
				}
			}
			inline function stretch(size:Int) return size < panel ? 1. : Math.round(size / panel) * panel / size;
			layout.stretchX = stretch(x1 - layout.x);
			layout.stretchY = stretch(y1 - layout.y);
		}
		return layouts;
	}

	static function addFloorAndCeiling(mesh:WorldMesh, s:Sector, cx:Int, cy:Int, ?layout:CeilingLayout):Void {
		var f = mesh.span(s.floorTex), c = mesh.span(s.ceilTex);
		var east = new Point(1, 0, 0), north = new Point(0, 1, 0);
		mesh.get(s.floorTex).rect(new Point(cx, cy, s.floorZ), east, north, cx / f[0], -cy / f[1], (cx + 1) / f[0], -(cy + 1) / f[1], new Point(0, 0, 1), s.shade);
		// Ceilings sit a little darker than floors, like Build maps usually did.
		var x = 0, y = 0, ku = 1 / c[0], kv = 1 / c[1];
		if (layout != null) {
			x = layout.x;
			y = layout.y;
			ku *= layout.stretchX;
			kv *= layout.stretchY;
		}
		mesh.get(s.ceilTex).rect(new Point(cx, cy, s.ceilZ), east, north, (cx - x) * ku, (y - cy) * kv, (cx + 1 - x) * ku, (y - cy - 1) * kv, new Point(0, 0, -1), s.shade + 2);
		if (s.ceilTex == "glass") {
			if (cx % 2 == 0) mesh.box("brass", "brass", cx - .035, cy, s.ceilZ - .1, cx + .035, cy + 1, s.ceilZ, 4);
			if (cy % 2 == 0) mesh.box("brass", "brass", cx, cy - .035, s.ceilZ - .1, cx + 1, cy + .035, s.ceilZ, 4);
		}
	}

	/**
		Walls along one cell edge from `a` to `b` (as seen from inside the cell):
		whatever part of the room's height isn't open to a room next door.
		`along` is the edge's starting coordinate, so textures line up across cells
		and read left to right from inside the room (on maps without baked light, they're mirrored).
		`shadeBias` darkens east/west faces slightly to give rooms some form.
	**/
	static function addEdge(map:GridMap, mesh:WorldMesh, s:Sector, cx:Int, cy:Int, dx:Int, dy:Int, a:Point, b:Point, along:Int, shadeBias:Float):Void {
		var shade = s.shade + shadeBias, beside = map.stackAt(cx + dx, cy + dy);
		var opening = beside.length > 0 || s != map.sectorAt(cx, cy) ? null : s.wallTex == "open" ? HouseWindows.into(map, cx, cy, dx, dy) : HouseWindows.on(map, cx, cy, dx, dy);
		var from = s.floorZ, below = false;
		var ua:Float = along, ub:Float = along + 1;
		if (mesh.baked) {
			var rightward = dx < 0 || dy > 0;
			ua = rightward ? along + 1 : -along;
			ub = rightward ? along : -along - 1;
			// Panelled party walls start at the room's corner.
			if (s.wallTex == "partyWall") {
				var room = extent(map, s, cx, cy, dx != 0), shift = rightward ? -room.from : room.to;
				ua += shift;
				ub += shift;
			}
		}
		// The front doors' opening has no wall toward the drive.
		if (beside.length == 0 && map.outside(cx + dx, cy + dy)) beside = [map.grounds.room];
		for (n in beside) {
			if (n.ceilZ <= s.floorZ || n.floorZ >= s.ceilZ) continue;
			if (n.floorZ > from + EPS) solid(map, mesh, s, cx, cy, dx, dy, a, b, along, ua, ub, shade, from, n.floorZ, below, true, opening);
			from = Math.max(from, n.ceilZ);
			below = true;
		}
		if (from < s.ceilZ - EPS) solid(map, mesh, s, cx, cy, dx, dy, a, b, along, ua, ub, shade, from, s.ceilZ, below, false, opening);
	}

	/** Where a room begins and ends around a cell, along y or along x. **/
	static function extent(map:GridMap, s:Sector, cx:Int, cy:Int, alongY:Bool):{from:Int, to:Int} {
		inline function inside(i:Int) return (alongY ? map.stackAt(cx, i) : map.stackAt(i, cy)).indexOf(s) >= 0;
		var from = alongY ? cy : cx, to = from + 1;
		while (inside(from - 1)) from--;
		while (inside(to)) to++;
		return {from: from, to: to};
	}

	/**
		Cuts one cell of wall, from `a` to `b`, where a window begins or ends partway along it. `part` gets each piece as fractions
		of the cell, and whether it's the window's.
	**/
	static function cut(a:Point, b:Point, w:HouseWindows.HouseWindow, part:(from:Float, to:Float, open:Bool) -> Void):Void {
		var start = w.axis == 0 ? a.y : a.x, way = (w.axis == 0 ? b.y : b.x) - start;
		var p = (w.a0 - start) / way, q = (w.a1 - start) / way;
		var from = Math.max(0, Math.min(p, q)), to = Math.min(1, Math.max(p, q));
		if (from > EPS) part(0, from, false);
		if (to > from) part(from, to, true);
		if (to < 1 - EPS) part(to, 1, false);
	}

	static inline function between(a:Point, b:Point, t:Float):Point return new Point(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.z);

	/** One solid stretch of wall from z0 to z1, with an opening under it and/or over it, its texture running from `ua` to `ub` meters. **/
	static function solid(map:GridMap, mesh:WorldMesh, s:Sector, cx:Int, cy:Int, dx:Int, dy:Int, a:Point, b:Point, along:Int, ua:Float, ub:Float, shade:Float,
			z0:Float, z1:Float, openBelow:Bool, openAbove:Bool, ?opening:HouseWindows.HouseWindow):Void {
		if (opening != null) {
			// The wall beside a window, under it and over it.
			cut(a, b, opening, (from, to, open) -> {
				inline function piece(low:Float, high:Float) if (high > low + EPS)
					solid(map, mesh, s, cx, cy, dx, dy, between(a, b, from), between(a, b, to), along, ua + (ub - ua) * from, ua + (ub - ua) * to, shade, low, high,
						openBelow, openAbove);
				if (!open) piece(z0, z1) else {
					piece(z0, Math.min(z1, opening.bottom));
					piece(Math.max(z0, opening.top), z1);
				}
			});
			return;
		}
		// The party wall master contains six panels and one continuous wainscot.
		if (s.wallTex == "partyWall") {
			var tall = s.ceilZ - s.floorZ;
			wall(mesh, "partyWall", a, b, z0, z1, ua / 6, ub / 6, (s.ceilZ - z1) / tall, (s.ceilZ - z0) / tall, shade);
			return;
		}
		// The front edge of a floor.
		if (openBelow && openAbove) {
			plain(mesh, s.edgeTex == null ? s.upperTex : s.edgeTex, a, b, z0, z1, ua, ub, z1, shade);
			return;
		}
		if (s.wallTex == "glass" || s.wallTex == "open") {
			if (!map.facesOutside(cx, cy, dx, dy) && s.innerTex != null) {
				plain(mesh, s.innerTex, a, b, z0, z1, ua, ub, s.floorZ + WALL_TEX_HEIGHT, shade);
				return;
			}
			if (s.wallTex == "open") return;
			if (!openBelow && !openAbove) {
				glazing(mesh, s, a, b, along, shade);
				return;
			}
		}
		var low = mesh.span(s.wallTex), high = mesh.span(s.upperTex);
		// On maps without baked light, everything over damask is as wide as the damask.
		var wide = !mesh.baked && s.wallTex == "damask" ? low[0] : high[0];
		var u0 = ua / low[0], u1 = ub / low[0], v0 = ua / wide, v1 = ub / wide;
		// Over a door or a lower ceiling, the upper wall comes all the way down.
		var lowerTop = openBelow ? z0 : Math.max(z0, Math.min(z1, s.floorZ + WALL_TEX_HEIGHT));
		if (lowerTop > z0) wall(mesh, s.wallTex, a, b, z0, lowerTop, u0, u1, (s.floorZ + WALL_TEX_HEIGHT - lowerTop) / WALL_TEX_HEIGHT,
			(s.floorZ + WALL_TEX_HEIGHT - z0) / WALL_TEX_HEIGHT, shade);
		if (z1 > lowerTop + EPS) wall(mesh, s.upperTex, a, b, lowerTop, z1, v0, v1, (s.ceilZ - z1) / high[1], (s.ceilZ - lowerTop) / high[1], shade);
	}

	/** A wall in one texture at its own scale, with `v` = 0 at height `top`. **/
	static function plain(mesh:WorldMesh, tex:String, a:Point, b:Point, z0:Float, z1:Float, ua:Float, ub:Float, top:Float, shade:Float):Void {
		var span = mesh.span(tex);
		wall(mesh, tex, a, b, z0, z1, ua / span[0], ub / span[0], (top - z1) / span[1], (top - z0) / span[1], shade);
	}

	/** An outside wall of a glazed room: a stone curb, panes and brass bars. **/
	static function glazing(mesh:WorldMesh, s:Sector, a:Point, b:Point, along:Int, shade:Float):Void {
		wall(mesh, "glass", a, b, s.floorZ + .35, s.ceilZ, along, along + 1, 0, 1, 0);
		var curb = mesh.span("ivory");
		wall(mesh, "ivory", a, b, s.floorZ, s.floorZ + .35, along / curb[0], (along + 1) / curb[0], 0, .35 / curb[1], shade);
		if (along % 2 == 0) mesh.box("brass", "brass", a.x - .045, a.y - .045, s.floorZ, a.x + .045, a.y + .045, s.ceilZ, 4);
		var bars = [s.floorZ + .35, s.floorZ + 3.3, s.ceilZ - .06];
		if (s.ceilZ - s.floorZ > 8) bars.push(s.floorZ + 6.2);
		for (z in bars)
			mesh.box("brass", "brass", Math.min(a.x, b.x) - .035, Math.min(a.y, b.y) - .035, z, Math.max(a.x, b.x) + .035, Math.max(a.y, b.y) + .035, z + .06, 4);
	}

	static function wall(mesh:WorldMesh, tex:String, a:Point, b:Point, z0:Float, z1:Float, u0:Float, u1:Float, vTop:Float, vBottom:Float, shade:Float):Void {
		mesh.get(tex).rect(new Point(a.x, a.y, z1), new Point(b.x - a.x, b.y - a.y, 0), new Point(0, 0, z0 - z1), u0, vTop, u1, vBottom,
			new Point(-(b.y - a.y), b.x - a.x, 0), shade);
	}

	static function addProp(map:GridMap, mesh:WorldMesh, p:Prop):Void {
		var x = (p.x0 + p.x1) / 2, y = (p.y0 + p.y1) / 2, base = p.baseZ == null ? 0. : p.baseZ, s = mesh.enterProp(map, p);
		if (p.kind == "galleryDeck") {
			// Actual spaced metal bars: the room below remains visible through the grate.
			var z = p.height;
			for (i in 0...Std.int(Math.ceil((p.x1 - p.x0) / .18)) + 1) {
				var x = Math.min(p.x1 - .025, p.x0 + i * .18);
				mesh.box("grateMetal", "grateMetal", x, p.y0, z - .07, x + .025, p.y1, z, 5);
			}
			for (i in 0...Std.int(Math.ceil((p.y1 - p.y0) / .18)) + 1) {
				var y = Math.min(p.y1 - .025, p.y0 + i * .18);
				mesh.box("grateMetal", "grateMetal", p.x0, y, z - .07, p.x1, y + .025, z, 5);
			}
			return;
		}
		if (p.hidden == true) return;
		var shade = (s == null ? 8.0 : s.shade) + (p.shade == null ? 0 : p.shade);
		switch p.kind {
			case "column": PropArt.column(mesh, x, y, base, p.height, (p.x1 - p.x0) / 2, p.sideTex, p.topTex, shade);
			case "balustrade": PropArt.balustrade(mesh, p, base, shade);
			case "ironRail": PropArt.ironRail(mesh, p, base, shade);
			case "roundTable": PropArt.roundTable(mesh, x, y, base, p.height, (p.x1 - p.x0) / 2, p.topTex, p.sideTex, shade);
			case "globe": PropArt.globe(mesh, x, y, base, p.height, shade);
			// Without baked light, candles are plain boxes.
			case "flame" if (mesh.baked): PropArt.flame(mesh, x, y, base, p.height, (p.x1 - p.x0) / 2);
			case "candle" if (mesh.baked): PropArt.candle(mesh, x, y, base, p.height, (p.x1 - p.x0) / 2, p.sideTex, shade);
			case "dish" if (mesh.baked): PropArt.dish(mesh, x, y, base, p.height, (p.x1 - p.x0) / 2, p.sideTex, shade);
			case "candelabra": PropArt.candelabra(mesh, p, base, shade);
			case "ball", "pot", "skittle": PropArt.small(mesh, p.kind, x, y, base, p.height, (p.x1 - p.x0) / 2, p.sideTex, shade);
			default: mesh.box(p.topTex, p.sideTex, p.x0, p.y0, base, p.x1, p.y1, p.height, shade);
		}
	}

	/**
		How high the house stands over a cell, seen from outdoors: 0 for open
		ground, including the strip a glazed or open room looks out over.
	**/
	public static function masonry(map:GridMap, cx:Int, cy:Int):Float {
		if (map.outside(cx, cy)) return 0;
		var stack = map.stackAt(cx, cy);
		if (stack.length > 0 && GridMap.airy(stack[0])) return 0;
		if (stack.length == 0) for (d in [[1, 0], [-1, 0], [0, 1], [0, -1]])
			for (s in map.stackAt(cx + d[0], cy + d[1]))
				if (GridMap.airy(s) && map.facesOutside(cx, cy, -d[0], -d[1])) return 0;
		// Taking in the neighbors covers the walls themselves, and doorways through them.
		var z = 0.0;
		for (dy in -1...2) for (dx in -1...2) {
			var top = map.houseAt(cx + dx, cy + dy);
			if (top != null) z = Math.max(z, top + PARAPET);
		}
		return z;
	}

	/** The house from outdoors, wherever an open-air room or a window has a view of it. **/
	static function addFacade(map:GridMap, mesh:WorldMesh):Void {
		var views = HouseWindows.outlooks(map);
		var open:Null<Sector> = null;
		for (cy in 0...map.height) for (cx in 0...map.width) for (s in map.stackAt(cx, cy)) if (s.wallTex == "open") open = s;
		if (open == null && map.grounds == null && HouseWindows.glazed(map).length == 0) return;
		mesh.enterOutdoors(map.grounds != null ? map.grounds.room : open);
		for (cy in 0...map.height) for (cx in 0...map.width) {
			var z = masonry(map, cx, cy);
			if (z == 0) continue;
			function face(dx:Int, dy:Int, a:Point, b:Point, along:Int) {
				if (!HouseWindows.seen(map, views, cx, cy, dx, dy)) return;
				var n = masonry(map, cx + dx, cy + dy);
				if (n >= z - EPS) return;
				// Rooms behind their own walls already draw what's inside.
				if (n == 0 && map.stackAt(cx + dx, cy + dy).length > 0) return;
				var low = n == 0 ? -.1 : n;
				// Over the front doors' opening.
				if (map.outside(cx + dx, cy + dy)) for (s in map.stackAt(cx, cy)) low = s.ceilZ;
				var flip = mesh.baked && (dy > 0 || dx < 0) ? -1 : 1;
				function front(z0:Float, z1:Float, from = 0., to = 1.)
					plain(mesh, "facade", between(a, b, from), between(a, b, to), z0, z1, (along + from) * flip, (along + to) * flip, 3, 13 + Math.abs(dx));
				// Windows go right through.
				var w = HouseWindows.on(map, cx - dx, cy - dy, dx, dy, true);
				if (w == null) front(low, z) else cut(a, b, w, (from, to, open) -> if (!open) front(low, z, from, to) else {
					front(low, w.bottom, from, to);
					front(w.top, z, from, to);
				});
				var out = .12;
				mesh.box("ivory", "ivory", Math.min(a.x, b.x) - (dx < 0 ? out : 0), Math.min(a.y, b.y) - (dy < 0 ? out : 0), z - .16,
					Math.max(a.x, b.x) + (dx > 0 ? out : 0), Math.max(a.y, b.y) + (dy > 0 ? out : 0), z + .04, 12);
			}
			face(0, 1, new Point(cx, cy + 1, 0), new Point(cx + 1, cy + 1, 0), cx);
			face(0, -1, new Point(cx, cy, 0), new Point(cx + 1, cy, 0), cx);
			face(1, 0, new Point(cx + 1, cy, 0), new Point(cx + 1, cy + 1, 0), cy);
			face(-1, 0, new Point(cx, cy, 0), new Point(cx, cy + 1, 0), cy);
		}
		for (w in map.curtained) reveal(map, mesh, w);
		if (map.grounds != null) addRoofs(map, mesh);
	}

	/** Flat roofs behind the parapets, for a look at the house from high up. **/
	static function addRoofs(map:GridMap, mesh:WorldMesh):Void {
		var b = mesh.get("slate"), span = mesh.span("slate"), up = new Point(0, 0, 1);
		/** The roof over a cell, or 0 where there's none, or glass. **/
		function roof(cx:Int, cy:Int):Float {
			if (cx >= map.width) return 0;
			for (s in map.stackAt(cx, cy)) if (s.ceilTex == "glass" || s.ceilTex == "open") return 0;
			return masonry(map, cx, cy);
		}
		for (cy in 0...map.height) {
			var from = 0, z = roof(0, cy);
			for (cx in 1...map.width + 1) {
				var next = roof(cx, cy);
				if (next == z && cx < map.width) continue;
				if (z > 0) {
					inline function at(x:Int, y:Int) return new Point(x, y, z - PARAPET + .12);
					inline function uv(x:Int, y:Int) return new h3d.prim.UV(x / span[0], -y / span[1]);
					b.quad(at(from, cy), at(cx, cy), at(cx, cy + 1), at(from, cy + 1), uv(from, cy), uv(cx, cy), uv(cx, cy + 1), uv(from, cy + 1), up, 16);
				}
				from = cx;
				z = next;
			}
		}
	}

	/** The stone inside the wall round a window that's a picture, out from the room, and a sill and a lintel where its outside is drawn. **/
	static function reveal(map:GridMap, mesh:WorldMesh, w:HouseWindows.HouseWindow):Void {
		// Where no one sees the outside of the wall, the hole is a shallow one. It lies in shadow, so that from inside the glass stays as dark as the night.
		var o = w.depth == 0 ? w : HouseWindows.outside(w), deep = Math.max(.2, w.depth), span = mesh.span("facade"), to = mesh.get("facade");
		inline function place(a:Float, out:Float, z:Float) return w.axis == 1 ? new Point(a, w.at - out * w.inward, z) : new Point(w.at - out * w.inward, a, z);
		inline function way(a:Float, z:Float) return w.axis == 1 ? new Point(a, 0, z) : new Point(0, a, z);
		inline function uv(u:Float, v:Float) return new h3d.prim.UV(u / span[0], v / span[1]);
		for (side in [1, -1]) {
			var a = side > 0 ? w.a0 : w.a1, b = side > 0 ? o.a0 : o.a1;
			WorldMesh.face(to, place(a, 0, w.top), place(b, deep, o.top), place(b, deep, o.bottom), place(a, 0, w.bottom),
				uv(0, 3 - w.top), uv(deep, 3 - o.top), uv(deep, 3 - o.bottom), uv(0, 3 - w.bottom), way(side, 0), 19);
		}
		for (up in [1, -1]) {
			var z = up > 0 ? w.bottom : w.top, far = up > 0 ? o.bottom : o.top;
			WorldMesh.face(to, place(w.a0, 0, z), place(w.a1, 0, z), place(o.a1, deep, far), place(o.a0, deep, far),
				uv(w.a0, 0), uv(w.a1, 0), uv(o.a1, deep), uv(o.a0, deep), new Point(0, 0, up), up > 0 ? 17 : 21);
		}
		if (w.depth == 0) return;
		// A terrace's roof can meet the wall below the window's top.
		var roof = HouseWindows.beyond(map, w), top = o.top;
		if (roof != null && roof.ceilZ < top) {
			top = roof.ceilZ;
			var a = place(o.a0, deep, 0), b = place(o.a1, deep, 0);
			plain(mesh, "facade", a, b, top, o.top, o.a0, o.a1, 3, 14);
		}
		for (z in (top == o.top ? [o.bottom, top] : [o.bottom])) {
			var p = place(o.a0 - .14, deep - .06, z), q = place(o.a1 + .14, deep + .1, z);
			mesh.box("ivory", "ivory", Math.min(p.x, q.x), Math.min(p.y, q.y), z - .1, Math.max(p.x, q.x), Math.max(p.y, q.y), z + .02, 12);
		}
	}
}
