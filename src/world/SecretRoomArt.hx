// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import art.DecalArt;
import render.BuildShader;
import world.SecretRooms.SecretRoom;

/** What a secret room looks like, in meshes of its own, so that another type can take its place while the game runs. **/
class SecretRoomArt {
	public final room:SecretRoom;

	final level:Level;
	final textures:art.WorldTextures;
	final palette:render.Palette;
	final lut:h3d.mat.Texture;
	final parent:h3d.scene.Object;
	final visibility:Float;
	final baked:Bool;
	var node:Null<h3d.scene.Object>;

	/** The pictures' shaders. Unlike the surfaces', their textures belong to this room alone. **/
	var hung:Array<BuildShader> = [];

	/** `baked`: the map's lights go into the meshes. **/
	public function new(room:SecretRoom, level:Level, textures:art.WorldTextures, palette:render.Palette, lut:h3d.mat.Texture, parent:h3d.scene.Object, visibility:Float, baked:Bool) {
		this.room = room;
		this.level = level;
		this.textures = textures;
		this.palette = palette;
		this.lut = lut;
		this.parent = parent;
		this.visibility = visibility;
		this.baked = baked;
	}

	/** Builds the room as it is now in place of what it was, and returns its shaders. **/
	public function build():Array<BuildShader> {
		if (node != null) {
			for (m in node.getMeshes()) if (m.primitive != null) m.primitive.dispose();
			for (s in hung) s.indexMap.dispose();
			node.remove();
		}
		node = new h3d.scene.Object(parent);
		var map = level.map, glow = baked ? new LightField(map, level.lights()).reduce : null;
		var mesh = new WorldMesh(textures, lut, visibility, glow), pictures = new DecalArt(map, palette, lut, glow);
		WorldBuilder.buildRoom(map, mesh, room);
		for (d in room.pictures) {
			var path = DecalArt.path(d.art), angle = d.facing * Math.PI / 180;
			if (!hxd.Res.loader.exists(path)) continue;
			if (d.flat == true) pictures.flat(path, d.x, d.y, d.z, d.w, d.h, angle, room.sectors[0], visibility);
			else pictures.wall(path, d.x, d.y, d.z, d.w, d.h, angle, room.sectors[0], visibility);
		}
		hung = pictures.finish(node);
		return mesh.finish(node).concat(hung);
	}
}
