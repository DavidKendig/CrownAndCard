// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import art.WorldTextures;
import render.BuildShader;
import render.MeshBuilder;
import world.GridMap.Sector;

/**
	Everything fixed in the world, sorted into one mesh per texture (§13.6).
	Whatever adds geometry says which room it stands in first, so the surfaces
	pick up that room's shade falloff and storm shelter.
**/
class WorldMesh {
	final builders = new Map<String, MeshBuilder>();
	final textures:WorldTextures;
	final shadeLut:h3d.mat.Texture;
	final defaultVisibility:Float;

	/** Light baked into the vertices, or null when the shader's own eight lights do. **/
	public final light:Null<(x:Float, y:Float, z:Float) -> Float>;

	public var baked(get, never):Bool;

	inline function get_baked():Bool return light != null;

	var visibility = 1.0;
	var sheltered = 0.0;

	public function new(textures:WorldTextures, shadeLut:h3d.mat.Texture, defaultVisibility:Float, ?light:(x:Float, y:Float, z:Float) -> Float) {
		this.textures = textures;
		this.shadeLut = shadeLut;
		this.defaultVisibility = defaultVisibility;
		this.light = light;
	}

	/** Whether lightning reaches a room: through its glass, its open sides or the front windows. **/
	public static function stormy(map:GridMap, room:Null<Sector>):Bool {
		if (room == null || room.wallTex == "glass" || room.wallTex == "open") return true;
		for (w in map.windows) if (map.sectorAt(Std.int(w.x0), Std.int(w.y)) == room) return true;
		return false;
	}

	/** Sets the room that the next surfaces belong to. **/
	public function enter(map:GridMap, room:Null<Sector>):Void {
		visibility = room == null || room.visibility == null ? 1 : room.visibility / defaultVisibility;
		sheltered = baked && !stormy(map, room) ? 1 : 0;
	}

	public function get(key:String):MeshBuilder {
		var b = builders.get(key);
		if (b == null) {
			textures.get(key); // an unknown name should fail here, next to whatever used it
			b = new MeshBuilder();
			b.light = light;
			builders.set(key, b);
		}
		b.visibility = visibility;
		b.sheltered = sheltered;
		return b;
	}

	/** A box in the current room, with each texture at its own scale when lights are baked. **/
	public function box(topTex:String, sideTex:String, x0:Float, y0:Float, z0:Float, x1:Float, y1:Float, z1:Float, shade:Float):Void {
		var top = get(topTex), side = get(sideTex);
		if (!baked) {
			MeshBuilder.box(top, side, x0, y0, z0, x1, y1, z1, shade);
			return;
		}
		var t = WorldTextures.span(topTex), s = WorldTextures.span(sideTex);
		MeshBuilder.litBox(top, side, x0, y0, z0, x1, y1, z1, shade, t[0], t[1], s[0], s[1]);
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
			var shader = new BuildShader(textures.get(key), shadeLut, false);
			if (key == "glass") {
				mat.blendMode = Alpha;
				mat.mainPass.depthWrite = false;
				shader.opacity = .055;
			}
			if (key == "ropeBraid") shader.uvScale.set(8, 8);
			if (key == "pillarMarble") shader.uvScale.set(1, .45);
			mat.mainPass.addShader(shader);
			new h3d.scene.Mesh(b.toPrimitive(), mat, parent);
			shaders.push(shader);
		}
		return shaders;
	}
}
