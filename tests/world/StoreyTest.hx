// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import utest.Assert;
import world.GridMap.Sector;

/** Stacked storeys, curved stairs, lifts and game stations, on small maps of their own. **/
class StoreyTest extends utest.Test {
	static function room(name:String, floor:Float, ceil:Float):Sector
		return {name: name, floorZ: floor, ceilZ: ceil, floorTex: "stone", ceilTex: "stone", wallTex: "damask", upperTex: "damask", shade: 8};

	/** A 9 m hall (cells 1-5) beside a low room with a gallery over it (cells 6-9). **/
	static function stacked():GridMap {
		var rows = ["###########"].concat([for (_ in 0...8) "#hhhhhllll#"]).concat(["###########"]);
		var upper = ["###########"].concat([for (_ in 0...8) "######gggg#"]).concat(["###########"]);
		return new GridMap(rows, ["h" => room("Hall", 0, 9), "l" => room("Low", 0, 4), "g" => room("Gallery", 4.5, 9)], [upper]);
	}

	function testRoomsStack() {
		var m = stacked();
		Assert.equals("Low", m.roomAt(8, 5, 0).name);
		Assert.equals("Gallery", m.roomAt(8, 5, 4.5).name);
		Assert.equals("Gallery", m.roomAt(8, 5, 6).name);
		Assert.equals("Hall", m.roomAt(3, 5, 6).name);
		Assert.isNull(m.roomAt(0, 5, 0));
		Assert.floatEquals(0, m.floorAt(8, 5, 0));
		Assert.floatEquals(4.5, m.floorAt(8, 5, 4.5));
		Assert.floatEquals(9, m.roofAt(8, 5));
		Assert.isNull(m.roofAt(0, 0));
		// Between the ceiling and the floor above it there's only slab.
		Assert.isTrue(m.openAt(8, 5, 3.9));
		Assert.isFalse(m.openAt(8, 5, 4.2));
		Assert.isTrue(m.openAt(8, 5, 4.6));
	}

	function testWalkingUnderAndOnAGallery() {
		var m = stacked();
		// Below, the hall and the low room are one space.
		var p = m.slide(3, 5, 5, 0, .25, 0);
		Assert.floatEquals(8, p.x);
		Assert.floatEquals(0, p.z);
		// Above, the gallery's open edge has no floor beyond it, so it can't be stepped off.
		p = m.slide(8, 5, -5, 0, .25, 4.5);
		Assert.isTrue(p.x >= 6);
		Assert.floatEquals(4.5, p.z);
		// Head height matters: a 1.5 m gap isn't a way through.
		var low = new GridMap(["####", "#ab#", "####"], ["a" => room("A", 0, 3), "b" => room("B", 0, 1.5)]);
		Assert.isTrue(low.blocked(2.5, 1.5, .25, 0));
		Assert.isFalse(low.blocked(1.5, 1.5, .2, 0));
	}

	function testCurvedStairsClimbBothWays() {
		var rows = [StringTools.lpad("", "#", 30)].concat([for (_ in 0...26) "#" + StringTools.lpad("", "h", 28) + "#"]).concat([StringTools.lpad("", "#", 30)]);
		var m = new GridMap(rows, ["h" => room("Hall", 0, 9)]);
		CurvedStairs.furnish(m, 15, 13);
		for (east in [true, false]) {
			var r = (CurvedStairs.INNER + CurvedStairs.OUTER) / 2, foot = east ? 0. : Math.PI;
			var x = 15 + r * Math.cos(foot), y = 12.6, z = 0.;
			// Follow the curve in short steps, as a walking player does.
			function follow(from:Float, to:Float) for (i in 0...241) {
				var a = from + (to - from) * i / 240;
				var p = m.slide(x, y, 15 + r * Math.cos(a) - x, 13 + r * Math.sin(a) - y, .25, z);
				x = p.x;
				y = p.y;
				z = p.z;
			}
			follow(foot, Math.PI / 2);
			Assert.floatEquals(CurvedStairs.RISE, z);
			Assert.isTrue(Math.abs(x - 15) < .1);
			// The balustrade holds at the landing's edge.
			var edge = m.slide(x, y, 0, -4, .25, z);
			Assert.isTrue(edge.y > 13 + CurvedStairs.INNER);
			Assert.floatEquals(CurvedStairs.RISE, edge.z);
			follow(Math.PI / 2, foot);
			Assert.isTrue(z < .1);
		}
		// Under the landing there's room to walk through on the ground floor.
		Assert.isFalse(m.blocked(15, 24, .25, 0));
		Assert.floatEquals(0, m.floorAt(15, 24, 0));
		Assert.floatEquals(CurvedStairs.RISE, m.floorAt(15, 24, CurvedStairs.RISE));
	}

	function testLiftCarriesItsRider() {
		var m = stacked();
		// A shaft in the hall beside the gallery's edge at x 6.
		var lift = new Lift(m, 4.7, 5, 0, 4.5), x = 4.7, y = 5., z = m.floorAt(4.7, 5, 0);
		Assert.floatEquals(Lift.THICKNESS, z);
		Assert.isTrue(lift.carries(x, y, z));
		Assert.isNull(lift.callableFrom(x, y, z));
		// At the bottom the east gate is shut and the north one open.
		Assert.isTrue(m.slide(x, y, 0, 2, .25, z).y > 6.9);
		lift.ride();
		var ticks = 0, left = false;
		while (lift.moving && ticks++ < 1000) {
			// Nobody walks off the platform while it moves.
			if (m.slide(x, y, 0, 2, .25, z).y >= 5 + Lift.HALF) left = true;
			z += lift.update(.05);
		}
		Assert.isFalse(left);
		Assert.floatEquals(4.5 + Lift.THICKNESS, z);
		// Off onto the gallery through the east gate.
		var p = m.slide(x, y, 3, 0, .25, z);
		Assert.floatEquals(7.7, p.x);
		Assert.floatEquals(4.5, p.z);
		// Down in the hall someone else can call it back.
		Assert.equals(0., lift.callableFrom(4.7, 6.8, 0));
		lift.send(0);
		while (lift.moving) lift.update(.05);
		Assert.floatEquals(0, lift.z);
	}

	function testStationsTurn() {
		var s = GameTables.get("blackjack");
		Assert.equals(0, GameTables.turns(null));
		Assert.equals(0, GameTables.turns(270));
		Assert.equals(1, GameTables.turns(0));
		Assert.equals(2, GameTables.turns(90));
		Assert.equals(3, GameTables.turns(180));
		// Guests sit south of a table facing south, and east of one facing east.
		Assert.isTrue(GameTables.at(s, 10, 10, 270, 10, 8.8, Math.PI / 2));
		Assert.isFalse(GameTables.at(s, 10, 10, 270, 10, 8.8, -Math.PI / 2));
		Assert.isFalse(GameTables.at(s, 10, 10, 270, 10, 11.2, -Math.PI / 2)); // the dealer's side
		Assert.isTrue(GameTables.at(s, 10, 10, 0, 11.2, 10, Math.PI));
		// Round tables are played from anywhere.
		var round = GameTables.get("war");
		for (a in 0...8) {
			var t = a * Math.PI / 4;
			Assert.isTrue(GameTables.at(round, 5, 5, null, 5 + 1.2 * Math.cos(t), 5 + 1.2 * Math.sin(t), t + Math.PI));
		}
		// A turned table takes its woodwork with it.
		var m = stacked();
		GameTables.furnish(m, s, 3, 5, 0);
		Assert.isTrue(m.blocked(3, 6.1, .1, 0));
		Assert.isFalse(m.blocked(4.1, 5, .1, 0));
	}

	/** Every game has its own top, and it lies on its table unstretched. **/
	function testStationsHaveTheirOwnPictures() {
		var seen = new Map<String, String>();
		for (s in GameTables.ALL) for (p in GameTables.pictures(s)) {
			Assert.isFalse(seen.exists(p), '${s.game} borrows $p from ${seen.get(p)}');
			seen.set(p, s.game);
		}
		Assert.equals("manor/table-three-card-poker.png", GameTables.get("three-card-poker").top);
		// Neighboring machines never stand at the same reels.
		var slots = GameTables.get("slots");
		for (i in 1...Std.int(slots.w)) Assert.notEquals(GameTables.front(slots, i - 1), GameTables.front(slots, i));
		#if sys
		for (s in GameTables.ALL) for (p in GameTables.pictures(s)) {
			var shape = switch s.shape {
				case Table: s.w / s.d;
				case Tub: (s.w - 2 * GameTables.RAIL) / (s.d - 2 * GameTables.RAIL);
				case Wheel if (p != s.top): s.w / GameTables.COUNTER;
				case Machines: 1 / 1.88;
				default: 1.;
			}
			if (!sys.FileSystem.exists("res/" + p)) {
				Assert.fail('${s.game} has no picture $p');
				continue;
			}
			// A PNG's size stands at bytes 16 to 23, high byte first.
			var file = sys.io.File.read("res/" + p);
			file.bigEndian = true;
			file.seek(16, SeekBegin);
			var w = file.readInt32(), h = file.readInt32();
			file.close();
			Assert.isTrue(Math.abs(w / h / shape - 1) < .015, '$p is $w x $h on a surface of ${shape} to 1');
		}
		#end
	}

	function testStationWoodwork() {
		// The craps tub's rail is wood outside and rubber inside, and leaves the layout's floor clear.
		var m = stacked(), craps = GameTables.get("craps"), w = craps.w / 2 - GameTables.RAIL, d = craps.d / 2 - GameTables.RAIL;
		GameTables.furnish(m, craps, 3, 5, 270);
		var lining = [for (p in m.props) if (p.sideTex == "crapsRubber") p];
		Assert.equals(4, lining.length);
		for (p in m.props) if (p.height > 1) {
			Assert.isTrue(p.x0 >= 3 + w - 1e-9 || p.x1 <= 3 - w + 1e-9 || p.y0 >= 5 + d - 1e-9 || p.y1 <= 5 - d + 1e-9);
			Assert.equals("banisterWood", p.topTex);
			for (o in m.props) if (o != p && o.height > 1)
				Assert.isTrue(p.x0 >= o.x1 - 1e-9 || o.x0 >= p.x1 - 1e-9 || p.y0 >= o.y1 - 1e-9 || o.y0 >= p.y1 - 1e-9, "rails overlap and would flicker");
		}
		for (p in lining) Assert.isTrue(Math.abs(Math.abs(p.x0 + p.x1 - 6) / 2 - w - .01) < 1e-9 || Math.abs(Math.abs(p.y0 + p.y1 - 10) / 2 - d - .01) < 1e-9);
		// The Big Six pointer hangs just in front of the wheel, over the top of its rim, whichever way the station faces.
		for (facing in [270, 0, 90, 180]) {
			m = stacked();
			var six = GameTables.get("big-six"), t = GameTables.turns(facing);
			GameTables.furnish(m, six, 3, 5, facing);
			var tongue = Lambda.find(m.props, p -> p.sideTex == "leather");
			var at = GameTables.turn((tongue.x0 + tongue.x1) / 2 - 3, (tongue.y0 + tongue.y1) / 2 - 5, -t & 3);
			Assert.floatEquals(0, at.x);
			var gap = six.d / 2 - GameTables.WHEEL_BACK - at.y;
			Assert.isTrue(gap > .01 && gap < .04, 'the pointer is $gap m in front of the wheel');
			// The wheel reaches from 0.55 to 2.65 m.
			Assert.isTrue(tongue.baseZ < 2.6 && tongue.height > 2.6);
			Assert.isFalse(tongue.solid);
		}
	}

	function testMapFileKeepsTheNewParts() {
		var m = MapData.blank("Two Floors");
		m.storeys = [{name: "Upper", rows: [for (r in m.rows) StringTools.lpad("", "#", r.length)]}];
		m.decals = [{art: "portrait-1", x: 3, y: 3, z: 1, w: 1, h: 2, facing: 90}, {art: "sign:BAR", x: 3, y: 3, z: 1, w: 1, h: 2, facing: 0, flat: true}];
		m.fixtures.push({type: "gameTable", x: 5, y: 5, game: "craps", facing: 90});
		m.guests.push({name: "Upstairs", x: 5, y: 5, z: 4.5, facing: 0, art: "statue_lady"});
		m.sectors[0].visibility = .3;
		var once = MapData.stringify(MapData.parse(MapData.stringify(m)));
		var again = MapData.parse(once);
		Assert.equals(once, MapData.stringify(again));
		Assert.equals("Upper", again.storeys[0].name);
		Assert.equals("craps", again.fixtures[again.fixtures.length - 1].game);
		Assert.isTrue(again.decals[1].flat);
		Assert.floatEquals(4.5, again.guests[again.guests.length - 1].z);
		Assert.floatEquals(.3, again.sectors[0].visibility);
		// Broken ones are reported, not loaded.
		again.storeys[0].rows.pop();
		Assert.isTrue(MapData.hasErrors(MapData.check(again)));
		m.fixtures.push({type: "gameTable", x: 5, y: 5, game: "tiddlywinks"});
		Assert.isTrue(MapData.hasErrors(MapData.check(m)));
	}
}
