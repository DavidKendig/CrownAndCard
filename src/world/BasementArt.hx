// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import art.FoyerArt;
import h3d.col.Point;
import render.Palette;

/** Authored machinery faces on the basement's solid, textured props. */
class BasementArt {
	public static inline var BOILER = "materials/basement-boiler.png";

	public static function build(map:GridMap, palette:Palette, mesh:WorldMesh):Void {
		for (p in map.props) if (p.kind == "basementBoiler") {
			mesh.enterProp(map, p);
			// It stands out in the dark: there's a fire in it.
			mesh.picture(BOILER, () -> FoyerArt.texture(false, false, BOILER, palette, 512, 512))
				.rect(new Point(p.x0, p.y0 - .006, p.height), new Point(p.x1 - p.x0, 0, 0), new Point(0, 0, (p.baseZ == null ? 0. : p.baseZ) - p.height),
					0, 0, 1, 1, new Point(0, -1, 0), 2);
		}
	}
}
