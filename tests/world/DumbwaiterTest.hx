// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import utest.Assert;
import world.MapData;

/** The dumbwaiter (§4.2) in a small house. ManorTest rides the kitchen's. **/
class DumbwaiterTest extends utest.Test {
	/** A shaft at x 6 - 8, y 5 - 7, with a room to its south on both storeys and one to its east upstairs. **/
	static function house():MapFile {
		var m = MapData.blank("Pantry");
		m.rows = ["##############", "##############", "##############", "######ss######", "######ss######", "#aaaaaaaaaaaa#", "#aaaaaaaaaaaa#", "#aaaaaaaaaaaa#", "#aaaaaaaaaaaa#", "##############"];
		m.storeys = [{name: "Upper", rows: ["##############", "##############", "##############", "########ccccc#", "########ccccc#", "#bbbbbbbbbbbb#", "#bbbbbbbbbbbb#", "#bbbbbbbbbbbb#", "#bbbbbbbbbbbb#", "##############"]}];
		function room(key:String, name:String, floor:Float, ceiling:Float)
			m.sectors.push({key: key, name: name, floorZ: floor, ceilZ: ceiling, floorTex: "slate", ceilTex: "coffer", wallTex: "planks", upperTex: "planks", shade: 9});
		room("s", "Shaft", 0, 7);
		room("b", "Landing", 4, 7);
		room("c", "Linen Room", 4, 7);
		m.fixtures.push({type: "dumbwaiter", x: 7, y: 6});
		m.lights[0].x = 4;
		m.lights[0].y = 3;
		return m;
	}

	function testOnlyOneHatchIsOpen() {
		var level = new Level(house()), d = level.dumbwaiters[0];
		Assert.same([], [for (p in MapData.check(level.data)) if (p.message.indexOf("No front desk") < 0) p.message]);
		Assert.same(["Parlour", "Landing", "Linen Room"], [for (l in d.landings) l.room]);
		Assert.equals("Parlour", d.bound.room);
		for (l in d.landings) {
			d.send(l);
			if (d.moving) for (o in d.landings) Assert.isTrue(o.gate.solid); // shut on the way
			while (d.moving) d.update(.05);
			// It still looks shut, so nobody walks through it yet.
			if (l.up == 0) Assert.isTrue(l.gate.solid);
			for (_ in 0...10) d.update(.05);
			for (o in d.landings) {
				Assert.equals(o != l, o.gate.solid, '${o.room} while the car is at ${l.room}');
				Assert.equals(o == l ? 1. : 0., o.up);
			}
		}
	}

	/** On a floor with a hatch on two sides, someone in the car opens the other one by facing it. **/
	function testTheHatchAcross() {
		var d = new Level(house()).dumbwaiters[0], landing = d.landings[1], linen = d.landings[2];
		d.send(landing);
		Assert.isNull(d.facing(7, 6, 0, false)); // not on the way
		while (d.moving) d.update(.05);
		Assert.equals(linen, d.facing(7, 6, 0, false));
		Assert.isNull(d.facing(7, 6, Math.PI, false));
		Assert.isNull(d.facing(7, 6, -Math.PI / 2, false));
		d.send(linen);
		Assert.isFalse(d.moving);
		Assert.equals(landing, d.facing(7, 6, -Math.PI / 2, false));
		Assert.isNull(d.facing(7, 6, 0, false));
	}

	/** While secrets are kept, only a rider who steps right up to the paneling finds the hatch behind it. **/
	function testASecretHatchHasToBeFound() {
		var m = house();
		m.sectors[3].floorZ += .1; // a step up from the landing
		m.secretRooms = [{name: "Hideout", key: "c", type: "blank", wall: {x0: 13, y0: 5, x1: 14, y1: 7}}];
		Assert.same([], problems(m));
		var level = new Level(m), d = level.dumbwaiters[0];
		Assert.same(["Landing", "Parlour"], [for (l in d.stops()) l.room]);
		d.send(d.landings[1]);
		while (d.moving) d.update(.05);
		Assert.equals("Hideout", d.facing(7, 6, 0, true).room);
		Assert.isNull(d.facing(7, 6, 0, false));
		Assert.isNull(d.facing(7.6, 6, .5, false));
		Assert.equals("Hideout", d.facing(7.6, 6, .1, false).room);
		Assert.isTrue(level.map.slide(7, 6, .6, 0, .25, d.z + Dumbwaiter.THICKNESS).x > 7.55); // there's room to
	}

	function testCallingIt() {
		var level = new Level(house()), d = level.dumbwaiters[0], map = level.map;
		Assert.equals("Parlour", d.at(7, 4, 0).room);
		Assert.equals("Landing", d.at(7, 4, 4).room);
		Assert.equals("Linen Room", d.at(9, 6, 4).room);
		Assert.isNull(d.at(9, 4, 0)); // round the corner
		Assert.isNull(d.at(7, 2, 0)); // too far
		Assert.isNull(d.at(7, 6, 0)); // in the car
		Assert.isTrue(d.carries(7, 6, 0));
		// Nobody falls down the shaft while the car is elsewhere.
		Assert.isTrue(map.slide(10, 6, -3, 0, .25, 4).x > 8);
		Assert.isTrue(map.slide(7, 3, 0, 3, .25, 4).y < 5);
		Assert.isTrue(d.carries(7, map.slide(7, 3, 0, 3, .25, 0).y, 0));
	}

	/** Riding it, feet stay on its floor all the way, and its hatches never shut on anyone. **/
	function testRiders() {
		var d = new Level(house()).dumbwaiters[0], feet = d.z + Dumbwaiter.THICKNESS, at = d.clear(7.9, 5.02);
		Assert.isTrue(Math.abs(at.x - 7) <= Dumbwaiter.HALF - .25 && Math.abs(at.y - 6) <= Dumbwaiter.HALF - .25);
		d.send(d.landings[1]);
		while (d.moving) {
			Assert.isTrue(d.carries(at.x, at.y, feet));
			feet += d.update(1 / 30);
		}
		Assert.floatEquals(4 + Dumbwaiter.THICKNESS, feet);
	}

	/** Walking on the way, in any direction and at any speed, nobody gets out through a hatch or into a wall. **/
	function testNobodyWalksOutOnTheWay() {
		var level = new Level(house()), d = level.dumbwaiters[0], dt = 1 / 30;
		for (from in d.landings) for (to in d.landings) if (from.floor != to.floor) for (speed in [2.2, 4.2]) for (i in 0...24) {
			d.send(from);
			while (d.moving) d.update(.1);
			var a = i * Math.PI / 12, x = d.x, y = d.y, feet = d.z + Dumbwaiter.THICKNESS, out = false;
			d.send(to);
			while (d.moving) {
				var riding = d.carries(x, y, feet);
				d.update(dt);
				if (riding) feet = d.z + Dumbwaiter.THICKNESS;
				var p = level.map.slide(x, y, Math.cos(a) * speed * dt, Math.sin(a) * speed * dt, GridMap.WALKER, feet);
				x = p.x;
				y = p.y;
				feet = p.z;
				if (!d.carries(x, y, feet)) out = true;
			}
			Assert.isFalse(out, 'out of the car from ${from.room} to ${to.room}, heading ${i * 15}');
		}
	}

	/** Someone at the bottom of the empty shaft can call the car down and ride out. **/
	function testUnderTheCar() {
		var d = new Level(house()).dumbwaiters[0];
		d.send(d.landings[1]);
		while (d.moving) d.update(.05);
		Assert.equals("Parlour", d.at(7.3, 6.2, 0).room);
		Assert.isNull(d.at(7.3, 6.2, 2));
	}

	static function problems(m:MapFile):Array<String>
		return [for (p in MapData.check(m)) if (p.message.indexOf("No front desk") < 0) p.message];

	/** Wherever it's put, the map can still be checked and built, and Haxen says what's wrong. **/
	function testABadShaftIsNamed() {
		var m = house();
		for (i in 0...26) for (y in [3., 5.4, 6., 6.5]) {
			m.fixtures[m.fixtures.length - 1].x = 1 + i * .5 + (i % 3) * .1;
			m.fixtures[m.fixtures.length - 1].y = y;
			Assert.isTrue(problems(m).length > 0 || y == 6);
		}
		// Out in a room there's nowhere for it to go, and the room stays a room.
		m = house();
		m.fixtures[m.fixtures.length - 1].x = 4;
		m.fixtures[m.fixtures.length - 1].y = 3;
		Assert.isTrue(problems(m)[0].indexOf("nowhere to stop") >= 0);
		Assert.isTrue(Lambda.exists(new Survey(new Level(m)).rooms, r -> r.name == "Parlour"));
		m = house();
		m.fixtures[m.fixtures.length - 1].x = 7.1;
		Assert.isTrue(problems(m)[0].indexOf("whole meters") >= 0);
		// A room against its west side is open to the shaft.
		m = house();
		m.rows[3] = "#####ass######";
		Assert.same(["The dumbwaiter's shaft is open to Parlour: it needs a wall on its west side."], problems(m));
		// The shaft ends too low for the upper floor.
		m = house();
		m.sectors[1].ceilZ = 5.5;
		Assert.equals(2, [for (p in problems(m)) if (p.indexOf("doesn't stop at") >= 0) p].length);
		// The shaft has to be one room 2 m square, with openings as wide.
		var oneRoom = "The dumbwaiter's shaft has to be one room, 2 x 2 m and as tall as the whole ride, painted on the lowest floor only.";
		m = house();
		m.sectors[1].ceilZ = 4;
		m.sectors.push({key: "t", name: "Shaft, top", floorZ: 4, ceilZ: 7, floorTex: "slate", ceilTex: "coffer", wallTex: "planks", upperTex: "planks", shade: 9});
		m.storeys[0].rows[3] = "######ttccccc#";
		m.storeys[0].rows[4] = "######ttccccc#";
		Assert.contains(oneRoom, problems(m));
		for (rows in [["######ss######", "######ss######", "######ss######"], ["##############", "#####sss######", "#####sss######"], ["##############", "#######s######", "######ss######"]]) {
			m = house();
			for (i in 0...3) m.rows[2 + i] = rows[i];
			Assert.contains(oneRoom, problems(m), rows.join(" "));
		}
		for (row in ["#######d######", "######d#######"]) {
			m = house();
			m.sectors.push({key: "d", name: "Doorway", floorZ: 0, ceilZ: 2.5, floorTex: "slate", ceilTex: "coffer", wallTex: "planks", upperTex: "planks", shade: 9});
			m.rows[5] = row;
			var said = problems(m), stops = Lambda.exists(new Level(m).dumbwaiters[0].landings, l -> l.floor == 0);
			Assert.equals(!stops, said.indexOf("The dumbwaiter doesn't stop at Doorway: the opening has to be 2 m wide, like the shaft.") >= 0, said.join(" "));
			Assert.isTrue(said.length > 0, row);
		}
		// Furniture in front of a hatch.
		m = house();
		m.props.push({x0: 6, y0: 4.3, x1: 8, y1: 4.8, height: 1, topTex: "tableWood", sideTex: "tableWood"});
		Assert.same(["Something is in the way at Parlour: keep 1 m clear in front of the dumbwaiter's hatch, as wide as the shaft."], problems(m));
		// Nothing but a secret room up there: riders would never learn of it, or get there.
		m = house();
		m.storeys[0].rows = [for (r in m.storeys[0].rows) StringTools.replace(r, "b", "#")];
		m.secretRooms = [{name: "Hideout", key: "c", type: "blank", wall: {x0: 9, y0: 4, x1: 11, y1: 5}}];
		Assert.isTrue(Lambda.exists(problems(m), p -> p.indexOf("can't open Hideout") >= 0));
	}

	/** A room exactly as high as a hatch is high enough, whatever its floor's height comes to in floating point. **/
	function testRoomsAsLowAsAHatch() {
		for (floor in [3., 3.5, 4., 4.5, 4.7, 5.]) {
			var m = house();
			for (i in [2, 3]) {
				m.sectors[i].floorZ = floor;
				m.sectors[i].ceilZ = Math.round((floor + Dumbwaiter.TALL) * 1000) / 1000;
			}
			m.sectors[1].ceilZ = m.sectors[2].ceilZ;
			m.sectors[0].ceilZ = 2.9;
			Assert.same([], problems(m), 'floor at $floor');
			Assert.equals(3, new Level(m).dumbwaiters[0].landings.length, 'floor at $floor');
		}
	}

	/** A secret room's furniture leaves its hatch clear, on whichever side the shaft is. **/
	function testSecretFurnitureKeepsOffTheHatch() {
		for (type in SecretRooms.TYPES) for (y in [4, 7, 8, 11]) { // the shaft's south edge
			var m = MapData.blank("Pantry");
			m.rows = [for (row in 0...14) switch 13 - row {
				case 0, 13: "#################";
				case 1, 2: "#aaaaaaaaaaaaaaa#";
				case 3: "##############aa#";
				case cy: "###" + (cy == y || cy == y + 1 ? "ss" : "##") + "bbbbbbbb#aa#";
			}];
			for (r in [{key: "s", name: "Shaft"}, {key: "b", name: "Cupboard"}])
				m.sectors.push({key: r.key, name: r.name, floorZ: 0, ceilZ: 3.4, floorTex: "slate", ceilTex: "coffer", wallTex: "planks", upperTex: "planks", shade: 9});
			m.start.x = m.lights[0].x = 4;
			m.start.y = m.lights[0].y = 2;
			m.fixtures.push({type: "dumbwaiter", x: 4, y: y + 1});
			m.secretRooms = [{name: "Hideout", key: "b", type: type.id, wall: {x0: 13, y0: 7, x1: 14, y1: 10}}];
			Assert.isFalse(Lambda.exists(problems(m), p -> p.indexOf("in the way") >= 0), '${type.id}, shaft at $y');
			var level = new Level(m), d = level.dumbwaiters[0];
			Assert.floatEquals(6.6, level.map.slide(d.x, d.y, 2.6, 0, GridMap.WALKER, Dumbwaiter.THICKNESS).x, '${type.id}, shaft at $y');
		}
	}

	/** Walled in, it's left out and Haxen says why. **/
	function testNowhereToStop() {
		var m = house();
		m.rows = [for (r in m.rows) StringTools.replace(r, "a", "#")];
		m.storeys[0].rows = [for (r in m.storeys[0].rows) ~/[bc]/g.replace(r, "#")];
		m.start.x = 7;
		m.start.y = 6;
		Assert.equals(0, new Level(m).dumbwaiters.length);
		Assert.isTrue(Lambda.exists(MapData.check(m), p -> p.message.indexOf("nowhere to stop") >= 0));
	}
}
