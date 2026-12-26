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
		Assert.equals(16, level.map.windows.length); // four beside the front doors and twelve in the ballroom
		Assert.equals(53., level.frontX());
		Assert.equals(1, level.lifts.length);
	}

	/** Two sentries at its door, who turn to face the player, and an empty chair among four guests. **/
	function testThePrivateParty() {
		var map = level.map, guests = level.data.guests;
		Assert.equals("Private Party", map.sectorAtWorld(7, 31).name);
		var guards = [for (g in guests) if (StringTools.startsWith(g.art, "security_") && map.sectorAtWorld(g.x, g.y + 2).name != "Security") g];
		Assert.equals(2, guards.length);
		for (g in guards) {
			Assert.isTrue(g.turns);
			Assert.isNull(g.walkTo);
		}
		// Between them and in.
		for (i in 0...31) Assert.isFalse(map.blocked(7, 22 + i * .2, .25), 'The way in is blocked at ${22 + i * .2}');
		var chair = Lambda.find(guests, g -> g.name == "Empty chair");
		Assert.isTrue(level.atPrivateTable(chair.x, chair.y, Math.PI / 2));
		Assert.isFalse(level.atPrivateTable(chair.x, chair.y, -Math.PI / 2));
		Assert.isFalse(map.blocked(chair.x, chair.y, .25));
		Assert.equals(4, [for (g in guests) if (map.sectorAtWorld(g.x, g.y).name == "Private Party" && StringTools.endsWith(g.art, "_seated")) g].length);
	}

	function testRangeLoanAndExit() {
		var range = new TargetRange(level);
		Assert.isFalse(range.atRack(58.5, 60.3, 0, 0));
		Assert.isFalse(range.atRack(61, 60.3, 0, Math.PI));
		Assert.isFalse(range.atRack(58, 57, 0, Math.PI));
		range.take(58.5, 60.3, 0, Math.PI);
		Assert.isTrue(range.equipped);
		Assert.isFalse(range.fire(58.5, 60.3, 1.6, Math.PI, 0));
		Assert.equals(30, range.ammo);
		Assert.isTrue(range.fire(63.5, 56.45, 1.6, 0, -.009));
		range.update(.01, level.map.roomAt(56.5, 56.5, 0)); // doorway
		Assert.isFalse(range.equipped);
		Assert.equals(0., range.kick);
		range.update(.2, level.map.roomAt(63.5, 56.45, 0));
		Assert.equals(0, range.score);
		Assert.isFalse(range.fire(63.5, 56.45, 1.6, 0, 0));
	}

	function testFiveTargetFacesAndGravity() {
		var range = new TargetRange(level), room = level.map.roomAt(63.5, 56.45, 0);
		range.take(58.5, 60.3, 0, Math.PI);
		var hits:Array<world.TargetRange.Impact> = [];
		range.onHit = p -> hits.push(p);
		for (i in 0...5) {
			var y = 52.95 + 1.75 * i;
			Assert.isTrue(range.fire(63.5, y, 1.32, 0, 0));
			Assert.isTrue(range.kick > 0);
			range.update(.02, room);
			Assert.equals(i, hits.length);
			Assert.isFalse(range.fire(63.5, y, 1.32, 0, 0));
			range.update(.14, room);
			Assert.equals(i + 1, hits.length);
			Assert.floatEquals(y, hits[i].y);
			Assert.floatEquals(94.26, hits[i].x);
			Assert.isTrue(hits[i].z < 1.32 && hits[i].z > 1.31);
		}
		Assert.equals(25, range.score);
		Assert.equals(25, range.ammo);
		// On line for the center of the next lane, but behind its partition.
		range.fire(63.5, 57.28, 1.32, Math.atan2(58.2 - 57.28, 94.26 - 63.5), 0);
		range.update(.2, room);
		Assert.equals("Miss", range.result);
		Assert.equals(25, range.score);
	}

	function testRangeRingsAndReload() {
		var range = new TargetRange(level), room = level.map.roomAt(63.5, 56.45, 0);
		range.take(58.5, 60.3, 0, Math.PI);
		for (i in 0...30) {
			var before = range.score, offset = [0., .20, .30, .4, .5, .65][i % 6];
			Assert.isTrue(range.fire(63.5, 56.45 + offset, 1.32, 0, 0));
			range.update(.2, room);
			Assert.equals(5 - i % 6, range.score - before);
		}
		Assert.isFalse(range.fire(63.5, 56.45, 1.32, 0, 0));
		range.reload();
		range.update(1, room);
		Assert.isFalse(range.fire(63.5, 56.45, 1.32, 0, 0));
		range.update(1, room);
		Assert.equals(30, range.ammo);
		range.putBack();
		Assert.isFalse(range.equipped);
		Assert.equals(0, range.score);
	}

	function testEveryWeaponOnTheRack() {
		var room = level.map.roomAt(63.5, 56.45, 0), drops = [];
		for (w in Weapon.ALL) {
			var range = new TargetRange(level);
			range.onHit = p -> drops.push(TargetRange.CENTER - p.z);
			range.take(58.5, 60.3, 0, Math.PI, w);
			Assert.equals(w, range.weapon);
			Assert.equals(w.capacity, range.ammo);
			Assert.isTrue(range.fire(63.5, 56.45, 1.32, 0, 0));
			range.update(.2, room);
			Assert.equals(5, range.score);
			range.reload();
			Assert.isFalse(range.fire(63.5, 56.45, 1.32, 0, 0));
			range.update(w.reload - .01, room);
			Assert.equals(w.capacity - 1, range.ammo);
			range.update(.02, room);
			Assert.equals(w.capacity, range.ammo);
			range.putBack();
			Assert.isNull(range.weapon);
		}
		// Slower rounds take longer to arrive, so they fall farther.
		Assert.equals(4, drops.length);
		for (i in 0...3) Assert.isTrue([drops[0], drops[1], drops[3], drops[2]][i] < [drops[1], drops[3], drops[2]][i]);
		Assert.isTrue(drops[2] < .05);
	}

	/** Holding the trigger fires at the weapon's own rate, whatever the frame rate. **/
	function testAutomaticFire() {
		var room = level.map.roomAt(63.5, 56.45, 0);
		for (w in [Weapon.M60, Weapon.P90]) for (fps in [30, 60, 144]) {
			var range = new TargetRange(level), hits = 0, left = 0., right = 0., high = 0.;
			range.onHit = _ -> hits++;
			range.take(58.5, 60.3, 0, Math.PI, w);
			for (_ in 0...fps * 2) {
				range.fire(63.5, 56.45, 1.32, 0, 0);
				left = Math.min(left, range.drift);
				right = Math.max(right, range.drift);
				high = Math.max(high, range.kick);
				range.update(1 / fps, room);
			}
			var fired = w.capacity - range.ammo;
			Assert.isTrue(Math.abs(fired - 2 / w.cycle) <= 1.5, '${w.name} fired $fired in two seconds at $fps fps');
			Assert.isTrue(hits >= fired - 1);
			Assert.isTrue(left < 0 && right > 0 && left >= -w.drift && right <= w.drift);
			Assert.isTrue(high > w.kick && high < w.kick * 3);
		}
		Assert.isFalse(Weapon.M16A4.auto || Weapon.M9.auto);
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

	/** Claude Van Darn has the west spare room to himself, with a clear way round it. **/
	function testLegionnaireGoesRoundTheSpareRoom() {
		var claude = [for (g in level.data.guests) if (g.name == "Claude Van Darn") g];
		Assert.equals(1, claude.length);
		var g = claude[0];
		Assert.equals("legionnaire", g.art);
		Assert.isNull(GuestRounds.problem(level.map, g));
		for (s in g.stops) Assert.equals("Spare Room (west)", level.map.roomAt(s.x, s.y, 0).name);
		Assert.equals(1, [for (s in g.stops) if (s.sits == true) s].length);
		Assert.isTrue([for (s in g.stops) if (s.sits != true && s.seconds > 0) s].length > 0);
		// Run the actual map timings. A short stop can otherwise end before a gesture starts.
		var route = new GuestRounds(g, 1.48, 8);
		var tidy = false, twirl = false, walked = false, returned = false;
		for (_ in 0...1800) {
			route.update(.05, 0, 0, false);
			switch route.pose {
				case Standing: if (route.row == 7) tidy = true;
				case Walking: walked = true;
				case Seated:
					if (route.row == 6) twirl = true;
					if (walked) returned = true;
			}
			if (returned) break;
		}
		Assert.isTrue(tidy, "No time to straighten his tunic");
		Assert.isTrue(twirl, "No time to twirl his mustache");
		Assert.isTrue(returned, "Did not return to the chair");
		for (other in level.data.guests) if (other != g) {
			var room = level.map.roomAt(other.x, other.y, other.z == null ? 0 : other.z);
			Assert.isTrue(room == null || room.name != "Spare Room (west)", '${other.name} is in his room');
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
