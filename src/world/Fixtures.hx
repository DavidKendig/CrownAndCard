// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import world.GridMap.Prop;

/** What Haxen needs to draw and describe a fixture type. **/
typedef FixtureKind = {
	var type:String;
	var label:String;
	var description:String;

	/** Footprint relative to the anchor, in meters (+Y north). **/
	var x0:Float;

	var y0:Float;
	var x1:Float;
	var y1:Float;

	/** Round footprint (the fountain). **/
	var round:Bool;
}

/**
	Built set pieces placed by an anchor point (§13.6). Each adds its
	collision and walkable geometry to the grid map here; the 3D art for the
	ones that need it is in world.FixtureArt. Interactions (checking in,
	leaving, sitting at the table) follow the fixture wherever it's placed.

	Fixtures keep the orientation they have in the manor: the desk, stairs
	and card table face south (toward a player coming from the south), and
	the doors are in a south wall. Windows and game tables turn by their `facing`.
**/
class Fixtures {
	public static final KINDS:Array<FixtureKind> = [
		{
			type: "basementStairs", label: "Basement stairs", round: false,
			description: "A three-metre-wide flight of nineteen stone treads descending 3.6 m to a basement, with aged iron posts and a carved doorway. Anchor: center of the top edge; stairs descend north.",
			x0: -1.5, y0: 0, x1: 1.5, y1: 6
		},
		{
			type: "fourPosterBed", label: "King four-poster bed", round: false,
			description: "A king-size 1.93 x 2.03 m mattress in a carved four-poster frame, with pillows, curtains and a canopy. All faces use PNG artwork. Anchor: center; headboard faces north. Overall footprint: 2.44 x 2.56 m.",
			x0: -1.22, y0: -1.28, x1: 1.22, y1: 1.28
		},
		{
			type: "privateTable", label: "Private party table", round: false,
			description: "A 6 x 1.4 m table with a draped teal cloth and a spread of tabletop games. Standing 1.7 m south of its center and facing it (put an empty chair there) opens the multiplayer tables: host or join friends. Anchor: its center.",
			x0: -3, y0: -.7, x1: 3, y1: .7
		},
		{
			type: "rouletteTable", label: "Roulette table", round: false,
			description: "A 2.4 x 1.35 m roulette table with a complete betting mat and resting wheel. Facing it from the guests' side opens the game menu. Anchor: its center.",
			x0: -1.2, y0: -0.675, x1: 1.2, y1: 0.675
		},
		{
			type: "frontDoors", label: "Front doors", round: false,
			description: "The grand doors in a south wall. Walking up to them asks whether to leave the manor, unless they open onto a front drive. Anchor: the middle of the wall line.",
			x0: -2.6, y0: -0.2, x1: 2.6, y1: 1.2
		},
		{
			type: "frontDrive", label: "Front drive", round: false,
			description: "The way to the house: gates, an avenue and a circular drive round a cherub fountain, with cars and limousines and a delivery van people can walk into. The front doors then open onto it, and leaving the manor is asked at the gates. It lies outside the map, 60 m wide and 60 m deep. It needs front doors at the same spot, in the map's southernmost wall, and a hall at least 6.8 m high behind them. Anchor: the same as the front doors'.",
			x0: -30, y0: -61, x1: 30, y1: -1
		},
		{
			type: "window", label: "Window", round: false,
			description: "A tall leaded window, 2 m wide, looking out on the grounds and the storm. It needs a free stretch of outside wall and a room at least 6 m high. Its `facing` is the way into the room. Anchor: the middle of the wall's inner face, on a whole meter.",
			x0: -1, y0: -1, x1: 1, y1: .3
		},
		{
			type: "frontDesk", label: "Front desk", round: false,
			description: "Mr. Quill's welcome desk with the Guest Register. Standing south of it and facing north checks in (saves). Place a guest with the hooded_keeper art just north of it.",
			x0: -2.35, y0: -0.7, x1: 2.35, y1: 1.45
		},
		{
			type: "fountain", label: "Fountain", round: true,
			description: "The three-tier marble fountain with running water. Anchor: its center.",
			x0: -1.72, y0: -1.72, x1: 1.72, y1: 1.72
		},
		{
			type: "grandStairs", label: "Grand stairs", round: false,
			description: "Twenty real treads up to a 3.6 m landing, closed with velvet ropes, and the upper doorway. Anchor: the middle of the bottom step.",
			x0: -4.4, y0: -0.6, x1: 4.4, y1: 6.5
		},
		{
			type: "cardTable", label: "Card table", round: false,
			description: "The 2.4 × 1.2 m card table. Facing it from the south, east or west opens the game menu. Anchor: its center.",
			x0: -1.2, y0: -0.6, x1: 1.2, y1: 0.6
		},
		{
			type: "gameTable", label: "Game table", round: false,
			description: "A station for one game at its real size (its `game` picks which, its `facing` turns it). Facing it from the guests' side sits down at that game. Anchor: its center.",
			x0: -1.4, y0: -0.8, x1: 1.4, y1: 0.8
		},
		{
			type: "curvedStairs", label: "Curved twin stairs", round: false,
			description: "Two flights sweeping up a 26 m circle to a 4.5 m landing in the north, with the round wall behind them. Needs a two-story hall 26 m wide whose north wall is 13 m north of the anchor. Anchor: the circle's center.",
			x0: -13, y0: 0, x1: 13, y1: 13
		},
		{
			type: "lift", label: "Lift", round: false,
			description: "A caged lift to the floor above: doors on the east side, and on the north side at the bottom if there's a room there. Anchor: the middle of its 2.6 m platform.",
			x0: -1.3, y0: -1.3, x1: 1.3, y1: 1.3
		},
		{
			type: "dumbwaiter", label: "Dumbwaiter", round: false,
			description: "A wooden car big enough to ride in. It needs a shaft 2 x 2 m: one room that runs from the lowest floor it serves to above the highest. It stops at every room right against the south or east side of the shaft, on any floor, and waits at the one at its own height first. A hatch into a secret room looks like paneling. Anchor: the middle of its shaft.",
			x0: -1, y0: -1, x1: 1, y1: 1
		},
		{
			type: "palm", label: "Potted palm", round: false,
			description: "A palm in a ceramic planter. Anchor: its center.",
			x0: -.44, y0: -.44, x1: .44, y1: .44
		},
		{
			type: "fern", label: "Potted fern", round: false,
			description: "A fern in a ceramic planter. Anchor: its center.",
			x0: -.44, y0: -.44, x1: .44, y1: .44
		},
		{
			type: "gardenChess", label: "Garden chess", round: false,
			description: "A game of chess with knee-high pieces, left in the middle game, for a board of 0.75 m squares (draw the board itself as a flat picture). White plays from the south. Facing it from any side takes over the game or starts a new one. Captured pieces stand in rows up to 4.1 m east and west of the middle. Anchor: the board's center.",
			x0: -3, y0: -3, x1: 3, y1: 3
		},
		{
			type: "target", label: "Archery target", round: false,
			description: "A round target on a wooden stand, facing west down the range. Anchor: the middle of its stand.",
			x0: -.35, y0: -.6, x1: .35, y1: .6
		},
		{
			type: "velvetRope", label: "Velvet rope", round: false,
			description: "A velvet rope on two brass posts, 2.4 m wide, that closes off a doorway in a north or south wall. Walking up to it says that it's closed. Anchor: its middle.",
			x0: -1.2, y0: -.09, x1: 1.2, y1: .09
		},
	];

	public static function get(type:String):Null<FixtureKind> {
		for (k in KINDS) if (k.type == type) return k;
		return null;
	}

	/** Adds a fixture's collision and walkable geometry to the grid map, standing on a floor at height `z`. **/
	public static function furnish(map:GridMap, type:String, ax:Float, ay:Float, z:Float = 0):Void {
		var props = map.props.length, arcs = map.arcs.length, plants = map.plants.length;
		// Everything is measured from the fixture's own floor, then raised with it.
		place(map, type, ax, ay, z);
		if (z == 0) return;
		for (i in props...map.props.length) {
			var p = map.props[i];
			p.baseZ = (p.baseZ == null ? 0 : p.baseZ) + z;
			p.height += z;
		}
		for (i in arcs...map.arcs.length) {
			var a = map.arcs[i];
			a.z0 += z;
			a.z1 += z;
			a.base0 = (a.base0 == null ? 0 : a.base0) + z;
			if (a.base1 != null) a.base1 += z;
		}
		for (i in plants...map.plants.length) map.plants[i].z += z;
	}

	static function place(map:GridMap, type:String, ax:Float, ay:Float, floor:Float):Void {
		function box(x0:Float, y0:Float, x1:Float, y1:Float, top:Float, tex:String, base:Float = 0, solid:Bool = true, ?kind:String) {
			map.props.push({x0: ax + x0, y0: ay + y0, x1: ax + x1, y1: ay + y1, height: top, baseZ: base, topTex: tex, sideTex: tex, solid: solid, kind: kind});
		}
		switch type {
			case "basementStairs":
				var bottom = -3.6;
				for (i in 0...19) {
					var y=i*.3, z=-(i+1)*.18;
					map.props.push({x0:ax-1.5,y0:ay+y,x1:ax+1.5,y1:ay+y+.3,baseZ:bottom,height:z,
						topTex:"basementStair",sideTex:"basementStair",walkable:true,kind:"basementStair"});
					if(i%3==0) for(dx in [-1.4,1.4])
						map.props.push({x0:ax+dx-.045,y0:ay+y+.08,x1:ax+dx+.045,y1:ay+y+.17,baseZ:z,height:z+.92,
							topTex:"basementMetal",sideTex:"basementMetal",solid:false,kind:"basementRail"});
				}
				// Doorposts and lintel mark the change from the carpeted hall.
				for(dx in [-1.58,1.50]) map.props.push({x0:ax+dx,y0:ay-.10,x1:ax+dx+.08,y1:ay+.18,baseZ:0.,height:2.75,
					topTex:"basementMetal",sideTex:"basementMetal",solid:false,kind:"basementDoorFrame"});
				map.props.push({x0:ax-1.58,y0:ay-.10,x1:ax+1.58,y1:ay+.18,baseZ:2.67,height:2.85,
					topTex:"basementMetal",sideTex:"basementMetal",solid:false,kind:"basementDoorFrame"});
			case "fourPosterBed":
				// A single solid footprint includes the four posts; the detailed, closed
				// geometry and all six textured faces are built by FourPosterBed.
				var bed = get(type);
				map.props.push({x0:ax+bed.x0,y0:ay+bed.y0,x1:ax+bed.x1,y1:ay+bed.y1,
					height:2.94,topTex:"banisterWood",sideTex:"banisterWood",hidden:true,kind:"fourPosterBed"});
			case "privateTable":
				map.props.push({x0:ax-3,y0:ay-.7,x1:ax+3,y1:ay+.7,height:.82,topTex:"tableWood",sideTex:"tableWood",hidden:true});
				box(-3,-.7,3,.7,.82,"tableWood",.77,false);
				for(dx in [-2.5,2.5]) for(dy in [-.43,.43]) box(dx-.09,dy-.09,dx+.09,dy+.09,.78,"tableWood");
			case "frontDesk":
				// Broad desk, overhanging marble counter, brass plinth, and the Guest Register.
				box(-2.2, -.6, 2.2, .6, 1.08, "tableWood");
				box(-2.35, -.7, 2.35, .7, 1.16, "stone", 1.08);
				box(-2.25, -.65, 2.25, .65, .10, "brass");
				box(-.35, -.25, .35, .2, 1.20, "ivory", 1.16, false);
				box(-.03, -.26, .03, .21, 1.205, "brass", 1.2, false);
				for (dx in [-1.8, 1.8]) {
					box(dx - .10, -.1, dx + .10, .1, 1.22, "brass", 1.16, false, "dish");
					box(dx - .03, -.03, dx + .03, .03, 1.57, "ivory", 1.22, false, "candle");
					box(dx - .025, -.03, dx + .025, .03, 1.65, "flame", 1.57, false, "flame");
				}
				// The keeper behind the desk has a solid footprint.
				map.props.push({x0: ax - .35, y0: ay + .75, x1: ax + .35, y1: ay + 1.45, height: 2, topTex: "stone", sideTex: "stone", hidden: true});
			case "fountain":
				// Circular collision follows the 3D rim.
				map.props.push({x0: ax - 1.6, y0: ay - 1.6, x1: ax + 1.6, y1: ay + 1.6, height: .5, topTex: "stone", sideTex: "stone", hidden: true,
					collisionRadius: 1.72});
			case "grandStairs":
				// Twenty true treads rise to a 3.6 m landing. Future access only needs rope removal.
				for (i in 0...20) {
					var y = i * .3, z = (i + 1) * .18;
					map.props.push({x0: ax - 4, y0: ay + y, x1: ax + 4, y1: ay + y + .3, height: z, topTex: "stairMarble", sideTex: "stairMarble", walkable: true, kind: "stair"});
					box(-1.75, y, 1.75, y + .3, z + .008, "carpet", z, false);
					// Brass nosings make the individual risers legible from below.
					box(-3.95, y - .012, 3.95, y + .035, z + .012, "brass", z - .025, false);
					for (dx in [-3.88, 3.88]) {
						box(dx - .07, y + .10, dx + .07, y + .20, z + .9, "banisterWood", z, false);
						box(dx - .11, y, dx + .11, y + .3, z + 1, "banisterWood", z + .92, false);
					}
				}
				map.props.push({x0: ax - 4, y0: ay + 6, x1: ax + 4, y1: ay + 6.5, height: 3.6, topTex: "stairMarble", sideTex: "stairMarble", walkable: true, kind: "landing"});
				box(-1.75, 6, 1.75, 6.48, 3.608, "carpet", 3.6, false);
				for (dx in [-3.9, 3.9]) box(dx - .25, -.2, dx + .25, .3, 1.25, "banisterWood");
				rope(map, ax - 4.4, ay - .6, ax + 4.4, ay - .6);
				rope(map, ax - 4.4, ay - .6, ax - 4.4, ay + 6.3);
				rope(map, ax + 4.4, ay - .6, ax + 4.4, ay + 6.3);
			case "velvetRope":
				rope(map, ax - 1.09, ay, ax + 1.09, ay);
			case "curvedStairs":
				CurvedStairs.furnish(map, ax, ay);
			case "palm", "fern":
				// On the floor of the room there. Off the ground floor, a spot on a wall line or a floor's edge can be another storey's.
				var ground = map.floorAt(ax, ay, floor);
				if (floor != 0 && Math.abs(ground - floor) >= Level.SAME_FLOOR) ground = floor;
				Conservatory.planter(map, ax, ay, ground - floor, type == "palm");
			case "target":
				map.props.push({x0: ax - .3, y0: ay - .6, x1: ax + .3, y1: ay + .6, height: 1.9, topTex: "banisterWood", sideTex: "banisterWood", hidden: true});
				for (dy in [-.42, .42]) {
					box(-.02, dy - .035, .05, dy + .035, 1.2, "banisterWood", 0, false);
					box(.25, dy - .035, .32, dy + .035, .9, "banisterWood", 0, false);
					box(-.02, dy - .035, .32, dy + .035, .5, "banisterWood", .43, false);
				}
				box(-.02, -.5, .05, .5, .82, "banisterWood", .74, false);
			case "cardTable":
				map.props.push({x0: ax - 1.2, y0: ay - .6, x1: ax + 1.2, y1: ay + .6, height: 0.9, topTex: "felt", sideTex: "tableWood"});
			case "rouletteTable":
				map.props.push({x0: ax - 1.2, y0: ay - .675, x1: ax + 1.2, y1: ay + .675, height: 0.9, topTex: "felt", sideTex: "tableWood"});
			default:
		}
	}

	static function rope(map:GridMap, x0:Float, y0:Float, x1:Float, y1:Float):Void {
		map.props.push({x0: x0 - .09, y0: y0 - .09, x1: x1 + .09, y1: y1 + .09, height: 1, topTex: "brass", sideTex: "brass", hidden: true, kind: "rope"});
		var length = Math.sqrt((x1 - x0) * (x1 - x0) + (y1 - y0) * (y1 - y0));
		var spans = Std.int(Math.ceil(length / 2.2));
		for (i in 0...spans + 1) {
			var x = x0 + (x1 - x0) * i / spans, y = y0 + (y1 - y0) * i / spans;
			map.props.push({x0: x - .07, y0: y - .07, x1: x + .07, y1: y + .07, height: 1.05, topTex: "brass", sideTex: "brass", solid: false});
		}
		// Short enough that the sag looks like a curve from up close.
		var each = 36, pieces = spans * each;
		for (i in 0...pieces) {
			var a = i / pieces, b = (i + 1) / pieces;
			var z = .92 - .23 * Math.sin(Math.PI * ((i % each) + .5) / each);
			map.props.push({x0: x0 + (x1 - x0) * a - .025, y0: y0 + (y1 - y0) * a - .025, x1: x0 + (x1 - x0) * b + .025, y1: y0 + (y1 - y0) * b + .025,
				height: z + .065, baseZ: z, topTex: "ropeBraid", sideTex: "ropeBraid", solid: false});
		}
	}

	// --- Interaction zones, relative to each fixture's anchor ---

	/** Standing south of the desk and facing it. **/
	public static function atDesk(ax:Float, ay:Float, x:Float, y:Float, yaw:Float):Bool {
		return x > ax - 2.2 && x < ax + 2.2 && y >= ay - 3.1 && y < ay - .7 && Math.sin(yaw) > 0.55;
	}

	/** At the doors, just inside the wall. **/
	public static function atDoor(ax:Float, ay:Float, x:Float, y:Float):Bool {
		return x > ax - 2 && x < ax + 2 && y < ay + 1.2 && y >= ay;
	}

	/** Far enough from the doors that walking back up to them asks again. **/
	public static function awayFromDoor(ax:Float, ay:Float, x:Float, y:Float):Bool {
		return y > ay + 1.9 || x < ax - 2.5 || x > ax + 2.5;
	}

	/** In front of the roped-off stairs. **/
	public static function belowStairs(ax:Float, ay:Float, x:Float, y:Float):Bool {
		return y > ay - 1.9 && y < ay && x > ax - 5 && x < ax + 5;
	}

	/** Up against a velvet rope and facing it, from either side. **/
	public static function atRope(ax:Float, ay:Float, x:Float, y:Float, yaw:Float):Bool
		return Math.abs(x - ax) < 1.8 && Math.abs(y - ay) < 1.6 && Math.sin(yaw) * (ay - y) > .45 * Math.abs(ay - y);

	/**
		At the Private Party table's empty chair (1.7 m south of its center) and
		facing the table: the multiplayer seat (§13.13).
	**/
	public static function atPrivateSeat(ax:Float, ay:Float, x:Float, y:Float, yaw:Float):Bool {
		var sx = ax, sy = ay - 1.7;
		if ((x - sx) * (x - sx) + (y - sy) * (y - sy) > 0.9 * 0.9) return false;
		// Facing north, toward the table, within about 55 degrees.
		return Math.sin(yaw) > 0.57;
	}

	/** Standing at the table on the guests' side (the dealer works the north side) and facing it. **/
	public static function atTable(ax:Float, ay:Float, x:Float, y:Float, yaw:Float):Bool {
		var x0 = ax - 1.2, x1 = ax + 1.2, y0 = ay - .6, y1 = ay + .6;
		if (y > y1) return false;
		var dx = Math.max(x0 - x, Math.max(0, x - x1));
		var dy = Math.max(y0 - y, Math.max(0, y - y1));
		if (dx * dx + dy * dy > 1.0) return false;
		// Facing the table's center, within about 55 degrees.
		var tx = ax - x, ty = ay - y, len = Math.sqrt(tx * tx + ty * ty);
		if (len < 1e-6) return true;
		return (Math.cos(yaw) * tx + Math.sin(yaw) * ty) / len > 0.57;
	}
}
