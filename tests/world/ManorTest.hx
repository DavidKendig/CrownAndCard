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

	/** The room someone or something on any floor is in. **/
	static function roomNameOf(x:Float, y:Float, ?z:Float):Null<String> {
		var s = level.map.roomAt(x, y, (z == null ? 0. : z) + .05);
		return s == null ? null : s.name;
	}

	function testLoadsCleanly() {
		Assert.same([], [for (p in MapData.check(level.data)) '${p.message} (${p.x}, ${p.y})']);
		Assert.isTrue(level.atDesk(53, 5, Math.PI / 2));
		Assert.isTrue(level.atDoor(53, 1.5));
		Assert.isTrue(level.atPrivateTable(7, 29.3, Math.PI / 2));
		Assert.equals(16, level.map.windows.length); // four beside the front doors and twelve in the ballroom
		Assert.equals(53., level.frontX());
		Assert.equals(2, level.lifts.length);
		Assert.equals(1, level.dumbwaiters.length);
	}

	/** Two sentries at its door, who turn to face the player, a velvet rope between them, and an empty chair among four guests. **/
	function testThePrivateParty() {
		var map = level.map, guests = level.data.guests;
		Assert.equals("Private Party", map.sectorAtWorld(7, 31).name);
		var guards = [for (g in guests) if (StringTools.startsWith(g.art, "security_") && roomNameOf(g.x, g.y + 2, g.z) != "Security") g];
		Assert.equals(2, guards.length);
		for (g in guards) {
			Assert.isTrue(g.turns);
			Assert.isNull(g.walkTo);
		}
		// Roped off between them until multiplayer is finished; clear behind that.
		var rope = Lambda.find(level.data.fixtures, f -> f.type == "velvetRope");
		Assert.isFalse(Level.MULTIPLAYER_OPEN);
		for (i in 0...31) {
			var y = 22 + i * .2;
			Assert.equals(Math.abs(y - rope.y) < .09 + .25, map.blocked(7, y, .25), 'on the way in at $y');
		}
		Assert.isFalse(reaches(map, 7, 22, 7, 28));
		Assert.equals(rope, level.ropeAt(7, 22.4, Math.PI / 2));
		Assert.isNull(level.ropeAt(7, 22.4, -Math.PI / 2));
		Assert.isNull(level.ropeAt(7, 21, Math.PI / 2));
		// Only a rope at this room is about playing with friends.
		Assert.isTrue(level.closesParty(rope));
		for (at in [[53., 12.], [29.5, 10.5], [7., 12.]]) Assert.isFalse(level.closesParty({type: "velvetRope", x: at[0], y: at[1]}), 'a rope at $at');
		Assert.isFalse(level.closesParty({type: "velvetRope", x: rope.x, y: rope.y, z: 4.5}));
		var chair = Lambda.find(guests, g -> g.name == "Empty chair");
		Assert.isTrue(level.atPrivateTable(chair.x, chair.y, Math.PI / 2));
		Assert.isFalse(level.atPrivateTable(chair.x, chair.y, -Math.PI / 2));
		Assert.isFalse(map.blocked(chair.x, chair.y, .25));
		Assert.equals(4, [for (g in guests) if (roomNameOf(g.x, g.y, g.z) == "Private Party" && StringTools.endsWith(g.art, "_seated")) g].length);
	}

	/** Whether a player can get from one spot to another through the part of the map around them. **/
	static function reaches(map:GridMap, x0:Float, y0:Float, x1:Float, y1:Float):Bool {
		final STEP = .05;
		var seen = new Map<Int, Bool>(), next = [{i: 0, j: 0}];
		while (next.length > 0) {
			var at = next.pop(), x = x0 + at.i * STEP, y = y0 + at.j * STEP, key = at.i * 4096 + at.j;
			if (seen.exists(key) || Math.abs(x - x0) > 7 || Math.abs(y - y0) > 8 || map.blocked(x, y, GridMap.WALKER)) continue;
			if (Math.abs(x - x1) < STEP && Math.abs(y - y1) < STEP) return true;
			seen.set(key, true);
			for (d in [[1, 0], [-1, 0], [0, 1], [0, -1]]) next.push({i: at.i + d[0], j: at.j + d[1]});
		}
		return false;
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
			"Garden Pavilion", "Portrait Gallery"]) Assert.notNull(room(name), name);
		for (name in ["Entrance Hall", "Ballroom Casino", "Conservatory", "Library"]) Assert.isTrue(room(name).tall >= 9, '$name is two stories high');
	}

	/** Double doors stand ajar from the hall into the casino and the conservatory, with room for two people to pass between them. **/
	function testDoubleDoorsOffTheHall() {
		var map = level.map;
		for (d in [{wall: 39.5, into: -1, room: "Ballroom Casino"}, {wall: 66.5, into: 1, room: "Conservatory"}]) {
			Assert.equals("Double Doorway", map.sectorAtWorld(d.wall, 5).name);
			Assert.equals(d.room, map.sectorAtWorld(d.wall + d.into * 2, 5).name);
			Assert.equals("Entrance Hall", map.sectorAtWorld(d.wall - d.into * 2, 5).name);
			for (y in [4.5, 5., 5.5]) for (i in -30...31) Assert.isFalse(map.blocked(d.wall + i * .1, y, .25), '${d.room}: the way in is blocked at ${d.wall + i * .1}, $y');
			// Two leaves, painted on both faces, on the room's side of the wall. Nobody walks through one.
			var leaves = [for (p in level.data.decals) if (p.art == "door" && Math.abs(p.x - d.wall) < 2 && Math.abs(p.y - 5) < 2) p];
			Assert.equals(4, leaves.length);
			for (p in leaves) {
				Assert.isTrue((p.x - d.wall) * d.into > .5 && p.h > 4);
				Assert.isTrue(map.blocked(p.x, p.y, .1));
			}
			Assert.equals(2, Lambda.count(leaves, p -> p.y > 5));
		}
	}

	/** The slot machines line the wall between the hall's doors and the cashier's cage, and leave the cashier a way out. **/
	function testSlotsBetweenTheDoorsAndTheCage() {
		var map = level.map, slots = Lambda.find(room("Ballroom Casino").stations, s -> s.label == "Slots");
		var cashier = Lambda.find(level.data.guests, g -> g.name == "Cashier");
		var gate = Lambda.find(level.data.decals, d -> d.art == "door-low" && roomNameOf(d.x, d.y, d.z) == "Ballroom Casino" && d.y > slots.y1 && d.facing == 270);
		Assert.notNull(gate);
		// Backs to the hall's wall, clear of the doors on one side and of the cage's staff door on the other.
		Assert.isTrue(slots.x1 <= 39 && slots.x1 > 38.9);
		Assert.isTrue(slots.y0 > 7.2 && slots.y1 < gate.y - 2 && gate.y < cashier.y);
		// The cashier can walk to the door from inside, and from the door out onto the floor.
		var y = cashier.y - .5;
		while (y > gate.y + .4) {
			Assert.isFalse(map.blocked(gate.x, y, .25), 'something in the cage at $y');
			y -= .1;
		}
		Assert.isTrue(map.blocked(gate.x, gate.y, .1)); // it's shut
		for (i in 4...18) for (x in [gate.x - .15, gate.x, gate.x + .15]) Assert.isFalse(map.blocked(x, gate.y - i * .1, .25), 'the cage door is blocked at ${gate.y - i * .1}');
		for (i in 0...31) Assert.isFalse(map.blocked(gate.x - i * .1, gate.y - 1, .3), 'no way out past ${gate.x - i * .1}');
	}

	/** All six of the Dining Hall's windows keep their picture, and look out through the wall behind it. **/
	function testTheDiningHallLooksOut() {
		var map = level.map, pictures = [for (d in level.data.decals) if (d.art == "window" && roomNameOf(d.x, d.y, d.z) == "Dining Hall") d];
		Assert.equals(6, pictures.length);
		Assert.equals(6, map.curtained.length);
		for (d in pictures) {
			var w = HouseWindows.behindPicture(map, d);
			Assert.notNull(w, 'the window at ${d.x} is only painted');
			// Behind the picture's frame, and right through the wall.
			Assert.isTrue(w.a0 > d.x - d.w / 2 && w.a1 < d.x + d.w / 2 && w.bottom > d.z && w.top < d.z + d.h);
			Assert.isTrue(w.depth > 0);
			// It's still a wall to walk into.
			Assert.isTrue(map.blocked(d.x, w.at + .5, .2));
		}
		// The one behind the pavilion looks out under its roof, the rest on open ground.
		Assert.equals(1, Lambda.count(map.curtained, w -> HouseWindows.beyond(map, w) != null));
	}

	#if js
	function testEveryRoomCanBeWalkedTo() {
		for (r in survey.rooms) {
			Assert.notNull(r.spot, '${r.name} has nowhere to stand');
			// The rope keeps everyone out of the Private Party until multiplayer is finished.
			if (r.name == "Private Party" && !Level.MULTIPLAYER_OPEN) Assert.isNull(r.walk, "The velvet rope lets people past");
			else Assert.notNull(r.walk, '${r.name} can\'t be reached on foot');
		}
		// The building is big, but no room is more than a minute's walk from the front desk, or a little over to the third floor by the back stairs.
		for (r in survey.rooms) if (r.walk != null) Assert.isTrue(r.walk < (r.storey == 2 ? 142 : 132), '${r.name} is ${r.walk} m away');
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

	/** The board can be played from every side, and even with all thirty men taken there's a way round it. **/
	function testTheGardenChessBoard() {
		Assert.equals(1, level.chessboards.length);
		var board = level.chessboards[0], map = level.map;
		Assert.equals("Chess player", level.chessPartner(board).name);
		for (at in [{x: board.x, y: board.y + 4.3, yaw: -90}, {x: board.x + 1.2, y: board.y - 4.3, yaw: 90}, {x: board.x + 4.5, y: board.y, yaw: 180}, {x: board.x - 4.4, y: board.y, yaw: 0}]) {
			Assert.isFalse(map.blocked(at.x, at.y, GridMap.WALKER, 0));
			Assert.equals(board, level.chessAt(at.x, at.y, at.yaw * Math.PI / 180, 0));
			Assert.isNull(level.chessAt(at.x, at.y, (at.yaw + 180) * Math.PI / 180, 0));
			Assert.isNull(level.chessAt(at.x, at.y, at.yaw * Math.PI / 180, 4.5));
		}
		board.begin("4k3/8/8/8/8/8/8/4K3 w - - 0 1");
		for (_ in 0...600) board.update(1 / 60);
		Assert.equals(30, Lambda.count(board.men, m -> m.spot >= 0));
		for (m in board.men) if (m.spot >= 0) {
			Assert.floatEquals(0, m.z);
			Assert.equals("Conservatory", map.roomAt(m.x, m.y, 0).name);
			for (g in level.data.guests) Assert.isTrue(Math.abs(g.x - m.x) > .6 || Math.abs(g.y - m.y) > .6, '${g.name} has a chessman on their feet');
		}
		Assert.isTrue(reaches(map, board.x, board.y + 4.3, board.x - 4.7, board.y - 3.4));
		Assert.isTrue(reaches(map, board.x, board.y + 4.3, board.x + 4.7, board.y - 3.4));
		board.begin(games.chess.ChessGame.unfinished().position.fen());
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
				case Talking: Assert.fail("Claude greeted someone outside the room");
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

	/** Offices, places to meet and bathrooms on the second floor, bedrooms with their bathrooms on the third. **/
	function testUpstairs() {
		for (storey => names in [1 => ["Second Floor Hall", "Stair Hall", "Secretary's Office", "Accounts Office", "Manager's Office", "Records Office", "Conference Room", "Board Room",
				"Meeting Room", "Women's Bathroom", "Men's Bathroom", "Secret Room, 2nd Floor", "Elevator", "Back Stairs"],
			2 => ["Third Floor Hall", "Master Bedroom", "Master Bathroom", "Ruby Bedroom", "Topaz Bedroom", "Emerald Bedroom", "Sapphire Bedroom", "Garnet Bedroom",
				"Onyx Bedroom", "Guest Bathroom", "Secret Room, 3rd Floor"]])
			for (name in names) {
				var there = [for (r in survey.rooms) if (r.name == name && r.storey == storey) r];
				// Behind solid walls the secret rooms aren't on the plan.
				Assert.equals(name == "Guest Bathroom" ? 6 : StringTools.startsWith(name, "Secret") && !StringTools.startsWith(name, "Secretary") && !level.secretsShow ? 0 : 1, there.length, name);
				for (r in there) Assert.isTrue(r.tall >= 3, '$name is only ${r.tall} m high');
			}
		Assert.equals(7, [for (r in survey.rooms) if (StringTools.endsWith(r.name, "Bedroom")) r].length);
		for (r in survey.rooms) if (StringTools.endsWith(r.name, "Bedroom"))
			Assert.equals(1, Lambda.count(level.data.fixtures, f -> f.type == "fourPosterBed" && roomNameOf(f.x, f.y, f.z) == r.name), r.name);
		Assert.equals("Second Floor", survey.storeyName(1));
		Assert.equals("Third Floor", survey.storeyName(2));
		Assert.equals("Cellar", survey.storeyName(-1));
	}

	/** Every bedroom has a door to the hall and one to a bathroom that nobody else can walk into. **/
	function testEveryBedroomHasItsOwnBathroom() {
		var map = level.map, doors:Array<Array<String>> = [], baths:Array<SurveyedRoom> = [], users:Array<Array<SurveyedRoom>> = [];
		for (cy in 0...map.height) for (cx in 0...map.width) {
			var s = map.roomAt(cx + .5, cy + .5, 9.05);
			if (s == null || s.name != "Bedroom Doorway") continue;
			for (way in [{x: 1, y: 0}, {x: 0, y: 1}]) {
				var a = survey.at(cx + .5 - way.x, cy + .5 - way.y, 9), b = survey.at(cx + .5 + way.x, cy + .5 + way.y, 9);
				if (a == null || b == null) continue;
				doors.push([a.name, b.name]);
				for (r in [a, b]) if (StringTools.endsWith(r.name, "Bathroom")) {
					var i = baths.indexOf(r), other = r == a ? b : a;
					if (i < 0) {
						i = baths.push(r) - 1;
						users.push([]);
					}
					if (users[i].indexOf(other) < 0) users[i].push(other);
				}
			}
		}
		Assert.equals(7, baths.length);
		for (u in users) Assert.equals(1, u.length, [for (r in u) r.name].join(" and ") + " share a bathroom");
		for (r in survey.rooms) if (StringTools.endsWith(r.name, "Bedroom")) {
			var beyond = [for (d in doors) if (d.indexOf(r.name) >= 0) d[0] == r.name ? d[1] : d[0]];
			Assert.contains("Third Floor Hall", beyond);
			Assert.contains(r.name == "Master Bedroom" ? "Master Bathroom" : "Guest Bathroom", beyond);
		}
		for (d in doors) if (StringTools.endsWith(d[0], "Bathroom") || StringTools.endsWith(d[1], "Bathroom")) Assert.isFalse(d.indexOf("Third Floor Hall") >= 0);
		// All of them have a toilet and somewhere to wash, and so have the second floor's two.
		for (r in survey.rooms) if (StringTools.endsWith(r.name, "Bathroom")) {
			function has(art:String) return Lambda.exists(level.data.decals, d -> StringTools.startsWith(d.art, art) && survey.at(d.x, d.y, d.z) == r);
			// The third floor's tubs and toilets are built of boxes: enamel ones, .62 and 1 m high, that nobody walks through.
			function stands(tall:Float) return Lambda.exists(level.map.props, p -> p.hidden == true && p.topTex == "enamel" && p.solid != false
				&& Math.abs(p.height - p.baseZ - tall) < .001 && survey.at((p.x0 + p.x1) / 2, (p.y0 + p.y1) / 2, 9) == r);
			Assert.isTrue((has("toilet") || stands(1)) && has("washstand-top") && has("mirror"), '${r.name} at ${r.x0}, ${r.y0} lacks something');
			if (r.storey == 2) Assert.isTrue(stands(.62), '${r.name} at ${r.x0}, ${r.y0} has no tub');
		}
	}

	/** Nothing is built into the two-story rooms or over the Dining Hall, whose windows need open sky. **/
	function testTallRoomsKeepTheirHeight() {
		var map = level.map, tall = ["Entrance Hall" => 9., "Ballroom Casino" => 9., "Conservatory" => 9., "Library" => 9., "Library Lift" => 9., "Dining Hall" => 6.];
		var seen = new Map<String, Int>();
		for (cy in 0...map.height) for (cx in 0...map.width) {
			var stack = map.stackAt(cx, cy);
			for (s in stack) if (tall.exists(s.name) && s.ceilZ == tall[s.name]) {
				Assert.equals(1, stack.length, '${s.name} has something over or under it at $cx, $cy');
				seen[s.name] = (seen.exists(s.name) ? seen[s.name] : 0) + 1;
			}
			// Rooms one above the other have a floor's thickness between them, which also keeps their lights apart.
			for (i in 1...stack.length) Assert.isTrue(stack[i].floorZ - stack[i - 1].ceilZ >= .39,
				'${stack[i].name} lies right on ${stack[i - 1].name} at $cx, $cy');
		}
		// All of each room, wall to wall.
		for (name => cells in ["Entrance Hall" => 544, "Ballroom Casino" => 874, "Conservatory" => 600, "Library" => 475, "Library Lift" => 9, "Dining Hall" => 490])
			Assert.equals(cells, seen[name], '$name has ${seen[name]} full-height cells');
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

	/** The library's lift only goes to the second floor. Another one, elsewhere, goes on from there to the third. **/
	function testElevatorToTheThirdFloor() {
		var map = level.map, lift = level.lifts[1], r = GridMap.WALKER;
		Assert.equals("Library Lift", roomNameOf(level.lifts[0].x, level.lifts[0].y));
		Assert.isTrue(level.lifts[0].opensNorth);
		Assert.equals("Elevator", roomNameOf(lift.x, lift.y, 4.5));
		Assert.floatEquals(4.5, lift.bottom);
		Assert.floatEquals(9, lift.top);
		Assert.isFalse(lift.opensNorth);
		Assert.isNull(lift.callableFrom(lift.x + 2, lift.y, 0)); // the corridor below has no elevator
		Assert.equals("Spare Room (west)", roomNameOf(lift.x, lift.y));
		for (floor in [4.5, 9.]) {
			lift.send(floor);
			while (lift.moving) lift.update(.05);
			var inside = map.slide(lift.x + 3, lift.y, -3, 0, r, floor);
			Assert.isTrue(lift.carries(inside.x, inside.y, inside.z), 'can\'t walk into the elevator at $floor');
			var out = map.slide(lift.x, lift.y, 3, 0, r, lift.z + Lift.THICKNESS);
			Assert.floatEquals(lift.x + 3, out.x);
			Assert.floatEquals(floor, out.z);
			Assert.equals(floor == 9 ? "Third Floor Hall" : "Stair Hall", roomNameOf(out.x, out.y, out.z));
			// Nobody walks into the shaft on the floor it isn't at.
			var other = 13.5 - floor;
			Assert.isTrue(map.slide(lift.x + 3, lift.y, -3, 0, r, other).x > lift.x + Lift.HALF);
			Assert.equals(other, lift.callableFrom(lift.x + 2, lift.y, other));
		}
		lift.send(lift.bottom);
		while (lift.moving) lift.update(.05);
	}

	/** They start at the back of the house and climb toward the front, up to the third floor's hall. **/
	function testBackStairs() {
		var map = level.map, r = GridMap.WALKER, at = {x: 54.5, y: 61., z: 4.5}, high = 4.5;
		Assert.equals("Back Stairs", roomNameOf(at.x, at.y, at.z));
		// From the second floor's hall to their foot, beside the flight.
		for (i in 0...90) Assert.isFalse(map.blocked(51.7, 52 + i * .1, r, 4.5), 'the way to the stairs is blocked at ${52 + i * .1}');
		while (at.y > 50.5) {
			var next = map.slide(at.x, at.y, 0, -.1, r, at.z);
			if (next.y > at.y - .09) break;
			Assert.isTrue(next.z >= at.z - .001 && next.z - at.z <= GridMap.STEP, 'a step from ${at.z} to ${next.z}');
			at = next;
		}
		Assert.isTrue(at.y <= 50.5, 'stuck on the stairs at ${at.y}');
		Assert.floatEquals(9, at.z);
		Assert.equals("Third Floor Hall", roomNameOf(at.x, at.y, at.z));
		// And down again.
		while (at.y < 60.5) {
			var next = map.slide(at.x, at.y, 0, .1, r, at.z);
			if (next.y < at.y + .09) break;
			at = next;
		}
		Assert.floatEquals(4.5, at.z);
		// The third floor ends at a railing, and nobody falls off the side of the flight.
		Assert.isTrue(map.slide(51.5, 51, 0, 3, r, 9).y < 52);
		Assert.isTrue(map.slide(54.5, 54, -3, 0, r, map.floorAt(54.5, 54, 8)).x > 53);
	}

	/** From the kitchen to the cellar and both floors upstairs, where it opens on the hall and into the secret rooms. **/
	function testTheKitchensDumbwaiter() {
		var map = level.map, d = level.dumbwaiters[0], r = GridMap.WALKER;
		var kitchen = room("Kitchen");
		Assert.isTrue(d.x + Dumbwaiter.HALF == kitchen.x1 && d.y + Dumbwaiter.HALF == kitchen.y1, "not in the kitchen's northeast corner");
		Assert.same(["Wine Cellar", "Kitchen", "Secret Room, 2nd Floor", "Second Floor Hall", "Secret Room, 3rd Floor", "Third Floor Hall"], [for (l in d.landings) l.room]);
		Assert.same(["Third Floor Hall", "Second Floor Hall", "Kitchen", "Wine Cellar"], [for (l in d.stops()) l.room]);
		Assert.equals("Kitchen", d.bound.room);
		var start = d.bound;
		for (l in d.landings) {
			d.send(l);
			var from = d.z, went = 0.;
			for (_ in 0...400) went += d.update(.05);
			Assert.isFalse(d.moving);
			Assert.floatEquals(l.floor, from + went);
			// In from where the hatch opens and out again, and nowhere else.
			for (other in d.landings) {
				var south = other.side == South, x = south ? d.x : d.x + 2.4, y = south ? d.y - 2.4 : d.y;
				Assert.equals(other.room, roomNameOf(x, y, other.floor));
				var p = map.slide(x, y, d.x - x, d.y - y, r, other.floor);
				Assert.equals(other == l, d.carries(p.x, p.y, p.z), '${other.room} with the car at ${l.room}');
				if (other.floor != l.floor) continue;
				var out = map.slide(d.x, d.y, x - d.x, y - d.y, r, d.z + Dumbwaiter.THICKNESS);
				Assert.equals(other == l, !d.carries(out.x, out.y, out.z), 'out to ${other.room} with the car at ${l.room}');
			}
			// The other two sides are walls.
			Assert.isTrue(d.carries(map.slide(d.x, d.y, -3, 0, r, d.z + Dumbwaiter.THICKNESS).x, d.y, d.z));
			Assert.isTrue(d.carries(d.x, map.slide(d.x, d.y, 0, 3, r, d.z + Dumbwaiter.THICKNESS).y, d.z));
		}
		d.send(start);
		for (_ in 0...400) d.update(.05);
	}

	/** The manor with its secret rooms' walls as given, whichever way the map has them now. **/
	static function withWalls(walls:String):Level {
		var data = MapData.parse(MapData.stringify(level.data));
		data.secretWalls = walls;
		return new Level(data);
	}

	/** The entrance hall's curved flights are on the plans of the two floors they join, and the landing is on the upper one's. **/
	function testTheCurvedStairsOnThePlans() {
		var kinds = [for (storey in survey.lowest...survey.highest + 1) [for (a in level.map.arcs) if (a.walkable == true && survey.touches(a, storey)) a.kind]];
		Assert.same([[], ["stair", "stair"], ["stair", "stair", "landing"], []], kinds);
	}

	/** Behind glass while they're being tried out. With solid walls nothing shows that they're there. **/
	function testTheSecretRooms() {
		var open = withWalls(SecretRooms.CLEAR), hidden = withWalls(SecretRooms.SOLID), seen = new Survey(open), plan = new Survey(hidden);
		Assert.equals(2, open.secretRooms.length);
		Assert.isTrue(open.secretsShow);
		Assert.isFalse(hidden.secretsShow);
		for (l in [open, hidden]) if (l.data.secretWalls != level.data.secretWalls) Assert.same([], [for (p in MapData.check(l.data)) p.message]);
		for (i => s in open.secretRooms) {
			Assert.isTrue(SecretRooms.exists(s.def.type));
			var w = s.def.wall, x = (w.x0 + w.x1) / 2, y = (w.y0 + w.y1) / 2, z = s.space.floor, r = GridMap.WALKER;
			// Off the main hall, through the glass.
			Assert.equals(i == 0 ? "Second Floor Hall" : "Third Floor Hall", roomNameOf(w.x1 + .5, y, z));
			Assert.floatEquals(w.x0 - 1, open.map.slide(w.x1 + 1, y, -3, 0, r, z).x);
			Assert.isTrue(hidden.map.slide(w.x1 + 1, y, -3, 0, r, z).x > w.x1);
			Assert.isNull(hidden.map.roomAt(x, y, z + .05));
			Assert.isTrue(Lambda.exists(seen.rooms, r -> r.name == s.def.name));
			Assert.isNull(plan.at(w.x0 - 1, y, z));
			Assert.isFalse(Lambda.exists(plan.rooms, r -> r.name == s.def.name));
		}
		// The dumbwaiter still goes there.
		Assert.equals(2, Lambda.count(hidden.dumbwaiters[0].landings, l -> l.secret));
	}

	/** Whatever type is in them, people get in from the dumbwaiter and through the glass, and from one to the other. **/
	function testEverySecretRoomTypeCanBeWalkedInto() {
		var open = withWalls(SecretRooms.CLEAR), map = open.map, d = open.dumbwaiters[0], r = GridMap.WALKER;
		for (s in open.secretRooms) {
			var hatch = Lambda.find(d.landings, l -> l.room == s.def.name), z = s.space.floor, glass = s.space.glass;
			Assert.equals(1, s.space.hatches.length);
			d.send(hatch);
			while (d.moving || hatch.up < 1) d.update(.05);
			for (type in SecretRooms.TYPES) {
				s.fill(type);
				var at = map.slide(d.x, d.y, 0, -3, r, z + Dumbwaiter.THICKNESS);
				Assert.floatEquals(d.y - 3, at.y, '${type.id} is in the way of the hatch');
				var level = map.slide(at.x, at.y, 0, glass.y - at.y, r, z);
				Assert.floatEquals(glass.y, level.y, '${type.id} is in the way');
				Assert.floatEquals(glass.x + 1.5, map.slide(level.x, level.y, glass.x + 1.5 - level.x, 0, r, z).x, '${type.id} is in the way of the glass');
			}
		}
	}
}
