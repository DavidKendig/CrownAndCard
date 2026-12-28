// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import utest.Assert;
import world.Lightning.StormClock;
import world.Lightning.Strike;
import world.Lightning.StrikeKind;
import world.StormLight.OpeningKind;

/** The storm's timing, where its light gets in and how it sounds from each room. **/
class StormTest extends utest.Test {
	static function rng():rng.IRng return new rng.Xoshiro128ss(1, 2, 3, 4);

	static final KINDS:Array<StrikeKind> = [Near, Middle, Crawler, Sheet];

	static final KINDS_OF_OPENING:Array<OpeningKind> = [Window, Glass, Open];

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

	static var built:Null<GridMap> = null;

	static function manor():GridMap {
		if (built == null) built = new Level(MapData.parse(#if sys sys.io.File.getContent("res/maps/manor.json") #else haxe.Resource.getString("manor") #end)).map;
		return built;
	}

	/** Whether light from one direction lands on a point. **/
	static function lit(map:GridMap, x:Float, y:Float, z:Float, azimuthDeg:Float, riseDeg:Float):Bool {
		var a = azimuthDeg * Math.PI / 180, e = riseDeg * Math.PI / 180;
		return StormLight.reaches(map, x, y, z, Math.cos(a) * Math.cos(e), Math.sin(a) * Math.cos(e), Math.sin(e));
	}

	function testWhereLightningShinesInTheManor() {
		var map = manor(), o = StormLight.openings(map);
		// The hall's windows in two pairs, the ballroom's in three rows, two glass walls and a roof, three open sides of the pavilion, and the Dining Hall's row.
		Assert.equals(12, o.length);
		Assert.equals("6,3,3", [for (kind in KINDS_OF_OPENING) Lambda.count(o, n -> n.kind == kind)].join(","));
		Assert.equals(0, StormLight.leftOut(map).length);
		Assert.isTrue(o.length <= StormLight.MAX_OPENINGS);
		// The hall: just inside a window with the strike to the south, but not from the north or beside the window.
		Assert.isTrue(lit(map, 49, 4, 0, -90, 40));
		Assert.isFalse(lit(map, 49, 4, 0, 90, 40));
		Assert.isFalse(lit(map, 53, 4, 0, -90, 40));
		// The conservatory: through its walls and its roof, but not through the house beside it.
		Assert.isTrue(lit(map, 80, 12, 0, -60, 30));
		Assert.isTrue(lit(map, 80, 12, 0, 180, 60));
		Assert.isFalse(lit(map, 70, 12, 0, 180, 20));
		// Under the balcony along its north side, only through the walls.
		Assert.isFalse(lit(map, 82, 22.5, 0, 0, 40));
		// The pavilion: from the garden, but not through its own roof.
		Assert.isTrue(lit(map, 53, 70, 0, 90, 35));
		Assert.isFalse(lit(map, 53, 68, 0, 90, 80));
		// The ballroom: through every window of the long row, but not the wall between two, and from the west too.
		for (i in 0...9) Assert.isTrue(lit(map, 3.5 + i * 4, 3, 0, -90, 40));
		for (i in 0...8) Assert.isFalse(lit(map, 5 + i * 4, 3, 0, -90, 40));
		for (y in [4, 10, 21]) Assert.isTrue(lit(map, 4, y, 0, 180, 40));
		for (y in [7, 15.5, 18]) Assert.isFalse(lit(map, 4, y, 0, 180, 40));
		Assert.isFalse(lit(map, 20, 10, 0, 0, 40));
		// The Dining Hall: from the north through the glass of all six painted windows, but not the wall between two or from across the house.
		for (i in 0...6) Assert.isTrue(lit(map, 17.3 + i * 6, 59, 0, 90, 40));
		for (i in 0...5) Assert.isFalse(lit(map, 20 + i * 6, 59, 0, 90, 40));
		Assert.isFalse(lit(map, 17.3, 61.94, 2, -90, 30));
		// Rooms with no view of the sky.
		Assert.isFalse(lit(map, 30, 40, 0, -90, 30));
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
		// So there is with a glass room or an open side, which show it as well as a window does.
		Assert.isTrue(hung("portrait-1", 8, 10.95, 270, false, "glass").hasStorm());
		Assert.isTrue(hung("portrait-1", 8, 10.95, 270, false, "open").hasStorm());
		Assert.isFalse(hung("portrait-1", 8, 10.95, 270, false, "house").hasStorm());
		// On the other walls, each looks into the room.
		var west = hung("window", 1.05, 5, 0).map.paintedWindows[0], east = hung("window", 14.95, 5, 180).map.paintedWindows[0], south = hung("window", 8, 1.05, 90).map.paintedWindows[0];
		Assert.isTrue(west.axis == 0 && west.inward == 1 && east.axis == 0 && east.inward == -1 && south.axis == 1 && south.inward == 1);
		// A wide one beside a narrow one lets in light across all its glass, and the same one twice changes nothing.
		var pair = hung("window", 4).data;
		pair.decals.push({art: "window", x: 10, y: 10.95, z: 1.2, w: 3.6, h: 3.6, facing: 270});
		for (_ in 0...2) {
			var map = new Level(pair).map;
			Assert.equals(2, StormLight.openings(map).length);
			for (x in [3.6, 4.4, 9., 11.]) Assert.isTrue(lit(map, x, 8, 0, 90, 40));
			for (x in [3.2, 4.8, 6., 8.6, 11.4]) Assert.isFalse(lit(map, x, 8, 0, 90, 40));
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

	/** A window picture gets a hole in the wall behind its glass wherever there's something to see. Its painted glass stays where there isn't. **/
	function testPicturesWithClearGlass() {
		var map = hung("window").map, w = map.curtained[0];
		Assert.equals(1, map.curtained.length);
		Assert.isTrue(w.axis == 1 && w.at == 11 && w.inward == -1);
		// The frame hides the hole's edges: it's wider than the glass and narrower than the picture.
		var glass = map.paintedWindows[0];
		Assert.isTrue(w.a0 < glass.a0 && w.a1 > glass.a1 && w.a0 > 7.1 && w.a1 < 8.9 && w.bottom > 1.2 && w.top < 4.8);
		// It widens on its way out, unless a corner is in the way.
		Assert.isTrue(HouseWindows.outside(w).a0 < w.a0 && HouseWindows.outside(w).a1 > w.a1);
		var corner = hung("window", 2.2).map.curtained[0];
		Assert.equals(corner.a0, HouseWindows.outside(corner).a0);
		// People still can't walk through, and it isn't one of the tall windows with marble round them.
		Assert.isTrue(map.blocked(8, 11.3, .2));
		Assert.equals(0, map.windows.length);
		// The wall has a hole from the first cell the glass touches to the last, and nowhere else.
		Assert.notNull(HouseWindows.on(map, 7, 10, 0, 1));
		Assert.notNull(HouseWindows.on(map, 8, 10, 0, 1));
		Assert.isNull(HouseWindows.on(map, 6, 10, 0, 1));
		Assert.isNull(HouseWindows.on(map, 9, 10, 0, 1));
		// Onto an open-sided room, which sees in by it too, but not into a room of the house.
		var thick = hung("window", 8, 10.95, 270, false, "open");
		Assert.equals(1, thick.map.paintedWindows.length);
		Assert.equals(0, thick.map.curtained.length); // through 2 m of wall there'd be little to see
		var data = thick.data;
		data.rows[7] = data.rows[6];
		var terrace = new Level(data).map;
		Assert.equals("Garden", HouseWindows.beyond(terrace, terrace.curtained[0]).name);
		Assert.notNull(HouseWindows.into(terrace, 8, 12, 0, -1));
		Assert.isNull(HouseWindows.into(terrace, 4, 12, 0, -1));
		data.sectors[1].wallTex = data.sectors[0].wallTex;
		Assert.equals(0, new Level(data).map.curtained.length);
		// One that hangs too far off the wall lets the storm in, but its glass is only painted.
		var off = hung("window", 8, 10.8).map;
		Assert.equals(1, off.paintedWindows.length);
		Assert.equals(0, off.curtained.length);
		// On a panel, even a thin one, it stays in front of the panel.
		for (thick in [.05, .1]) {
			var panel = hung("window", 8, 11 - thick - .012).data;
			panel.props = [{x0: 6.5, y0: 11 - thick, x1: 9.5, y1: 11., height: 5., topTex: "planks", sideTex: "planks"}];
			Assert.equals(0, new Level(panel).map.curtained.length);
			panel.props[0].x1 = 7.;
			panel.props[0].x0 = 5.;
			Assert.equals(thick < .06 ? 1 : 0, new Level(panel).map.curtained.length); // beside it, only the distance counts
		}
		// On the other walls.
		for (m in [hung("window", 1.05, 5, 0), hung("window", 14.95, 5, 180), hung("window", 8, 1.05, 90)]) Assert.equals(1, m.map.curtained.length);
	}

	/** Where an open-sided room meets the end of a window's wall, the hole keeps away from the corner. **/
	function testPicturesBesideATerrace() {
		function at(x:Float):GridMap {
			var m = MapData.blank("Hall", 22, 20), terrace = Reflect.copy(m.sectors[0]), hall = m.sectors[0].key;
			m.sectors[0].ceilZ = 8;
			terrace.key = "t";
			terrace.name = "Terrace";
			terrace.wallTex = "open";
			terrace.ceilZ = 4;
			m.sectors.push(terrace);
			m.rows = [for (row in 0...20) [for (x in 0...22) {
				var y = 19 - row;
				x >= 2 && x < 12 && y >= 2 && y < 12 ? hall : x >= 12 && x < 20 && y >= 6 && y < 18 ? "t" : "#";
			}].join("")];
			m.decals = [{art: "window", x: x, y: 11.94, z: 1.2, w: 1.8, h: 3.6, facing: 270}];
			return new Level(m).map;
		}
		// In the last meter the glass is only painted. A little farther off the hole goes straight through, and beyond that it widens.
		var last = at(10.5), near = at(10), far = at(7);
		Assert.equals(1, last.paintedWindows.length);
		Assert.equals(0, last.curtained.length);
		Assert.equals(1, near.curtained.length);
		Assert.equals(near.curtained[0].a1, HouseWindows.outside(near.curtained[0]).a1);
		Assert.isTrue(HouseWindows.outside(far.curtained[0]).a1 > far.curtained[0].a1);
	}

	/** Holes that would run into each other or into a real window. **/
	function testCrowdedPicturesOfWindows() {
		function row(xs:Array<Float>, ?fixture:Float):GridMap {
			var data = hung("window", xs[0]).data;
			for (x in xs.slice(1)) data.decals.push({art: "window", x: x, y: 10.95, z: 1.2, w: 1.8, h: 3.6, facing: 270});
			if (fixture != null) data.fixtures.push({type: "window", x: fixture, y: 11, facing: 270});
			return new Level(data).map;
		}
		function straight(w:HouseWindows.HouseWindow) return HouseWindows.outside(w).a0 == w.a0;
		// Far apart, both widen. Closer, they go straight through.
		Assert.equals(2, Lambda.count(row([4, 10]).curtained, w -> !straight(w)));
		Assert.equals(2, Lambda.count(row([4, 6.2]).curtained, straight));
		// Sharing a meter of wall, only the first is a hole.
		var pair = row([4, 5]);
		Assert.equals(1, pair.curtained.length);
		Assert.equals(2, pair.paintedWindows.length);
		// A real window comes first.
		var beside = row([9.5], 8);
		Assert.equals(1, beside.windows.length);
		Assert.equals(0, beside.curtained.length);
		Assert.equals(1, row([12], 8).curtained.length);
	}

	function testRainStopsAtEveryRoof() {
		var map = manor();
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
		var far = hall(46, [6, 38]);
		Assert.equals(2, StormLight.openings(far).length);
		Assert.isTrue(lit(far, 38, 3, 0, -90, 40));
		Assert.isFalse(lit(far, 22, 3, 0, -90, 40));
		Assert.equals(0, StormLight.leftOut(hall(40, [4, 8, 12, 16])).length);
		// More rows than the shader has room for: the longest ones stay.
		var many = hall(200, [for (i in 0...14) 4 + i * 11].concat([170, 173, 176]));
		Assert.equals(StormLight.MAX_OPENINGS, StormLight.openings(many).length);
		Assert.equals(3, StormLight.leftOut(many).length);
		Assert.isTrue(lit(many, 173, 3, 0, -90, 40));
	}

	/** Whether any lightning gets to a point. **/
	static function shines(map:GridMap, x:Float, y:Float, z:Float):Bool return StormLight.openingsAt(map, x, y, z) != 0;

	function testWhichRoomsLightningReaches() {
		var map = manor(), at = (x, y, z) -> StormLight.reachesRoom(map, map.roomAt(x, y, z)), o = StormLight.openings(map);
		Assert.isTrue(StormLight.reachesRoom(map, null));
		Assert.isTrue(at(53, 10, .1) && at(80, 12, .1) && at(53, 68, .1));
		Assert.isTrue(at(82, 22, .1) && at(82, 22, 4.6)); // under the balcony and on it
		Assert.isTrue(at(20, 10, .1) && at(30, 55, .1));
		Assert.isFalse(at(30, 40, .1) || at(47, 35, .1) || at(12, 40, -3.9));
		// Every room is lit by its own openings only, and the ones with none stay dark.
		var strange = 0, dark = 0, flashing = 0;
		for (y in 0...map.height) for (x in 0...map.width) {
			for (room in map.stackAt(x, y)) {
				var bits = StormLight.openingsAt(map, x + .5, y + .5, room.floorZ + 1);
				for (n in 0...o.length) if (bits & 1 << n != 0 && !StringTools.startsWith(room.name, o[n].room)) strange++;
				if (bits == 0 && at(x + .5, y + .5, room.floorZ + .1)) dark++;
			}
			// Nor do the walls around a dark room flash, the ones it shares with a lit one included.
			if (map.stackAt(x, y).length == 0) for (dy in -1...2) for (dx in -1...2) for (room in map.stackAt(x + dx, y + dy))
				if (!StormLight.reachesRoom(map, room) && shines(map, x + .5, y + .5, room.floorZ + 1)) flashing++;
		}
		Assert.equals(0, strange);
		Assert.equals(0, dark, "all of a lit room sees its openings here");
		Assert.equals(0, flashing);
	}

	function testOutdoorsStartsAtTheRoof() {
		var map = manor(), roofs = StormLight.roofs(map), at = (x:Int, y:Int) -> roofs[y * map.width + x];
		Assert.equals(9., at(53, 10));
		Assert.equals(4.2, at(53, 68));
		Assert.equals(9., at(53, 0));
		// Behind the Dining Hall's windows, down to their sills. The one behind the pavilion is under a roof.
		for (x in 15...19) Assert.isTrue(at(x, 62) > .5 && at(x, 62) < 1);
		Assert.equals(6., at(47, 62));
		// Open ground: the garden, and right outside the glass and the pavilion.
		Assert.isTrue(at(20, 72) < 0 && at(97, 12) < 0 && at(53, 74) < 0);
		// Between two rooms of the house there's only wall.
		Assert.isTrue(at(39, 40) > 3);
		// In a wall that people can see from outside, a window lets the sky right through.
		var m = MapData.blank("Hall", 40, 24), garden = Reflect.copy(m.sectors[0]);
		m.sectors[0].ceilZ = 8;
		garden.key = "g";
		garden.name = "Pavilion";
		garden.wallTex = "open";
		m.sectors.push(garden);
		m.rows = plan(40, 24, [{k: m.sectors[0].key, x0: 1, y0: 1, x1: 16, y1: 10}, {k: "g", x0: 20, y0: 12, x1: 30, y1: 20}]);
		m.fixtures = [{type: "window", x: 8, y: 10, facing: 270}, {type: "window", x: 8, y: 1, facing: 90}];
		var small = new Level(m).map, high = StormLight.roofs(small);
		Assert.equals("1,0", [for (w in small.windows) w.depth].join(","));
		Assert.isTrue(high[10 * 40 + 7] > .5 && high[10 * 40 + 7] < 1.15);
		Assert.equals(8., high[10 * 40 + 5]);
		Assert.equals(8., high[7]);
		// Its frame stands in the open there, and in the hall's light where the wall is shut behind it.
		Assert.isFalse(shines(small, 7.5, 10.5, 3));
		Assert.isTrue(shines(small, 7.5, .5, 3) && shines(small, 5.5, 10.5, 3) && shines(small, 8, 5, 1));
	}

	/** Seen from a glass room, the hall's wall over the low way between them is as dark as the rest of it. **/
	function testTheHallsWallOverALowPassage() {
		var map = house(30, 20, [room("a", "Hall", 0, 8), room("p", "Passage", 0, 3), room("v", "Conservatory", 0, 7, true)], plan(30, 20,
			[{k: "a", x0: 1, y0: 1, x1: 13, y1: 19}, {k: "p", x0: 13, y0: 8, x1: 16, y1: 10}, {k: "v", x0: 16, y0: 2, x1: 28, y1: 18}]), 7);
		var roofs = StormLight.roofs(map);
		for (y in 3...17) Assert.equals(8., roofs[y * 30 + 13], 'at $y');
		// Farther out, the sky starts at the passage's own roof.
		Assert.equals(3., roofs[8 * 30 + 15]);
	}

	/** The stone front rises as high as the house, not as high as the glass rooms and terraces on top of it. **/
	function testHowHighTheHouseStands() {
		var all = (k:String) -> plan(12, 12, [{k: k, x0: 1, y0: 1, x1: 11, y1: 11}]);
		var terrace = room("t", "Terrace", 7.5, 10.5);
		terrace.wallTex = "open";
		function top(ground:String, upper:String) return house(12, 12, [room("a", "Hall", 0, 7), room("v", "Glass", 0, 7, true), room("g", "Upper glass", 7.5, 11, true), terrace,
			room("u", "Upper", 7.5, 11)], all(ground), 6, [all(upper)]).houseAt(5, 5);
		Assert.equals(7., top("a", "g"));
		Assert.equals(7., top("a", "t"));
		Assert.equals(11., top("a", "u"));
		Assert.isNull(top("v", "g"));
		Assert.isNull(top("v", "u"));
	}

	/** A room in world heights. **/
	static function room(key:String, name:String, floor:Float, ceil:Float, glass = false):MapData.SectorDef
		return {key: key, name: name, floorZ: floor, ceilZ: ceil, floorTex: "parquet", ceilTex: glass ? "glass" : "coffer", wallTex: glass ? "glass" : "damask",
			upperTex: glass ? "glass" : "damaskUpper", shade: 8.};

	/** Rows with rooms painted in from the south-west corner: key, then x0, y0, x1, y1 (cells x0 up to but not including x1). **/
	static function plan(width:Int, height:Int, rooms:Array<{k:String, x0:Int, y0:Int, x1:Int, y1:Int}>):Array<String>
		return [for (r in 0...height) [for (x in 0...width) {
			var y = height - 1 - r, key = "#";
			for (o in rooms) if (x >= o.x0 && x < o.x1 && y >= o.y0 && y < o.y1) key = o.k;
			key;
		}].join("")];

	static function house(width:Int, height:Int, sectors:Array<MapData.SectorDef>, rows:Array<String>, doors:Int, ?storeys:Array<Array<String>>):GridMap {
		var m = MapData.blank("House", width, height);
		m.sectors = sectors;
		m.rows = rows;
		if (storeys != null) m.storeys = [for (i => s in storeys) {name: 'Storey $i', rows: s}];
		m.fixtures = [{type: "frontDoors", x: doors, y: 1}];
		m.start = {x: doors, y: 4, facing: 90};
		return new Level(m).map;
	}

	function testLightningStaysOnItsOwnStorey() {
		var all = (k:String) -> plan(26, 12, [{k: k, x0: 1, y0: 1, x1: 25, y1: 11}]);
		var map = house(26, 12, [room("a", "Hall", 0, 7), room("c", "Cellar", -3.5, -.5), room("u", "Attic", 7.5, 10.5)], all("a"), 13, [all("c"), all("u")]);
		Assert.equals(2, StormLight.openings(map).length);
		Assert.isTrue(shines(map, 13, 6, .1) && shines(map, 13, 6, 6.9) && shines(map, 9, .8, 3));
		Assert.isFalse(shines(map, 13, 6, -.6) || shines(map, 13, 6, 7.6) || shines(map, 9, .8, -2));
		// Someone in the cellar hears less than someone upstairs, under the roof.
		var o = StormLight.openings(map);
		Assert.isTrue(StormMix.at(map, o, 13, 10, -3.5).indoors < StormMix.at(map, o, 13, 10, 7.5).indoors);
	}

	/** Two glass wings with a taller hall between them. **/
	static function wings():GridMap
		return house(48, 20, [room("a", "Hall", 0, 8), room("v", "Conservatory", 0, 7, true)], plan(48, 20,
			[{k: "v", x0: 2, y0: 3, x1: 12, y1: 16}, {k: "a", x0: 14, y0: 1, x1: 34, y1: 18}, {k: "v", x0: 36, y0: 3, x1: 46, y1: 16}]), 24);

	/** Neither wing's roof may light the hall. **/
	function testGlassWingsLeaveTheHallBetweenThemAlone() {
		var map = wings();
		Assert.equals(2, StormLight.glassRooms(map).length);
		for (n in StormLight.openings(map)) if (n.axis == 2) Assert.equals(10., n.a1 - n.a0);
		var o = StormLight.openings(map);
		for (y in 1...18) for (x in 14...34) for (n in 0...o.length)
			if (o[n].kind == Glass) Assert.equals(0, StormLight.openingsAt(map, x + .5, y + .5, 1) & 1 << n);
		Assert.isFalse(lit(map, 24, 14, 0, 0, 40));
		Assert.isTrue(lit(map, 41, 9, 0, 0, 40) && lit(map, 7, 9, 0, 180, 40));
		// Rain falls on the wings' roofs, not through the hall's.
		Assert.floatEquals(8.2, RainShelter.base(map, 24, 9));
	}

	/** An L-shaped glass room round a corner of the hall. **/
	static function corner():GridMap
		return house(40, 30, [room("a", "Hall", 0, 8), room("v", "Conservatory", 0, 7, true)], plan(40, 30,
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
		var glass = room("v", "Sun Room", 0, 3.6, true);
		glass.ceilTex = "coffer";
		var map = house(52, 24, [room("a", "Hall", 0, 7), glass, room("c", "Cellar", -3.6, -.6), room("u", "Bedroom", 3.6, 6.6)], plan(52, 24,
			[{k: "a", x0: 1, y0: 1, x1: 21, y1: 20}, {k: "v", x0: 23, y0: 8, x1: 37, y1: 18}]), 10,
			[plan(52, 24, [{k: "c", x0: 2, y0: 2, x1: 50, y1: 22}]), plan(52, 24, [{k: "u", x0: 23, y0: 8, x1: 37, y1: 18}])]);
		Assert.equals(3, Lambda.count(StormLight.openings(map), n -> n.kind == Glass));
		Assert.isTrue(shines(map, 30, 13, .05) && shines(map, 30, 13, 3.55));
		// The bedroom's floor lies right on the glass room's ceiling, and stays dark.
		Assert.isFalse(shines(map, 30, 13, 3.65) || shines(map, 30, 13, -.7));
	}

	/** Rooms painted with one room type are still separate rooms, and a doorway only lets light straight through. **/
	function testWallsStopLightBetweenRoomsOfOneType() {
		var rooms = [{k: "a", x0: 1, y0: 1, x1: 25, y1: 8}, {k: "a", x0: 26, y0: 1, x1: 39, y1: 8}];
		var apart = house(40, 10, [room("a", "Parlour", 0, 6)], plan(40, 10, rooms), 13);
		for (y in 1...8) for (x in 26...39) Assert.isFalse(shines(apart, x + .5, y + .5, 1));
		rooms.push({k: "a", x0: 25, y0: 6, x1: 26, y1: 7});
		var joined = house(40, 10, [room("a", "Parlour", 0, 6)], plan(40, 10, rooms), 13);
		Assert.isTrue(shines(joined, 13, 4, 1) && shines(joined, 25.5, 6.5, 1));
		Assert.isFalse(shines(joined, 30, 1.5, 1) || shines(joined, 38, 2, 1));
	}

	/** Two room types with one name, side by side: one room, dark where its windows are out of sight. **/
	function testRoomOfTwoTypes() {
		var map = house(40, 26, [room("a", "Hall", 0, 7), room("b", "Hall", 0, 3.5)], plan(40, 26,
			[{k: "a", x0: 10, y0: 1, x1: 30, y1: 12}, {k: "b", x0: 24, y0: 8, x1: 36, y1: 24}]), 20);
		Assert.isTrue(shines(map, 20, 6, 1) && shines(map, 26, 10, 1));
		Assert.isFalse(lit(map, 34, 20, 0, -90, 35) || lit(map, 34, 20, 0, 90, 35) || shines(map, 35.5, 9, 1));
	}

	/** A glass room upstairs has its own light, and the library under it none. **/
	function testGlassRoomUpstairs() {
		var map = house(40, 24, [room("a", "Hall", 0, 7), room("l", "Library", 0, 3.3), room("v", "Winter Garden", 7.2, 11.2, true)], plan(40, 24,
			[{k: "a", x0: 1, y0: 1, x1: 21, y1: 20}, {k: "l", x0: 23, y0: 8, x1: 37, y1: 18}]), 10,
			[plan(40, 24, [{k: "v", x0: 23, y0: 8, x1: 37, y1: 18}])]);
		Assert.isTrue(shines(map, 30, 13, 8) && lit(map, 30, 13, 7.2, 0, 60));
		Assert.isFalse(shines(map, 30, 13, 1));
		Assert.floatEquals(11.4, RainShelter.base(map, 30, 13));
	}

	/** A round glass room has more little sides than the shader has room for. They're put together, so none of it goes dark. **/
	function testRoundGlassRoom() {
		var rows = [for (r in 0...30) [for (x in 0...30) {
			var dx = x + .5 - 15, dy = r + .5 - 15;
			dx * dx + dy * dy < 121 ? "v" : "#";
		}].join("")];
		var m = MapData.blank("Rotunda", 30, 30);
		m.sectors = [room("v", "Rotunda", 0, 6, true)];
		m.rows = rows;
		m.start = {x: 15, y: 15, facing: 90};
		var map = new Level(m).map, o = StormLight.openings(map);
		Assert.isTrue(o.length > 4 && o.length <= StormLight.MAX_OPENINGS);
		Assert.equals(0, StormLight.leftOut(map).length);
		Assert.isTrue(lit(map, 15, 15, 0, 0, 60) && lit(map, 5, 15, 0, 180, 30) && lit(map, 15, 25, 0, 90, 30) && lit(map, 22, 22, 0, 40, 30));
		for (y in 0...30) for (x in 0...30) if (map.stackAt(x, y).length > 0) Assert.isTrue(shines(map, x + .5, y + .5, 1), 'dark in $x, $y');
	}

	/** Many small rooms along one wall share an opening, and each still has its own windows only. **/
	function testManyRoomsWithAWindowEach() {
		var rooms = [for (i in 0...16) {k: String.fromCharCode("a".code + i), x0: 1 + i * 6, y0: 1, x1: 6 + i * 6, y1: 9}];
		var m = MapData.blank("Guest wing", 98, 10);
		m.sectors = [for (r in rooms) room(r.k, 'Room ${r.k}', 0, 6.5)];
		m.rows = plan(98, 10, rooms);
		m.start = {x: 3, y: 5, facing: 90};
		m.fixtures = [for (i in 0...16) if (i != 7) {type: "window", x: 4 + i * 6, y: 1, facing: 90}];
		var map = new Level(m).map;
		Assert.isTrue(StormLight.openings(map).length <= StormLight.MAX_OPENINGS);
		Assert.equals(0, StormLight.leftOut(map).length);
		for (i in 0...16) {
			Assert.equals(i != 7, lit(map, 4 + i * 6, 3, 0, -90, 40));
			Assert.equals(i != 7, StormLight.reachesRoom(map, map.roomAt(4 + i * 6, 5, .1)));
			Assert.isFalse(lit(map, 1.5 + i * 6, 3, 0, -90, 40));
		}
	}

	/** Glass that rises above the rooms around it lets light in over their roofs. **/
	static function tower():GridMap {
		var v = room("v", "Lantern Room", 0, 7, true);
		v.ceilTex = "coffer";
		return house(40, 40, [room("a", "Hall", 0, 7), room("b", "Bedrooms", 0, 3), v], plan(40, 40, [{k: "a", x0: 1, y0: 1, x1: 21, y1: 5}, {k: "b", x0: 8, y0: 8, x1: 34, y1: 34},
			{k: "#", x0: 13, y0: 13, x1: 29, y1: 29}, {k: "v", x0: 14, y0: 14, x1: 28, y1: 28}]), 10);
	}

	/** A papered room with a glass roof. **/
	static function studio():GridMap {
		var s = room("s", "Studio", 0, 5);
		s.ceilTex = "glass";
		return house(40, 24, [room("a", "Hall", 0, 7), s], plan(40, 24, [{k: "a", x0: 1, y0: 1, x1: 21, y1: 20}, {k: "s", x0: 23, y0: 5, x1: 37, y1: 19}]), 10);
	}

	/** A tall glass room that opens into a lower part with a solid ceiling. **/
	static function alcove():GridMap {
		var low = room("w", "Conservatory", 0, 4.1, true);
		low.ceilTex = "coffer";
		return house(44, 30, [room("a", "Hall", 0, 7), room("v", "Conservatory", 0, 7, true), low], plan(44, 30, [{k: "a", x0: 1, y0: 1, x1: 21, y1: 20},
			{k: "v", x0: 23, y0: 3, x1: 41, y1: 19}, {k: "w", x0: 23, y0: 19, x1: 41, y1: 23}]), 10);
	}

	/** Two glass storeys joined by a well, or by a balcony along one side. **/
	static function storeys(balcony:Bool):GridMap {
		var low = room("w", "Conservatory", 0, 3.2, true), well = room("v", "Conservatory", 0, 7, true);
		low.ceilTex = "coffer";
		var open = balcony ? {k: "v", x0: 23, y0: 4, x1: 47, y1: 20} : {k: "v", x0: 33, y0: 14, x1: 37, y1: 18}, all = {k: "w", x0: 23, y0: 4, x1: 47, y1: 28};
		return house(50, 32, [room("a", "Hall", 0, 7), low, well, room("u", "Upper Conservatory", 3.5, 7, true)], plan(50, 32, [{k: "a", x0: 1, y0: 1, x1: 21, y1: 20}, all, open]), 10,
			[plan(50, 32, [{k: "u", x0: all.x0, y0: all.y0, x1: all.x1, y1: all.y1}, {k: "#", x0: open.x0, y0: open.y0, x1: open.x1, y1: open.y1}])]);
	}

	/** Follows light back from a point in small steps, through rooms, windows, glass and open sides, to see whether it comes from the sky over the highest roof (`top`). **/
	static function fromSky(map:GridMap, top:Float, x:Float, y:Float, z:Float, dx:Float, dy:Float, dz:Float):Bool {
		function holding(z:Float) return Lambda.find(map.stackAt(Math.floor(x), Math.floor(y)), s -> z >= s.floorZ && z < s.ceilZ);
		function through(axis:Int, at:Float, a0:Float, a1:Float, bottom:Float, top:Float) {
			var a = axis == 0 ? y : x;
			return Math.abs((axis == 0 ? x : y) - at) < .1 && a > a0 && a < a1 && z > bottom && z < top;
		}
		var room = holding(z);
		while (z < top) {
			var cx = Math.floor(x), cy = Math.floor(y);
			x += dx * .03;
			y += dy * .03;
			z += dz * .03;
			var now = holding(z);
			if (room == null) {
				// Outside already: the rest of the house can still be in the way.
				if (now != null) return false;
			} else if (now == null) {
				var glass = if (z >= room.ceilZ) room.ceilTex == "glass" else {
					var side = Math.floor(x) != cx ? {x: dx > 0 ? 1 : -1, y: 0} : {x: 0, y: dy > 0 ? 1 : -1};
					(room.wallTex == "glass" && z > room.floorZ + .35 || room.wallTex == "open" && z > room.floorZ + 1)
						&& (room.innerTex == null || map.facesOutside(cx, cy, side.x, side.y));
				}
				if (!glass && !Lambda.exists(map.windows, w -> through(w.axis, w.at, w.a0, w.a1, w.bottom, w.top))
					&& !Lambda.exists(map.paintedWindows, w -> through(w.axis, w.at, w.a0, w.a1, w.bottom, w.top))) return false;
			} else if (now != room && now.floorZ > z - .05) return false;
			room = now;
		}
		return true;
	}

	/** Compares the light on random spots of some rooms with rays followed one by one. **/
	function follows(name:String, map:GridMap, rooms:Array<String>, ?pos:haxe.PosInfos) {
		var r = rng(), spots = 0, sky = 0, leaks = 0, missing = 0, top = .1;
		for (y in 0...map.height) for (x in 0...map.width) for (s in map.stackAt(x, y)) top = Math.max(top, s.ceilZ + .1);
		while (spots < #if js 3000 #else 500 #end) {
			var x = r.nextFloat() * map.width, y = r.nextFloat() * map.height, stack = map.stackAt(Math.floor(x), Math.floor(y));
			if (stack.length == 0) continue;
			var s = stack[r.below(stack.length)];
			if (rooms.indexOf(s.name) < 0) continue;
			spots++;
			var z = s.floorZ + (r.below(2) == 0 ? .01 : r.nextFloat() * (s.ceilZ - s.floorZ - .1)), a = r.nextFloat() * Math.PI * 2, e = .5 + r.nextFloat() * .45;
			var dx = Math.cos(a) * Math.cos(e), dy = Math.sin(a) * Math.cos(e), dz = Math.sin(e);
			var truth = fromSky(map, top, x, y, z, dx, dy, dz), told = StormLight.reaches(map, x, y, z, dx, dy, dz);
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
		follows("manor", manor(), ["Entrance Hall", "Ballroom Casino", "Dining Hall", "Conservatory", "Conservatory Balcony", "Garden Pavilion"]);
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
		var map = house(128, 128, [room("a", "Hall", 0, 7), room("v", "Conservatory", 0, 7, true)], plan(128, 128, [{k: "a", x0: 1, y0: 1, x1: 127, y1: 10}, {k: "v", x0: 1, y0: 12, x1: 127, y1: 127},
			{k: "#", x0: 4, y0: 15, x1: 124, y1: 124}, {k: "v", x0: 5, y0: 16, x1: 123, y1: 123}, {k: "v", x0: 60, y0: 15, x1: 61, y1: 16}]), 64);
		var before = haxe.Timer.stamp();
		Assert.isTrue(StormLight.openings(map).length > 4);
		StormLight.cells(map);
		var took = haxe.Timer.stamp() - before;
		Assert.isTrue(took < 2, 'took $took s');
	}
	#end

	function testColumnsThatCastShadows() {
		var map = manor(), posts = StormLight.posts(map);
		// Twelve around the pavilion, five under the conservatory's balcony and eight in the ballroom. The hall's stand too far from its windows.
		Assert.equals(12, posts.filter(p -> p.y > 62).length);
		Assert.equals(5, posts.filter(p -> p.x > 69 && p.y < 22).length);
		Assert.equals(8, posts.filter(p -> p.x < 39 && p.y < 24).length);
		Assert.equals(25, posts.length);
		Assert.isTrue(posts.length <= StormLight.MAX_POSTS);
		for (p in posts) Assert.isTrue(p.top > 2);
	}

	/** Slim square boxes are pillars too. Shelves, tables, lampposts and hanging lamps aren't. **/
	function testSquarePillars() {
		var m = MapData.blank("Hall", 26, 16), box = (x:Float, y:Float, w:Float, d:Float, base:Float, top:Float) ->
			m.props.push({x0: x - w / 2, y0: y - d / 2, x1: x + w / 2, y1: y + d / 2, baseZ: base, height: top, topTex: "ivory", sideTex: "ivory"});
		m.sectors[0].ceilZ = 8;
		for (x in [6, 9, 17, 20]) m.fixtures.push({type: "window", x: x, y: 1, facing: 90});
		var before = StormLight.posts(new Level(m).map).length;
		box(8, 4, .5, .5, 0, 7);
		box(18, 5, .5, .6, .1, 7);
		box(12, 4, 2, .5, 0, 3);
		box(10, 5, 1, 1, 0, .8);
		box(14, 5, .5, .5, 4, 7);
		box(16, 5, .1, .1, 0, 3);
		box(15, 6, .4, .4, 0, 1);
		var posts = StormLight.posts(new Level(m).map);
		Assert.equals(2, posts.length - before);
		Assert.isTrue(posts.length <= StormLight.MAX_POSTS);
	}

	function testClockWaitsAfterAStrikeOutOfTurn() {
		var clock = new StormClock(rng(), .5);
		clock.postpone();
		for (_ in 0...95) Assert.isNull(clock.update(.1));
	}

	function testHowTheManorSounds() {
		var map = manor(), o = StormLight.openings(map);
		var garden = StormMix.at(map, o, 53, 68, 0), glass = StormMix.at(map, o, 80, 12, 0), window = StormMix.at(map, o, 49, 3, 0);
		var stairs = StormMix.at(map, o, 53, 20, 0), saloon = StormMix.at(map, o, 30, 40, 0), cellar = StormMix.at(map, o, 12, 40, -4);
		Assert.equals(1., garden.open);
		Assert.equals(1., StormMix.at(map, o, 53, -4, 0).open);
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
		var map = manor(), o = StormLight.openings(map), mix = new StormMix(), before = 0.;
		for (_ in 0...120) {
			mix.update(1 / 60, map, o, 53, 68, 0);
			Assert.isTrue(mix.open >= before && mix.open - before < .1);
			before = mix.open;
		}
		Assert.isTrue(mix.open > .99);
		// Into the conservatory: the glass takes over, and the open rain fades.
		before = mix.glass;
		for (_ in 0...120) {
			mix.update(1 / 60, map, o, 80, 12, 0);
			Assert.isTrue(mix.glass >= before && mix.glass - before < .1);
			before = mix.glass;
		}
		Assert.isTrue(mix.glass > .99 && mix.open < .2);
	}
}
