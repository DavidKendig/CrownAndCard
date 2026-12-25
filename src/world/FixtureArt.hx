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

	/** The rooms that fixtures with meshes of their own stand in. **/
	var placed:Array<{shaders:Array<BuildShader>, room:Null<GridMap.Sector>, x:Float, y:Float, z:Float}>;
}

/** The 3D art that goes with each fixture (see Fixtures for their collision), placed at its anchor. */
class FixtureArt {
	/**
		`mesh` and `decals` collect the parts that share the world's textures;
		they're turned into meshes by the caller afterwards.
	**/
	public static function build(level:Level, palette:Palette, lut:h3d.mat.Texture, parent:h3d.scene.Object, mesh:WorldMesh, decals:DecalArt,
			visibility:Float):BuiltFixtures {
		var built:BuiltFixtures = {shaders: [], water: [], animations: [], placed: []};
		var map = level.map;
		for (f in level.data.fixtures) {
			var room = map.sectorAtWorld(f.x, f.y), own:Array<BuildShader> = [], shade = room == null ? 8. : room.shade;
			switch f.type {
				case "frontDoors":
					own.push(FoyerArt.panel("foyer/grand-doors.png", 256, 384, f.x - 2.6, f.x + 2.6, f.y + .025, 0, 6.8, true, palette, lut, parent));
				case "frontDesk":
					own.push(FoyerArt.panel("foyer/welcome-desk.png", 256, 80, f.x - 2.2, f.x + 2.2, f.y - .615, .10, 1.08, false, palette, lut, parent));
				case "grandStairs":
					// The upper doorway is a visual destination for the future second floor.
					own.push(FoyerArt.panel("foyer/grand-doors.png", 192, 288, f.x - 1.5, f.x + 1.5, f.y + 6.475, 3.6, 7.8, false, palette, lut, parent));
				case "fountain":
					var fountain = Fountain.build(palette, lut, parent, f.x, f.y);
					own = fountain.shaders;
					built.water = built.water.concat(fountain.water);
					built.animations.push(fountain.animate);
				case "cardTable":
					own = BlackjackTable.build(palette, lut, parent, f.x, f.y);
				case "rouletteTable":
					own = RouletteTable.build(palette, lut, parent, f.x, f.y);
				case "privateTable":
					own = PrivateTable.build(palette, lut, parent, f.x, f.y);
				case "curvedStairs":
					CurvedStairsArt.build(map, mesh, f.x, f.y);
				case "gameTable":
					var station = GameTables.get(f.game);
					if (station != null) GameTableArt.build(decals, station, f.x, f.y, f.facing, room, visibility);
				case "gardenChess":
					mesh.enter(map, room);
					GardenChessArt.build(mesh, f.x, f.y, shade);
				case "target":
					decals.wall("manor/target.png", f.x - .04, f.y, .72, 1.2, 1.2, Math.PI, room, visibility);
				default:
			}
			if (own.length > 0) {
				built.shaders = built.shaders.concat(own);
				built.placed.push({shaders: own, room: room, x: f.x, y: f.y, z: 1.2});
			}
		}
		if (level.data.decals != null) for (d in level.data.decals) {
			var angle = d.facing * Math.PI / 180, path = DecalArt.path(d.art);
			// Wall pictures belong to the room in front of them.
			var room = map.roomAt(d.x + Math.cos(angle) * .3, d.y + Math.sin(angle) * .3, d.z + .05);
			if (d.flat == true) decals.flat(path, d.x, d.y, d.z, d.w, d.h, angle, map.roomAt(d.x, d.y, d.z), visibility);
			else decals.wall(path, d.x, d.y, d.z, d.w, d.h, angle, room, visibility);
		}
		return built;
	}
}
