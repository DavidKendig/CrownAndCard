// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import utest.Assert;
import world.MapData;

/** Secret rooms (§4.5) on a small map: a parlour with one behind its east wall. **/
class SecretRoomsTest extends utest.Test {
	static function house(walls:String):MapFile {
		var m = MapData.blank("Hideout");
		m.rows = [for (i in 0...12) i == 0 || i == 11 ? "################" : "#aaaaaaaa#bbbbb#"];
		m.start.x = 4;
		m.lights[0].x = 4;
		m.lights[0].y = 3;
		m.sectors.push({key: "b", name: "Cupboard", floorZ: 0, ceilZ: 3.4, floorTex: "slate", ceilTex: "coffer", wallTex: "brick", upperTex: "brick", shade: 9});
		m.secretRooms = [{name: "Hideaway", key: "b", type: "blank", wall: {x0: 9, y0: 4, x1: 10, y1: 7}}];
		m.secretWalls = walls;
		return m;
	}

	/** What's wrong with a map, apart from having no front desk. **/
	static function check(m:MapFile):Array<Problem> return [for (p in MapData.check(m)) if (p.message.indexOf("No front desk") < 0) p];

	static function problems(m:MapFile):Array<String> return [for (p in check(m)) p.message];

	function testGlassIsAWayInAndASolidWallIsnt() {
		for (walls in ["clear", "solid"]) {
			var level = new Level(house(walls)), clear = walls == "clear", room = level.secretRooms[0];
			Assert.equals(clear, level.secretsShow);
			var x = level.map.slide(7.5, 5.5, 5, 0, .25, 0).x;
			if (clear) Assert.floatEquals(12.5, x) else Assert.isTrue(x < 9);
			Assert.isTrue(level.map.slide(7.5, 8.5, 5, 0, .25, 0).x < 9); // beside the glass there's still a wall
			Assert.equals(clear, Lambda.exists(level.map.props, p -> p.kind == "secretWall"));
			Assert.equals("Hideaway", level.map.roomAt(12, 5, 0).name);
			Assert.isTrue(level.isSecret(level.map.roomAt(12, 5, 0)));
			Assert.isFalse(level.isSecret(level.map.roomAt(5, 5, 0)));
			Assert.equals(!clear, level.hides(room.sectors[0]));
			// The map itself keeps its wall and its room.
			Assert.equals("#", level.data.rows[6].charAt(9));
			Assert.equals("Cupboard", level.data.sectors[1].name);
			Assert.same([], problems(level.data));
			Assert.equals(clear ? 2 : 1, new Survey(level).rooms.length);
		}
	}

	/** Every type fits a room of any size, and leaves nothing behind when another takes its place. **/
	function testTypesSwap() {
		var level = new Level(house("clear")), room = level.secretRooms[0], map = level.map, before = map.props.length;
		Assert.same([], room.props);
		var first = room.type, seen = [];
		do {
			seen.push(room.type.id);
			Assert.isTrue(room.lights.length > 0, '${room.type.id} is dark');
			for (s in room.sectors) {
				Assert.equals(room.type.floorTex, s.floorTex);
				Assert.equals(room.type.wallTex, s.wallTex);
				Assert.contains(s.floorTex, MapData.TEXTURES);
				Assert.contains(s.wallTex, MapData.TEXTURES);
			}
			Assert.equals(before + room.props.length, map.props.length);
			for (p in room.props) {
				Assert.isTrue(p.x0 >= room.space.x0 && p.x1 <= room.space.x1 && p.y0 >= room.space.y0 && p.y1 <= room.space.y1, '${room.type.id} pokes out of the room');
				Assert.isTrue(p.baseZ >= room.space.floor && p.height < room.space.top);
				if (p.solid != false) Assert.isTrue(map.blocked((p.x0 + p.x1) / 2, (p.y0 + p.y1) / 2, .1, 0));
			}
			// There's room to stand behind the glass.
			Assert.isFalse(map.blocked(10.5, 5.5, .25, 0), '${room.type.id} stands in the way in');
			room.fill(SecretRooms.after(room.type));
		} while (room.type != first);
		Assert.same([for (t in SecretRooms.TYPES) t.id], seen);
		Assert.equals(before, map.props.length);
		Assert.isFalse(map.blocked(12.5, 6, .25, 0));
		Assert.equals(2, room.sectors.length);
	}

	function testSavedWithTheMap() {
		var m = house("clear"), again = MapData.parse(MapData.stringify(m));
		Assert.same(m.secretRooms, again.secretRooms);
		Assert.equals("clear", again.secretWalls);
		again.secretRooms[0].type = "study";
		Assert.equals("study", new Level(MapData.parse(MapData.stringify(again))).secretRooms[0].type.id);
		// Maps without any are as they were, and a map that doesn't say hides its secrets.
		Assert.isNull(MapData.parse(MapData.stringify(MapData.blank("Plain"))).secretRooms);
		Reflect.deleteField(m, "secretWalls");
		Assert.isFalse(new Level(MapData.parse(MapData.stringify(m))).secretsShow);
	}

	/** Mistakes are warnings: the house still loads, without the room or without its glass. **/
	function testMistakes() {
		var m = house("clear");
		m.secretRooms[0].type = "aquarium";
		Assert.isTrue(problems(m)[0].indexOf("aquarium") >= 0);
		Assert.equals("blank", new Level(m).secretRooms[0].type.id);
		for (wall in [{x0: 8, y0: 4, x1: 9, y1: 7}, {x0: 9, y0: 4, x1: 9, y1: 7}, {x0: 9, y0: 10, x1: 10, y1: 40}, {x0: -3, y0: 4, x1: -1, y1: 7}]) {
			m = house("clear");
			m.secretRooms[0].wall = wall;
			var found = check(m), level = new Level(m);
			Assert.equals(1, found.length);
			Assert.isFalse(found[0].error);
			Assert.isTrue(level.map.slide(7.5, 5.5, 5, 0, .25, 0).x < 9);
			Assert.isFalse(Lambda.exists(level.map.props, p -> p.kind == "secretWall"));
		}
		// Glass away from its room, and glass in the air of a tall room downstairs.
		m = house("clear");
		m.secretRooms[0].wall = {x0: 0, y0: 4, x1: 1, y1: 7};
		Assert.same(["The glass wall of Hideaway isn't beside its room."], problems(m));
		m = house("clear");
		m.storeys = [{name: "Upper", rows: [for (r in m.rows) StringTools.replace(r, "a", "#")]}];
		m.rows = [for (r in m.rows) StringTools.replace(r, "b", "#")];
		m.sectors[0].ceilZ = 9;
		m.sectors[1].floorZ = 4;
		m.sectors[1].ceilZ = 7;
		Assert.same([], problems(m));
		m.secretRooms[0].wall = {x0: 8, y0: 4, x1: 10, y1: 7};
		Assert.same(["The glass wall of Hideaway stands in Parlour, which rises through its floor there."], problems(m));
		m = house("clear");
		m.secretRooms[0].key = "z";
		Assert.equals(1, problems(m).length);
		Assert.equals(0, new Level(m).secretRooms.length);
		m = house("frosted");
		Assert.isTrue(Lambda.exists(MapData.check(m), p -> p.error));
		m = house("clear");
		m.secretRooms.push(m.secretRooms[0]);
		Assert.isTrue(Lambda.exists(MapData.check(m), p -> p.error));
	}
}
