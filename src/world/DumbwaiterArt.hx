// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import h3d.col.Point;
import h3d.prim.UV;
import render.BuildShader;

/** A dumbwaiter's moving parts: the car, open to the south and east, and the hatches that slide up into the shaft. **/
class DumbwaiterArt {
	/** Space between the car and the shaft, where the hatches run. **/
	static inline var GAP = .07;

	public final shaders:Array<BuildShader>;
	public final car:Dumbwaiter;

	final cage:h3d.scene.Object;
	final hatches:Array<{node:h3d.scene.Object, landing:Dumbwaiter.Landing}> = [];

	public function new(car:Dumbwaiter, textures:art.WorldTextures, lut:h3d.mat.Texture, parent:h3d.scene.Object) {
		this.car = car;
		var parts = new MovingParts(textures, lut, parent), box = parts.box, e = Dumbwaiter.HALF, h = e - GAP, sill = Dumbwaiter.THICKNESS, top = Dumbwaiter.TALL + .12;
		shaders = parts.shaders;
		cage = parts.build(() -> {
			// The floor reaches the hatches' sills, so there's no gap to step over.
			box("tableWood", -e, -e + Dumbwaiter.SILL, -.1, e - Dumbwaiter.SILL, e, sill - .01, 11);
			var f = h - .06;
			parts.get("parquet").quad(new Point(-f, f, sill), new Point(f, f, sill), new Point(f, -f, sill), new Point(-f, -f, sill), new UV(0, 0), new UV(1, 0), new UV(1, 1),
				new UV(0, 1), new Point(0, 0, 1), 10);
			for (side in [-1, 1]) {
				box("brass", side < 0 ? -h : h - .06, -h, sill - .01, side < 0 ? -h + .06 : h, h, sill + .008);
				box("brass", -h, side < 0 ? -h : h - .06, sill - .01, h, side < 0 ? -h + .06 : h, sill + .008);
			}
			// Paneled back and side, a rail to hold on to, and the ropes' beam and a lamp overhead.
			panel(parts, true, h - .05, -h, h, sill, top, 10);
			panel(parts, false, -h, -h, h, sill, top, 10);
			box("brass", -h + .09, h - .14, 1., h - .1, h - .1, 1.04);
			box("brass", -h + .1, -h + .1, 1., -h + .14, h - .09, 1.04);
			for (x in [-h, h - .06]) for (y in [-h, h - .06]) box("banisterWood", x, y, 0, x + .06, y + .06, top, 9);
			box("tableWood", -h, -h, top, h, h, top + .1, 11);
			box("brass", -.05, -.05, top - .1, .05, .05, top, 7);
			box("lampGlass", -.09, -.09, top - .26, .09, .09, top - .1, 0);
			// The bell push for the floors.
			box("brass", -h + .05, -.09, 1.22, -h + .065, .09, 1.6, 7);
			for (i in 0...4) box("ivory", -h + .065, -.025, 1.28 + i * .075, -h + .08, .025, 1.325 + i * .075, 6);
		});
		for (l in car.landings) {
			var south = l.side == South, node = parts.build(() -> {
				// Everything is measured from the middle of the shaft's edge, `into` the shaft.
				if (l.secret) panel(parts, south, south ? 0 : -.05, -e, e, 0, Dumbwaiter.TALL, 10);
				else hatch(parts, south, e);
			});
			hatches.push({node: node, landing: l});
		}
		update();
	}

	/** Plain paneling .05 m thick from `at`, running east-west (`alongX`) or north-south between `a0` and `a1`. A secret room's hatch and the car's walls are the same. **/
	static function panel(parts:MovingParts, alongX:Bool, at:Float, a0:Float, a1:Float, z0:Float, z1:Float, shade:Float):Void {
		function part(tex:String, a:Float, b:Float, low:Float, high:Float, proud:Float, dark:Float)
			if (alongX) parts.box(tex, a, at - proud, low, b, at + .05 + proud, high, dark) else parts.box(tex, at - proud, a, low, at + .05 + proud, b, high, dark);
		part("flutedWood", a0, a1, z0, z1, -.012, shade + 1);
		for (z in [z0, z0 + (z1 - z0) * .42, z1 - .1]) part("tableWood", a0, a1, z, z + .1, 0, shade);
		for (i in 0...3) {
			var a = a0 + (a1 - a0 - .1) * i / 2;
			part("tableWood", a, a + .1, z0, z1, 0, shade);
		}
	}

	/** A cupboard's sash: four raised panels in a frame, with a brass lift handle and a strip along the bottom. **/
	static function hatch(parts:MovingParts, alongX:Bool, e:Float):Void {
		var tall = Dumbwaiter.TALL;
		function part(tex:String, a:Float, b:Float, low:Float, high:Float, proud:Float, dark:Float) {
			// The south hatch hangs just north of its edge, the east one just west of it.
			var near = alongX ? .005 : -.045, n0 = near + .012 - proud, n1 = near + .028 + proud;
			if (alongX) parts.box(tex, a, n0, low, b, n1, high, dark) else parts.box(tex, n0, a, low, n1, b, high, dark);
		}
		part("tableWood", -e, e, 0, tall, 0, 10);
		for (a in [-e, -.06, e - .12]) part("banisterWood", a, a + .12, 0, tall, .008, 9);
		for (z in [0., tall * .48, tall - .12]) part("banisterWood", -e, e, z, z + .12, .008, 9);
		for (a in [-e + .22, .16]) for (z in [.24, tall * .48 + .24]) part("flutedWood", a, a + e - .38, z, z + tall * .48 - .36, .006, 10);
		part("brass", -.22, .22, .2, .235, .012, 7);
		part("brass", -e, e, 0, .035, .01, 8);
	}

	public function update():Void {
		cage.setPosition(car.x, car.y, car.z);
		for (h in hatches) {
			var l = h.landing, south = l.side == South;
			h.node.setPosition(car.x + (south ? 0 : Dumbwaiter.HALF), car.y - (south ? Dumbwaiter.HALF : 0), l.floor + l.up * (Dumbwaiter.TALL + .02));
			// Out of sight above, once it's up.
			h.node.visible = l.up < 1;
		}
	}
}
