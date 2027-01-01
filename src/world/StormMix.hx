// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import world.StormLight.StormOpening;

/** How the storm sounds from where the player stands: how much of each kind of rain, and how muffled. **/
class StormMix {
	/** Rain falling in the open. **/
	public var open(default, null) = 0.0;

	/** Rain drumming on glass. **/
	public var glass(default, null) = 0.0;

	/** Rain on the other side of a wall or window. **/
	public var indoors(default, null) = 0.0;

	/** How clearly thunder comes through: 1 outdoors, about .4 in the cellar. **/
	public var clarity(default, null) = 1.0;

	public function new() {}

	/** Moves toward the sound of a place, over about half a second. **/
	public function update(dt:Float, map:GridMap, openings:Array<StormOpening>, x:Float, y:Float, z:Float):Void {
		var to = at(map, openings, x, y, z), k = 1 - Math.exp(-dt * 4);
		open += (to.open - open) * k;
		glass += (to.glass - glass) * k;
		indoors += (to.indoors - indoors) * k;
		clarity += (to.clarity - clarity) * k;
	}

	public static function at(map:GridMap, openings:Array<StormOpening>, x:Float, y:Float, z:Float):{open:Float, glass:Float, indoors:Float, clarity:Float} {
		var room = map.roomAt(x, y, z + .1);
		// Under a roof out on the drive, it drums overhead.
		if (map.sheltered(x, y, z)) return {open: .45, glass: .5, indoors: 0., clarity: .9};
		if (room == null || room.wallTex == "open") return {open: 1., glass: 0., indoors: 0., clarity: 1.};
		if (room.wallTex == "glass" || room.ceilTex == "glass") return {open: .16, glass: 1., indoors: 0., clarity: .9};
		// Through walls: louder near a window, near the rooms the weather gets into, and under the roof.
		var window = 0., fromGlass = 0., fromOpen = 0.;
		for (o in openings) {
			var near = Math.max(0, 1 - distance(o, x, y, z + 1.6) / 20);
			switch o.kind {
				case Window: window = Math.max(window, near);
				case Glass: fromGlass = Math.max(fromGlass, near);
				case Open: fromOpen = Math.max(fromOpen, near);
			}
		}
		if (room.ceilZ <= 0) return {open: 0., glass: 0., indoors: .06, clarity: .42};
		var stack = map.stackAt(Math.floor(x), Math.floor(y)), roof = stack[stack.length - 1] == room ? .1 : 0.;
		var near = Math.max(window, .8 * Math.max(fromGlass, fromOpen));
		return {open: .16 * fromOpen * fromOpen, glass: .2 * fromGlass * fromGlass, indoors: .2 + roof + .7 * window * window, clarity: .56 + .2 * near};
	}

	static function distance(o:StormOpening, x:Float, y:Float, z:Float):Float {
		inline function off(v:Float, a:Float, b:Float) return v < a ? a - v : v > b ? v - b : 0.;
		var dx = o.axis == 0 ? o.at - x : off(x, o.a0, o.a1);
		var dy = o.axis == 1 ? o.at - y : o.axis == 0 ? off(y, o.a0, o.a1) : off(y, o.b0, o.b1);
		var dz = o.axis == 2 ? o.at - z : off(z, o.b0, o.b1);
		return Math.sqrt(dx * dx + dy * dy + dz * dz);
	}
}
