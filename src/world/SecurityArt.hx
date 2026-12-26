// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import art.FoyerArt;
import h3d.col.Point;
import render.Palette;

/** Authored decorative CCTV and VHS panels on the room's physical equipment. */
class SecurityArt {
	public static function build(map:GridMap, palette:Palette, mesh:WorldMesh):Void {
		for (p in map.props) {
			var monitors = p.kind == "securityMonitors";
			if (!monitors && p.kind != "securityVhs") continue;
			mesh.enterProp(map, p);
			var path = monitors ? "materials/security-monitors.png" : "materials/security-vhs.png";
			var front = mesh.picture(path, () -> FoyerArt.texture(false, false, path, palette, 384, monitors ? 256 : 128));
			var corner = new Point(p.x0, p.y0 - .006, p.height), across = new Point(p.x1 - p.x0, 0, 0);
			var down = new Point(0, 0, (p.baseZ == null ? 0. : p.baseZ) - p.height), normal = new Point(0, -1, 0);
			// The screens glow.
			front.rect(corner, across, down, 0, 0, 1, 1, normal, monitors ? 0 : 4);
		}
	}
}
