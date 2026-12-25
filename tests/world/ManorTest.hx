// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import utest.Assert;
import world.Survey.SurveyedRoom;

/**
	The new Dodriec Manor (§4.1): that it can be walked, and that its tables fit.
	Walking the whole house takes the interpreter half a minute, so those tests
	run in the JavaScript suite (tests-js.hxml) only.
**/
class ManorTest extends utest.Test {
	static var level:Level;
	static var survey:Survey;

	function setupClass() {
		level = new Level(MapData.parse(#if sys sys.io.File.getContent("res/maps/manor.json") #else haxe.Resource.getString("manor") #end));
		survey = new Survey(level);
		#if js
		survey.measureWalks();
		#end
	}

	static function room(name:String):SurveyedRoom {
		var r = Lambda.find(survey.rooms, r -> r.name == name);
		if (r == null) throw 'No room called $name';
		return r;
	}

	function testLoadsCleanly() {
		Assert.same([], [for (p in MapData.check(level.data)) '${p.message} (${p.x}, ${p.y})']);
		Assert.isTrue(level.atDesk(53, 5, Math.PI / 2));
		Assert.isTrue(level.atDoor(53, 1.5));
		Assert.isTrue(level.atPrivateTable(7, 29.3, Math.PI / 2));
		Assert.equals(4, level.map.windows.length);
		Assert.equals(1, level.lifts.length);
	}

	/** Every room on the owner's plan is there. **/
	function testRoomsOfThePlan() {
		for (name in ["Entrance Hall", "Ballroom Casino", "Conservatory", "Conservatory Balcony", "Private Party", "Kitchen", "Wine Cellar", "Saloon",
			"Women's Bathroom", "Men's Bathroom", "Main Corridor", "Security", "Library", "Library Lift", "Library Gallery", "Dining Hall", "Target Range",
			"Garden Pavilion"]) Assert.notNull(room(name), name);
		for (name in ["Entrance Hall", "Ballroom Casino", "Conservatory", "Library"]) Assert.isTrue(room(name).tall >= 9, '$name is two stories high');
	}

	#if js
	function testEveryRoomCanBeWalkedTo() {
		for (r in survey.rooms) {
			Assert.notNull(r.spot, '${r.name} has nowhere to stand');
			Assert.notNull(r.walk, '${r.name} can\'t be reached on foot');
		}
		// The building is big, but no room is more than a minute's walk from the front desk.
		for (r in survey.rooms) if (r.walk != null) Assert.isTrue(r.walk < 132, '${r.name} is ${r.walk} m away');
	}

	/** Each game can be reached and sat down at. **/
	function testEveryGameTableCanBePlayed() {
		var map = level.map;
		for (f in level.data.fixtures) if (f.type == "gameTable") {
			var found = false;
			for (dy in -4...5) for (dx in -4...5) {
				var x = Math.floor(f.x) + dx + .5, y = Math.floor(f.y) + dy + .5;
				if (survey.walkTo(x, y, 0) == null) continue;
				var s = level.stationAt(x, y, Math.atan2(f.y - y, f.x - x));
				if (s != null && s.game == f.game) found = true;
			}
			Assert.isTrue(found, 'nobody can sit down at ${f.game}');
		}
	}

	#end

	function testTheCasinoHoldsTheCasinoGames() {
		var casino = room("Ballroom Casino");
		var games = [for (s in casino.stations) s.label];
		for (g in ["Blackjack", "Baccarat", "Three Card Poker", "Roulette", "Craps", "Texas Hold'em", "Seven-Card Stud", "Five-Card Draw", "Chemin de Fer",
			"Liar's Dice", "Chuck-a-luck", "Big Six Wheel", "Slots", "Video Poker"]) Assert.contains(g, games);
		// Chairs on both sides and people walking between them need about 2.5 m.
		Assert.isTrue(casino.gap >= 2.5, 'tables are only ${casino.gap} m apart');
		// Every game that's playable today has a table somewhere in the house.
		var placed = [for (f in level.data.fixtures) if (f.type == "gameTable") f.game];
		for (s in GameTables.ALL) Assert.contains(s.game, placed);
	}

	/** Stations don't overlap each other or stand in walls. **/
	function testTablesStandClear() {
		for (r in survey.rooms) for (s in r.stations) {
			Assert.isTrue(s.x0 >= r.x0 && s.x1 <= r.x1 && s.y0 >= r.y0 && s.y1 <= r.y1, '${s.label} pokes out of ${r.name}');
			for (o in r.stations) if (o != s) Assert.isTrue(s.x0 >= o.x1 || o.x0 >= s.x1 || s.y0 >= o.y1 || o.y0 >= s.y1, '${s.label} overlaps ${o.label}');
		}
	}

	/** The hall's round wall must not be felt in the rooms beside it. **/
	function testCurvedWallsStayInTheHall() {
		for (a in level.map.arcs) for (i in 0...41) {
			var t = a.a0 + (a.a1 - a.a0) * i / 40, x = a.cx + Math.cos(t) * a.r1, y = a.cy + Math.sin(t) * a.r1;
			var room = level.map.sectorAtWorld(x, y);
			Assert.isTrue(room == null || room.name == "Entrance Hall" || room.name == "Doorway", 'a curved wall reaches ${room == null ? "" : room.name} at $x, $y');
		}
	}

	/** Guests who stroll don't walk through furniture. **/
	function testStrollersHaveAClearPath() {
		for (g in level.data.guests) if (g.walkTo != null) {
			var z = g.z == null ? 0. : g.z, n = 40;
			for (i in 0...n + 1) {
				var x = g.x + (g.walkTo.x - g.x) * i / n, y = g.y + (g.walkTo.y - g.y) * i / n;
				Assert.isFalse(level.map.blocked(x, y, .2, z), '${g.name} walks into something at $x, $y');
			}
		}
	}

	/** Two ways up from the hall, one lift from the library, one stair down from the kitchen. **/
	function testWaysBetweenStoreys() {
		var map = level.map;
		Assert.floatEquals(CurvedStairs.RISE, map.floorAt(53, 22, CurvedStairs.RISE));
		Assert.equals("Portrait Gallery", map.roomAt(53, 26, 4.5).name);
		Assert.equals("Main Corridor", map.roomAt(53, 26, 0).name);
		var lift = level.lifts[0];
		Assert.floatEquals(0, lift.bottom);
		Assert.floatEquals(4.5, lift.top);
		#if js
		Assert.notNull(survey.walkTo(lift.x, lift.y + Lift.HALF + .7, 0));
		Assert.notNull(survey.walkTo(lift.x + Lift.HALF + .7, lift.y, 4.5));
		// In from either side of the library, up, out onto the gallery, back in and down again.
		var map = level.map, r = GridMap.WALKER;
		for (from in [{x: lift.x, y: lift.y + 3}, {x: lift.x + 3, y: lift.y}]) {
			var p = map.slide(from.x, from.y, lift.x - from.x, lift.y - from.y, r, 0);
			Assert.isTrue(lift.carries(p.x, p.y, p.z), 'can\'t walk into the lift from ${from.x}, ${from.y}');
		}
		lift.ride();
		while (lift.moving) lift.update(.05);
		var out = map.slide(lift.x, lift.y, 3, 0, r, lift.z + Lift.THICKNESS);
		Assert.floatEquals(lift.x + 3, out.x);
		Assert.floatEquals(4.5, out.z);
		var back = map.slide(out.x, out.y, -3, 0, r, out.z);
		Assert.isTrue(lift.carries(back.x, back.y, back.z), "can't walk into the lift from the gallery");
		// Nobody steps off the north side up there, or into the empty shaft below.
		Assert.isTrue(map.slide(lift.x, lift.y, 0, 3, r, lift.z + Lift.THICKNESS).y < lift.y + Lift.HALF);
		Assert.isTrue(map.slide(lift.x + 3, lift.y, -3, 0, r, 0).x > lift.x + Lift.HALF);
		Assert.isTrue(map.slide(lift.x, lift.y + 3, 0, -3, r, 0).y > lift.y + Lift.HALF);
		Assert.equals(0., lift.callableFrom(lift.x + 2, lift.y, 0));
		lift.ride();
		while (lift.moving) lift.update(.05);
		#end
		Assert.equals("Wine Cellar", map.roomAt(15, 35, -4).name);
	}
}
