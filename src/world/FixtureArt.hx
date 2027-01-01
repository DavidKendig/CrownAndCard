// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import art.DecalArt;
import art.FoyerArt;
import render.BuildShader;
import render.Palette;

typedef BuiltFixtures = {
	var shaders:Array<BuildShader>;
	var water:Array<BuildShader>;
	var animations:Array<Float->Void>;

	/** The front drive, whose doors move. **/
	var drive:Null<FrontDriveArt>;

	/** The rooms that fixtures with meshes of their own stand in. **/
	var placed:Array<{shaders:Array<BuildShader>, room:Null<GridMap.Sector>, x:Float, y:Float, z:Float}>;
}

/** The 3D art that goes with each fixture (see Fixtures for their collision), placed at its anchor. */
class FixtureArt {
	/**
		`mesh` and `decals` collect the parts that share the world's textures, and
		the pictures on props; they're turned into meshes by the caller afterwards.
	**/
	public static function build(level:Level, palette:Palette, lut:h3d.mat.Texture, parent:h3d.scene.Object, mesh:WorldMesh, decals:DecalArt,
			visibility:Float):BuiltFixtures {
		var built:BuiltFixtures = {shaders: [], water: [], animations: [], drive: null, placed: []};
		var map = level.map;
		KitchenArt.build(map, palette, mesh);
		SalonArt.build(map, palette, mesh);
		SecurityArt.build(map, palette, mesh);
		LibraryArt.build(map, palette, mesh);
		BasementArt.build(map, palette, mesh);
		FourPosterBed.build(level, palette, mesh);
		for (f in level.data.fixtures) {
			var room = level.roomOf(f), own:Array<BuildShader> = [], shade = room == null ? 8. : room.shade;
			// Fixtures upstairs and in the cellar are built at height 0 too, on a node raised to their floor.
			var floor = f.z == null ? 0. : f.z, at = parent;
			if (floor != 0) {
				at = new h3d.scene.Object(parent);
				at.z = floor;
			}
			switch f.type {
				case "frontDoors" if (level.drive != null && floor == 0 && f.x == level.drive.x):
					// They open onto the drive.
					var drive = new FrontDriveArt(map, level.drive, palette, lut, at, mesh), grounds = level.drive.grounds.room;
					own = drive.shaders;
					built.drive = drive;
					var fountain = new CherubFountain(mesh, grounds, palette, lut, at, f.x, FrontDrive.CENTER);
					built.shaders = built.shaders.concat(fountain.shaders);
					built.water = built.water.concat(fountain.water);
					built.animations.push(fountain.animate);
					built.placed.push({shaders: fountain.shaders, room: grounds, x: f.x, y: FrontDrive.CENTER, z: 1.2});
				case "frontDoors" if (mesh.baked):
					// At the picture's own proportions.
					own.push(FoyerArt.panel("manor/front-doors.png", 290, 435, f.x - 2.265, f.x + 2.265, f.y + .025, 0, 6.8, true, palette, lut, at));
				case "frontDoors":
					own.push(FoyerArt.panel("foyer/grand-doors.png", 256, 384, f.x - 2.6, f.x + 2.6, f.y + .025, 0, 6.8, true, palette, lut, at));
				case "frontDesk" if (mesh.baked):
					// Carved panels all round, and the Guest Register.
					decals.wall("manor/welcome-desk.png", f.x, f.y - .615, floor + .10, 4.4, .98, -Math.PI / 2, room, visibility);
					for (side in [-1, 1])
						decals.wall("manor/desk-end.png", f.x + side * 2.215, f.y, floor + .10, 1.2, .98, side > 0 ? 0 : Math.PI, room, visibility);
					// The clerk's side: drawers, pigeonholes and the keys.
					decals.wall("manor/desk-back.png", f.x, f.y + .615, floor + .10, 4.4, .98, Math.PI / 2, room, visibility);
					decals.flat("manor/register.png", f.x, f.y - .02, floor + 1.206, .7, .45, -Math.PI / 2, room, visibility);
				case "frontDesk":
					own.push(FoyerArt.panel("foyer/welcome-desk.png", 256, 80, f.x - 2.2, f.x + 2.2, f.y - .615, .10, 1.08, false, palette, lut, at));
				case "grandStairs":
					// The upper doorway is a visual destination for the future second floor.
					own.push(FoyerArt.panel("foyer/grand-doors.png", 192, 288, f.x - 1.5, f.x + 1.5, f.y + 6.475, 3.6, 7.8, false, palette, lut, at));
				case "fountain":
					var fountain = Fountain.build(palette, lut, at, f.x, f.y, mesh.baked);
					own = fountain.shaders;
					built.water = built.water.concat(fountain.water);
					built.animations.push(fountain.animate);
				case "cardTable":
					own = BlackjackTable.build(palette, lut, at, f.x, f.y);
				case "rouletteTable":
					own = RouletteTable.build(palette, lut, at, f.x, f.y);
				case "privateTable":
					own = PrivateTable.build(palette, lut, at, f.x, f.y);
				case "curvedStairs":
					CurvedStairsArt.build(map, mesh, room, f.x, f.y, floor);
				case "gameTable":
					var station = GameTables.get(f.game);
					if (station != null) GameTableArt.build(decals, station, f.x, f.y, f.facing, room, visibility, floor);
				case "target":
					// A thick straw boss leaning on its stand: painted rings toward the archer, coils behind.
					mesh.enter(map, room);
					var r = TargetRange.RADIUS, z = floor + TargetRange.CENTER;
					PropArt.drum(mesh, "sandbags", f.x - .135, f.x - .035, f.y, z, r - .01, shade);
					decals.wall("manor/target.png", f.x - TargetRange.FACE, f.y, z - r, 2*r, 2*r, Math.PI, room, visibility);
					decals.wall("manor/target-back.png", f.x - .03, f.y, z - r, 2*r, 2*r, 0, room, visibility);
				default:
			}
			if (own.length > 0) {
				built.shaders = built.shaders.concat(own);
				built.placed.push({shaders: own, room: room, x: f.x, y: f.y, z: floor + 1.2});
			}
		}
		if (level.data.decals != null) for (d in level.data.decals) {
			var angle = d.facing * Math.PI / 180, path = DecalArt.path(d.art);
			if (!hxd.Res.loader.exists(path)) continue; // MapData.check has already said so
			// Wall pictures belong to the room in front of them.
			var room = map.roomAt(d.x + Math.cos(angle) * .3, d.y + Math.sin(angle) * .3, d.z + .05);
			if (d.flat == true) {
				decals.flat(path, d.x, d.y, d.z, d.w, d.h, angle, map.roomAt(d.x, d.y, d.z), visibility);
				continue;
			}
			var hole = HouseWindows.behindPicture(map, d);
			if (hole == null) decals.wall(path, d.x, d.y, d.z, d.w, d.h, angle, room, visibility, HouseWindows.painted(map, d) == null ? null : Painted);
			else {
				// Close against the wall, so that the hole never shows past the frame.
				var at = hole.at + hole.inward * HouseWindows.STANDS_OFF;
				decals.wall(path, hole.axis == 0 ? at : d.x, hole.axis == 0 ? d.y : at, d.z, d.w, d.h, angle, room, visibility, Clear);
			}
		}
		return built;
	}
}
