// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import art.DecalArt;
import world.GameTables.Station;
import world.GridMap.Sector;

/** The painted parts of a game station: layouts, wheels and machine fronts (§4.3). **/
class GameTableArt {
	public static function build(decals:DecalArt, s:Station, x:Float, y:Float, facing:Null<Float>, room:Null<Sector>, visibility:Float):Void {
		var turns = GameTables.turns(facing), look = -Math.PI / 2 + turns * Math.PI / 2, up = look + Math.PI;
		function upright(art:String, dx:Float, dy:Float, z:Float, w:Float, h:Float) {
			var p = GameTables.turn(dx, dy, turns);
			decals.wall(art, x + p.x, y + p.y, z, w, h, look, room, visibility);
		}
		switch s.shape {
			case Table: decals.flat(s.top, x, y, .908, s.w, s.d, up, room, visibility);
			case Tub: decals.flat(s.top, x, y, .788, s.w - .28, s.d - .28, up, room, visibility);
			case Round: decals.flat(s.top, x, y, .79, s.w - .02, s.d - .02, up, room, visibility);
			case Wheel: upright(s.top, 0, s.d / 2 - .32, .55, 2.1, 2.1);
			case Machines:
				var count = Std.int(s.w);
				for (i in 0...count) upright(s.top, i + .5 - s.w / 2, -s.d / 2 + .025, .12, 1, 1.88);
		}
	}
}
