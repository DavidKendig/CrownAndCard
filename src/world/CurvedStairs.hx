// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

/**
	The Entrance Hall's twin staircase (§4.2): two flights sweep up around a
	circle and meet at a landing against the north wall. The hall's north half
	is round, following the stairs' outer edge. Anchor: the circle's center.

	Collision uses smooth ramps, so climbing doesn't jolt the camera; the
	treads drawn over them are in world.CurvedStairsArt.
**/
class CurvedStairs {
	/** Balustrade side and wall side. **/
	public static inline var INNER = 9.4;

	public static inline var OUTER = 13.0;

	/** The landing's height: the upper storey's floor. **/
	public static inline var RISE = 4.5;

	public static inline var STEPS = 30;

	/** Underside of the landing. **/
	public static inline var SOFFIT = 4.1;

	/** Half the landing's angle (it spans this much either side of north). **/
	public static final LANDING = 17 * Math.PI / 180;

	/** How far the landing's deck runs past the round wall to meet the flat one. **/
	public static inline var DECK = 13.7;

	/** The balustrade's height above the treads. **/
	public static inline var RAIL = 1.02;

	public static final NORTH = Math.PI / 2;

	public static function furnish(map:GridMap, x:Float, y:Float):Void {
		var east = NORTH - LANDING, west = NORTH + LANDING;
		function arc(kind:String, r0:Float, r1:Float, a0:Float, a1:Float, z0:Float, z1:Float, b0:Float, b1:Float, walkable:Bool)
			map.arcs.push({cx: x, cy: y, r0: r0, r1: r1, a0: a0, a1: a1, z0: z0, z1: z1, base0: b0, base1: b1, walkable: walkable, kind: kind});
		// Solid masonry flights, then the landing with a passage under it.
		arc("stair", INNER, OUTER, 0, east, 0, RISE, 0, 0, true);
		arc("stair", INNER, OUTER, west, Math.PI, RISE, 0, 0, 0, true);
		arc("landing", INNER, DECK, east, west, RISE, RISE, SOFFIT, SOFFIT, true);
		// Balustrades along the inner edge.
		var i0 = INNER - .02, i1 = INNER + .24;
		arc("rail", i0, i1, 0, east, RAIL, RISE + RAIL, 0, RISE, false);
		arc("rail", i0, i1, west, Math.PI, RISE + RAIL, RAIL, RISE, 0, false);
		arc("rail", i0, i1, east, west, RISE + RAIL, RISE + RAIL, RISE, RISE, false);
		// The round wall. It stays inside the hall's own masonry, so the rooms next door never feel it.
		arc("wall", OUTER, OUTER + .9, 0, east, 20, 20, 0, 0, false);
		arc("wall", OUTER, OUTER + .9, west, Math.PI, 20, 20, 0, 0, false);
	}
}
