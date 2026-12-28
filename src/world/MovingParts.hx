// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import render.BuildShader;
import render.MeshBuilder;

/** Builds the parts of the house that move, like a lift's cage: boxes and faces in the world's textures, each part on a node of its own. **/
class MovingParts {
	public final shaders:Array<BuildShader> = [];

	final textures:art.WorldTextures;
	final lut:h3d.mat.Texture;
	final parent:h3d.scene.Object;

	/** The part being drawn. **/
	var parts = new Map<String, MeshBuilder>();

	public function new(textures:art.WorldTextures, lut:h3d.mat.Texture, parent:h3d.scene.Object) {
		this.textures = textures;
		this.lut = lut;
		this.parent = parent;
	}

	/** Makes one part of whatever `draw` adds with `get` and `box`. **/
	public function build(draw:() -> Void):h3d.scene.Object {
		var root = new h3d.scene.Object(parent);
		parts = new Map();
		draw();
		for (key => b in parts) {
			var mat = h3d.mat.Material.create();
			mat.mainPass.enableLights = false;
			mat.shadows = false;
			mat.mainPass.culling = None;
			var shader = new BuildShader(textures.get(key), lut, false);
			shaders.push(shader);
			mat.mainPass.addShader(shader);
			new h3d.scene.Mesh(b.toPrimitive(), mat, root);
		}
		return root;
	}

	/** Where the faces in one texture go. **/
	public function get(tex:String):MeshBuilder {
		var b = parts.get(tex);
		if (b == null) parts.set(tex, b = new MeshBuilder());
		return b;
	}

	public function box(tex:String, x0:Float, y0:Float, z0:Float, x1:Float, y1:Float, z1:Float, shade = 9.):Void {
		if (tex == "brass" && MeshBuilder.thin(x0, y0, z0, x1, y1, z1)) {
			MeshBuilder.bar(get("brassBar"), x0, y0, z0, x1, y1, z1, shade, textures.span("brassBar")[0]);
			return;
		}
		var s = textures.span(tex);
		MeshBuilder.litBox(get(tex), get(tex), x0, y0, z0, x1, y1, z1, shade, s[0], s[1], s[0], s[1]);
	}
}
