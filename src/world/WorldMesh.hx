// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import art.WorldTextures;
import h3d.col.Point;
import h3d.prim.UV;
import render.BuildShader;
import render.MeshBuilder;
import world.GridMap.Prop;
import world.GridMap.Sector;

/**
	Everything fixed in the world, sorted into one mesh per texture (§13.6).
	Whatever adds geometry says which room it stands in first, so the surfaces
	pick up that room's shade falloff and storm shelter.
**/
class WorldMesh {
	final builders = new Map<String, MeshBuilder>();

	/** Art that isn't among the world's textures (see `picture`). **/
	final pictures = new Map<String, {texture:h3d.mat.Texture, cutOut:Bool}>();
	final textures:WorldTextures;
	final shadeLut:h3d.mat.Texture;
	final defaultVisibility:Float;

	/** Light baked into the vertices, or null when the shader's own eight lights do. **/
	public final light:Null<(x:Float, y:Float, z:Float) -> Float>;

	public var baked(get, never):Bool;

	inline function get_baked():Bool return light != null;

	var visibility = 1.0;
	var sheltered = 0.0;

	/** Textures whose grain follows the long side of whatever they're put on. **/
	static final GRAINED = ["tableWood", "banisterWood"];

	public function new(textures:WorldTextures, shadeLut:h3d.mat.Texture, defaultVisibility:Float, ?light:(x:Float, y:Float, z:Float) -> Float) {
		this.textures = textures;
		this.shadeLut = shadeLut;
		this.defaultVisibility = defaultVisibility;
		this.light = light;
	}

	/** Sets the room that the next surfaces belong to. **/
	public function enter(map:GridMap, room:Null<Sector>):Void {
		visibility = room == null || room.visibility == null ? 1 : room.visibility / defaultVisibility;
		sheltered = baked && !StormLight.reachesRoom(map, room) ? 1 : 0;
	}

	/** The next surfaces stand in the open, where lightning always reaches. They fade with distance the way `room` does. **/
	public function enterOutdoors(room:Null<Sector>):Void {
		visibility = room == null || room.visibility == null ? 1 : room.visibility / defaultVisibility;
		sheltered = 0;
	}

	/** Sets the room to the one a prop stands or hangs in, and returns it. **/
	public function enterProp(map:GridMap, p:Prop):Null<Sector> {
		var x = (p.x0 + p.x1) / 2, y = (p.y0 + p.y1) / 2, s = map.roomAt(x, y, (p.baseZ == null ? 0. : p.baseZ) + .05);
		if (s == null) s = map.sectorAtWorld(x, y);
		enter(map, s);
		return s;
	}

	/** Meters one repeat of a texture covers in this map. **/
	public inline function span(key:String):Array<Float> return textures.span(key);

	public function get(key:String):MeshBuilder {
		if (!builders.exists(key)) textures.get(key); // an unknown name should fail here, next to whatever used it
		return batch(key);
	}

	/**
		The mesh for a picture that a fixture or prop brings along. `name` tells
		it from the others, and `texture` makes it the first time. A cut-out one
		shows what's behind its clear pixels.
	**/
	public function picture(name:String, texture:() -> h3d.mat.Texture, cutOut = false):MeshBuilder {
		if (!pictures.exists(name)) pictures.set(name, {texture: texture(), cutOut: cutOut});
		return batch(name);
	}

	function batch(key:String):MeshBuilder {
		var b = builders.get(key);
		if (b == null) {
			b = new MeshBuilder();
			b.light = light;
			builders.set(key, b);
		}
		b.visibility = visibility;
		b.sheltered = sheltered;
		return b;
	}

	/** A quad with light read at each corner, a little way along its normal. **/
	public static function face(to:MeshBuilder, a:Point, b:Point, c:Point, d:Point, ua:UV, ub:UV, uc:UV, ud:UV, n:Point, shade:Float):Void {
		if (to.light == null) {
			to.quad(a, b, c, d, ua, ub, uc, ud, n, shade);
			return;
		}
		inline function lit(p:Point) return shade - to.light(p.x + n.x * .15, p.y + n.y * .15, p.z + n.z * .15);
		to.quadLit(a, b, c, d, ua, ub, uc, ud, n, lit(a), lit(b), lit(c), lit(d));
	}

	/** A box in the current room, with each painted texture at its own scale. **/
	public function box(topTex:String, sideTex:String, x0:Float, y0:Float, z0:Float, x1:Float, y1:Float, z1:Float, shade:Float):Void {
		if (baked && topTex == "brass" && sideTex == "brass" && MeshBuilder.thin(x0, y0, z0, x1, y1, z1)) {
			MeshBuilder.bar(get("brassBar"), x0, y0, z0, x1, y1, z1, shade, span("brassBar")[0]);
			return;
		}
		var top = get(topTex), side = get(sideTex);
		var topPainted = baked || textures.isPainted(topTex), sidePainted = baked || textures.isPainted(sideTex);
		if (!topPainted && !sidePainted) {
			MeshBuilder.box(top, side, x0, y0, z0, x1, y1, z1, shade);
			return;
		}
		// A small map's own textures repeat every meter on props, whatever they do on walls.
		var t = topPainted ? span(topTex) : [1., 1.], s = sidePainted ? span(sideTex) : [1., 1.];
		MeshBuilder.litBox(top, side, x0, y0, z0, x1, y1, z1, shade, t[0], t[1], s[0], s[1], GRAINED.indexOf(topTex) >= 0, GRAINED.indexOf(sideTex) >= 0);
	}

	/** Builds the meshes and returns their shaders. **/
	public function finish(parent:h3d.scene.Object):Array<BuildShader> {
		var shaders = [];
		for (key => b in builders) {
			if (b.isEmpty) continue;
			var mat = h3d.mat.Material.create();
			mat.mainPass.enableLights = false;
			mat.shadows = false;
			mat.mainPass.culling = None;
			var picture = pictures.get(key);
			var shader = picture == null ? new BuildShader(textures.get(key), shadeLut, false) : new BuildShader(picture.texture, shadeLut, picture.cutOut);
			if (key == "glass") {
				mat.blendMode = Alpha;
				mat.mainPass.depthWrite = false;
				shader.opacity = .055;
			}
			if (key == "ropeBraid") shader.uvScale.set(8, 8);
			if (key == "pillarMarble" && !baked) shader.uvScale.set(1, .45);
			mat.mainPass.addShader(shader);
			new h3d.scene.Mesh(b.toPrimitive(), mat, parent);
			shaders.push(shader);
		}
		return shaders;
	}
}
