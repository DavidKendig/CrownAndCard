// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import utest.Assert;
import world.Lightning.StormClock;
import world.Lightning.Strike;
import world.Lightning.StrikeKind;
import world.StormLight.StormOpening;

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

	static function manor(name:String):GridMap {
		#if sys
		return new Level(MapData.parse(sys.io.File.getContent('res/maps/$name.json'))).map;
		#else
		return new Level(MapData.parse(haxe.Resource.getString(name))).map;
		#end
	}

	/** Whether light from one direction lands on a point. **/
	static function lit(openings:Array<StormOpening>, x:Float, y:Float, z:Float, azimuthDeg:Float, riseDeg:Float):Bool {
		var a = azimuthDeg * Math.PI / 180, e = riseDeg * Math.PI / 180;
		for (o in openings) if (StormLight.reaches(o, x, y, z, Math.cos(a) * Math.cos(e), Math.sin(a) * Math.cos(e), Math.sin(e))) return true;
		return false;
	}

	function testWhereLightningShinesInTheManor() {
		var o = StormLight.openings(manor("manor"));
		// The hall's windows in two pairs, the ballroom's in three rows, two glass walls and a roof, three open sides of the pavilion, and the Dining Hall's row.
		Assert.equals(12, o.length);
		Assert.equals(0, StormLight.leftOut(manor("manor")).length);
		Assert.isTrue(o.length <= StormLight.MAX_OPENINGS);
		// The hall: just inside a window with the strike to the south, but not from the north or beside the window.
		Assert.isTrue(lit(o, 49, 4, 0, -90, 40));
		Assert.isFalse(lit(o, 49, 4, 0, 90, 40));
		Assert.isFalse(lit(o, 53, 4, 0, -90, 40));
		// The conservatory: through its walls and its roof, but not through the house beside it.
		Assert.isTrue(lit(o, 80, 12, 0, -60, 30));
		Assert.isTrue(lit(o, 80, 12, 0, 180, 60));
		Assert.isFalse(lit(o, 70, 12, 0, 180, 20));
		// Under the balcony along its north side, only through the walls.
		Assert.isFalse(lit(o, 82, 22.5, 0, 0, 40));
		// The pavilion: from the garden, but not through its own roof.
		Assert.isTrue(lit(o, 53, 70, 0, 90, 35));
		Assert.isFalse(lit(o, 53, 68, 0, 90, 80));
		// The ballroom: through every window of the long row, but not the wall between two, and from the west too.
		for (i in 0...9) Assert.isTrue(lit(o, 3.5 + i * 4, 3, 0, -90, 40));
		for (i in 0...8) Assert.isFalse(lit(o, 5 + i * 4, 3, 0, -90, 40));
		for (y in [4, 10, 21]) Assert.isTrue(lit(o, 4, y, 0, 180, 40));
		for (y in [7, 15.5, 18]) Assert.isFalse(lit(o, 4, y, 0, 180, 40));
		Assert.isFalse(lit(o, 20, 10, 0, 0, 40));
		// The Dining Hall: from the north through the glass of all six painted windows, but not the wall between two or from across the house.
		for (i in 0...6) Assert.isTrue(lit(o, 17.3 + i * 6, 59, 0, 90, 40));
		for (i in 0...5) Assert.isFalse(lit(o, 20 + i * 6, 59, 0, 90, 40));
		Assert.isFalse(lit(o, 17.3, 61.94, 2, -90, 30));
		// Rooms with no view of the sky.
		Assert.isFalse(lit(o, 30, 40, 0, -90, 30));
	}

	/** A room 16 m by 12 m with a picture on a wall: on its north side unless told otherwise. **/
	static function hung(art:String, x = 8., y = 10.95, facing = 270., flat = false, beyond = "#"):Level {
		var m = MapData.blank("Hall", 16, 20);
		m.sectors[0].ceilZ = 8;
		// The first row is the north edge: grounds, or a room beyond the wall, then the wall and the hall.
		var garden = Reflect.copy(m.sectors[0]);
		garden.key = "g";
		garden.name = "Garden";
		garden.wallTex = beyond == "glass" || beyond == "open" ? beyond : m.sectors[0].wallTex;
		m.sectors.push(garden);
		var inside = m.sectors[0].key;
		m.rows = [for (row in 0...20) [for (x in 0...16) {
			var y = 19 - row;
			x == 0 || x == 15 || y == 0 || y == 19 ? "#" : y < 11 ? inside : y > 12 && beyond != "#" ? "g" : "#";
		}].join("")];
		m.decals = [{art: art, x: x, y: y, z: 1.2, w: 1.8, h: 3.6, facing: facing, flat: flat}];
		return new Level(m);
	}

	function testPaintedWindows() {
		var w = hung("window").map.paintedWindows;
		Assert.equals(1, w.length);
		Assert.isTrue(w[0].axis == 1 && w[0].inward == -1);
		// It's the glass that counts, not the curtains, and it lies just behind the picture.
		Assert.isTrue(w[0].a0 > 7.2 && w[0].a1 < 8.8 && w[0].bottom > 1.2 && w[0].top < 4.8);
		Assert.isTrue(w[0].at > 10.95 && w[0].at < 11.2);
		// Other pictures, pictures lying down and ones at an angle aren't windows.
		Assert.equals(0, hung("portrait-1").map.paintedWindows.length);
		Assert.equals(0, hung("window", 8, 10.95, 270, true).map.paintedWindows.length);
		Assert.equals(0, hung("window", 8, 10.95, 250).map.paintedWindows.length);
		// Behind the wall: open ground or an open-sided room, but not a room of the house.
		Assert.equals(1, hung("window", 8, 10.95, 270, false, "open").map.paintedWindows.length);
		Assert.equals(0, hung("window", 8, 10.95, 270, false, "house").map.paintedWindows.length);
		// Not in the middle of the room either.
		Assert.equals(0, hung("window", 8, 6).map.paintedWindows.length);
		// Nor one that's too small to let anything in, or in a room under the ground.
		var buried = hung("window").data;
		buried.sectors[0].floorZ = -4;
		buried.sectors[0].ceilZ = -.5;
		buried.decals[0].z = -3.5;
		buried.decals[0].h = 2.5;
		Assert.equals(0, new Level(buried).map.paintedWindows.length);
		var thin = hung("window").data;
		thin.decals[0].w = 0;
		Assert.equals(0, new Level(thin).map.paintedWindows.length);
		// Even with no other window, there's a storm to see.
		Assert.isTrue(hung("window").hasStorm());
		Assert.isFalse(hung("portrait-1").hasStorm());
		// On the other walls, each looks into the room.
		var west = hung("window", 1.05, 5, 0).map.paintedWindows[0], east = hung("window", 14.95, 5, 180).map.paintedWindows[0], south = hung("window", 8, 1.05, 90).map.paintedWindows[0];
		Assert.isTrue(west.axis == 0 && west.inward == 1 && east.axis == 0 && east.inward == -1 && south.axis == 1 && south.inward == 1);
		// A wide one beside a narrow one lets in light across all its glass, and the same one twice changes nothing.
		var pair = hung("window", 4).data;
		pair.decals.push({art: "window", x: 10, y: 10.95, z: 1.2, w: 3.6, h: 3.6, facing: 270});
		for (_ in 0...2) {
			var o = StormLight.openings(new Level(pair).map);
			Assert.equals(2, o.length);
			for (x in [3.6, 4.4, 9., 11.]) Assert.isTrue(lit(o, x, 8, 0, 90, 40));
			for (x in [3.2, 4.8, 6., 8.6, 11.4]) Assert.isFalse(lit(o, x, 8, 0, 90, 40));
			pair.decals = pair.decals.concat([for (d in pair.decals) Reflect.copy(d)]);
		}
		// With too many windows, the painted ones go dark first.
		var m = MapData.blank("Hall", 200, 12);
		m.sectors[0].ceilZ = 8;
		for (i in 0...StormLight.MAX_OPENINGS) m.fixtures.push({type: "window", x: 4 + i * 11, y: 1, facing: 90});
		m.decals = [for (i in 0...3) {art: "window", x: 20. + i * 5, y: 10.95, z: 1.2, w: 1.8, h: 3.6, facing: 270.}];
		var many = new Level(m).map;
		Assert.equals(3, many.paintedWindows.length);
		Assert.equals(1, StormLight.leftOut(many).length);
		Assert.equals(0, StormLight.openings(many).filter(o -> o.at > 10).length);
	}

	function testRainStopsAtEveryRoof() {
		var map = manor("manor");
		for (y in 0...map.height) for (x in 0...map.width) {
			var roof = 0.;
			for (room in map.stackAt(x, y)) roof = Math.max(roof, room.ceilZ);
			if (roof > 0) Assert.isTrue(RainShelter.base(map, x + .5, y + .5) > roof, 'rain in $x, $y');
		}
		// Out in the garden it falls to the ground.
		Assert.equals(0., RainShelter.base(map, 20.5, 70.5));
	}

	/** A hall with windows in one wall, by the middles of them. **/
	static function hall(width:Int, middles:Array<Int>):GridMap {
		var m = MapData.blank("Hall", width, 12);
		m.sectors[0].ceilZ = 8;
		for (x in middles) m.fixtures.push({type: "window", x: x, y: 1, facing: 90});
		return new Level(m).map;
	}

	function testRowsOfWindows() {
		// Evenly spaced windows light the room as one opening; ones far apart don't light the wall between them.
		Assert.equals(1, StormLight.openings(hall(40, [4, 8, 12, 16])).length);
		var far = StormLight.openings(hall(46, [6, 38]));
		Assert.equals(2, far.length);
		Assert.isTrue(lit(far, 38, 3, 0, -90, 40));
		Assert.isFalse(lit(far, 22, 3, 0, -90, 40));
		Assert.equals(0, StormLight.leftOut(hall(40, [4, 8, 12, 16])).length);
		// More rows than the shader has room for: the longest ones stay.
		var many = hall(200, [for (i in 0...14) 4 + i * 11].concat([170, 173, 176]));
		Assert.equals(StormLight.MAX_OPENINGS, StormLight.openings(many).length);
		Assert.equals(3, StormLight.leftOut(many).length);
		Assert.isTrue(lit(StormLight.openings(many), 173, 3, 0, -90, 40));
	}

	function testWhichRoomsLightningReaches() {
		var map = manor("manor"), at = (x, y, z) -> StormLight.reachesRoom(map, map.roomAt(x, y, z));
		Assert.isTrue(StormLight.reachesRoom(map, null));
		Assert.isTrue(at(53, 10, .1) && at(80, 12, .1) && at(53, 68, .1));
		Assert.isTrue(at(82, 22, .1) && at(82, 22, 4.6)); // under the balcony and on it
		Assert.isTrue(at(20, 10, .1) && at(30, 55, .1));
		Assert.isFalse(at(30, 40, .1) || at(47, 35, .1) || at(12, 40, -3.9));
	}

	function testColumnsThatCastShadows() {
		var map = manor("manor"), posts = StormLight.posts(map);
		// Twelve around the pavilion, five under the conservatory's balcony and eight in the ballroom. The hall's stand too far from its windows.
		Assert.equals(12, posts.filter(p -> p.y > 62).length);
		Assert.equals(5, posts.filter(p -> p.x > 69 && p.y < 22).length);
		Assert.equals(8, posts.filter(p -> p.x < 39 && p.y < 24).length);
		Assert.equals(25, posts.length);
		Assert.isTrue(posts.length <= StormLight.MAX_POSTS);
		for (p in posts) Assert.isTrue(p.top > 2);
	}

	function testClockWaitsAfterAStrikeOutOfTurn() {
		var clock = new StormClock(rng(), .5);
		clock.postpone();
		for (_ in 0...95) Assert.isNull(clock.update(.1));
	}

	function testHowTheManorSounds() {
		var map = manor("manor"), o = StormLight.openings(map);
		var garden = StormMix.at(map, o, 53, 68, 0), glass = StormMix.at(map, o, 80, 12, 0), window = StormMix.at(map, o, 49, 3, 0);
		var stairs = StormMix.at(map, o, 53, 20, 0), saloon = StormMix.at(map, o, 30, 40, 0), cellar = StormMix.at(map, o, 12, 40, -4);
		Assert.equals(1., garden.open);
		Assert.equals(1., glass.glass);
		Assert.isTrue(window.open == 0 || window.open < .1);
		Assert.isTrue(window.indoors > stairs.indoors && stairs.indoors >= saloon.indoors && saloon.indoors > cellar.indoors);
		Assert.isTrue(cellar.indoors > 0);
		// Beside the Dining Hall's painted windows it's as loud as by a real one.
		var dining = StormMix.at(map, o, 29, 61, 0);
		Assert.isTrue(dining.indoors > saloon.indoors + .4 && dining.clarity > saloon.clarity);
		Assert.isTrue(garden.clarity > glass.clarity && glass.clarity > window.clarity && window.clarity > saloon.clarity && saloon.clarity > cellar.clarity);
	}

	function testGlassRoofsSoundLikeGlass() {
		var m = MapData.blank("Atrium", 16, 12);
		m.sectors[0].ceilTex = "glass";
		var map = new Level(m).map;
		Assert.equals(1., StormMix.at(map, StormLight.openings(map), 8, 6, 0).glass);
	}

	function testMixFollowsThePlayerSmoothly() {
		var map = manor("manor"), o = StormLight.openings(map), mix = new StormMix(), before = 0.;
		for (_ in 0...120) {
			mix.update(1 / 60, map, o, 53, 68, 0);
			Assert.isTrue(mix.open >= before && mix.open - before < .1);
			before = mix.open;
		}
		Assert.isTrue(mix.open > .99);
	}
}
