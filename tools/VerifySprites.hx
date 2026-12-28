// SPDX-License-Identifier: AGPL-3.0-or-later
import art.SpriteArt;
import render.Palette;

/** CPU-only validation of the shipped PNGs and their palette import. */
class VerifySprites {
	/** Every sheet has the frames ui.WeaponArt cuts it into, and they line up with each other, the crosshair and the flash. **/
	static function checkWeapon(weapon:world.Weapon):Void {
		var rifle = weapon == world.Weapon.M16A4, name = weapon.name, high = ui.WeaponArt.FRAME_H, middle = 180;
		function sheet(file:String, w:Int, columns:Int, rows:Int):(Int, Int, Int) -> Bool {
			var px = hxd.Res.load('sprites/$file.png').toImage().getPixels();
			if (px.width != w * columns || px.height != high * rows) throw 'Wrong $name sheet size: $file';
			var solid = (frame:Int, x:Int, y:Int) -> px.getPixel(frame % columns * w + x, Std.int(frame / columns) * high + y) >>> 24 != 0;
			for (frame in 0...columns * rows) {
				var below = 0;
				for (x in 0...w) if (solid(frame, x, high - 1)) below++;
				if (below < 60) throw 'A frame of the $name ends above its bottom edge: $file $frame';
			}
			sheets.set(file, px);
			return solid;
		}
		var held = rifle ? "m16a4_v2" : weapon.id, reload = rifle ? "m16a4_reload_v2" : weapon.id + "_reload";
		var columns = rifle ? 5 : 3, frames = rifle ? 5 : 6, last = switch weapon.id { case "m60": 39; case "m9": 27; default: 31; };
		var muzzle = ui.WeaponArt.MUZZLES[weapon.id], center = ui.WeaponArt.CENTER, wide = Std.int(ui.WeaponArt.WIDE / 2);
		var solid = sheet(held, ui.WeaponArt.HELD, columns, Std.int(frames / columns));
		for (frame in 0...frames) {
			for (x in -6...7) for (y in -6...7) if (solid(frame, center + x, middle + y)) throw 'The $name covers the crosshair in frame $frame';
			// The muzzle sits where the flash is drawn.
			var there = 0;
			for (x in -4...5) for (y in -2...7) if (solid(frame, muzzle[0] + x, muzzle[1] + y)) there++;
			if (there < 25) throw 'The muzzle of the $name moved in frame $frame';
		}
		sheet(reload, ui.WeaponArt.WIDE, 4, Std.int((last + 1) / 4));
		// The change of sheets is invisible: a reload starts from the empty weapon and ends at rest.
		same(name, sheets[held], columns, 0, sheets[reload], last);
		if (rifle) return;
		same(name, sheets[held], columns, 5, sheets[reload], 0);
		var aimed = sheet(weapon.id + "_aim", ui.WeaponArt.WIDE, 3, 2);
		// The P90 aims with a small ring, the others with the tip of a front sight.
		var ring = [for (s in [[-4, 0], [4, 0], [0, -4], [0, 4]]) if (aimed(0, wide + s[0], middle + s[1])) 1].length == 4 && !aimed(0, wide, middle);
		var tip = aimed(0, wide, middle + 2) && !aimed(0, wide, middle - 8);
		if (weapon == world.Weapon.P90 ? !ring : !tip) throw 'The sights of the $name miss the crosshair';
	}

	static final sheets = new Map<String, hxd.Pixels>();

	static function same(name:String, held:hxd.Pixels, columns:Int, frame:Int, reload:hxd.Pixels, step:Int):Void {
		var high = ui.WeaponArt.FRAME_H, x0 = frame % columns * ui.WeaponArt.HELD, y0 = Std.int(frame / columns) * high;
		var x1 = step % 4 * ui.WeaponArt.WIDE + Std.int(ui.WeaponArt.WIDE / 2) - ui.WeaponArt.CENTER, y1 = Std.int(step / 4) * high, off = 0;
		for (y in 0...high) for (x in 0...ui.WeaponArt.HELD) if (held.getPixel(x0 + x, y0 + y) != reload.getPixel(x1 + x, y1 + y)) off++;
		if (off > 0) throw 'The $name shifts between its held frame $frame and its reload frame $step: $off pixels';
	}

	static function main() {
		hxd.Res.initEmbed();
		var palette = new Palette();
		// Every bed face samples one of sixteen opaque, authored atlas regions.
		var bedAtlas=art.FoyerArt.surface(world.FourPosterBed.ATLAS,palette,512,512);
		for (tile in 0...16) {
			var colors=new Map<Int,Bool>();
			for (y in 0...128) for (x in 0...128) {
				var c=bedAtlas.get((tile%4)*128+x,Std.int(tile/4)*128+y);
				if(c==0) throw 'Transparent bed surface: $tile';
				colors.set(c,true);
			}
			if([for(_ in colors.keys()) 1].length<4) throw 'Missing bed artwork: $tile';
		}
		var coverlet=hxd.Res.load(world.FourPosterBed.COVERLET).toImage().getPixels();
		if(coverlet.width<512 || coverlet.height<512) throw "Missing king-bed coverlet artwork";
		var bedroomCarpet=hxd.Res.load("materials/bedroom-carpet.png").toImage().getPixels();
		if(bedroomCarpet.width<512 || bedroomCarpet.height<512) throw "Missing bedroom carpet artwork";
		for(asset in ["basement-stairs.png","basement-materials.png","basement-boiler.png"]) {
			var pixels=hxd.Res.load('materials/$asset').toImage().getPixels();
			if(pixels.width<512 || pixels.height<512) throw 'Missing basement artwork: $asset';
		}
		for(name in world.BathroomArt.ASSETS) {
			var sheet=world.BathroomArt.sheet(name,palette);
			for(f in 0...5) {
				var opaque=0;
				for(y in 0...128) for(x in 0...96) {
					if(sheet.get(f*96+x,y)!=0) opaque++;
					if((x==0 || x==95 || y==0 || y==127) && sheet.get(f*96+x,y)!=0) throw 'Missing fixture gutter: $name';
				}
				if(opaque<100) throw 'Empty fixture angle: $name';
			}
		}
		for (name in world.CourtyardTrees.SPECIES.concat(world.CourtyardTrees.SPECIALS)) {
			var tree = art.FoyerArt.surface('sprites/$name.png',palette,256,512,0,1,true);
			var opaque = 0, transparent = 0;
			for (y in 0...tree.height) for (x in 0...tree.width)
				if (tree.get(x,y) == 0) transparent++; else opaque++;
			if (opaque < 1000 || transparent < 1000 || tree.get(0,0) != 0) throw 'Invalid tree cutout: $name';
		}
		for (name in SpriteArt.CHARACTERS) {
			var guest = SpriteArt.characterSheet(name, palette);
			var w = SpriteArt.frameWidth(name), h = SpriteArt.frameHeight(name), rows = SpriteArt.animationRows(name);
			if (guest.width != w * 5 || guest.height != h * rows) throw 'Wrong dimensions: $name';
			for (row in 0...rows) for (frame in 0...5) {
				var opaque = 0, navy = 0, changed = 0;
				for (y in 0...h) for (x in 0...w) {
					var i = guest.get(frame * w + x, row * h + y);
					if (i != 0) opaque++;
					if (Palette.rampOf(i) == Palette.NAVY) navy++;
					if ((x == 0 || x == w - 1 || y == 0 || y == h - 1) && i != 0) throw 'Missing gutter: $name';
					if (row > 0 && i != guest.get(frame * w + x, (row - 1) * h + y)) changed++;
				}
				if (opaque < 500) throw 'Unusable $name frame $frame row $row';
				if (!StringTools.startsWith(name, "female_guest") && !StringTools.startsWith(name, "security_") && !StringTools.startsWith(name, "legionnaire") && name != "party_chair" && name != "salon-singer" && navy < 100) throw 'Blue outfit lost in $name frame $frame';
				if (row > 0 && changed < (StringTools.startsWith(name, "legionnaire") ? 20 : 50)) throw 'Repeated animation in $name frame $frame row $row';
			}
		}
		if (@:privateAccess art.SpritePreview.NAMES.length != SpriteArt.CHARACTERS.length) throw "The sprite preview misses a name";
		// At 720 lines every figure is drawn twice as fine, with the same outline to within a few pixels.
		for (name in [for (n in SpriteArt.CHARACTERS) n].concat([for (n in SpriteArt.STATUES.keys()) n])) {
			var guest = SpriteArt.sheet(name, palette), fine = SpriteArt.sheet(name, palette, 2);
			if (fine.width != guest.width * 2 || fine.height != guest.height * 2) throw 'Wrong dimensions at 720 lines: $name';
			var solid = 0, off = 0;
			for (y in 0...guest.height) for (x in 0...guest.width) {
				var there = 0;
				for (dy in 0...2) for (dx in 0...2) if (fine.get(x * 2 + dx, y * 2 + dy) != 0) there++;
				if (guest.get(x, y) != 0) solid++;
				if (guest.get(x, y) != 0 ? there == 0 : there == 4) off++;
			}
			if (off * 25 > solid) throw '$name has another outline at 720 lines: $off of $solid pixels';
		}
		// Walkers are as tall as the same guest standing, at every step, stand on the same line and have the same head.
		for (scale in 1...3) for (pair in [["male_guest_walk", "masked_guest"], ["female_guest_walk", "female_guest"]]) {
			var walk = SpriteArt.characterSheet(pair[0], palette, scale), still = SpriteArt.characterSheet(pair[1], palette, scale);
			for (frame in 0...5) {
				var stood = extent(still, frame, 0, SpriteArt.GUEST_W * scale, SpriteArt.GUEST_H * scale);
				for (row in 0...SpriteArt.WALK_STEPS) {
					var step = extent(walk, frame, row, SpriteArt.WALK_W * scale, SpriteArt.WALK_H * scale);
					if (Math.abs(step.tall - stood.tall) >= 3 * scale) throw '${pair[0]} is ${step.tall} tall, not ${stood.tall}, in frame $frame row $row';
					if (scale > 1) continue;
					if (step.below != stood.below) throw '${pair[0]} leaves the floor in frame $frame row $row';
					if (step.head != stood.head) throw '${pair[0]} has another head in frame $frame row $row';
				}
			}
		}
		checkLegionnaire(palette);
		checkMasquerade(palette);
		checkClearGlass(palette);
		for (statue in SpriteArt.STATUES.keys()) {
			var marble = SpriteArt.sheet(statue, palette);
			if (marble.width != SpriteArt.frameWidth(statue) * 5 || marble.height != SpriteArt.frameHeight(statue)) throw 'Wrong dimensions: $statue';
			for (y in 0...marble.height) for (x in 0...marble.width)
				if (marble.get(x, y) != 0 && Palette.rampOf(marble.get(x, y)) != Palette.IVORY) throw '$statue isn\'t all marble';
		}
		for (name in world.MapData.BUILT_IN) checkMap(name);
		for (asset in ["fountain.png","welcome-desk.png","grand-doors.png"]) {
			var pixels=hxd.Res.load('foyer/$asset').toImage().getPixels();
			if(pixels.width<256 || pixels.height<256) throw 'Missing foyer source: $asset';
		}
		var codes=new Map<String,Bool>();
		for(i in 0...52) {
			var card=cards.Card.fromIndex(i), path=art.CardArt.path(card);
			var face=hxd.Res.load(path).toImage().getPixels();
			if(face.width!=200 || face.height!=280) throw 'Wrong card proportions: $path';
			if(codes.exists(card.code)) throw "Duplicate card face";
			codes.set(card.code,true);
		}
		var back=hxd.Res.load("cards/back.png").toImage().getPixels();
		if(back.width*7!=back.height*5) throw "Wrong card back proportions";
		// ui.PlayerHand pours the drink into the glass at these measurements (tools/build_hand.py).
		for (lines in render.Resolution.CHOICES) {
			var hand = hxd.Res.load('sprites/player_hands_$lines.png').toImage().getPixels(), fine = lines / render.Resolution.GRID;
			if (hand.width != Math.round(223 * fine) || hand.height != Math.round(173 * fine)) throw 'Wrong player hand size at $lines lines';
			for (y in Math.ceil(3 * fine)...Math.floor(11 * fine)) if (hand.getPixel(Math.floor(41 * fine), y) >>> 24 != 0) throw 'The glass in the player\'s hand isn\'t empty at $lines lines';
		}
		for (weapon in world.Weapon.ALL) {
			// The rack leaves out a weapon that hasn't been drawn yet. A half-finished set still fails here.
			var started = weapon == world.Weapon.M16A4;
			for (end in ["", "_profile", "_reload", "_aim", "_flash"]) if (hxd.Res.loader.exists('sprites/${weapon.id}$end.png')) started = true;
			if (started) checkWeapon(weapon) else trace('No pictures of the ${weapon.name} yet');
		}
		var scope = hxd.Res.load("sprites/m16a4_scope.png").toImage().getPixels();
		if (scope.width != 432 || scope.height != 360 || scope.getPixel(216, 160) >>> 24 != 0 || scope.getPixel(216, 180) >>> 24 == 0)
			throw "The M16A4 scope needs a clear lens and centered reticle";
		// Art that is already in the palette's colors keeps every one of them.
		for (i in 1...Palette.SIZE) if (palette.colors[palette.nearestRgb(palette.colors[i])] != palette.colors[i]) throw 'Color $i becomes another one';
		// Blue remains cool through the actual LUT, not just in the preview.
		var lut = palette.buildShadeLut(), steady = palette.buildShadeLut(true);
		for (table in [lut, steady]) for (shade in 0...Palette.SHADES) for (step in 0...Palette.RAMP_STEPS) {
			var c = table.getPixel(Palette.index(Palette.NAVY, step), shade);
			if ((c & 255) < ((c >> 16) & 255)) throw 'Navy turned brown at shade $shade';
		}
		// The table for painted rooms changes hue at least a third less often on the way to dark, and still ends in black.
		var plain = hueChanges(palette, lut), held = hueChanges(palette, steady);
		if (held * 3 > plain * 2) throw 'The steady shade table changes hue $held times, the plain one $plain';
		for (i in 0...Palette.SIZE) if (steady.getPixel(i, Palette.SHADES - 1) & 0xFFFFFF > 0x303030) throw 'Color $i never gets dark';
		// Heaps builds a shader the first time it draws with it, so a mistake compiles and then stops the game at the first frame.
		var shader = new render.BuildShader(null, null, false);
		var globals = new hxsl.Globals();
		for (variant in 0...64) {
			shader.alphaTest = variant & 1 != 0;
			shader.waterSurface = variant & 2 != 0;
			shader.waterStream = variant & 4 != 0;
			shader.stormOpenAir = variant & 8 != 0;
			shader.stormMapped = variant & 16 != 0;
			shader.stormGlass = variant & 32 != 0;
			shader.updateConstants(globals);
		}
		new render.SkyShader(null, null, 1, null, 1, 1).updateConstants(globals);
		var chandelier = SpriteArt.chandelier(palette);
		if (chandelier.width != 96 || chandelier.height != 72) throw "Wrong prop dimensions";
		// Opaque darkest pixels must never become transparent palette index zero.
		var px = hxd.Pixels.alloc(2, 2, RGBA);
		px.clear(0);
		px.setPixel(0, 0, 0xFF0E0D12);
		var imported = SpriteArt.importSheet(px, palette, 1, 4, 4);
		if (imported.get(1, 1) == 0 || imported.get(0, 0) != 0) throw "Alpha/index-zero regression";
		trace("All character poses: angles, animation rows, walk routes, blue outfits, HUD, shade LUT, gutters and alpha PASS");
		// Heaps' resource runtime owns a timer; this headless verifier is done.
		js.Syntax.code("process.exit(0)");
	}

	/** Claude Van Darn: as tall walking as standing, on still feet when he only moves his arms, and on a chair that never changes. **/
	static function checkLegionnaire(palette:Palette):Void {
		var w = SpriteArt.LEGION_W, h = SpriteArt.LEGION_H, sw = SpriteArt.LEGION_SEAT_W, sh = SpriteArt.LEGION_SEAT_H;
		var stand = SpriteArt.characterSheet("legionnaire", palette), walk = SpriteArt.characterSheet("legionnaire_walk", palette);
		var seated = SpriteArt.characterSheet("legionnaire_seated", palette), chair = SpriteArt.characterSheet("party_chair", palette);
		var cw = SpriteArt.frameWidth("party_chair"), ch = SpriteArt.frameHeight("party_chair");
		for (frame in 0...5) {
			var stood = extent(stand, frame, 0, w, h);
			for (row in 0...SpriteArt.animationRows("legionnaire")) {
				var pose = extent(stand, frame, row, w, h), step = extent(walk, frame, row, w, h);
				if (pose.below != stood.below || step.below != stood.below) throw 'The legionnaire leaves the floor in frame $frame row $row';
				if (step.head != stood.head) throw 'The legionnaire changes head while walking in frame $frame row $row';
				if (Math.abs(pose.tall - stood.tall) > 2 || Math.abs(step.tall - stood.tall) > 3) throw 'The legionnaire changes height in frame $frame row $row: ${stood.tall}, ${pose.tall}, ${step.tall}';
				// Legs and boots: the lowest 45 of 128 rows.
				for (y in h - 45...h) for (x in 0...w)
					if (stand.get(frame * w + x, row * h + y) != stand.get(frame * w + x, y)) throw 'The legionnaire\'s legs move in frame $frame row $row';
				var kept = 0, all = 0;
				for (y in 0...ch) for (x in 0...cw) {
					var i = chair.get(frame * cw + x, y);
					if (i == 0) continue;
					all++;
					if (seated.get(frame * sw + ((sw - cw) >> 1) + x, row * sh + sh - ch + y) == i) kept++;
				}
				// He hides some of it from the front and the side; from behind, all of it shows.
				if (kept < all * (frame < 3 ? .12 : 1)) throw 'The legionnaire\'s chair changes in frame $frame row $row ($kept of $all)';
			}
		}
	}

	/** A figure's height, the empty rows under it, and its head (the pixels of its top 15 rows, from the leftmost one on). **/
	static function extent(sheet:render.IndexCanvas, frame:Int, row:Int, w:Int, h:Int):{tall:Int, below:Int, head:String} {
		var top = -1, bottom = 0, left = w;
		for (y in 0...h) for (x in 0...w) if (sheet.get(frame * w + x, row * h + y) != 0) {
			if (top < 0) top = y;
			bottom = y;
			if (y < top + 15 && x < left) left = x;
		}
		var head = [for (y in top...top + 15) for (x in left...left + 24) x < w ? sheet.get(frame * w + x, row * h + y) : 0];
		return {tall: bottom - top + 1, below: h - 1 - bottom, head: head.join(" ")};
	}

	/** How often colors move to another ramp from one shade level to the next, leaving out the near-black ones. **/
	static function hueChanges(palette:Palette, lut:hxd.Pixels):Int {
		var ramps = new Map<Int, Int>(), changes = 0;
		for (i => c in palette.colors) if (!ramps.exists(c)) ramps.set(c, Palette.rampOf(i));
		for (i in 0...Palette.SIZE) for (shade in 1...22)
			if (ramps.get(lut.getPixel(i, shade) & 0xFFFFFF) != ramps.get(lut.getPixel(i, shade - 1) & 0xFFFFFF)) changes++;
		return changes;
	}

	/** A built-in map as the game loads it (res/maps): its people, its pictures and its tables. **/
	/** Taking the glass out of the picture of a window touches nothing else in it, and all of it is where the wall is open behind (`HouseWindows.opening`). **/
	static function checkClearGlass(palette:Palette):Void {
		var size = hxd.Res.load(art.DecalArt.path("window")).toImage().getSize(), w = size.width, h = size.height, cut = 0;
		var picture = art.FoyerArt.surface(art.DecalArt.path("window"), palette, w, h, 0, 1, true), clear = @:privateAccess art.DecalArt.clearGlass(picture);
		for (y in 0...h) for (x in 0...w) if (clear.get(x, y) != picture.get(x, y)) {
			var ramp = Palette.rampOf(picture.get(x, y));
			if (clear.get(x, y) != 0 || ramp != Palette.NAVY && ramp != Palette.NIGHT) throw 'The curtained window changed at $x, $y';
			var across = Math.abs((x + .5) / w - .5), up = 1 - (y + .5) / h;
			if (across > .44 || up < .03 || up > .95) throw 'Clear glass in front of the wall at $x, $y';
			cut++;
		}
		if (cut < w * h * .35 || cut > w * h * .55) throw 'The curtained window has $cut clear pixels of ${w * h}';
	}

	static function checkMap(name:String):Void {
		var level = new world.Level(core.MapSource.builtIn(name));
		if (name == "manor") {
			var next = core.MapSource.builtIn(name);
			var changed = false;
			for (i => g in level.data.guests) if (g.art != next.guests[i].art) {
				if (g.randomGuest != true) throw 'Fixed character changed: ${g.name}';
				changed = true;
			}
			if (!changed) throw "Two manor loads produced the same cast";
		}
		var map = level.map;
		for (spawn in level.data.guests) {
			if (!SpriteArt.known(spawn.art)) throw 'Missing art for ${spawn.name} in $name';
			if (spawn.stops != null) {
				var trouble = world.GuestRounds.problem(map, spawn);
				if (trouble != null) throw trouble.text;
				if (SpriteArt.ensemble(spawn.art)) {
					var route = new world.GuestRounds(spawn, SpriteArt.stride(spawn.art), SpriteArt.WALK_STEPS);
					var seated = [], steps = new Map<Int, Bool>();
					for (_ in 0...900) {
						route.update(.05, route.x, route.y + 2);
						var id = SpriteArt.sheetFor(spawn.art, route.pose);
						if (!SpriteArt.known(id) || route.row >= SpriteArt.animationRows(id)) throw 'Invalid pose: $id row ${route.row}';
						if (route.pose == Walking) steps.set(route.row, true);
						if (route.pose == Seated && seated[seated.length - 1] != route.row) seated.push(route.row);
						if (route.pose == Walking && seated.length > 0) break;
					}
					if (Lambda.count(steps) != 8 || seated.join(",") != "2,3,0,1,0,3,2") throw 'Incomplete walk or sit for ${spawn.name}: $seated';
				}
			}
			if (spawn.walkTo == null) continue;
			var walk = new world.GuestWalkPath(spawn.x, spawn.y, spawn.walkTo.x, spawn.walkTo.y, SpriteArt.stride(spawn.art)), feet = spawn.z == null ? 0. : spawn.z;
			var phases = new Map<Int, Bool>();
			var out = Math.atan2(spawn.walkTo.y - spawn.y, spawn.walkTo.x - spawn.x), turned = false, ticks = 0;
			while (!turned && ticks++ < 900) {
				walk.update(0.1, map);
				if (map.blocked(walk.x, walk.y, 0.25, feet)) throw '${spawn.name} entered a wall or table in $name';
				if (walk.y < Math.min(spawn.y, spawn.walkTo.y) - .001 || walk.y > Math.max(spawn.y, spawn.walkTo.y) + .001) throw '${spawn.name} left the route';
				phases.set(walk.phase, true);
				if (Math.cos(walk.facing - out) < 0) turned = true;
			}
			if (!turned || [for (_ in phases.keys()) 1].length != SpriteArt.WALK_STEPS) throw '${spawn.name} did not turn and animate';
		}
		if (level.data.guests[0].art != "hooded_keeper") throw "Front desk must use the hooded keeper";
		var start=level.data.start;
		if(map.blocked(start.x,start.y,.25) || !level.atDesk(start.x,start.y,level.startYaw)) throw "Invalid foyer spawn";
		if (level.data.decals != null) for (d in level.data.decals)
			if (!hxd.Res.loader.exists(art.DecalArt.path(d.art))) throw 'Missing picture ${d.art}';
		for (s in world.GameTables.ALL) for (file in world.GameTables.pictures(s)) if (!hxd.Res.loader.exists(file)) throw 'Missing table picture $file';
	}

	/** Every colorway must be selectable and show distinct faces, folds and gestures. */
	static function checkMasquerade(palette:Palette):Void {
		var guests = world.Masquerade.GUESTS;
		var masks = world.Masquerade.MASKS.length;
		var atlas = art.FoyerArt.source("sprites/masquerade_heads.png");
		if (atlas.width != 5 * 96 || atlas.height != masks * 96) throw "Mask roster and atlas disagree";
		var men = world.Masquerade.GENTS;
		var tuxedos = art.FoyerArt.source("sprites/tuxedo_heads.png");
		if (tuxedos.width != 5 * 96 || tuxedos.height != men.length * 96) throw "Tuxedo roster and atlas disagree";
		if (masks < 27 || men.length < 27 || world.Masquerade.COLORS.length != 7 || guests.length != masks * 7 + men.length)
			throw "Expected the seven dress colors and all tuxedos";
		for (guest in men) if (SpriteArt.stride(guest + "_walk") != SpriteArt.stride("male_guest_walk")) throw 'Bad stride for $guest';
		var staff = art.FoyerArt.source("sprites/staff_heads.png");
		if (world.Staff.ALL.length != 16 || staff.width != 480 || staff.height != 96 * world.Staff.ALL.length)
			throw "Staff roster and atlas disagree";
		guests = guests.concat(world.Staff.ALL);
		for (scale in 1...3) for (suffix in world.Masquerade.POSES) {
			var seen = new Map<Int, Bool>();
			for (guest in guests) {
				var id = guest + suffix;
				if (!SpriteArt.known(id) || world.MapData.ARTS.indexOf(id) < 0 || world.MapData.ROUNDS.indexOf(guest) < 0)
					throw 'Missing guest: $id';
				var sheet = SpriteArt.sheet(id, palette, scale);
				var w = SpriteArt.frameWidth(id) * scale, h = SpriteArt.frameHeight(id) * scale;
				var rows = suffix == "_walk" ? 8 : suffix == "_seated" ? 4 : 1;
				if (sheet.width != w * 5 || sheet.height != h * rows) throw 'Bad dimensions: $id';
				for (v in 0...5) for (r in 0...rows) {
					var opaque = 0, changed = 0, hash = 0;
					for (y in 0...h) for (x in 0...w) {
						var i = sheet.get(v*w+x, r*h+y);
						if (i == 0) continue;
						if (x == 0 || x == w-1 || y == 0 || y == h-1) throw 'Clipped: $id $v $r at scale $scale';
						opaque++;
						if (r > 0 && i != sheet.get(v*w+x, (r-1)*h+y)) changed++;
						if (v == 0 && r == 0) hash = (hash << 5) - hash + i;
					}
					if (opaque < 500 || (r > 0 && changed < 20)) throw 'Empty or repeated: $id $v $r';
					if (v == 0 && r == 0) {
						if (seen.exists(hash)) throw 'Duplicate guest: $id';
						seen.set(hash, true);
					}
				}
			}
		}
	}
}
