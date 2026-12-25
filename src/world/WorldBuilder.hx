// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import art.WorldTextures;
import h3d.col.Point;
import world.GridMap.Prop;
import world.GridMap.Sector;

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

	public static function build(map:GridMap, mesh:WorldMesh):Void {
		for (cy in 0...map.height)
			for (cx in 0...map.width)
				for (s in map.stackAt(cx, cy)) {
					mesh.enter(map, s);
					addFloorAndCeiling(mesh, s, cx, cy);
					addEdge(map, mesh, s, cx, cy, 1, 0, new Point(cx + 1, cy, 0), new Point(cx + 1, cy + 1, 0), cy, 1);
					addEdge(map, mesh, s, cx, cy, -1, 0, new Point(cx, cy + 1, 0), new Point(cx, cy, 0), cy, 1);
					addEdge(map, mesh, s, cx, cy, 0, 1, new Point(cx + 1, cy + 1, 0), new Point(cx, cy + 1, 0), cx, 0);
					var opening:Null<FoyerWindows.FoyerWindow> = null;
					for (w in map.windows) if (cy == w.y && cx >= w.x0 && cx + 1 <= w.x1) opening = w;
					addEdge(map, mesh, s, cx, cy, 0, -1, new Point(cx, cy, 0), new Point(cx + 1, cy, 0), cx, 0, opening);
				}
		for (p in map.props) addProp(map, mesh, p);
		addFacade(map, mesh);
	}

	static function addFloorAndCeiling(mesh:WorldMesh, s:Sector, cx:Int, cy:Int):Void {
		var f = WorldTextures.span(s.floorTex), c = WorldTextures.span(s.ceilTex);
		var east = new Point(1, 0, 0), north = new Point(0, 1, 0);
		mesh.get(s.floorTex).rect(new Point(cx, cy, s.floorZ), east, north, cx / f[0], -cy / f[1], (cx + 1) / f[0], -(cy + 1) / f[1], new Point(0, 0, 1), s.shade);
		// Ceilings sit a little darker than floors, like Build maps usually did.
		mesh.get(s.ceilTex).rect(new Point(cx, cy, s.ceilZ), east, north, cx / c[0], -cy / c[1], (cx + 1) / c[0], -(cy + 1) / c[1], new Point(0, 0, -1), s.shade + 2);
		if (s.ceilTex == "glass") {
			if (cx % 2 == 0) mesh.box("brass", "brass", cx - .035, cy, s.ceilZ - .1, cx + .035, cy + 1, s.ceilZ, 4);
			if (cy % 2 == 0) mesh.box("brass", "brass", cx, cy - .035, s.ceilZ - .1, cx + 1, cy + .035, s.ceilZ, 4);
		}
	}

	/**
		Walls along one cell edge from `a` to `b` (as seen from inside the cell):
		whatever part of the room's height isn't open to a room next door.
		`along` is the edge's starting coordinate, so textures line up across cells.
		`shadeBias` darkens east/west faces slightly to give rooms some form.
	**/
	static function addEdge(map:GridMap, mesh:WorldMesh, s:Sector, cx:Int, cy:Int, dx:Int, dy:Int, a:Point, b:Point, along:Int, shadeBias:Float,
			?opening:FoyerWindows.FoyerWindow):Void {
		var shade = s.shade + shadeBias, beside = map.stackAt(cx + dx, cy + dy);
		var from = s.floorZ, below = false;
		for (n in beside) {
			if (n.ceilZ <= s.floorZ || n.floorZ >= s.ceilZ) continue;
			if (n.floorZ > from + EPS) solid(map, mesh, s, cx, cy, dx, dy, a, b, along, shade, from, n.floorZ, below, true, opening);
			from = Math.max(from, n.ceilZ);
			below = true;
		}
		if (from < s.ceilZ - EPS) solid(map, mesh, s, cx, cy, dx, dy, a, b, along, shade, from, s.ceilZ, below, false, opening);
	}

	/** One solid stretch of wall from z0 to z1, with an opening under it and/or over it. **/
	static function solid(map:GridMap, mesh:WorldMesh, s:Sector, cx:Int, cy:Int, dx:Int, dy:Int, a:Point, b:Point, along:Int, shade:Float, z0:Float, z1:Float,
			openBelow:Bool, openAbove:Bool, ?opening:FoyerWindows.FoyerWindow):Void {
		// The party wall master contains six panels and one continuous wainscot.
		if (s.wallTex == "partyWall" && opening == null) {
			var tall = s.ceilZ - s.floorZ;
			wall(mesh, "partyWall", a, b, z0, z1, along / 6, (along + 1) / 6, (s.ceilZ - z1) / tall, (s.ceilZ - z0) / tall, shade);
			return;
		}
		// The front edge of a floor.
		if (openBelow && openAbove) {
			plain(mesh, s.edgeTex == null ? s.upperTex : s.edgeTex, a, b, z0, z1, along, z1, shade);
			return;
		}
		if (s.wallTex == "glass" || s.wallTex == "open") {
			if (!map.facesOutside(cx, cy, dx, dy) && s.innerTex != null) {
				plain(mesh, s.innerTex, a, b, z0, z1, along, s.floorZ + WALL_TEX_HEIGHT, shade);
				return;
			}
			if (s.wallTex == "open") return;
			if (!openBelow && !openAbove) {
				glazing(mesh, s, a, b, along, shade);
				return;
			}
		}
		var low = WorldTextures.span(s.wallTex), high = WorldTextures.span(s.upperTex);
		// Maps without baked light keep the first manor's rule: everything over damask is as wide as the damask.
		var wide = !mesh.baked && s.wallTex == "damask" ? low[0] : high[0];
		var u0 = along / low[0], u1 = (along + 1) / low[0], v0 = along / wide, v1 = (along + 1) / wide;
		if (opening != null) {
			wall(mesh, s.wallTex, a, b, s.floorZ, opening.bottom, u0, u1, (s.floorZ + WALL_TEX_HEIGHT - opening.bottom) / WALL_TEX_HEIGHT, 1, shade);
			wall(mesh, s.upperTex, a, b, opening.top, s.ceilZ, v0, v1, 0, (s.ceilZ - opening.top) / high[1], shade);
			return;
		}
		// Over a door or a lower ceiling, the upper wall comes all the way down.
		var lowerTop = openBelow ? z0 : Math.min(z1, s.floorZ + WALL_TEX_HEIGHT);
		if (lowerTop > z0) wall(mesh, s.wallTex, a, b, z0, lowerTop, u0, u1, (s.floorZ + WALL_TEX_HEIGHT - lowerTop) / WALL_TEX_HEIGHT,
			(s.floorZ + WALL_TEX_HEIGHT - z0) / WALL_TEX_HEIGHT, shade);
		if (z1 > lowerTop + EPS) wall(mesh, s.upperTex, a, b, lowerTop, z1, v0, v1, (s.ceilZ - z1) / high[1], (s.ceilZ - lowerTop) / high[1], shade);
	}

	/** A wall in one texture at its own scale, with `v` = 0 at height `top`. **/
	static function plain(mesh:WorldMesh, tex:String, a:Point, b:Point, z0:Float, z1:Float, along:Int, top:Float, shade:Float):Void {
		var span = WorldTextures.span(tex);
		wall(mesh, tex, a, b, z0, z1, along / span[0], (along + 1) / span[0], (top - z1) / span[1], (top - z0) / span[1], shade);
	}

	/** An outside wall of a glazed room: a stone curb, panes and brass bars. **/
	static function glazing(mesh:WorldMesh, s:Sector, a:Point, b:Point, along:Int, shade:Float):Void {
		wall(mesh, "glass", a, b, s.floorZ + .35, s.ceilZ, along, along + 1, 0, 1, 0);
		wall(mesh, "ivory", a, b, s.floorZ, s.floorZ + .35, along, along + 1, 0, .35, shade);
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
		var x = (p.x0 + p.x1) / 2, y = (p.y0 + p.y1) / 2, base = p.baseZ == null ? 0. : p.baseZ;
		var s = map.roomAt(x, y, base + .05);
		if (s == null) s = map.sectorAtWorld(x, y);
		mesh.enter(map, s);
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
		var shade = s == null ? 8.0 : s.shade;
		switch p.kind {
			case "column": PropArt.column(mesh, x, y, base, p.height, (p.x1 - p.x0) / 2, p.sideTex, p.topTex, shade);
			case "balustrade": PropArt.balustrade(mesh, p, base, shade);
			case "ironRail": PropArt.ironRail(mesh, p, base, shade);
			case "roundTable": PropArt.roundTable(mesh, x, y, base, p.height, (p.x1 - p.x0) / 2, p.topTex, p.sideTex, shade);
			case "globe": PropArt.globe(mesh, x, y, base, p.height, shade);
			default: mesh.box(p.topTex, p.sideTex, p.x0, p.y0, base, p.x1, p.y1, p.height, shade);
		}
	}

	/**
		How high the house stands over a cell, seen from outdoors: 0 for open
		ground, including the strip a glazed or open room looks out over.
	**/
	public static function masonry(map:GridMap, cx:Int, cy:Int):Float {
		var stack = map.stackAt(cx, cy);
		if (stack.length > 0 && (stack[0].wallTex == "glass" || stack[0].wallTex == "open")) return 0;
		if (stack.length == 0) for (d in [[1, 0], [-1, 0], [0, 1], [0, -1]])
			for (s in map.stackAt(cx + d[0], cy + d[1]))
				if ((s.wallTex == "glass" || s.wallTex == "open") && map.facesOutside(cx, cy, -d[0], -d[1])) return 0;
		// Taking in the neighbors covers the walls themselves, and doorways through them.
		var z = 0.0;
		for (dy in -1...2) for (dx in -1...2) {
			var near = map.stackAt(cx + dx, cy + dy);
			if (near.length > 0 && near[0].wallTex != "glass" && near[0].wallTex != "open") z = Math.max(z, map.roofAt(cx + dx, cy + dy) + PARAPET);
		}
		return z;
	}

	/** The house from outdoors, for maps with an open-air room to see it from. South fronts face away from all of them. **/
	static function addFacade(map:GridMap, mesh:WorldMesh):Void {
		var open:Null<Sector> = null;
		for (cy in 0...map.height) for (cx in 0...map.width) for (s in map.stackAt(cx, cy)) if (s.wallTex == "open") open = s;
		if (open == null) return;
		mesh.enter(map, open);
		for (cy in 0...map.height) for (cx in 0...map.width) {
			var z = masonry(map, cx, cy);
			if (z == 0) continue;
			function face(dx:Int, dy:Int, a:Point, b:Point, along:Int) {
				var n = masonry(map, cx + dx, cy + dy);
				if (n >= z - EPS) return;
				// Rooms behind their own walls already draw what's inside.
				if (n == 0 && map.stackAt(cx + dx, cy + dy).length > 0) return;
				var low = n == 0 ? -.1 : n;
				plain(mesh, "facade", a, b, low, z, along, 3, 13 + Math.abs(dx));
				var out = .12;
				mesh.box("ivory", "ivory", Math.min(a.x, b.x) - (dx < 0 ? out : 0), Math.min(a.y, b.y) - (dy < 0 ? out : 0), z - .16,
					Math.max(a.x, b.x) + (dx > 0 ? out : 0), Math.max(a.y, b.y) + (dy > 0 ? out : 0), z + .04, 12);
			}
			face(0, 1, new Point(cx, cy + 1, 0), new Point(cx + 1, cy + 1, 0), cx);
			face(1, 0, new Point(cx + 1, cy, 0), new Point(cx + 1, cy + 1, 0), cy);
			face(-1, 0, new Point(cx, cy, 0), new Point(cx, cy + 1, 0), cy);
		}
	}
}
