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
		if (!aimed(0, wide, middle + 2) || aimed(0, wide, middle - 8)) throw 'The sights of the $name miss the crosshair';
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
				if (!StringTools.startsWith(name, "female_guest") && !StringTools.startsWith(name, "security_") && !StringTools.startsWith(name, "legionnaire") && name != "party_chair" && navy < 100) throw 'Blue outfit lost in $name frame $frame';
				if (row > 0 && changed < (StringTools.startsWith(name, "legionnaire") ? 20 : 50)) throw 'Repeated animation in $name frame $frame row $row';
			}
		}
		// Walkers are as tall as the same guest standing, at every step, stand on the same line and have the same head.
		for (pair in [["male_guest_walk", "masked_guest"], ["female_guest_walk", "female_guest"]]) {
			var walk = SpriteArt.characterSheet(pair[0], palette), still = SpriteArt.characterSheet(pair[1], palette);
			for (frame in 0...5) {
				var stood = extent(still, frame, 0, SpriteArt.GUEST_W, SpriteArt.GUEST_H);
				for (row in 0...SpriteArt.WALK_STEPS) {
					var step = extent(walk, frame, row, SpriteArt.WALK_W, SpriteArt.WALK_H);
					if (Math.abs(step.tall - stood.tall) > 2) throw '${pair[0]} is ${step.tall} tall, not ${stood.tall}, in frame $frame row $row';
					if (step.below != stood.below) throw '${pair[0]} leaves the floor in frame $frame row $row';
					if (step.head != stood.head) throw '${pair[0]} has another head in frame $frame row $row';
				}
			}
		}
		checkLegionnaire(palette);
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
		var hand = hxd.Res.load("sprites/player_hands.png").toImage().getPixels();
		if (hand.width != 223 || hand.height != 173) throw "Wrong player hand size";
		for (y in 2...11) if (hand.getPixel(41, y) >>> 24 != 0) throw "The glass in the player's hand isn't empty";
		for (weapon in world.Weapon.ALL) {
			// The rack leaves out a weapon that hasn't been drawn yet. A half-finished set still fails here.
			var started = weapon == world.Weapon.M16A4;
			for (end in ["", "_profile", "_reload", "_aim", "_flash"]) if (hxd.Res.loader.exists('sprites/${weapon.id}$end.png')) started = true;
			if (started) checkWeapon(weapon) else trace('No pictures of the ${weapon.name} yet');
		}
		var scope = hxd.Res.load("sprites/m16a4_scope.png").toImage().getPixels();
		if (scope.width != 432 || scope.height != 360 || scope.getPixel(216, 160) >>> 24 != 0 || scope.getPixel(216, 180) >>> 24 == 0)
			throw "The M16A4 scope needs a clear lens and centered reticle";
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
	static function checkMap(name:String):Void {
		var level = new world.Level(world.MapData.parse(hxd.Res.load('maps/$name.json').toText()));
		var map = level.map;
		for (spawn in level.data.guests) {
			if (!SpriteArt.known(spawn.art)) throw 'Missing art for ${spawn.name} in $name';
			if (spawn.stops != null) {
				var trouble = world.GuestRounds.problem(map, spawn);
				if (trouble != null) throw trouble.text;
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
		if (name != "manor-original") return;
		// Both side aisles must reach the original playable rooms without crossing ropes.
		for (x in [7.5,18.5]) {
			var p={x:start.x,y:start.y};
			p=map.slide(p.x,p.y,x-p.x,0,.25);
			p=map.slide(p.x,p.y,0,24-p.y,.25);
			if(Math.abs(p.x-x)>.01 || Math.abs(p.y-24)>.01) throw "Foyer aisle is blocked";
		}
	}
}
