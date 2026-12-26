// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import art.FoyerArt;
import h3d.col.Point;
import render.Palette;

/** One shared PNG on bookcase faces; map boxes provide wooden sides and collision. */
class LibraryArt {
	static inline var SHELF = "materials/library-bookshelf.png";

	public static function build(map:GridMap, palette:Palette, mesh:WorldMesh):Void {
		for (p in map.props) {
			if (p.kind != "libraryShelf" && p.kind != "libraryShelfDouble") continue;
			mesh.enterProp(map, p);
			var tall = p.height - (p.baseZ == null ? 0. : p.baseZ);
			for (north in (p.kind == "libraryShelfDouble" ? [false, true] : [false])) {
				var y = north ? p.y1 + .006 : p.y0 - .006, x = north ? p.x1 : p.x0, w = p.x1 - p.x0;
				mesh.picture(SHELF, () -> FoyerArt.surface(SHELF, palette, 192, 256).toIndexTexture(false, false))
					.rect(new Point(x, y, p.height), new Point(north ? -w : w, 0, 0), new Point(0, 0, -tall), 0, 0, 1, 1, new Point(0, north ? 1 : -1, 0),
						6);
			}
		}
	}
}
