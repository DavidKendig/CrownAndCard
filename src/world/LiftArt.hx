// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import h3d.col.Point;
import h3d.prim.UV;
import render.BuildShader;

/** A lift's moving parts: the platform with its cage, and the landing gates that close behind it. **/
class LiftArt {
	public final shaders:Array<BuildShader>;

	public final lift:Lift;
	final cage:h3d.scene.Object;
	final gates:Array<{mesh:h3d.scene.Object, prop:GridMap.Prop, slide:Float, alongX:Bool, width:Float}> = [];

	public function new(lift:Lift, textures:art.WorldTextures, lut:h3d.mat.Texture, parent:h3d.scene.Object) {
		this.lift = lift;
		var h = Lift.HALF;
		var parts = new MovingParts(textures, lut, parent), box = parts.box, get = parts.get;
		shaders = parts.shaders;
		cage = parts.build(() -> {
			box("tableWood", -h, -h, -.12, h, h, 0);
			// One picture fills the floor inside the brass sill.
			var f = h - .08, z = Lift.THICKNESS;
			get("liftFloor").quad(new Point(-f, f, z), new Point(f, f, z), new Point(f, -f, z), new Point(-f, -f, z), new UV(0, 0), new UV(1, 0), new UV(1, 1),
				new UV(0, 1), new Point(0, 0, 1), 10);
			box("brass", -h, -h, 0, h, -h + .08, Lift.THICKNESS + .01);
			box("brass", -h, h - .08, 0, h, h, Lift.THICKNESS + .01);
			// Bars on the two sides without a door, a canopy and a lamp.
			for (i in 0...14) {
				var t = -h + .1 + i * (2 * h - .2) / 13;
				box("brass", t - .012, -h + .04, .06, t + .012, -h + .065, 2.3);
				box("brass", -h + .04, t - .012, .06, -h + .065, t + .012, 2.3);
			}
			for (z in [1.0, 2.3]) {
				box("brass", -h + .02, -h + .02, z, h - .02, -h + .09, z + .06);
				box("brass", -h + .02, -h + .02, z, -h + .09, h - .02, z + .06);
			}
			for (x in [-h + .06, h - .06]) for (y in [-h + .06, h - .06]) box("brass", x - .035, y - .035, 0, x + .035, y + .035, 2.42);
			box("tableWood", -h, -h, 2.36, h, h, 2.46);
			box("lampGlass", -.12, -.12, 2.2, .12, .12, 2.36, 0);
		});
		for (g in lift.gates.concat(lift.screens)) {
			var p = g.prop, alongX = p.x1 - p.x0 > p.y1 - p.y0, width = alongX ? p.x1 - p.x0 : p.y1 - p.y0;
			// Each gate is one leaf of lattice that slides aside.
			var mesh = parts.build(() -> {
				function bar(a:Float, b:Float, z0:Float, z1:Float, shade = 9.)
					if (alongX) box("brass", a, .03, z0, b, .06, z1, shade) else box("brass", .03, a, z0, .06, b, z1, shade);
				var n = 16;
				for (i in 0...n + 1) bar(width * i / n - .012, width * i / n + .012, .04, 2.1, i % 2 == 0 ? 8 : 12);
				for (z in [.04, .7, 1.4, 2.08]) bar(0, width, z, z + .05);
			});
			mesh.setPosition(p.x0, p.y0, g.floor);
			gates.push({mesh: mesh, prop: p, slide: 0, alongX: alongX, width: width});
		}
		update(1);
	}

	public function update(dt:Float):Void {
		cage.setPosition(lift.x, lift.y, lift.z);
		for (g in gates) {
			// Folding gates: the lattice closes up against one post when it opens.
			var goal = g.prop.solid == false ? 1. : 0.;
			g.slide += Math.max(-dt * 2.5, Math.min(dt * 2.5, goal - g.slide));
			var fold = 1 - .88 * g.slide;
			if (g.alongX) g.mesh.scaleX = fold else g.mesh.scaleY = fold;
		}
	}
}
