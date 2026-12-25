// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import utest.Assert;
import world.Lightning.StormClock;
import world.Lightning.Strike;
import world.Lightning.StrikeKind;

/** The storm's timing, where its light gets in and how it sounds from each room. **/
class StormTest extends utest.Test {
	static function rng():rng.IRng return new rng.Xoshiro128ss(1, 2, 3, 4);

	static final KINDS:Array<StrikeKind> = [Near, Middle, Crawler, Sheet];

	/** When the light rises after a fall, in a storm played at the given frame times. **/
	static function flashes(seconds:Float, frame:Int -> Float):Array<Float> {
		var r = rng(), clock = new StormClock(r), strike:Null<Strike> = null, age = 0., now = 0., at = [], low = 0., high = 0., rising = false, i = 0;
		while (now < seconds) {
			var dt = frame(i++);
			now += dt;
			age += dt;
			var kind = clock.update(dt);
			if (kind != null) {
				strike = new Strike(kind, 0, r);
				age = 0;
			}
			// Any swing of a twentieth of full brightness counts, half of what the accessibility rules call a flash.
			var light = strike == null ? 0. : strike.light(age);
			if (rising) {
				high = Math.max(high, light);
				if (light < high - .05) {
					rising = false;
					low = light;
				}
			} else {
				low = Math.min(low, light);
				if (light > low + .05) {
					rising = true;
					high = light;
					at.push(now);
				}
			}
		}
		return at;
	}

	function testNoSecondHasMoreThanThreeFlashes() {
		var uneven = [1 / 144, 1 / 144, .1, 1 / 30, 1 / 60, .05];
		for (frame in [_ -> 1 / 240, _ -> 1 / 60, _ -> 1 / 24, i -> uneven[i % uneven.length]]) {
			var at = flashes(3000, frame), most = 0;
			Assert.isTrue(at.length > 150);
			for (i in 0...at.length) {
				var n = 0;
				while (i + n < at.length && at[i + n] - at[i] <= 1) n++;
				if (n > most) most = n;
			}
			Assert.isTrue(most > 1 && most <= 3, '$most flashes in a second');
		}
		// After a stall the storm can run up to six times too fast for a second, and even then only one strike may fit.
		Assert.isTrue(StormClock.MIN_GAP > 7);
		var r = rng();
		for (kind in KINDS) for (_ in 0...300) Assert.isTrue(new Strike(kind, 0, r).over(4));
	}

	function testLightSpikesThenFades() {
		var s = new Strike(Near, 0, rng());
		Assert.equals(0., s.light(-.1));
		Assert.isTrue(s.light(Strike.LEADER * .9) < .2);
		Assert.floatEquals(1, s.light(Strike.LEADER));
		for (i in 0...400) Assert.isTrue(s.light(i * .01) >= 0 && s.light(i * .01) <= 1);
		Assert.floatEquals(0, s.leader(0));
		Assert.floatEquals(1, s.leader(1));
	}

	function testThunderFollowsAtTheSpeedOfSound() {
		var r = rng(), near = new Strike(Near, 0, r), middle = new Strike(Middle, 0, r), sheet = new Strike(Sheet, 0, r);
		Assert.floatEquals(near.distance / 343, near.thunderDelay);
		Assert.isTrue(near.thunderDelay < 1.3);
		Assert.isTrue(middle.thunderDelay > near.thunderDelay && sheet.thunderDelay > middle.thunderDelay);
	}

	function testStormClock() {
		var clock = new StormClock(rng()), gap = 0., seen = new Map<Int, Int>(), last:Null<StrikeKind> = null;
		for (_ in 0...200000) {
			gap += .05;
			var kind = clock.update(.05);
			if (kind == null) continue;
			Assert.isTrue(gap <= StormClock.MAX_GAP + .1);
			if (last != null) Assert.isTrue(gap >= StormClock.MIN_GAP - .1);
			Assert.isFalse(kind == Near && last == Near);
			seen.set(kind, (seen.exists(kind) ? seen.get(kind) : 0) + 1);
			last = kind;
			gap = 0;
		}
		for (kind in KINDS) Assert.isTrue(seen.exists(kind));
	}

	static function manor():GridMap {
		#if sys
		return new Level(MapData.parse(sys.io.File.getContent("res/maps/manor.json"))).map;
		#else
		return new Level(MapData.parse(haxe.Resource.getString("manor"))).map;
		#end
	}

	/** Whether light from one direction lands on a point. **/
	static function lit(map:GridMap, x:Float, y:Float, z:Float, azimuthDeg:Float, riseDeg:Float):Bool {
		var a = azimuthDeg * Math.PI / 180, e = riseDeg * Math.PI / 180;
		return StormLight.reaches(map, x, y, z, Math.cos(a) * Math.cos(e), Math.sin(a) * Math.cos(e), Math.sin(e));
	}

	function testWhereLightningShinesInTheManor() {
		var map = manor(), o = StormLight.openings(map);
		// Four hall windows, then the Conservatory's roof and two outer walls, and its glass above the house to the west and north.
		Assert.equals("0,0,0,0,1,1,1,1,1", [for (n in o) n.glass ? 1 : 0].join(","));
		Assert.equals("2,0,1", [for (n in o.slice(4, 7)) n.axis].join(","));
		Assert.isTrue(o[5].at == 63 && o[6].at == 3);
		for (n in o.slice(7)) Assert.isTrue((n.axis == 0 ? n.at == 49 : n.at == 19) && n.b0 > 3 && n.b1 == 7);
		Assert.isTrue(o.length <= StormLight.MAX_OPENINGS);
		// The hall: just inside a window with the strike to the south, but not from the north or beside the window.
		Assert.isTrue(lit(map, 29, 4, 0, -90, 40));
		Assert.isFalse(lit(map, 29, 4, 0, 90, 40));
		Assert.isFalse(lit(map, 33, 4, 0, -90, 40));
		// The Conservatory: through its walls and its roof, but not through the house beside it.
		Assert.isTrue(lit(map, 60, 10, 0, -60, 30));
		Assert.isTrue(lit(map, 58, 10, 0, 180, 60));
		Assert.isFalse(lit(map, 50, 10, 0, 180, 20));
		// Rooms with no view of the sky.
		Assert.isFalse(lit(map, 33, 27, 0, -90, 30));
		Assert.isFalse(lit(map, 56, 25, 0, -90, 30));
	}

	/** Whether any lightning gets to a point. **/
	static function shines(map:GridMap, x:Float, y:Float, z:Float):Bool return StormLight.openingsAt(map, x, y, z) != 0;

	function testWhichRoomsLightningReaches() {
		var map = manor();
		Assert.isTrue(shines(map, 33, 10, 1) && shines(map, 33, 10, 7.9) && shines(map, 56, 10, 6.9));
		// Every corner of the hall and the Conservatory, each by its own openings only.
		for (y in 0...map.height) for (x in 0...map.width) {
			var room = map.sectorAt(x, y), bits = StormLight.openingsAt(map, x + .5, y + .5, 1);
			if (room == null) continue;
			if (room.name == "Entrance Hall") Assert.isTrue(bits > 0 && bits < 16, 'hall $x,$y: $bits');
			else if (room.name == "Conservatory") Assert.equals(31 << 4, bits);
			else Assert.equals(0, bits);
		}
		// The windows' frames stand in the wall in front of the hall.
		Assert.isTrue(shines(map, 29, .8, 3));
		// The kitchen sits inside the hall's outline; the basement and the bedrooms have no view out.
		Assert.isFalse(shines(map, 25, 17, 1) || shines(map, 9, 45, -2) || shines(map, 3, 8, 1) || shines(map, 33, 27, 1));
		// Nor do the walls around the kitchen flash, the ones it shares with the hall included.
		var kitchen = map.sectorAt(25, 17), walls = 0, flashing = 0;
		for (y in 1...map.height - 1) for (x in 1...map.width - 1) {
			var beside = false;
			for (dy in -1...2) for (dx in -1...2) if (map.sectorAt(x + dx, y + dy) == kitchen) beside = true;
			if (map.sectorAt(x, y) != null || !beside) continue;
			walls++;
			if (shines(map, x, y, 1)) flashing++;
		}
		Assert.isTrue(walls > 0);
		Assert.equals(0, flashing);
	}

	static function room(key:String, name:String, ceil:Float, glass = false):MapData.SectorDef
		return {key: key, name: name, floorZ: 0., ceilZ: ceil, floorTex: "parquet", ceilTex: glass ? "glass" : "coffer", wallTex: glass ? "glass" : "damask",
			upperTex: glass ? "glass" : "damaskUpper", shade: 8.};

	/** Rows with rooms painted in from the south-west corner: key, then x0, y0, x1, y1 (cells x0 up to but not including x1). **/
	static function plan(width:Int, height:Int, rooms:Array<{k:String, x0:Int, y0:Int, x1:Int, y1:Int}>):Array<String>
		return [for (r in 0...height) [for (x in 0...width) {
			var y = height - 1 - r, key = "#";
			for (o in rooms) if (x >= o.x0 && x < o.x1 && y >= o.y0 && y < o.y1) key = o.k;
			key;
		}].join("")];

	static function house(width:Int, height:Int, sectors:Array<MapData.SectorDef>, rows:Array<String>, doors:Int, ?floors:Array<MapData.FloorDef>):GridMap {
		var m = MapData.blank("House", width, height);
		m.sectors = sectors;
		m.rows = rows;
		if (floors != null) m.floors = floors;
		m.fixtures = [{type: "frontDoors", x: doors, y: 1}];
		m.start = {x: doors, y: 4, facing: 90};
		return new Level(m).map;
	}

	function testLightningStaysOnItsOwnFloor() {
		var all = (k:String) -> plan(26, 12, [{k: k, x0: 1, y0: 1, x1: 25, y1: 11}]);
		var map = house(26, 12, [room("a", "Hall", 7), room("c", "Cellar", 3), room("u", "Attic", 3)], all("a"), 13,
			[{level: -1, name: "Basement", elevation: -3.5, rows: all("c")}, {level: 1, name: "First floor", elevation: 7.5, rows: all("u")}]);
		Assert.equals(4, StormLight.openings(map).length);
		Assert.isTrue(shines(map, 13, 6, .1) && shines(map, 13, 6, 6.9) && shines(map, 9, .8, 3));
		Assert.isFalse(shines(map, 13, 6, -.6) || shines(map, 13, 6, 7.6) || shines(map, 9, .8, -2));
		// Someone in the cellar hears less than someone upstairs, under the roof.
		var o = StormLight.openings(map);
		Assert.isTrue(StormMix.at(map, o, 13, 10, -3.5).indoors < StormMix.at(map, o, 13, 10, 7.5).indoors);
	}

	/** Two glass wings with a taller hall between them. **/
	static function wings():GridMap
		return house(48, 20, [room("a", "Hall", 8), room("v", "Conservatory", 7, true)], plan(48, 20,
			[{k: "v", x0: 2, y0: 3, x1: 12, y1: 16}, {k: "a", x0: 14, y0: 1, x1: 34, y1: 18}, {k: "v", x0: 36, y0: 3, x1: 46, y1: 16}]), 24);

	/** Neither wing's roof may light the hall. **/
	function testGlassWingsLeaveTheHallBetweenThemAlone() {
		var map = wings();
		Assert.equals(2, StormLight.glassRooms(map).length);
		for (n in StormLight.openings(map)) if (n.axis == 2) Assert.equals(10., n.a1 - n.a0);
		for (y in 1...18) for (x in 14...34) Assert.isTrue(StormLight.openingsAt(map, x + .5, y + .5, 1) < 16);
		Assert.isFalse(lit(map, 24, 14, 0, 0, 40));
		Assert.isTrue(lit(map, 41, 9, 0, 0, 40) && lit(map, 7, 9, 0, 180, 40));
		// Rain falls on the wings' roofs, not through the hall's.
		Assert.floatEquals(8.2, RainShelter.base(map, 24, 9));
	}

	/** An L-shaped glass room round a corner of the hall. **/
	static function corner():GridMap
		return house(40, 30, [room("a", "Hall", 8), room("v", "Conservatory", 7, true)], plan(40, 30,
			[{k: "a", x0: 2, y0: 1, x1: 22, y1: 16}, {k: "v", x0: 24, y0: 3, x1: 34, y1: 28}, {k: "v", x0: 4, y0: 18, x1: 34, y1: 28}]), 12);

	function testGlassRoundACorner() {
		var map = corner();
		Assert.equals(1, StormLight.glassRooms(map).length);
		var roofs = [for (n in StormLight.openings(map)) if (n.axis == 2) n];
		Assert.equals(2, roofs.length);
		// No roof over the hall, and its floor only takes light from its own windows.
		for (r in roofs) Assert.isFalse(r.a0 < 22 && r.b0 < 16);
		Assert.isFalse(lit(map, 12, 12, 0, 45, 40) || lit(map, 20, 14, 0, 0, 30));
		Assert.isTrue(lit(map, 29, 8, 0, 0, 40) && lit(map, 8, 23, 0, 90, 40));
	}

	/** A cellar under the grounds doesn't stand in front of the glass above it. **/
	function testCellarDoesNotBlockTheView() {
		var glass = room("v", "Sun Room", 3.6, true);
		glass.ceilTex = "coffer";
		var map = house(52, 24, [room("a", "Hall", 7), glass, room("c", "Cellar", 3), room("u", "Bedroom", 3)], plan(52, 24,
			[{k: "a", x0: 1, y0: 1, x1: 21, y1: 20}, {k: "v", x0: 23, y0: 8, x1: 37, y1: 18}]), 10,
			[{level: -1, name: "Basement", elevation: -3.6, rows: plan(52, 24, [{k: "c", x0: 2, y0: 2, x1: 50, y1: 22}])},
			{level: 1, name: "First floor", elevation: 3.6, rows: plan(52, 24, [{k: "u", x0: 23, y0: 8, x1: 37, y1: 18}])}]);
		Assert.equals(3, Lambda.count(StormLight.openings(map), n -> n.glass));
		Assert.isTrue(shines(map, 30, 13, .05) && shines(map, 30, 13, 3.55));
		// The bedroom's floor lies right on the glass room's ceiling, and stays dark.
		Assert.isFalse(shines(map, 30, 13, 3.65) || shines(map, 30, 13, -.7));
	}

	/** Rooms painted with one room type are still separate rooms, and a doorway only lets light straight through. **/
	function testWallsStopLightBetweenRoomsOfOneType() {
		var rooms = [{k: "a", x0: 1, y0: 1, x1: 25, y1: 8}, {k: "a", x0: 26, y0: 1, x1: 39, y1: 8}];
		var apart = house(40, 10, [room("a", "Parlour", 6)], plan(40, 10, rooms), 13);
		for (y in 1...8) for (x in 26...39) Assert.isFalse(shines(apart, x + .5, y + .5, 1));
		rooms.push({k: "a", x0: 25, y0: 6, x1: 26, y1: 7});
		var joined = house(40, 10, [room("a", "Parlour", 6)], plan(40, 10, rooms), 13);
		Assert.isTrue(shines(joined, 13, 4, 1) && shines(joined, 25.5, 6.5, 1));
		Assert.isFalse(shines(joined, 30, 1.5, 1) || shines(joined, 38, 2, 1));
	}

	/** Two room types with one name, side by side: one room, dark where its windows are out of sight. **/
	function testRoomOfTwoTypes() {
		var map = house(40, 26, [room("a", "Hall", 7), room("b", "Hall", 3.5)], plan(40, 26,
			[{k: "a", x0: 10, y0: 1, x1: 30, y1: 12}, {k: "b", x0: 24, y0: 8, x1: 36, y1: 24}]), 20);
		Assert.isTrue(shines(map, 20, 6, 1) && shines(map, 26, 10, 1));
		Assert.isFalse(lit(map, 34, 20, 0, -90, 35) || lit(map, 34, 20, 0, 90, 35) || shines(map, 35.5, 9, 1));
	}

	/** A glass room upstairs has its own light, and the library under it none. **/
	function testGlassRoomUpstairs() {
		var map = house(40, 24, [room("a", "Hall", 7), room("l", "Library", 3.3), room("v", "Winter Garden", 4, true)], plan(40, 24,
			[{k: "a", x0: 1, y0: 1, x1: 21, y1: 20}, {k: "l", x0: 23, y0: 8, x1: 37, y1: 18}]), 10,
			[{level: 1, name: "First floor", elevation: 7.2, rows: plan(40, 24, [{k: "v", x0: 23, y0: 8, x1: 37, y1: 18}])}]);
		Assert.isTrue(shines(map, 30, 13, 8) && lit(map, 30, 13, 7.2, 0, 60));
		Assert.isFalse(shines(map, 30, 13, 1));
		Assert.floatEquals(11.4, RainShelter.base(map, 30, 13));
	}

	/** Glass that rises above the rooms around it lets light in over their roofs. **/
	static function tower():GridMap {
		var v = room("v", "Lantern Room", 7, true);
		v.ceilTex = "coffer";
		return house(40, 40, [room("a", "Hall", 7), room("b", "Bedrooms", 3), v], plan(40, 40, [{k: "a", x0: 1, y0: 1, x1: 21, y1: 5}, {k: "b", x0: 8, y0: 8, x1: 34, y1: 34},
			{k: "#", x0: 13, y0: 13, x1: 29, y1: 29}, {k: "v", x0: 14, y0: 14, x1: 28, y1: 28}]), 10);
	}

	/** A papered room with a glass roof. **/
	static function studio():GridMap {
		var s = room("s", "Studio", 5);
		s.ceilTex = "glass";
		return house(40, 24, [room("a", "Hall", 7), s], plan(40, 24, [{k: "a", x0: 1, y0: 1, x1: 21, y1: 20}, {k: "s", x0: 23, y0: 5, x1: 37, y1: 19}]), 10);
	}

	/** A tall glass room that opens into a lower part with a solid ceiling. **/
	static function alcove():GridMap {
		var low = room("w", "Conservatory", 4.1, true);
		low.ceilTex = "coffer";
		return house(44, 30, [room("a", "Hall", 7), room("v", "Conservatory", 7, true), low], plan(44, 30, [{k: "a", x0: 1, y0: 1, x1: 21, y1: 20},
			{k: "v", x0: 23, y0: 3, x1: 41, y1: 19}, {k: "w", x0: 23, y0: 19, x1: 41, y1: 23}]), 10);
	}

	/** Two glass storeys joined by a well, or by a balcony along one side. **/
	static function storeys(balcony:Bool):GridMap {
		var low = room("w", "Conservatory", 3.2, true), well = room("v", "Conservatory", 7, true);
		low.ceilTex = "coffer";
		var open = balcony ? {k: "v", x0: 23, y0: 4, x1: 47, y1: 20} : {k: "v", x0: 33, y0: 14, x1: 37, y1: 18}, all = {k: "w", x0: 23, y0: 4, x1: 47, y1: 28};
		return house(50, 32, [room("a", "Hall", 7), low, well, room("u", "Upper Conservatory", 3.5, true)], plan(50, 32, [{k: "a", x0: 1, y0: 1, x1: 21, y1: 20}, all, open]), 10,
			[{level: 1, name: "First floor", elevation: 3.5, rows: plan(50, 32, [{k: "u", x0: all.x0, y0: all.y0, x1: all.x1, y1: all.y1}, {k: ".", x0: open.x0, y0: open.y0, x1: open.x1, y1: open.y1}])}]);
	}

	/** Follows light back from a point in small steps, through rooms, windows and glass, to see whether it comes from the sky. **/
	static function fromSky(map:GridMap, x:Float, y:Float, z:Float, dx:Float, dy:Float, dz:Float):Bool {
		function holding(z:Float) return Lambda.find(map.stackAt(Math.floor(x), Math.floor(y)), s -> z >= s.floorZ && z < s.ceilZ);
		var room = holding(z);
		while (z < 30) {
			x += dx * .03;
			y += dy * .03;
			z += dz * .03;
			var now = holding(z);
			if (room == null) {
				// Outside already: the rest of the house can still be in the way.
				if (now != null) return false;
			} else if (now == null) {
				var window = Lambda.exists(map.windows, w -> Math.abs(y - w.y) < .05 && x > w.x0 && x < w.x1 && z > w.bottom && z < w.top);
				if (!window && (z >= room.ceilZ ? room.ceilTex != "glass" : room.wallTex != "glass" || z < room.floorZ + .35)) return false;
			} else if (now != room && now.floorZ > z - .05) return false;
			room = now;
		}
		return true;
	}

	/** Compares the light on random spots of some rooms with rays followed one by one. **/
	function follows(name:String, map:GridMap, rooms:Array<String>, ?pos:haxe.PosInfos) {
		var r = rng(), spots = 0, sky = 0, leaks = 0, missing = 0;
		while (spots < #if js 3000 #else 500 #end) {
			var x = r.nextFloat() * map.width, y = r.nextFloat() * map.height, stack = map.stackAt(Math.floor(x), Math.floor(y));
			if (stack.length == 0) continue;
			var s = stack[r.below(stack.length)];
			if (rooms.indexOf(s.name) < 0) continue;
			spots++;
			var z = s.floorZ + (r.below(2) == 0 ? .01 : r.nextFloat() * (s.ceilZ - s.floorZ - .1)), a = r.nextFloat() * Math.PI * 2, e = .5 + r.nextFloat() * .45;
			var dx = Math.cos(a) * Math.cos(e), dy = Math.sin(a) * Math.cos(e), dz = Math.sin(e);
			var truth = fromSky(map, x, y, z, dx, dy, dz), told = StormLight.reaches(map, x, y, z, dx, dy, dz);
			if (truth) sky++;
			if (told && !truth) leaks++;
			if (truth && !told) missing++;
		}
		#if stormreport
		trace('$name: $sky of $spots spots see the sky, $leaks lit wrongly, $missing dark wrongly');
		#end
		Assert.isTrue(sky > spots / 10, '$name: only $sky spots see the sky', pos);
		Assert.isTrue(leaks <= spots * .05, '$name: $leaks of $spots spots lit wrongly', pos);
		Assert.isTrue(missing <= spots * .05, '$name: $missing of $spots spots dark wrongly', pos);
	}

	function testLightFollowsRaysThroughTheHouse() {
		follows("manor", manor(), ["Entrance Hall", "Conservatory"]);
		follows("wings", wings(), ["Hall", "Conservatory"]);
		follows("corner", corner(), ["Hall", "Conservatory"]);
		follows("tower", tower(), ["Lantern Room"]);
		follows("studio", studio(), ["Studio"]);
		follows("alcove", alcove(), ["Conservatory"]);
		follows("well", storeys(false), ["Conservatory", "Upper Conservatory"]);
		follows("balcony", storeys(true), ["Conservatory", "Upper Conservatory"]);
	}

	/** Nothing shines through a solid floor, however the storeys are joined. **/
	function testFloorsStopLight() {
		var well = storeys(false);
		Assert.equals(1, StormLight.glassRooms(well).length);
		Assert.isTrue(StormLight.openings(well).length <= StormLight.MAX_OPENINGS);
		// Many meters from the well, light from the south only comes through the storey's own wall.
		Assert.isFalse(lit(well, 27.3, 20.3, 0, -90, 40) || lit(well, 43.3, 20.3, 0, -90, 40));
		Assert.isTrue(lit(well, 27.3, 20.3, 3.5, -90, 40) && lit(well, 35, 16, 0, -90, 70));
		// From a balcony, up over the rail.
		Assert.isTrue(lit(storeys(true), 35, 21, 4, -90, 20));
	}

	#if js
	/** Even the largest map with glass all round has to load at once. **/
	function testLargeMapsLoadQuickly() {
		var map = house(128, 128, [room("a", "Hall", 7), room("v", "Conservatory", 7, true)], plan(128, 128, [{k: "a", x0: 1, y0: 1, x1: 127, y1: 10}, {k: "v", x0: 1, y0: 12, x1: 127, y1: 127},
			{k: "#", x0: 4, y0: 15, x1: 124, y1: 124}, {k: "v", x0: 5, y0: 16, x1: 123, y1: 123}, {k: "v", x0: 60, y0: 15, x1: 61, y1: 16}]), 64);
		var before = haxe.Timer.stamp();
		Assert.isTrue(StormLight.openings(map).length > 4);
		var took = haxe.Timer.stamp() - before;
		Assert.isTrue(took < 2, 'took $took s');
	}
	#end

	function testPillarsThatCastShadows() {
		var map = manor(), posts = StormLight.posts(map);
		// The seven down the sides of the hall, not the shelves, lamps or counters.
		Assert.equals(7, posts.length);
		for (p in posts) Assert.isTrue(p.top > 6 && p.radius < .3 && (p.x < 24 || p.x > 42));
	}

	function testClockWaitsAfterAStrikeOutOfTurn() {
		var clock = new StormClock(rng(), .5);
		clock.postpone();
		for (_ in 0...95) Assert.isNull(clock.update(.1));
	}

	function testHowTheManorSounds() {
		var map = manor(), o = StormLight.openings(map);
		var outside = StormMix.at(map, o, 33, -4, 0), glass = StormMix.at(map, o, 56, 10, 0), window = StormMix.at(map, o, 29, 3, 0);
		var stairs = StormMix.at(map, o, 33, 19, 0), rotunda = StormMix.at(map, o, 33, 28, 0), basement = StormMix.at(map, o, 9, 48, -3.6);
		Assert.equals(1., outside.open);
		Assert.equals(1., glass.glass);
		Assert.equals(0., window.open);
		Assert.isTrue(window.indoors > stairs.indoors && stairs.indoors >= rotunda.indoors && rotunda.indoors > basement.indoors);
		Assert.isTrue(basement.indoors > 0);
		Assert.isTrue(outside.clarity > glass.clarity && glass.clarity > window.clarity && window.clarity > rotunda.clarity && rotunda.clarity > basement.clarity);
	}

	function testMixFollowsThePlayerSmoothly() {
		var map = manor(), o = StormLight.openings(map), mix = new StormMix(), before = 0.;
		for (_ in 0...120) {
			mix.update(1 / 60, map, o, 56, 10, 0);
			Assert.isTrue(mix.glass >= before && mix.glass - before < .1);
			before = mix.glass;
		}
		Assert.isTrue(mix.glass > .99);
	}
}
