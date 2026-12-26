// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import art.FoyerArt;
import h3d.col.Point;
import render.Palette;

/** PNG surfaces follow their prop bounds, including maps edited in Haxen. */
class KitchenArt {
	public static function build(map:GridMap, palette:Palette, mesh:WorldMesh):Void {
		for (p in map.props) {
			var file = switch p.kind {
				case "kitchenCounter": "kitchen-counter-food";
				case "kitchenSink": "kitchen-sink";
				case "kitchenShelves": "kitchen-shelves";
				case "kitchenFreezer": "kitchen-freezer";
				case "kitchenRange": "kitchen-range";
				default: continue;
			};
			var w = p.x1 - p.x0, d = p.y1 - p.y0, h = p.height - (p.baseZ == null ? 0. : p.baseZ);
			// From the picture's upper left corner, across and down it.
			var corner:Point, across:Point, down:Point, normal:Point, size = [384, 128];
			switch p.kind {
				case "kitchenCounter":
					corner = new Point(p.x0, p.y1, p.height + .006);
					across = new Point(w, 0, 0);
					down = new Point(0, -d, 0);
					normal = new Point(0, 0, 1);
				case "kitchenSink":
					// The sink is approached from the north; its tap is against the south edge.
					corner = new Point(p.x1, p.y0, p.height + .006);
					across = new Point(-w, 0, 0);
					down = new Point(0, d, 0);
					normal = new Point(0, 0, 1);
				case "kitchenShelves":
					corner = new Point(p.x0, p.y0 - .006, p.height);
					across = new Point(w, 0, 0);
					down = new Point(0, 0, -h);
					normal = new Point(0, -1, 0);
					size = [384, 256];
				default:
					// The freezer and the range show their east faces.
					corner = new Point(p.x1 + .006, p.y1, p.height);
					across = new Point(0, -d, 0);
					down = new Point(0, 0, -h);
					normal = new Point(1, 0, 0);
					size = p.kind == "kitchenRange" ? [256, 128] : [128, 192];
			}
			mesh.enterProp(map, p);
			var path = 'materials/$file.png', toY = p.kind == "kitchenRange" ? .96 : 1.;
			mesh.picture(path, () -> FoyerArt.texture(false, false, path, palette, size[0], size[1], 0, toY))
				.rect(corner, across, down, 0, 0, 1, 1, normal, 3);
		}
	}
}
