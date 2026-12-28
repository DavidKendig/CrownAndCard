// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import haxen.Floors;
import haxen.Pictures;
import haxen.Plan;
import utest.Assert;
import world.GridMap.Prop;
import world.MapData;

/** The floors Haxen edits: their heights, and what goes with them. **/
class HaxenFloorsTest extends utest.Test {
	static function manor():MapFile return MapData.parse(#if sys sys.io.File.getContent("res/maps/manor.json") #else haxe.Resource.getString("manor") #end);

	static function box(x0:Float, y0:Float, x1:Float, y1:Float, base:Float, top:Float):Prop
		return {x0: x0, y0: y0, x1: x1, y1: y1, baseZ: base, height: top, topTex: "tableWood", sideTex: "tableWood"};

	static function room(key:String, name:String, floor:Float, ceiling:Float):SectorDef
		return {key: key, name: name, floorZ: floor, ceilZ: ceiling, floorTex: "parquet", ceilTex: "coffer", wallTex: "damask", upperTex: "damaskUpper", shade: 8};

	/** A blank map with one floor over it, and a loft painted there. **/
	static function withLoft():MapFile {
		var m = MapData.blank("Loft");
		Floors.edit(m);
		Floors.add(m, true);
		m.sectors.push(room("b", "Loft", 3.6, 6));
		m.storeys[0].rows[5] = "####bbbb########";
		return m;
	}

	function testManor() {
		var m = manor();
		Floors.edit(m);
		Assert.same([0., 4.5, 9., -4.], Floors.heights(m));
		Assert.same([2, 1, 0, 3], Floors.order(m));
		Assert.same(["G", "1", "2", "B1"], [for (i in 0...4) Floors.number(m, i)]);
		var each = [for (i in 0...4) Floors.count(Floors.things(m, i))];
		Assert.equals(m.props.length + m.decals.length + m.fixtures.length + m.guests.length + m.lights.length + m.chandeliers.length, each[0] + each[1] + each[2] + each[3]);
		// Up and back is where it was.
		Floors.move(m, 1, 4.5 + 1);
		Floors.move(m, 1, 4.5);
		var was = manor();
		for (i in 0...m.props.length) Assert.floatEquals(was.props[i].height, m.props[i].height, 1e-6);
		for (i in 0...m.decals.length) Assert.floatEquals(was.decals[i].z, m.decals[i].z, 1e-6);
		Floors.remove(m, 1);
		Assert.same([0., 9., -4.], Floors.heights(m));
		Assert.equals(each[0] + each[2] + each[3], Floors.count(Floors.things(m, 0)) + Floors.count(Floors.things(m, 1)) + Floors.count(Floors.things(m, 2)));
	}

	function testNewFloors() {
		var m = MapData.blank("New");
		Floors.edit(m);
		Assert.equals(1, Floors.add(m, true));
		Assert.equals(2, Floors.add(m, true));
		Assert.equals(3, Floors.add(m, false));
		Assert.same(["First floor", "Second floor", "Basement"], [for (s in m.storeys) s.name]);
		Assert.same([0., 3.6, 7.2, -3.6], Floors.heights(m));
		Assert.same([2, 1, 0, 3], Floors.order(m));
		Assert.same([1, 3, -1], [Floors.next(m, 0, 1), Floors.next(m, 0, -1), Floors.next(m, 2, 1)]);
		// 0.26.012's files have no height for an empty floor. Its name says which way it goes.
		var opened = MapData.parse(MapData.stringify(m));
		Floors.edit(opened);
		Assert.same([0., 3.6, 7.2, -3.6], Floors.heights(opened));
		Floors.move(m, 1, 4);
		Assert.equals(4., Floors.height(m, 1));
		// Now a saved one has it, until it gets a room.
		Floors.record(m);
		opened = MapData.parse(MapData.stringify(m));
		Floors.edit(opened);
		Assert.same([0., 4., 7.2, -3.6], Floors.heights(opened));
		opened.sectors.push(room("b", "Loft", 4, 7));
		opened.storeys[0].rows[5] = "####bbbb########";
		Floors.record(opened);
		Assert.same([false, true, true], [for (s in opened.storeys) Reflect.hasField(s, "z")]);
	}

	/** What stood on the floor stands on the floor where it's moved to. The basement stairs go down from the storey, not from their stairwell. **/
	function testMovedThingsStandOnTheFloor() {
		var m = MapData.blank("Stairwell");
		m.sectors.push(room("t", "Stairwell", -3.6, 3.4));
		m.rows = [for (r in 0...12) r > 3 && r < 10 ? "#aaa" + "ttt" + "aaaaaaaa#" : m.rows[r]];
		function moved(type:String, from:Float, to:Float):Float {
			var f:FixtureDef = {type: type, x: 6, y: from};
			Floors.stand(f, Plan.footing(m, 0, type, 6, from));
			f.y = to;
			Plan.restand(m, 0, f, 6, from, type);
			return Floors.foot(f);
		}
		Assert.equals(0., moved("basementStairs", 1.9, 2));
		Assert.equals(0., moved("basementStairs", 3, 1.5));
		Assert.equals(-3.6, moved("cardTable", 1.5, 4));
		Assert.equals(0., moved("cardTable", 4, 1.5));
		// One that was put at another height keeps it.
		var guest:GuestDef = {name: "Statue", x: 6, y: 1.5, z: .8, facing: 0, art: "statue_lady"};
		guest.y = 4;
		Plan.restand(m, 0, guest, 6, 1.5);
		Assert.equals(.8, guest.z);
	}

	function testRoomsKeepTheirHeights() {
		var m = MapData.blank("Rooms");
		Floors.edit(m);
		Floors.add(m, true);
		// A room of the ground floor is copied for the floor above, once.
		var copy = Floors.roomFor(m, "a", 1);
		Assert.notEquals("a", copy);
		Assert.same([3.6, 7.1], [m.sectors[1].floorZ, m.sectors[1].ceilZ]);
		m.storeys[0].rows[5] = "####" + copy + "###########";
		Assert.equals(copy, Floors.roomFor(m, "a", 1));
		Assert.equals("a", Floors.roomFor(m, copy, 0));
		Assert.equals(2, m.sectors.length);
		// One that isn't painted anywhere just moves.
		m.sectors.push(room("z", "Attic", 0, 3));
		Assert.equals("z", Floors.roomFor(m, "z", 1));
		Assert.same([3.6, 6.6], [m.sectors[2].floorZ, m.sectors[2].ceilZ]);
	}

	function testSharedRoomSplits() {
		var m = withLoft();
		m.rows[0] = "bbb#############";
		Floors.move(m, 1, 5);
		Assert.equals("bbb", m.rows[0].substr(0, 3));
		Assert.isTrue(m.storeys[0].rows[5].indexOf("b") < 0);
		Assert.same([0., 3.6, 5.], [for (s in m.sectors) s.floorZ]);
	}

	function testThingsGoWithTheirFloor() {
		var m = withLoft();
		m.props = [box(4.2, 6.2, 5, 6.8, 3.6, 4.5), box(4.2, 6.2, 5, 6.8, 0, .9)];
		m.lights = [{x: 5, y: 6.5, z: 6, radius: 5, power: 5}, {x: 5, y: 6.5, z: 3, radius: 5, power: 5}];
		m.guests = [{name: "Up", x: 6.5, y: 6.5, z: 3.6, facing: 90, art: "masked_guest"}, {name: "Down", x: 6.5, y: 6.5, facing: 90, art: "masked_guest"}];
		m.fixtures = [{type: "cardTable", x: 6, y: 6.5, z: 3.6}, {type: "cardTable", x: 6, y: 6.5}];
		m.decals = [{art: "rug", x: 7, y: 6.5, z: 3.612, w: 1, h: 1, facing: 90, flat: true}];
		m.start = {x: 4.5, y: 6.5, facing: 0, z: 3.6};
		Floors.move(m, 1, 4);
		Assert.same([4., 4.9, 0., .9], [m.props[0].baseZ, m.props[0].height, m.props[1].baseZ, m.props[1].height]);
		Assert.same([6.4, 3.], [for (l in m.lights) l.z]);
		Assert.same([4., 0.], [for (g in m.guests) Floors.foot(g)]);
		Assert.same([4., 0.], [for (f in m.fixtures) Floors.foot(f)]);
		Assert.same([4.012, 4.], [m.decals[0].z, m.start.z]);
		Assert.equals(1, Pictures.storeyOf(m, m.decals[0]));
		Assert.same([false, true], [for (i in 0...2) Plan.showsFixture(m, i, m.fixtures[0])]);
		Floors.remove(m, 1);
		Assert.same([1, 1, 1, 1], [m.props.length, m.lights.length, m.guests.length, m.fixtures.length]);
		Assert.isFalse(Reflect.hasField(m, "decals"));
		Assert.isFalse(Reflect.hasField(m, "storeys"));
		Assert.isFalse(Reflect.hasField(m.start, "z"));
	}
}
