// SPDX-License-Identifier: AGPL-3.0-or-later

import world.Vehicles;

/** Prints the sheets of the drive's vehicles as JSON, for tools/manor/vehicle_sheets.py. **/
class VehicleSheets {
	static function main() {
		Sys.println(haxe.Json.stringify([for (t in Vehicles.TYPES) {
			id: t.id,
			label: t.label,
			meters: [t.length, t.width, t.height],
			size: Vehicles.sheet(t),
			views: Vehicles.views(t),
			marks: Vehicles.marks(t),
			pieces: [for (f in Vehicles.faces(t)) if (f.view != null) {view: f.view, at: [for (q in f.uv) [q.u, q.v]]}]
		}]));
	}
}
