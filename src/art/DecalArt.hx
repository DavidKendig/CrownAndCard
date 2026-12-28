// SPDX-License-Identifier: AGPL-3.0-or-later
package art;

import h3d.col.Point;
import render.BuildShader;
import render.IndexCanvas;
import render.MeshBuilder;
import render.Palette;

/** What the blue glass in the picture of a window is. The values end the names of the meshes. **/
enum abstract PictureGlass(String) to String {
	/** Paint, which lights up with the sky. **/
	var Painted = "|painted";

	/** Clear: the wall is open behind it (`GridMap.curtained`). **/
	var Clear = "|clear";
}

/**
	Flat pictures in the world: portraits, signs, trophies, table tops, court
	markings. Pictures that share art share one mesh.
**/
class DecalArt {
	final map:world.GridMap;
	final palette:Palette;
	final lut:h3d.mat.Texture;
	final batches = new Map<String, MeshBuilder>();

	/** Light baked into each picture, or null. **/
	final light:Null<(x:Float, y:Float, z:Float) -> Float>;

	/** Meters between the points a picture is lit at: close enough that a lamp's glow falls smoothly across pale enamel. **/
	static inline var LIT_EVERY = .6;

	/** Pictures that glow: lit windows. **/
	static final BRIGHT = ["manor/skylight.png", "manor/fanlight.png"];

	public function new(map:world.GridMap, palette:Palette, lut:h3d.mat.Texture, light:Null<(x:Float, y:Float, z:Float) -> Float>) {
		this.map = map;
		this.palette = palette;
		this.lut = lut;
		this.light = light;
	}

	/** The file for a map's picture name: `sign:DINING HALL` is manor/sign-dining-hall.png. **/
	public static function path(art:String):String return 'manor/${world.MapData.pictureFile(art)}.png';

	function batch(path:String, room:Null<world.GridMap.Sector>, defaultVisibility:Float):MeshBuilder {
		var b = batches.get(path);
		if (b == null) {
			b = new MeshBuilder();
			b.light = light;
			batches.set(path, b);
		}
		b.visibility = room == null || room.visibility == null ? 1 : room.visibility / defaultVisibility;
		b.sheltered = light != null && !world.StormLight.reachesRoom(map, room) ? 1 : 0;
		return b;
	}

	/**
		A picture on a wall: (x, y, z) is the middle of its bottom edge, `facing` (radians) the way it looks. A negative width mirrors it.
		`glass`: it counts as a window (`HouseWindows.painted`), so lightning comes in by its glass.
	**/
	public function wall(path:String, x:Float, y:Float, z:Float, w:Float, h:Float, facing:Float, room:Null<world.GridMap.Sector>, defaultVisibility:Float, ?glass:PictureGlass):Void {
		var nx = Math.cos(facing), ny = Math.sin(facing), rx = -ny, ry = nx;
		var shade = BRIGHT.indexOf(path) >= 0 ? -6. : room == null ? 8. : room.shade;
		batch(glass == null ? path : path + glass, room, defaultVisibility).rect(new Point(x - rx * w / 2, y - ry * w / 2, z + h), new Point(rx * w, ry * w, 0), new Point(0, 0, -h), 0, 0, 1, 1,
			new Point(nx, ny, 0), shade, LIT_EVERY);
	}

	/** A picture lying face up, centered at (x, y, z), its top toward `up` (radians). **/
	public function flat(path:String, x:Float, y:Float, z:Float, w:Float, h:Float, up:Float, room:Null<world.GridMap.Sector>, defaultVisibility:Float):Void {
		var ux = Math.cos(up), uy = Math.sin(up), rx = uy, ry = -ux;
		batch(path, room, defaultVisibility).rect(new Point(x - rx * w / 2 + ux * h / 2, y - ry * w / 2 + uy * h / 2, z), new Point(rx * w, ry * w, 0),
			new Point(-ux * h, -uy * h, 0), 0, 0, 1, 1, new Point(0, 0, 1), room == null ? 8 : room.shade, LIT_EVERY);
	}

	/** Takes the blue glass out of the picture of a window, leaving its leads, frame and curtains. **/
	static function clearGlass(canvas:IndexCanvas):IndexCanvas {
		var out = canvas.copy();
		inline function blue(x:Int, y:Int):Bool {
			var i = canvas.get(x, y), ramp = Palette.rampOf(i);
			return i != 0 && (ramp == Palette.NAVY || ramp == Palette.NIGHT);
		}
		for (y in 0...canvas.height) for (x in 0...canvas.width) if (blue(x, y)) {
			// A stray blue thread in the curtains isn't glass.
			var beside = 0;
			for (dy in -1...2) for (dx in -1...2) if (blue(x + dx, y + dy)) beside++;
			if (beside > 3) out.set(x, y, 0);
		}
		return out;
	}

	/** Builds one mesh per picture file, and one more for each kind of glass in the ones that are windows. **/
	public function finish(parent:h3d.scene.Object):Array<BuildShader> {
		var shaders = [];
		for (name => b in batches) {
			var path = name.split("|")[0], painted = name == path + Painted;
			var size = hxd.Res.load(path).toImage().getSize();
			// Authored tops larger than this gain nothing at the game's resolution.
			var k = Math.min(1, 640 / Math.max(size.width, size.height));
			if (StringTools.startsWith(path, "manor/")) k = 1;
			var canvas:IndexCanvas = FoyerArt.surface(path, palette, Std.int(size.width * k), Std.int(size.height * k), 0, 1, true);
			if (name == path + Clear) canvas = clearGlass(canvas);
			var mat = h3d.mat.Material.create();
			mat.mainPass.enableLights = false;
			mat.shadows = false;
			mat.mainPass.culling = None;
			var shader = new BuildShader(canvas.toIndexTexture(true, false), lut, true);
			shader.stormGlass = painted;
			mat.mainPass.addShader(shader);
			new h3d.scene.Mesh(b.toPrimitive(), mat, parent);
			shaders.push(shader);
		}
		return shaders;
	}
}
