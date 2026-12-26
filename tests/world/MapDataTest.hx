// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import haxen.Pictures;
import haxen.Pictures.Usual;
import haxen.Plan;
import haxen.SurfaceColors;
import utest.Assert;
import world.GridMap.Prop;
import world.MapData;

class MapDataTest extends utest.Test {
	#if sys
	/** The first manor, kept as it was when the new one replaced it (tests of the new one are in ManorTest). **/
	function manor():MapFile return MapData.parse(sys.io.File.getContent("res/maps/manor-original.json"));

	function testTheManorLoadsCleanly() {
		var m = manor();
		Assert.equals("Dodriec Manor", m.name);
		Assert.equals(40, m.rows.length);
		Assert.same([], [for (p in MapData.check(m)) p.message]);
		var level = new Level(m);
		// Generated furnishings include a sealed upper gallery and plants.
		Assert.equals(1, [for(p in level.map.props) if(p.kind=="galleryDeck") p].length);
		Assert.equals(6, level.map.plants.length);
		Assert.isTrue(level.atDesk(13, 4, Math.PI / 2));
		Assert.isTrue(level.atTable(13, 34.8, Math.PI / 2));
		Assert.isTrue(level.atDoor(13, 1.5));
		Assert.isTrue(level.belowStairs(13, 13.5));
	}

	function testRoundTrip() {
		var m = manor();
		Assert.equals(MapData.stringify(m), MapData.stringify(MapData.parse(MapData.stringify(m))));
	}

	/** What Haxen offers covers everything the manor uses. **/
	function testTheManorUsesKnownNames() {
		var m = MapData.parse(sys.io.File.getContent("res/maps/manor.json"));
		Assert.same([], [for (p in MapData.check(m, Pictures.FILES)) p.message]);
		var shapes = [for (k in MapData.KINDS) k.kind].concat(["stair", "bookcase"]);
		for (p in m.props) if (p.kind != null) Assert.isTrue(shapes.indexOf(p.kind) >= 0, 'MapData.KINDS lacks "${p.kind}"');
		for (s in m.sectors) for (t in [s.floorTex, s.ceilTex, s.wallTex, s.upperTex]) Assert.isTrue(MapData.OLD_TEXTURES.indexOf(t) < 0, t);
	}

	/** The empty chair at the Private Party table is where multiplayer starts (§13.13). **/
	function testPrivateTableSeat() {
		var level = new Level(manor());
		Assert.isTrue(level.atPrivateTable(36, 24, Math.PI / 2)); // at the chair, facing the table
		Assert.isTrue(level.atPrivateTable(36.5, 23.4, Math.PI / 2));
		Assert.isFalse(level.atPrivateTable(36, 24, -Math.PI / 2)); // back to the table
		Assert.isFalse(level.atPrivateTable(33, 24, Math.PI / 2)); // another guest's place
		Assert.isFalse(level.atTable(36, 24, Math.PI / 2));
	}

	function testPrivatePartyEntranceAndSeating() {
		var m=manor(), level=new Level(m), map=level.map;
		Assert.equals("Private Party",map.sectorAtWorld(36,25).name);
		Assert.floatEquals(4.7,RainShelter.base(map,36,25));
		Assert.floatEquals(7.2,RainShelter.base(map,36,18.5));
		Assert.floatEquals(4.7,RainShelter.base(map,36,20));
		Assert.floatEquals(0,RainShelter.base(map,45,25));
		// Walk the main-hall passage between the two sentries, then into the salon.
		for(i in 0...61) Assert.isFalse(map.blocked(22+i*.2,20.5,.25));
		var guards=[for(g in m.guests) if(StringTools.startsWith(g.art,"security_")) g];
		Assert.equals(2,guards.length);
		for(g in guards) {Assert.isTrue(g.turns);Assert.isNull(g.walkTo);}
		var chair=[for(g in m.guests) if(g.art=="party_chair") g][0];
		Assert.equals(36,chair.x);
		Assert.equals(24,chair.y);
		Assert.isFalse(map.blocked(chair.x,chair.y,.25));
		Assert.equals(4,[for(g in m.guests) if(g.x>=29 && StringTools.endsWith(g.art,"_seated")) g].length);
	}
	#end

	function testBlankMapIsPlayable() {
		var m = MapData.blank("Test Parlour");
		var problems = MapData.check(m);
		Assert.isFalse(MapData.hasErrors(problems));
		Assert.equals(1, problems.length); // no front desk: a warning only
	}

	function testChecksCatchBrokenMaps() {
		function errors(change:MapFile->Void):Array<String> {
			var m = MapData.blank("Broken");
			change(m);
			return [for (p in MapData.check(m)) if (p.error) p.message];
		}
		Assert.equals(1, errors(m -> m.rows[3] = "#aaaaaaazaaaaaa#").length); // unknown room key
		Assert.equals(1, errors(m -> m.rows[2] = "#aa#").length); // ragged row
		Assert.equals(1, errors(m -> m.start = {x: 0.5, y: 0.5, facing: 0}).length); // start in a wall
		Assert.equals(1, errors(m -> m.sectors[0].floorTex = "lava").length);
		Assert.equals(1, errors(m -> m.name = "bad/name").length);
		Assert.equals(1, errors(m -> m.fixtures.push({type: "moat", x: 5, y: 5})).length);
		Assert.equals(0, errors(m -> m.props.push({x0: 3, y0: 3, x1: 5, y1: 5, height: 1, topTex: "stone", sideTex: "stone"})).length); // a fine prop
		// A prop right on the start point blocks it.
		Assert.equals(1, errors(m -> m.props.push({x0: 7, y0: 1.5, x1: 9, y1: 2.5, height: 1, topTex: "stone", sideTex: "stone"})).length);
	}

	/** Windows need a tall room and an outside wall, and Haxen draws them across that wall. **/
	function testWindows() {
		var m = MapData.blank("Windows");
		function warnings() return [for (p in MapData.check(m)) if (p.message.indexOf("window") >= 0) p.message].length;
		m.fixtures.push({type: "window", x: 1, y: 5, facing: 0});
		Assert.equals(1, warnings()); // the blank room is too low
		m.sectors[0].ceilZ = 8;
		Assert.equals(0, warnings());
		var round = MapData.parse(MapData.stringify(m));
		Assert.equals(0., round.fixtures[round.fixtures.length - 1].facing);
		Assert.equals(1, new Level(m).map.windows.length);
		var o = haxen.Plan.outline(m.fixtures[m.fixtures.length - 1]);
		Assert.same([0., 4., 1.3, 6.], [o.x0, o.y0, o.x1, o.y1]);
		// The plan shows it on the whole meters the game puts it on, wherever it was dragged.
		o = haxen.Plan.outline({type: "window", x: 1.3, y: 4.6, facing: 0});
		Assert.same([0., 4., 1.3, 6.], [o.x0, o.y0, o.x1, o.y1]);
		// Two in the same place count once, and one in the open floor doesn't count.
		m.fixtures.push({type: "window", x: 1, y: 6, facing: 0});
		Assert.equals(1, new Level(m).map.windows.length);
		Assert.equals(1, warnings());
		m.fixtures.push({type: "window", x: 5, y: 5, facing: 0});
		Assert.equals(2, warnings());
	}

	function testWindowsStayClearOfDoorsAndDeepFloors() {
		var m = MapData.blank("Hall", 30, 20);
		function warnings() return [for (p in MapData.check(m)) if (p.message.indexOf("window") >= 0) p.message].length;
		m.sectors[0].ceilZ = 8;
		m.start.y = 10;
		m.fixtures.push({type: "frontDoors", x: 14, y: 1});
		var level = new Level(m);
		Assert.equals(4, level.map.windows.length);
		// A click on the doors finds the nearest free wall instead, and so does one on a window.
		for (x in [14., 18., 21.]) {
			var spot = HouseWindows.nearest(level.map, x, 1, 12, level.takes);
			Assert.notNull(spot);
			if (spot != null) Assert.isTrue(level.takes(HouseWindows.inWall(level.map, spot.x, spot.y, spot.facing)));
		}
		m.fixtures.push({type: "window", x: 14, y: 1, facing: 90});
		Assert.equals(1, warnings());
		Assert.equals(4, new Level(m).map.windows.length);
		m.fixtures.pop();
		m.fixtures.push({type: "window", x: 1, y: 10, facing: 0});
		Assert.equals(0, warnings());
		m.sectors[0].floorZ = -2;
		Assert.equals(1, warnings());
	}

	/** Only the walls of an open-air room can be "open": anywhere else, the game would stop. **/
	function testOpenIsForOpenAirWalls() {
		function errors(change:MapFile->Void):Int {
			var m = MapData.blank("Garden");
			change(m);
			return [for (p in MapData.check(m)) if (p.error) p].length;
		}
		Assert.equals(0, errors(m -> m.sectors[0].wallTex = m.sectors[0].upperTex = "open"));
		Assert.equals(0, errors(m -> m.sectors[0].wallTex = "open"));
		Assert.equals(1, errors(m -> m.sectors[0].upperTex = "open"));
		Assert.equals(1, errors(m -> m.sectors[0].floorTex = "open"));
		Assert.equals(1, errors(m -> m.sectors[0].ceilTex = "open"));
		Assert.equals(1, errors(m -> m.sectors[0].edgeTex = "open"));
		Assert.equals(1, errors(m -> m.sectors[0].innerTex = "open"));
		Assert.equals(1, errors(m -> m.props.push({x0: 3, y0: 3, x1: 5, y1: 5, height: 1, topTex: "open", sideTex: "brass"})));
		Assert.equals(1, errors(m -> m.props.push({x0: 3, y0: 3, x1: 5, y1: 5, height: 1, topTex: "brass", sideTex: "open"})));
		// A veranda with a balcony over it, seen from the garden: the balcony's front needs a texture.
		function veranda(m:MapFile) {
			for (key in ["b", "c"]) {
				var s:SectorDef = Reflect.copy(m.sectors[0]);
				s.key = key;
				s.floorZ = key == "b" ? 0 : 4;
				s.ceilZ = s.floorZ + 3.5;
				m.sectors.push(s);
			}
			m.sectors[0].ceilZ = 9;
			m.sectors[0].wallTex = m.sectors[0].upperTex = "open";
			m.rows = [for (r in m.rows) StringTools.replace(r, "aaa#", "bbb#")];
			m.storeys = [{name: "Upstairs", rows: [for (r in m.rows) ~/[#a]/g.replace(r, "#").split("b").join("c")]}];
		}
		Assert.equals(1, errors(veranda));
		Assert.equals(0, errors(m -> {
			veranda(m);
			m.sectors[0].edgeTex = "ivory";
		}));
	}

	function testMissingPicturesAreNamed() {
		var m = MapData.blank("Gallery");
		m.fixtures.push({type: "frontDesk", x: 8, y: 7});
		m.decals = [for (art in ["door", "sign:MAIN HALL", "sign:MAIN HALL", "moat"]) {art: art, x: 5., y: 5., z: 1., w: 1., h: 1., facing: 0.}];
		Assert.same([], MapData.check(m)); // the game doesn't ask
		Assert.same([], MapData.check(m, ["door", "moat", "sign-main-hall"]));
		var problems = MapData.check(m, ["door"]);
		Assert.equals(2, problems.length);
		Assert.isFalse(MapData.hasErrors(problems));
		Assert.isTrue(problems[0].message.indexOf('"sign:MAIN HALL"') >= 0 && problems[0].message.indexOf("2 places") >= 0);
		Assert.isTrue(problems[1].message.indexOf('"moat"') >= 0);
		// The game draws an older map's bar shelves with one of today's pictures.
		m.decals[3].art = "backbar";
		Assert.same([], MapData.check(m, ["door", "sign-main-hall", "backbar-1"]));
		Assert.isTrue(Pictures.exists("backbar"));
	}

	static function box(x0:Float, y0:Float, x1:Float, y1:Float, base:Float, top:Float, hidden = false):Prop
		return {x0: x0, y0: y0, x1: x1, y1: y1, baseZ: base, height: top, topTex: "tableWood", sideTex: "tableWood", hidden: hidden};

	static function picture(x:Float, y:Float, z:Float, facing:Float, flat = false):DecalDef {
		var d:DecalDef = {art: "door", x: x, y: y, z: z, w: 1., h: 1., facing: facing};
		if (flat) d.flat = true;
		return d;
	}

	/** Haxen moves, copies and deletes a prop's pictures with it. **/
	function testPicturesBelongToProps() {
		var m = MapData.blank("Furniture");
		// A sideboard, one standing against its east side, a table and a collision-only box.
		m.props = [box(3, 3, 5, 4, 0, 1), box(5, 3, 6, 4, 0, 1), box(8, 3, 10, 5, 0, .75), box(12, 3, 13, 4, 0, 1, true)];
		function owner(d) return Pictures.owner(m, d);
		Assert.equals(0, owner(picture(4, 2.988, 0, 270))); // its painted front
		Assert.equals(0, owner(picture(5.012, 3.5, 0, 0))); // faces the second one, so it's on the first
		Assert.equals(1, owner(picture(4.988, 3.5, 0, 180))); // and the other way round
		Assert.equals(0, owner(picture(4, 3.5, 1.006, 90, true))); // a runner on its top
		Assert.equals(0, owner(picture(4, 3.98, 1.0, 270))); // bottles standing on it, against the wall
		Assert.equals(-1, owner(picture(4, 2.988, 1.2, 270))); // hung over it
		Assert.equals(-1, owner(picture(4, 2.9, 0, 270))); // too far in front
		Assert.equals(-1, owner(picture(4, 4.02, 0, 270))); // a door on the wall it hides
		Assert.equals(2, owner(picture(9, 4, .756, 90, true))); // a place setting
		Assert.equals(-1, owner(picture(9, 4, .012, 90, true))); // the rug under the table
		Assert.equals(3, owner(picture(12.5, 3.45, 0, 90))); // what an invisible box stands for
		m.decals = [picture(9, 4, .756, 90, true), picture(4, 2.988, 0, 270), picture(8.5, 4, .756, 90, true)];
		Assert.same([0, 2], Pictures.on(m, 2));
		Assert.same([1], Pictures.on(m, 0));
	}

	function testCopiedPropsKeepTheirPictures() {
		var m = MapData.blank("Copies");
		// A sideboard 3 m wide with a painted front and a runner, a stool, and one more beside it.
		m.props = [box(2, 3, 5, 3.6, 0, .95), box(10, 7, 11, 8, 0, .5), box(11, 7, 12, 8, 0, .5)];
		m.decals = [picture(3.5, 2.988, 0, 270), picture(3.5, 3.3, .956, 90, true), picture(10.5, 7.5, .506, 90, true), picture(11.5, 7.5, .506, 90, true)];
		function copy(i:Int, x:Float, y:Float) {
			var had = Pictures.on(m, i), made = Pictures.copyProp(m, i, had), p = m.props[m.props.length - 1];
			Assert.equals(had.length, made.length);
			Assert.same(made, Pictures.on(m, m.props.length - 1));
			Assert.same(had, Pictures.on(m, i));
			Assert.equals(x, p.x0);
			Assert.equals(y, p.y0);
		}
		copy(0, 2, 4); // the short way
		copy(3, 2, 5); // a copy of the copy
		copy(1, 9, 7); // the other stool is in the way to the east
		copy(1, 10, 8); // and now its own copy to the west
		// A target stands south of the second stool, so a click there would pick that, and to the north is the wall.
		m.fixtures = [{type: "target", x: 11.5, y: 6.5}];
		m.props.push(box(12, 7, 13, 8, 0, .5));
		m.decals.push(picture(12.5, 7.5, .506, 90, true));
		m.props.push(box(11, 8, 12, 9, 0, .5));
		m.decals.push(picture(11.5, 8.5, .506, 90, true));
		copy(2, 13, 7);
		// Nothing on it: it goes 1 m east, however wide it is.
		m.props.push(box(1, 9, 14, 9.1, 0, 1));
		copy(m.props.length - 1, 2, 9);
	}

	function testCopiedPictures() {
		var m = MapData.blank("Copies");
		m.decals = [Pictures.place(m, 0, "rug", RUG, 6, 6, .1), picture(5, 10.94, 1, 270), picture(12, 3, .012, 90, true)];
		// A copied rug lies over the first one, and one that lands clear stays on the floor.
		Assert.equals(3, Pictures.copy(m, 0));
		Assert.equals(7., m.decals[3].x);
		Assert.equals(.016, m.decals[3].z);
		Assert.equals(4, Pictures.copy(m, 2));
		Assert.equals(.012, m.decals[4].z);
		// One moved over the edge of the first rug goes on top of both, and then stays at that height.
		m.decals[4].x = 8;
		m.decals[4].y = 6;
		Pictures.settle(m, m.decals[4]);
		Assert.equals(.012, m.decals[4].z); // over the second one only, which is higher
		m.decals[4].x = 7.8;
		for (_ in 0...2) {
			Pictures.settle(m, m.decals[4]);
			Assert.equals(.02, m.decals[4].z);
		}
		// To the right along the north wall, for someone looking at it.
		Assert.equals(5, Pictures.copy(m, 1));
		Assert.equals(6., m.decals[5].x);
		Assert.equals(10.94, m.decals[5].y);
	}

	static final PORTRAIT:Usual = {w: 1.2, h: 1.6, flat: false, up: 1.15};
	static final RUG:Usual = {w: 3., h: 2., flat: true, up: .012};

	/** A hall 5 m high (a) beside a gallery (b) over solid wall, and a cellar (c) whose north side opens onto the foot of a stairwell (d). **/
	static function house():MapFile {
		var m = MapData.blank("House");
		function room(key:String, floor:Float, ceiling:Float) {
			var s:SectorDef = Reflect.copy(m.sectors[0]);
			s.key = key;
			s.floorZ = floor;
			s.ceilZ = ceiling;
			m.sectors.push(s);
		}
		room("a", 0, 8);
		room("b", 4.5, 8);
		room("c", -4, -.5);
		room("d", -4, 3);
		m.sectors.shift();
		var none = "################", hall = "#aaaaaaa########", gallery = "########bbbbbbb#";
		m.rows = [none, hall, hall, hall, hall, "#ddddddd########", none, none, none, none, none, none];
		m.storeys = [
			{name: "Upstairs", rows: [none, gallery, gallery, gallery, gallery, none, none, none, none, none, none, none]},
			{name: "Cellar", rows: [none, none, none, none, none, none, "#ccccccc########", "#ccccccc########", "#ccccccc########", none, none, none]}
		];
		return m;
	}

	function testPicturesHangOnTheStoreyInView() {
		var m = house();
		function hang(storey:Int, x:Float, y:Float) return Pictures.place(m, storey, "portrait-1", PORTRAIT, x, y, .1);
		// Upstairs, from inside the room and from inside its north wall.
		for (y in [10.8, 11.2]) {
			var d = hang(1, 12, y);
			Assert.equals(270., d.facing);
			Assert.floatEquals(10.94, d.y);
			Assert.floatEquals(5.65, d.z);
		}
		// In the cellar, where the ceiling is just high enough.
		for (y in [3.2, 2.8]) Assert.floatEquals(-2.85, hang(2, 4, y).z);
		// A cabinet hangs it at the height for its own room, or from its foot if it's too low for that.
		m.props = [box(12, 9, 13, 9.5, 4.5, 6.5), box(9, 9, 10, 9.5, 4.5, 5)];
		Assert.floatEquals(5.65, hang(1, 12.5, 8.95).z);
		Assert.floatEquals(4.5, hang(1, 9.5, 8.95).z);
	}

	function testStoreysShowTheirPictures() {
		var m = house();
		function shown(d:DecalDef) return [for (i in 0...Plan.storeys(m)) if (Pictures.shows(m, i, d)) i];
		Assert.same([0], shown(picture(4, 10.94, 1, 270)));
		Assert.same([1], shown(picture(12, 10.94, 5.65, 270)));
		Assert.same([2], shown(picture(4, 3.06, -3, 90)));
		// On the hall's side of the gallery's railing, seen from both.
		m.props = [box(8, 7, 8.1, 11, 4.5, 5.5)];
		Assert.same([0, 1], shown(Pictures.place(m, 1, "portrait-1", PORTRAIT, 7.8, 9, .1)));
		// Clicked where the gallery has nothing to hang it on, or a rug in its wall.
		Assert.isFalse(Pictures.shows(m, 1, Pictures.place(m, 1, "portrait-1", PORTRAIT, 5, 9, .1)));
		Assert.isFalse(Pictures.shows(m, 1, Pictures.place(m, 1, "rug", RUG, 12, 11.5, .1)));
		Assert.isTrue(Pictures.shows(m, 1, Pictures.place(m, 1, "rug", RUG, 12, 9, .1)));
	}

	/** Where one storey has wall, another can have the middle of a room. **/
	function testPicturesKeepOffOpenings() {
		var m = house();
		function hang(storey:Int, x:Float, y:Float) return Pictures.place(m, storey, "portrait-1", PORTRAIT, x, y, .1);
		// The gallery's open edge, over the hall: there's nothing to hang it on.
		Assert.equals(8.3, hang(1, 8.3, 9).x);
		// The cellar's opening to the stairs, near its west wall.
		Assert.equals(0., hang(2, 1.4, 5.8).facing);
		// From the hall, the wall under the gallery is solid.
		Assert.equals(180., hang(0, 7.8, 9).facing);
	}

	function testFlatPicturesClearEachOther() {
		var m = MapData.blank("Rugs");
		m.props = [box(3, 3, 5, 5, 0, .75)];
		m.decals = [];
		function lay(x:Float, y:Float):Float {
			var d = Pictures.place(m, 0, "rug", RUG, x, y, .1);
			Assert.isTrue(d.flat);
			m.decals.push(d);
			return d.z;
		}
		Assert.equals(.012, lay(8, 6));
		Assert.equals(.016, lay(10, 7)); // over a corner of it
		Assert.equals(.02, lay(9, 6.5)); // over both
		Assert.equals(.012, lay(8, 9)); // well clear, a meter north of the first
		Assert.equals(.756, lay(4, 4)); // on the table
		Assert.equals(.76, lay(4.2, 4));
		Assert.equals(.012, lay(4, 6)); // the ones on the table are too high to matter
	}

	function testUsualSizes() {
		var m = MapData.blank("Sizes");
		m.decals = [picture(5, 5, 1, 0), picture(5, 6, .5, 0)];
		m.decals[1].w = -2;
		Assert.same({w: 2., h: 1., flat: false, up: .5}, Pictures.usual(m, "door")); // the lowest one
		// The rest go by their files.
		var top = Pictures.usual(m, "table-blackjack");
		Assert.isTrue(top.flat);
		Assert.equals(2.4, top.w);
		Assert.equals(1.2, top.h);
		Assert.isFalse(Pictures.usual(m, "front-doors").flat);
		Assert.isFalse(Pictures.usual(m, "table-big-six").flat); // the wheel
		Assert.floatEquals(6.8, Pictures.usual(m, "front-doors").h, .01);
		Assert.same({w: 1., h: 1., flat: false, up: 1.2}, Pictures.usual(m, "moat"));
		var names = Pictures.names(m);
		for (surface in ["marble", "navy-marble", "lift-floor", "globe-map"]) Assert.isTrue(names.indexOf(surface) < 0, surface);
		for (name in ["table-craps", "sign:DINING HALL"]) Assert.isTrue(names.indexOf(name) >= 0, name);
	}

	function testSwappingPictures() {
		var m = MapData.blank("Swaps"), other:Usual = {w: 1., h: 2., flat: false, up: 1};
		var d = Pictures.place(m, 0, "portrait-1", PORTRAIT, 5, 10.9, .1);
		m.decals = [d];
		Assert.equals(1.15, d.z);
		// Still its usual size and height, though mirrored.
		d.w = -d.w;
		Pictures.swap(m, 0, d, "window", PORTRAIT, other, .1);
		Assert.equals(-1., d.w);
		Assert.equals(2., d.h);
		Assert.equals(1., d.z);
		// Set by hand.
		d.w = 1.5;
		d.z = .7;
		Pictures.swap(m, 0, d, "portrait-1", other, PORTRAIT, .1);
		Assert.equals(1.5, d.w);
		Assert.equals(2., d.h);
		Assert.equals(.7, d.z);
		// A rug lies down, and a portrait goes back up on the wall.
		d.w = 1.2;
		d.h = 1.6;
		Pictures.swap(m, 0, d, "rug", PORTRAIT, RUG, .1);
		Assert.same({art: "rug", x: 5., y: 10.9, z: .012, w: 3., h: 2., facing: 90., flat: true}, d);
		Pictures.swap(m, 0, d, "portrait-1", RUG, PORTRAIT, .1);
		Assert.isFalse(Reflect.hasField(d, "flat"));
		Assert.equals(270., d.facing);
		Assert.equals(1.15, d.z);
		// One laid flat by hand stays that way.
		d.flat = true;
		Pictures.swap(m, 0, d, "window", PORTRAIT, other, .1);
		Assert.isTrue(d.flat);
		Assert.equals(1.15, d.z);
		// One that grows over another at its height goes on top.
		var small:Usual = {w: 1., h: 1., flat: true, up: .012};
		m.decals = [Pictures.place(m, 0, "tea-table", small, 5, 5, .1), Pictures.place(m, 0, "tea-table", small, 6.5, 5, .1)];
		Pictures.swap(m, 0, m.decals[0], "stool-seat", small, small, .1);
		Assert.equals(.012, m.decals[0].z);
		Pictures.swap(m, 0, m.decals[1], "rug", small, RUG, .1);
		Assert.equals(.016, m.decals[1].z);
	}

	/** A resized column blocks as far as it's drawn, and a box blocks as a box. **/
	function testRoundFootprints() {
		var p = box(3, 3, 3.64, 3.64, 0, 4);
		p.kind = "column";
		MapData.refit(p);
		Assert.isNull(p.collisionRadius); // it had none
		p.collisionRadius = .32;
		p.x1 = 5;
		MapData.refit(p);
		Assert.equals(1., p.collisionRadius);
		p.kind = "globe"; // the same size in any box
		MapData.refit(p);
		Assert.equals(.48, p.collisionRadius);
		Reflect.deleteField(p, "kind");
		MapData.refit(p);
		Assert.isFalse(Reflect.hasField(p, "collisionRadius"));
	}

	function testHaxenKnowsEverySurface() {
		for (t in MapData.TEXTURES) Assert.isTrue(SurfaceColors.RGB.exists(t), 'haxen.SurfaceColors has no color for "$t"');
		for (t in MapData.OLD_TEXTURES) Assert.isTrue(MapData.TEXTURES.indexOf(t) >= 0, t);
	}

	function testGuestTurning() {
		function guestWith(fields:String) {
			var raw:Dynamic = haxe.Json.parse(MapData.stringify(MapData.blank("Turning")));
			raw.guests = [haxe.Json.parse('{"name": "G", "x": 5, "y": 5, "facing": 90, "art": "masked_guest"$fields}')];
			return MapData.parse(haxe.Json.stringify(raw)).guests[0];
		}
		var still = guestWith("");
		Assert.isNull(still.turns);
		Assert.isNull(still.spins);
		Assert.isTrue(guestWith(', "turns": true').turns);
		Assert.isTrue(guestWith(', "spins": true').spins);
		// Turning to face the player wins over spinning.
		var both = guestWith(', "turns": true, "spins": true');
		Assert.isTrue(both.turns);
		Assert.isNull(both.spins);
	}

	function testParseRejectsOtherFiles() {
		Assert.raises(() -> MapData.parse("{}"));
		Assert.raises(() -> MapData.parse("not json"));
		Assert.raises(() -> MapData.parse('{"format":"crown-and-card-map","version":99}'));
	}

	function testNames() {
		Assert.isTrue(MapData.validName("My Manor_2"));
		for (bad in ["", " lead", "a/b", "..", StringTools.lpad("", "x", 41)]) Assert.isFalse(MapData.validName(bad));
	}
}
