// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import games.chess.Position;
import h3d.col.Point;
import h3d.prim.UV;
import render.BuildShader;
import render.IndexCanvas;
import render.MeshBuilder;
import render.Palette;
import world.GardenChess.Chessman;

/** What can be marked on the squares of a garden chess board. The values are layers: higher ones lie on top. **/
enum abstract Mark(Int) to Int {
	/** Where the last move came from and went to. **/
	var LastMove;

	/** The king in check. **/
	var Check;

	/** The man picked up. **/
	var Picked;

	/** A square he may go to, and one where he takes something. **/
	var Free;

	var Takes;

	/** Where the pointer, or the keyboard's cursor, is. **/
	var Cursor;
}

/**
	The turned pieces of a garden chess set, marble against mahogany, and the
	marks on its board. The pieces move, so each has a mesh and a shader of
	its own, lit for the spot it stands on. That gives them the same look as
	the world around them, whose light is baked into its meshes.

	From above, white marble in lamplight would vanish against the white
	squares. So whoever plays sees the pieces with outlines and deeper shading
	(`clear`).
**/
class GardenChessArt {
	/** For the world to set up along with its own: lights, falloff and lightning. **/
	public final shaders:Array<BuildShader> = [];

	final board:GardenChess;
	final root:h3d.scene.Object;
	final light:Null<(x:Float, y:Float, z:Float) -> Float>;
	final men:Array<{man:Chessman, mesh:h3d.scene.Mesh, outline:h3d.scene.Mesh, shader:BuildShader, x:Float, y:Float, shape:Int}> = [];

	/** The pieces' shapes, by type for White, then for Black: as seen on a walk, made clear, and their outlines. **/
	final shapes:Array<h3d.prim.Polygon>;

	final clearShapes:Array<h3d.prim.Polygon>;
	final outlines:Array<h3d.prim.Polygon>;

	/** The base shade of the room, before any light. **/
	final shade:Float;

	/** Draws the pieces so they can be told apart from above. **/
	public var clear(default, set) = false;

	final marks:Array<{shader:BuildShader, material:h3d.mat.Material, shown:Array<h3d.scene.Mesh>}>;
	final tile:h3d.prim.Polygon;

	/** The pieces stand this high above the floor, on the picture of the board, with the marks just under them. **/
	static inline var FOOT = .02;

	/** How far an outline stands out from its piece, in meters: a pixel or two from over the board. **/
	static inline var OUTLINE = .024;

	/** How many shades darker the upright sides of the white and the black pieces are than their tops, when clear. **/
	static final RELIEF = [9, 6];

	/** Beyond this many meters they're too small and dark to draw. **/
	static inline var FAR = 60;

	/** `light` is what the lights take off the shade at a point, for maps whose lights are baked in (else null). **/
	public function new(board:GardenChess, map:GridMap, textures:art.WorldTextures, lut:h3d.mat.Texture, visibility:Float,
			light:Null<(x:Float, y:Float, z:Float) -> Float>, parent:h3d.scene.Object) {
		this.board = board;
		this.light = light;
		root = new h3d.scene.Object(parent);
		var room = map.roomAt(board.x, board.y, board.floor);
		if (room == null) room = map.sectorAtWorld(board.x, board.y);
		shade = room == null ? 8. : room.shade;
		/** For what shows the state of play, which stays as it is whatever the light does. **/
		function steady(picture:IndexCanvas):BuildShader {
			var shader = new BuildShader(picture.toIndexTexture(true, false), lut, true);
			shader.visibility = shader.stormExposure = 0;
			return shader;
		}
		function shape(side:Int, type:Int):h3d.prim.Polygon {
			// Built in the dark: the light where it stands is added as it moves.
			var mesh = new WorldMesh(textures, lut, visibility, light == null ? null : (_, _, _) -> 0.), one = new h3d.scene.Object();
			mesh.enter(map, room);
			build(mesh, texture(side), type, facing(side), side == 0 ? shade - 1 : shade + 1);
			mesh.finish(one);
			return cast(cast(one.getChildAt(0), h3d.scene.Mesh).primitive, h3d.prim.Polygon);
		}
		shapes = [for (side in 0...2) for (type in Position.PAWN...Position.KING + 1) shape(side, type)];
		clearShapes = [for (i => s in shapes) relief(s, RELIEF[Std.int(i / Position.KING)])];
		outlines = [for (side in 0...2) for (type in Position.PAWN...Position.KING + 1) outline(type, facing(side))];
		var inks = [for (index in [Palette.index(Palette.DARK_WOOD, 0), Palette.index(Palette.GOLD, 5)]) {
			var ink = new IndexCanvas(1, 1);
			ink.set(0, 0, index);
			var mat = material(steady(ink));
			// Only the far side of the outline's shape, which shows all around the piece in front of it.
			mat.mainPass.culling = Front;
			mat;
		}];
		for (m in board.men) {
			var shader = new BuildShader(textures.get(texture(m.side)), lut, false);
			var mesh = new h3d.scene.Mesh(shapes[shapeOf(m)], material(shader), root);
			shaders.push(shader);
			var outline = new h3d.scene.Mesh(outlines[shapeOf(m)], inks[m.side], mesh);
			outline.visible = false;
			men.push({man: m, mesh: mesh, outline: outline, shader: shader, x: Math.NaN, y: Math.NaN, shape: m.shape});
		}
		tile = square();
		marks = [for (layer in 0...Cursor + 1) {
			var shader = steady(picture(cast layer)), mat = material(shader);
			if (layer == LastMove || layer == Check) {
				mat.blendMode = Alpha;
				mat.mainPass.depthWrite = false;
				shader.opacity = .45;
			}
			{shader: shader, material: mat, shown: []};
		}];
		update(0, 0);
	}

	static inline function texture(side:Int):String return side == 0 ? "creamStone" : "banisterWood";

	/** White's pieces look up the board, Black's down it. **/
	static inline function facing(side:Int):Int return side == 0 ? 1 : -1;

	static inline function shapeOf(m:Chessman):Int return m.side * Position.KING + m.shape - Position.PAWN;

	static function material(shader:BuildShader):h3d.mat.Material {
		var mat = h3d.mat.Material.create();
		mat.mainPass.enableLights = false;
		mat.shadows = false;
		mat.mainPass.culling = None;
		mat.mainPass.addShader(shader);
		return mat;
	}

	/** Puts every piece where its man is. The camera is at (eyeX, eyeY). **/
	public function update(eyeX:Float, eyeY:Float):Void {
		var dx = board.x - eyeX, dy = board.y - eyeY;
		root.visible = dx * dx + dy * dy < FAR * FAR;
		for (m in men) {
			var man = m.man;
			m.mesh.visible = man.square >= 0 || man.spot >= 0 || man.moving;
			m.mesh.setPosition(man.x, man.y, man.z + FOOT);
			if (m.shape != man.shape) {
				m.shape = man.shape;
				dress(m.mesh, m.outline, man);
			}
			if (m.x == man.x && m.y == man.y) continue;
			m.x = man.x;
			m.y = man.y;
			if (light == null) continue;
			var lit = light(man.x, man.y, board.floor + FOOT + GardenChess.height(man.shape) / 2);
			// Any more light than this and the shading of white marble burns out.
			m.shader.shadeOffset = -(clear && man.side == 0 ? Math.min(lit, shade) : lit);
		}
	}

	function dress(mesh:h3d.scene.Mesh, outline:h3d.scene.Mesh, man:Chessman):Void {
		mesh.primitive = (clear ? clearShapes : shapes)[shapeOf(man)];
		outline.primitive = outlines[shapeOf(man)];
		outline.visible = clear;
	}

	function set_clear(on:Bool):Bool {
		if (on == clear) return on;
		clear = on;
		for (m in men) {
			dress(m.mesh, m.outline, m.man);
			m.x = Math.NaN; // to be lit again
		}
		return on;
	}

	// --- Marks ---

	/** Marks these squares and no others. **/
	public function mark(all:Array<{square:Int, mark:Mark}>):Void {
		var used = [for (_ in marks) 0];
		for (a in all) {
			var layer:Int = a.mark, of = marks[layer], i = used[layer]++, at = board.placeOf(a.square);
			if (i == of.shown.length) of.shown.push(new h3d.scene.Mesh(tile, of.material, root));
			of.shown[i].visible = true;
			of.shown[i].setPosition(at.x, at.y, board.floor + FOOT + .003 * (1 + layer));
		}
		for (layer in 0...marks.length) for (i in used[layer]...marks[layer].shown.length) marks[layer].shown[i].visible = false;
	}

	static function square():h3d.prim.Polygon {
		var b = new MeshBuilder(), h = GardenChess.SQUARE / 2;
		b.quad(new Point(-h, h, 0), new Point(h, h, 0), new Point(h, -h, 0), new Point(-h, -h, 0), new UV(0, 0), new UV(1, 0), new UV(1, 1), new UV(0, 1),
			new Point(0, 0, 1), 0);
		return b.toPrimitive();
	}

	/** Paints a mark, at the board's own 64 pixels a meter. **/
	static function picture(mark:Mark):IndexCanvas {
		var n = 48, c = new IndexCanvas(n, n);
		inline function gold(step:Int) return Palette.index(Palette.GOLD, step);
		function frame(inset:Int, thick:Int, index:Int)
			for (y in inset...n - inset) for (x in inset...n - inset) {
				var edge = Math.min(Math.min(x, y), Math.min(n - 1 - x, n - 1 - y)) - inset;
				if (edge < thick) c.set(x, y, index);
			}
		function disc(r:Float, hole:Float, index:Int)
			for (y in 0...n) for (x in 0...n) {
				var dx = x + .5 - n / 2, dy = y + .5 - n / 2, d = Math.sqrt(dx * dx + dy * dy);
				if (d < r && d >= hole) c.set(x, y, index);
			}
		switch mark {
			case LastMove: c.fillRect(0, 0, n, n, gold(10));
			case Check: c.fillRect(0, 0, n, n, Palette.index(Palette.RED, 10));
			case Picked:
				frame(0, 5, gold(3));
				frame(1, 3, gold(12));
			case Free:
				disc(8.5, 0, gold(3));
				disc(7, 0, gold(11));
			case Takes:
				disc(24, 17.5, Palette.index(Palette.RED, 2));
				disc(22.7, 18.8, Palette.index(Palette.RED, 11));
			case Cursor:
				frame(0, 6, Palette.index(Palette.TEAL, 1));
				frame(1, 4, Palette.index(Palette.TEAL, 13));
				// Only the corners.
				for (y in 0...n) for (x in 0...n) if (x > 14 && x < n - 15 || y > 14 && y < n - 15) c.set(x, y, 0);
		}
		return c;
	}

	// --- The pieces ---

	/** A piece's turned outline as (radius, height) from its foot up. **/
	static function profile(type:Int):Array<{r:Float, z:Float}> {
		var h = GardenChess.height(type), base = [{r: .2, z: 0.}, {r: .2, z: .05}, {r: .15, z: .1}, {r: .16, z: .13}];
		var head = switch type {
			case Position.PAWN: [{r: .07, z: h * .6}, {r: .11, z: h * .65}, {r: .06, z: h * .68}, {r: .105, z: h * .84}, {r: .06, z: h * .97}, {r: 0, z: h}];
			case Position.ROOK: [{r: .1, z: h * .7}, {r: .14, z: h * .76}, {r: .14, z: h}, {r: .09, z: h}, {r: .09, z: h - .06}, {r: 0, z: h - .06}];
			case Position.KNIGHT: [{r: .09, z: h * .4}, {r: .13, z: h * .46}, {r: .07, z: h * .5}, {r: .06, z: h * .55}];
			case Position.BISHOP: [{r: .065, z: h * .62}, {r: .12, z: h * .66}, {r: .06, z: h * .69}, {r: .1, z: h * .8}, {r: .05, z: h * .93}, {r: .03, z: h * .97}, {r: 0, z: h}];
			case Position.QUEEN: [{r: .07, z: h * .64}, {r: .13, z: h * .69}, {r: .07, z: h * .72}, {r: .14, z: h * .92}, {r: .08, z: h * .93}, {r: .04, z: h}, {r: 0, z: h}];
			default: [{r: .075, z: h * .64}, {r: .135, z: h * .68}, {r: .075, z: h * .71}, {r: .13, z: h * .86}, {r: .07, z: h * .89}, {r: 0, z: h * .9}];
		}
		return base.concat(head);
	}

	/** What a piece has besides its turned part: a knight's blocky horse's head, a king's cross. `d` is which way it faces. **/
	static function blocks(type:Int, d:Int):Array<{x:Float, y0:Float, y1:Float, z0:Float, z1:Float}> {
		var h = GardenChess.height(type);
		inline function part(y0:Float, y1:Float, z0:Float, z1:Float, half:Float)
			return {x: half, y0: Math.min(y0 * d, y1 * d), y1: Math.max(y0 * d, y1 * d), z0: z0, z1: z1};
		return switch type {
			case Position.KNIGHT: [part(-.1, .05, h * .52, h * .96, .055), part(.0, .17, h * .72, h * .9, .05), part(-.08, -.03, h * .94, h * 1.02, .045)];
			case Position.KING: [part(-.018, .018, h * .9, h + .02, .018), part(-.018, .018, h * .94, h * .98, .05)];
			default: [];
		}
	}

	/** Builds a piece standing at the origin, looking up the board (`d` 1) or down it (-1). **/
	static function build(mesh:WorldMesh, tex:String, type:Int, d:Int, shade:Float):Void {
		mesh.get(tex).lathe(0, 0, profile(type), 10, shade, mesh.span(tex)[0], mesh.span(tex)[1]);
		for (b in blocks(type, d)) mesh.box(tex, tex, -b.x, b.y0, b.z0, b.x, b.y1, b.z1, shade);
	}

	/** The same shape with its sides shaded darker than what faces up. **/
	static function relief(of:h3d.prim.Polygon, darker:Float):h3d.prim.Polygon {
		var out = new h3d.prim.Polygon(of.points), i = 0;
		out.normals = of.normals;
		out.uvs = of.uvs;
		out.colors = [];
		while (i < of.points.length) {
			var side = darker * (1 - Math.abs(slope(of.points, i).z));
			for (j in i...i + 3) out.colors.push(new Point(of.colors[j].x + side, of.colors[j].y, of.colors[j].z));
			i += 3;
		}
		return out;
	}

	/** Which way the triangle starting at a vertex faces, going by the order of its corners. **/
	static function slope(points:Array<Point>, i:Int):Point {
		var n = points[i + 1].sub(points[i]).cross(points[i + 2].sub(points[i]));
		n.normalize();
		return n;
	}

	/** A piece's shape a little larger all around, with its triangles in order so that only one side can be drawn. **/
	static function outline(type:Int, d:Int):h3d.prim.Polygon {
		var b = new MeshBuilder(), w = OUTLINE;
		// Closed at the bottom, just above the marks, so that a line goes round the foot too.
		b.lathe(0, 0, [{r: 0., z: w}, {r: .2 + w, z: w}].concat([for (p in profile(type)) if (p.z > w) p.r == 0 ? {r: 0., z: p.z + w} : {r: p.r + w, z: p.z}]), 10, 0);
		for (p in blocks(type, d)) MeshBuilder.box(b, b, -p.x - w, p.y0 - w, p.z0 - w, p.x + w, p.y1 + w, p.z1 + w, 0);
		var out = b.toPrimitive(), i = 0;
		while (i < out.points.length) {
			if (slope(out.points, i).dot(out.normals[i]) < -.01) {
				var p = out.points[i + 1];
				out.points[i + 1] = out.points[i + 2];
				out.points[i + 2] = p;
			}
			i += 3;
		}
		return out;
	}
}
