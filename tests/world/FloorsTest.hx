// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import utest.Assert;
import world.MapData.MapFile;

/**
	Maps from release 0.26.005 (§13.6). Their floors above and below the ground
	floor each had an elevation that everything on them was measured from. Read
	today they become storeys, with everything where it was.
**/
class FloorsTest extends utest.Test {
	static inline var R = 0.25;
	static inline var STEP = 0.037; // one walking frame at 60 fps
	static inline var NORTH = 1.5707963;

	/** 12 × 12 cells from a rule; walls all round. **/
	static function plan(cell:(Int, Int) -> String):Array<String> {
		return [for (r in 0...12) {
			var cy = 11 - r, line = "";
			for (cx in 0...12) line += cx == 0 || cy == 0 || cx == 11 || cy == 11 ? "#" : cell(cx, cy);
			line;
		}];
	}

	static function room(key:String, name:String, floorZ:Float, ceilZ:Float):Dynamic
		return {key: key, name: name, floorZ: floorZ, ceilZ: ceilZ, floorTex: "parquet", ceilTex: "coffer", wallTex: "damask", upperTex: "damaskUpper", shade: 8};

	/** A map file as release 0.26.005 wrote it. **/
	static function old(name:String, rooms:Array<Dynamic>, rows:Array<String>, floors:Array<Dynamic>):Dynamic {
		return {
			format: "crown-and-card-map", version: floors.length > 0 ? 2 : 1, name: name, rows: rows, sectors: rooms, floors: floors, props: [], fixtures: [],
			start: {x: 8, y: 2, facing: 90}, guests: [], lights: [{x: 8, y: 6, z: 3, radius: 8, power: 9}], chandeliers: []
		};
	}

	/** A list whose entries needn't have the same fields. **/
	static inline function things(list:Array<Dynamic>):Array<Dynamic> return list;

	static function read(raw:Dynamic):MapFile return MapData.parse(haxe.Json.stringify(raw));

	/**
		Three storeys over one grid. Ground floor: a hall, and a stairwell (x 4-7,
		y 2-7) whose stone stairs go down 3.6 m. Basement, 3.6 m down: a cellar
		north of the stairs (y 8-10). First floor, 3.6 m up: a study over the
		north of the hall, with the front desk in it.
	**/
	static function house():Dynamic {
		var m = old("House", [room("a", "Hall", 0, 3.5), room("t", "Stairwell", -3.6, 3.4), room("c", "Cellar", 0, 3.5), room("u", "Study", 0, 3)],
			plan((cx, cy) -> cx >= 4 && cx <= 7 && cy >= 2 && cy <= 7 ? "t" : "a"), [
				{level: -1, name: "Basement", elevation: -3.6, rows: plan((cx, cy) -> cy >= 8 && cy <= 10 ? "c" : "#")},
				{level: 1, name: "First floor", elevation: 3.6, rows: plan((cx, cy) -> cy >= 6 && cy <= 10 ? "u" : "#")},
			]);
		m.fixtures = things([{type: "basementStairs", x: 6, y: 2}, {type: "frontDesk", x: 5.5, y: 9.5, floor: 1}]);
		m.lights = [{x: 5, y: 8, z: 3, radius: 6, power: 8, floor: 1}];
		m.props = things([{x0: 2, y0: 9, x1: 3, y1: 10, height: .9, baseZ: 0, topTex: "tableWood", sideTex: "tableWood", floor: 1}]);
		m.start = {x: 6, y: 1.5, facing: 90};
		return m;
	}

	static function errors(m:MapFile):Array<String> return [for (p in MapData.check(m)) if (p.error) p.message];

	static function warnings(m:MapFile):Array<String> return [for (p in MapData.check(m)) if (!p.error) p.message];

	/** Walks `frames` steps along y and returns where that ends. **/
	static function walk(map:GridMap, x:Float, y:Float, z:Float, step:Float, frames = 400):{x:Float, y:Float, z:Float} {
		var p = {x: x, y: y, z: z};
		for (_ in 0...frames) p = map.slide(p.x, p.y, 0, step, R, p.z);
		return p;
	}

	function testEveryMapIsWrittenInOneFormat() {
		var flat = MapData.stringify(MapData.blank("Flat")), stacked = MapData.stringify(read(house()));
		for (text in [flat, stacked]) {
			Assert.isTrue(text.indexOf('"version": 3') >= 0);
			for (gone in ['"floors"', '"floor"', '"elevation"', '"level"']) Assert.equals(-1, text.indexOf(gone), gone);
		}
		Assert.equals(-1, flat.indexOf('"storeys"'));
		Assert.isTrue(stacked.indexOf('"storeys"') >= 0);
	}

	function testFloorsBecomeStoreys() {
		var m = read(house());
		Assert.same(["Basement", "First floor"], [for (s in m.storeys) s.name]);
		Assert.isNull(m.fixtures[0].z);
		Assert.equals(3.6, m.fixtures[1].z);
		Assert.equals(6.6, m.lights[0].z);
		Assert.equals(3.6, m.props[0].baseZ);
		Assert.equals(4.5, m.props[0].height);
		Assert.isNull(m.start.z);
		// Every room keeps its key and gets world heights.
		Assert.same(["a Hall 0 3.5", "t Stairwell -3.6 3.4", "c Cellar -3.6 -0.1", "u Study 3.6 6.6"],
			[for (s in m.sectors) '${s.key} ${s.name} ${s.floorZ} ${s.ceilZ}']);
		var text = MapData.stringify(m);
		Assert.equals(text, MapData.stringify(MapData.parse(text)));
	}

	function testTheHouseChecksClean() Assert.same([], [for (p in MapData.check(read(house()))) p.message]);

	function testEachStoreyIsItsOwnRoomOverTheSameCell() {
		var data = read(house()), map = new Level(data).map;
		// x 5.5, y 9.5: the cellar, the hall and the study are stacked.
		Assert.same(["Cellar", "Hall", "Study"], [for (s in map.stackAt(5, 9)) s.name]);
		Assert.equals("Cellar", map.roomAt(5.5, 9.5, -3.6).name);
		Assert.equals("Hall", map.roomAt(5.5, 9.5, 0).name);
		Assert.equals("Study", map.roomAt(5.5, 9.5, 3.6).name);
		for (i => z in [0, -3.6, 3.6]) Assert.equals(i, MapData.storeyOf(data, 5.5, 9.5, z));
		// Without a height, a cell is the ground floor's.
		Assert.equals("Hall", map.sectorAtWorld(5.5, 9.5).name);
	}

	function testWallsBelongToTheirStorey() {
		var map = new Level(read(house())).map;
		// The first floor is solid over the south of the hall: a wall up there, open floor down here.
		Assert.isTrue(map.blocked(2.5, 2.5, R, 3.6));
		Assert.isFalse(map.blocked(2.5, 2.5, R, 0));
		// The basement is solid beside the stairwell.
		Assert.isTrue(map.blocked(3.5, 4.5, R, -2));
	}

	function testWalkingDownTheBasementStairsAndBackUp() {
		var map = new Level(read(house())).map;
		Assert.floatEquals(0, map.floorAt(6, 1.5));
		var down = walk(map, 6, 1.5, 0, STEP);
		Assert.isTrue(down.y > 9, 'walked to y ${down.y}');
		Assert.floatEquals(-3.6, down.z);
		Assert.equals("Cellar", map.roomAt(down.x, down.y, down.z).name);
		var up = walk(map, down.x, down.y, down.z, -STEP);
		Assert.isTrue(up.y < 2, 'walked back to y ${up.y}');
		Assert.floatEquals(0, up.z);
		Assert.equals("Hall", map.roomAt(up.x, up.y, up.z).name);
	}

	function testThingsOnAFloorStandAtItsHeight() {
		var m = house();
		m.chandeliers = things([{x: 5, y: 8, z: 2.5, width: 1.5, floor: 1}, {x: 9, y: 4, z: 3, width: 1.5}]);
		m.fixtures.push({type: "gardenChess", x: 8, y: 9, floor: -1});
		var level = new Level(read(m));
		Assert.same([6.1, 3.], [for (c in level.data.chandeliers) c.z]);
		var table = Lambda.find(level.map.props, p -> p.topTex == "tableWood" && p.x0 == 2);
		Assert.floatEquals(3.6, table.baseZ);
		Assert.floatEquals(4.5, table.height);
		// The desk's counter is raised with it.
		var counter = [for (p in level.map.props) if (p.topTex == "stone" && p.y0 < 9.5 && p.y1 > 9.5 && p.baseZ != null && p.baseZ > 4) p];
		Assert.equals(1, counter.length);
		// Upstairs the desk is in the way, and in the hall under it nothing is.
		Assert.isTrue(level.map.blocked(5.5, 9.5, R, 3.6));
		Assert.isFalse(level.map.blocked(5.5, 9.5, R, 0));
		// The chess set stands in the cellar.
		for (p in level.map.props) if (p.x0 > 8) Assert.isTrue(p.height < 0);
		Assert.isTrue(level.map.blocked(5.4, 6.4, R, -3.6));
	}

	function testFixturesWorkOnlyOnTheirFloor() {
		var m = house();
		m.fixtures.push({type: "cardTable", x: 8, y: 9, floor: -1});
		m.fixtures.push({type: "frontDoors", x: 9, y: 8, floor: 1});
		var level = new Level(read(m));
		Assert.isTrue(level.atDesk(5.5, 7.5, NORTH, 3.6));
		Assert.isFalse(level.atDesk(5.5, 7.5, NORTH, 0));
		Assert.isTrue(level.atDesk(5.5, 7.5, NORTH)); // without a height: any floor
		Assert.isTrue(level.atTable(8, 7.8, NORTH, -3.6));
		Assert.isFalse(level.atTable(8, 7.8, NORTH, 0));
		Assert.isFalse(level.atTable(8, 7.8, NORTH, 3.6));
		Assert.isTrue(level.atDoor(9, 8.5, 3.6));
		Assert.isFalse(level.atDoor(9, 8.5, 0));
	}

	function testStartingUpstairs() {
		var m = house();
		m.start = {x: 5.5, y: 7.5, facing: 90, floor: 1};
		var data = read(m), level = new Level(data);
		Assert.floatEquals(3.6, level.startFeetZ());
		Assert.equals("Study", level.startRoom().name);
		Assert.same([], errors(data));
		// Under the study there's a table in the hall, which isn't in the way.
		var table:Dynamic = {x0: 5, y0: 7, x1: 6, y1: 8, height: .9, baseZ: 0, topTex: "tableWood", sideTex: "tableWood"};
		m.props.push(table);
		Assert.same([], errors(read(m)));
		table.floor = 1;
		var problems = [for (p in MapData.check(read(m))) if (p.error) p];
		Assert.equals(1, problems.length);
		Assert.isTrue(problems[0].message.indexOf("inside a prop") >= 0);
		Assert.equals(2, problems[0].storey);
	}

	function testGuestsStandAndWalkOnTheirFloor() {
		var m = house();
		m.sectors[3].floorZ = .2; // the study has a raised floor of its own
		m.guests = things([
			{name: "Reader", x: 8.5, y: 7.5, facing: 0, art: "male_guest_walk", floor: 1, walkTo: {x: 8.5, y: 10}},
			{name: "Doorman", x: 2.5, y: 2.5, facing: 0, art: "male_staff"},
			{name: "Cook", x: 9.5, y: 9.5, facing: 0, art: "chef", floor: -1},
		]);
		// A crate in the hall under the reader's walk.
		m.props.push({x0: 8, y0: 8, x1: 9, y1: 9, height: 1, baseZ: 0, topTex: "tableWood", sideTex: "tableWood"});
		var data = read(m), level = new Level(data);
		Assert.same([], [for (p in MapData.check(data)) p.message]);
		Assert.same([3.8, 0., -3.6], [for (g in level.data.guests) level.guestZ(g)]);
		inline function stroll(z:Float) return new GuestWalkPath(8.5, 7.5, 8.5, 10, 1.48, z);
		var above = stroll(level.guestZ(data.guests[0])), under = stroll(0);
		for (_ in 0...30) {
			above.update(.1, level.map);
			under.update(.1, level.map);
		}
		Assert.isTrue(above.y > 9.5, 'walked to ${above.y}');
		Assert.isTrue(under.y < 8, 'the crate let them by at ${under.y}');
	}

	/** One room painted on several floors was one room at several heights. Now each is a room of its own. **/
	function testARoomPaintedOnSeveralFloors() {
		var m = old("Flats", [room("a", "Flat", 0, 3), room("b", "Hall", 0, 3)], plan((cx, cy) -> cx < 6 ? "a" : "b"), [
			{level: 1, name: "First", elevation: 3.6, rows: plan((cx, cy) -> cx < 6 ? "a" : "#")},
			{level: 2, name: "Second", elevation: 7.2, rows: plan((cx, cy) -> cx < 6 ? "a" : "b")},
		]);
		var data = read(m), map = new Level(data).map;
		Assert.same([], errors(data));
		Assert.same([0, 3.6, 7.2], [for (s in map.stackAt(2, 5)) s.floorZ]);
		for (s in map.stackAt(2, 5)) Assert.equals("Flat", s.name);
		Assert.same([0, 7.2], [for (s in map.stackAt(8, 5)) s.floorZ]);
		Assert.equals("a", data.rows[5].charAt(2));
		Assert.equals("b", data.rows[5].charAt(8));
		Assert.equals(5, data.sectors.length);
		// A room that's only upstairs keeps its key.
		Assert.equals("u", read(house()).storeys[1].rows[3].charAt(5));
	}

	/** This used to be an error. Release 0.26.012 never checked its storeys for it, so maps with it are out there and have to load. **/
	function testRoomsOnTwoFloorsThatFillTheSameSpace() {
		var m = house();
		m.sectors[0].ceilZ = 5; // the hall now rises through the study
		var data = read(m), found = [for (p in MapData.check(data)) if (p.message.indexOf("fill the same space") >= 0) p];
		Assert.same([], errors(data));
		Assert.equals(1, found.length);
		Assert.isTrue(found[0].message.indexOf("Hall") >= 0 && found[0].message.indexOf("Study (First floor)") >= 0, found[0].message);
		Assert.equals(2, found[0].storey);
	}

	/** Walls on one floor don't cut off a taller room below: it shows there. **/
	function testATallRoomUnderWalls() {
		var m = house();
		m.sectors[1].ceilZ = 5; // the stairwell rises past the first floor's walls
		m.floors[1].rows = plan((cx, cy) -> cy >= 8 && cy <= 10 ? "u" : "#");
		var data = read(m);
		Assert.same([], [for (p in MapData.check(data)) p.message]);
		Assert.isTrue(new Level(data).map.openAt(6, 5, 4.5));
	}

	/** A 7.5 m hall (y 2-10) with a low room under a first-floor balcony (y 1). **/
	static function gallery():Dynamic
		return old("Gallery", [room("h", "Great hall", 0, 7.5), room("l", "Arcade", 0, 3.5), room("b", "Balcony", 0, 3)], plan((cx, cy) -> cy == 1 ? "l" : "h"),
			[{level: 1, name: "Gallery", elevation: 3.6, rows: plan((cx, cy) -> cy == 1 ? "b" : ".")}]);

	function testGalleryOverAHall() {
		var data = read(gallery());
		Assert.same([], errors(data));
		var map = new Level(data).map;
		Assert.equals("Balcony", map.roomAt(5.5, 1.5, 3.6).name);
		// Looking out over the hall from the balcony: open, but it's a drop, so you stay up.
		Assert.equals("Great hall", map.roomAt(5.5, 4.5, 3.6).name);
		var out = walk(map, 5.5, 1.5, 3.6, STEP, 200);
		Assert.isTrue(out.y < 2, 'stopped at the edge, y ${out.y}');
		Assert.floatEquals(3.6, out.z);
		// Down in the hall, the gallery's cells are open: nothing blocks.
		Assert.isFalse(map.blocked(5.5, 4.5, R, 0));
	}

	/** Shapes over an opening belong to the gallery: they hang in the hall, over its floor. **/
	function testShapesOverAnOpening() {
		var m = gallery();
		m.props = [{x0: 5, y0: 2, x1: 6, y1: 4, baseZ: -.2, height: 0, topTex: "parquet", sideTex: "tableWood", walkable: true, floor: 1}];
		var data = read(m), map = new Level(data).map;
		Assert.same([], errors(data));
		// A footbridge out from the balcony, with the hall under it.
		var out = walk(map, 5.5, 1.5, 3.6, STEP, 60);
		Assert.isTrue(out.y > 3, 'walked to ${out.y}');
		Assert.floatEquals(3.6, out.z);
		Assert.isFalse(map.blocked(5.5, 3, R, 0));
		Assert.floatEquals(0, map.floorAt(5.5, 3, 0));
	}

	/** Cells that were open to nothing are walls. **/
	function testOpenCellsWithNothingBelow() {
		var m = old("Hole", [room("a", "Room", 0, 3.5), room("u", "Upstairs", 0, 3)], plan((cx, cy) -> cx == 3 && cy == 3 ? "." : "a"),
			[{level: 1, name: "Upstairs", elevation: 3.6, rows: plan((cx, cy) -> cx == 5 && cy == 5 ? "." : "u")}]);
		var data = read(m), map = new Level(data).map;
		Assert.same([], errors(data));
		Assert.isTrue(map.blocked(5.5, 5.5, R, 3.6));
		Assert.isFalse(map.blocked(5.5, 5.5, R, 0));
		Assert.isTrue(map.blocked(3.5, 3.5, R, 0));
		// Also when it has no other floors.
		m.floors = [];
		Assert.same([], errors(read(m)));
		Assert.isTrue(new Level(read(m)).map.blocked(3.5, 3.5, R));
	}

	/** A gallery of props has no room that says how high it is. Haxen needs to know, or it takes it for the top floor. **/
	function testAFloorWithoutRoomsKeepsItsHeight() {
		var m = gallery();
		m.floors[0].rows = plan((cx, cy) -> ".");
		m.floors[0].elevation = 4.2;
		m.floors.push({level: 2, name: "Top", elevation: 9.6, rows: plan((cx, cy) -> cy == 1 ? "b" : "#")});
		m.fixtures = [{type: "cardTable", x: 6, y: 6, floor: 1}];
		var data = MapData.parse(MapData.stringify(read(m)));
		Assert.same([], errors(data));
		Assert.floatEquals(4.2, data.storeys[0].z);
		Assert.isFalse(Reflect.hasField(data.storeys[1], "z"));
		haxen.Floors.edit(data);
		Assert.same([0., 4.2, 9.6], haxen.Floors.heights(data));
		Assert.same([2, 1, 0], haxen.Floors.order(data));
		Assert.equals(1, haxen.Floors.things(data, 1).fixtures.length);
	}

	/** The same in the browser and the native game, where whole numbers end at 2,147,483,647. **/
	function testVeryHighFloors() {
		var m = house();
		m.floors[1].elevation = 3000;
		m.fixtures = [];
		var data = read(m), study = data.sectors[data.sectors.length - 1];
		Assert.same([], errors(data));
		Assert.same([3000., 3003.], [study.floorZ, study.ceilZ]);
		Assert.floatEquals(3003, data.lights[0].z);
	}

	/** Every room on every floor: thousands of new keys, each different, without a long wait. **/
	function testManyCopiesOfManyRooms() {
		var keys = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789", row = "#" + keys + "#", wall = StringTools.rpad("", "#", row.length);
		var m = old("Flats", [for (i in 0...keys.length) room(keys.charAt(i), 'Room $i', 0, 3)], [wall, row, wall],
			[for (k in 1...31) {level: k, name: 'Floor $k', elevation: k * 3.6, rows: [wall, row, wall]}]);
		var data = read(m), seen = [for (s in data.sectors) s.key => true];
		Assert.equals(31 * keys.length, data.sectors.length);
		Assert.equals(data.sectors.length, Lambda.count(seen));
		var text = MapData.stringify(data);
		Assert.equals(text, MapData.stringify(MapData.parse(text)));
		var top = data.storeys[29].rows[1];
		Assert.equals("Room 61", Lambda.find(data.sectors, s -> s.key == top.charAt(62)).name);
		Assert.floatEquals(108, Lambda.find(data.sectors, s -> s.key == top.charAt(62)).floorZ);
	}

	/** What was on a floor the map doesn't have was drawn on the ground floor. **/
	function testThingsOnAFloorTheMapLacks() {
		var m = house();
		m.guests = [{name: "Lost", x: 2.5, y: 5, facing: 0, art: "masked_guest", floor: 7}];
		m.props[0].floor = 7;
		m.fixtures[1].floor = 7;
		m.start = {x: 2.5, y: 2.5, facing: 90, floor: 7};
		var data = read(m), level = new Level(data);
		Assert.same([], errors(data));
		Assert.floatEquals(0, level.guestZ(data.guests[0]));
		Assert.floatEquals(0, level.startFeetZ());
		Assert.floatEquals(.9, data.props[0].height);
		Assert.isTrue(level.atDesk(5.5, 7.5, NORTH, 0));
	}

	function testErrorsSayWhereTheyAre() {
		var m = house();
		m.floors[1].rows[3] = "#uuuzuuuuuu#";
		var found = MapData.check(read(m));
		Assert.equals(1, found.length);
		Assert.isTrue(found[0].error);
		Assert.equals('Floor "First floor" uses "z", which isn\'t any room\'s key.', found[0].message);
		Assert.same([4.5, 8.5, 2.], [found[0].x, found[0].y, found[0].storey]);
		m = house();
		m.floors[0].rows.pop();
		Assert.same(['Floor "Basement" has 11 rows; the ground floor has 12.'], errors(read(m)));
		m = house();
		m.guests = [{name: "Lost", x: 5, y: 9, facing: 0, art: "moose", floor: 1}];
		found = MapData.check(read(m));
		Assert.same([true, 2], [(found[0].error : Dynamic), found[0].storey]);
	}

	function testAsManyFloorsAsYouLikeBothWays() {
		var m = old("Tower", [room("a", "Room", 0, 3.5)], plan((cx, cy) -> "a"), []);
		m.version = 2;
		for (k in 1...41) for (sign in [1, -1])
			m.floors.push({level: k * sign, name: 'Floor ${k * sign}', elevation: k * sign * MapData.STOREY, rows: plan((cx, cy) -> "a")});
		var data = read(m);
		Assert.same([], errors(data));
		data = MapData.parse(MapData.stringify(data));
		var map = new Level(data).map, stack = map.stackAt(5, 5);
		Assert.equals(81, stack.length);
		Assert.equals(81, data.sectors.length);
		for (i => s in stack) Assert.floatEquals((i - 40) * MapData.STOREY, s.floorZ);
		Assert.floatEquals(-17 * MapData.STOREY, map.roomAt(5.5, 5.5, -17 * MapData.STOREY + 1).floorZ);
		// Every room has a key of its own.
		var keys = [for (s in data.sectors) s.key => true];
		Assert.equals(81, Lambda.count(keys));
		for (key in keys.keys()) Assert.equals(1, key.length);
	}

	/** Two releases wrote version 2, each with its own storeys. **/
	function testBothKindsOfVersion2() {
		// 0.26.012: world heights, and "." could be a room like any other.
		var ours:Dynamic = old("Ours", [room("a", "Hall", 0, 3.5), room(".", "Study", 3.6, 6.6)], plan((cx, cy) -> "a"), []);
		ours.version = 2;
		Reflect.deleteField(ours, "floors");
		ours.storeys = [{name: "Upstairs", rows: plan((cx, cy) -> cy > 5 ? "." : "#")}];
		ours.guests = [{name: "Reader", x: 5, y: 8, z: 3.6, facing: 0, art: "masked_guest"}];
		var data = read(ours);
		Assert.equals(3, data.version);
		Assert.same([], errors(data));
		Assert.same(ours.storeys, data.storeys);
		Assert.same(ours.rows, data.rows);
		Assert.equals("Study", new Level(data).map.roomAt(5, 8, data.guests[0].z).name);
		// 0.26.005: an elevation for each floor.
		var theirs = old("Theirs", [room("a", "Hall", 0, 3.5), room("u", "Study", 0, 3)], plan((cx, cy) -> "a"),
			[{level: 1, name: "Upstairs", elevation: 3.6, rows: plan((cx, cy) -> cy > 5 ? "u" : "#")}]);
		data = read(theirs);
		Assert.equals(3, data.version);
		Assert.floatEquals(3.6, new Level(data).map.roomAt(5, 8, 3.6).floorZ);
		// With neither, or an empty list, it's one plan.
		for (list in ["storeys", "floors", ""]) {
			var flat = old("Flat", [room("a", "Hall", 0, 3.5)], plan((cx, cy) -> "a"), []);
			flat.version = 2;
			Reflect.deleteField(flat, "floors");
			if (list != "") Reflect.setField(flat, list, []);
			data = read(flat);
			Assert.same([], errors(data));
			Assert.same(flat.rows, data.rows);
			Assert.equals(1, new Level(data).map.stackAt(5, 5).length);
		}
	}

	/** A copy of the manor of release 0.26.005, the way Haxen saved it there. **/
	static function copy():Dynamic
		return haxe.Json.parse(#if sys sys.io.File.getContent("tests/maps/first-manor-0.26.005.json") #else haxe.Resource.getString("first-manor") #end);

	/** Compares everything in a file with the map it's read as: things from `from` on in each list stand `up` higher. **/
	static function samePlaces(raw:Dynamic, level:Level, up:Float):Void {
		var data = level.data, map = level.map;
		function lists(field:String, read:Array<Dynamic>, check:(Dynamic, Dynamic, Float) -> Void) {
			var written:Array<Dynamic> = Reflect.field(raw, field);
			Assert.equals(written.length, read.length, field);
			for (i => o in written) check(o, read[i], o.floor == null ? 0 : up);
		}
		function heights(o:Dynamic, field:String, up:Float):Float {
			var z:Null<Float> = Reflect.field(o, field);
			return (z == null ? 0. : z) + up;
		}
		function kept(o:Dynamic, now:Dynamic, but:Array<String>)
			for (f in Reflect.fields(o)) if (but.indexOf(f) < 0) Assert.same(Reflect.field(o, f), Reflect.field(now, f), f);
		lists("props", data.props, (o, p, up) -> {
			kept(o, p, ["baseZ", "height", "floor"]);
			Assert.floatEquals(heights(o, "baseZ", up), heights(p, "baseZ", 0));
			Assert.floatEquals(heights(o, "height", up), p.height);
		});
		for (field in ["lights", "chandeliers"]) lists(field, Reflect.field(data, field), (o, l, up) -> {
			kept(o, l, ["z", "floor"]);
			Assert.floatEquals(heights(o, "z", up), l.z);
		});
		lists("fixtures", data.fixtures, (o, f, up) -> {
			kept(o, f, ["floor"]);
			Assert.floatEquals(up, heights(f, "z", 0));
			Assert.notNull(level.roomOf(f), f.type);
		});
		lists("guests", data.guests, (o, g, up) -> {
			kept(o, g, ["floor"]);
			var room = map.roomAt(g.x, g.y, level.guestZ(g));
			Assert.equals(map.sectorAtWorld(g.x, g.y).name, room.name);
			Assert.floatEquals(map.sectorAtWorld(g.x, g.y).floorZ + up, up == 0 ? room.floorZ : level.guestZ(g));
		});
		var rooms = [for (s in (raw.sectors : Array<Dynamic>)) s.key => s], rows:Array<String> = raw.rows;
		var wrong = 0;
		for (cy in 0...map.height) for (cx in 0...map.width) {
			var s:Dynamic = rooms.get(rows[map.height - 1 - cy].charAt(cx)), stack = map.stackAt(cx, cy);
			if (stack.length != (s == null ? 0 : up == 0 ? 1 : 2)) wrong++;
			else for (i => now in stack) if (now.name != s.name || Math.abs(now.floorZ - s.floorZ - i * up) > 1e-6 || Math.abs(now.ceilZ - s.ceilZ - i * up) > 1e-6
				|| now.floorTex != s.floorTex || now.ceilTex != s.ceilTex || now.wallTex != s.wallTex || now.upperTex != s.upperTex || now.shade != s.shade) wrong++;
		}
		Assert.equals(0, wrong, '$wrong cells have another room');
	}

	function testACopyOfTheFirstManor() {
		var raw = copy(), data = read(raw), text = MapData.stringify(data);
		Assert.same([], [for (p in MapData.check(data)) p.message]);
		Assert.equals(text, MapData.stringify(MapData.parse(text)));
		samePlaces(raw, new Level(data), 0);
	}

	/** The same rooms and everything in them, once more on a floor 12 m up. **/
	function testTheSameHouseOnAFloorAbove() {
		var raw = copy(), up = 12.;
		raw.version = 2;
		raw.floors = [{level: 1, name: "Above", elevation: up, rows: raw.rows}];
		for (field in ["props", "fixtures", "guests", "lights", "chandeliers"]) {
			var all:Array<Dynamic> = Reflect.field(raw, field);
			for (o in all.copy()) {
				var again = Reflect.copy(o);
				again.floor = 1;
				all.push(again);
			}
		}
		var data = read(raw), level = new Level(data), map = level.map, text = MapData.stringify(data);
		Assert.same([], errors(data));
		Assert.equals(text, MapData.stringify(MapData.parse(text)));
		samePlaces(raw, level, up);
		// Whoever walks there finds the same things in the way at the same heights. Only the plants of a glazed room grow on the first storey alone.
		var first = new Level(read(copy())).map, other = 0;
		for (cy in 0...map.height) for (cx in 0...map.width) {
			var s = first.sectorAt(cx, cy), x = cx + .5, y = cy + .5;
			if (s == null || s.wallTex == "glass") continue;
			var z = first.floorAt(x, y, s.floorZ);
			if (Math.abs(map.floorAt(x, y, s.floorZ + up) - z - up) > 1e-6 || map.blocked(x, y, R, z + up) != first.blocked(x, y, R, z)) other++;
		}
		Assert.equals(0, other, '$other cells differ');
		for (f in data.fixtures) if (f.type == "frontDesk") Assert.isTrue(level.atDesk(f.x, f.y - 2, NORTH, f.z == null ? 0 : f.z));
	}
}
