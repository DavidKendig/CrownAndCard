// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import art.DecalArt;
import world.GameTables.Station;
import world.GridMap.Sector;

/** The painted parts of a game station: layouts, wheels and machine fronts (§4.3). **/
class GameTableArt {
	/** `base` is the height of the floor it stands on. **/
	public static function build(decals:DecalArt, s:Station, x:Float, y:Float, facing:Null<Float>, room:Null<Sector>, visibility:Float, base = 0.):Void {
		var turns = GameTables.turns(facing), look = -Math.PI / 2 + turns * Math.PI / 2, up = look + Math.PI;
		function upright(art:String, dx:Float, dy:Float, z:Float, w:Float, h:Float, quarter = 0) {
			var p = GameTables.turn(dx, dy, turns);
			decals.wall(art, x + p.x, y + p.y, base + z, w, h, look + quarter * Math.PI / 2, room, visibility);
		}
		function flat(art:String, dy:Float, z:Float, w:Float, h:Float) {
			var p = GameTables.turn(0, dy, turns);
			decals.flat(art, x + p.x, y + p.y, base + z, w, h, up, room, visibility);
		}
		switch s.shape {
			case Table: flat(s.top, 0, .908, s.w, s.d);
			case Tub: flat(s.top, 0, .788, s.w - 2 * GameTables.RAIL, s.d - 2 * GameTables.RAIL);
			// The turned top under it is a little smaller than the station (PropArt.roundTable): a wider picture's edge would float.
			case Round: flat(s.top, 0, .79, s.w - .05, s.d - .05);
			case Wheel:
				upright(s.top, 0, s.d / 2 - GameTables.WHEEL_BACK, .55, 2.1, 2.1);
				flat(s.more[0], (GameTables.COUNTER - s.d) / 2, .955, s.w, GameTables.COUNTER);
			case Machines:
				for (i in 0...Std.int(s.w)) upright(GameTables.front(s, i), i + .5 - s.w / 2, -s.d / 2 + .025, .12, 1, 1.88);
				// The ends of the bank, the same edge to the front on both.
				for (side in [-1, 1]) upright("manor/machine-side.png", side * (s.w / 2 + .012), .02, .12, side * (s.d - .04), 1.88, side);
		}
	}
}
