// SPDX-License-Identifier: AGPL-3.0-or-later
package art;

import render.IndexCanvas;
import render.Palette;
import world.Masquerade;
import world.Staff;

/** PNG source art imported onto the game's 64 texels/m palette grid. */
class SpriteArt {
	public static inline var GUEST_W = 48;
	public static inline var GUEST_H = 112;

	/** Walking figures are as tall as the standing ones, with room around them for a long step. **/
	public static inline var WALK_W = 72;

	public static inline var WALK_H = 120;
	public static inline var WALK_STEPS = 8;

	public static function guestSheet(palette:Palette):IndexCanvas {
		return characterSheet("masked_guest", palette);
	}

	public static final CHARACTERS = ["player", "masked_guest", "female_guest", "male_staff", "female_staff",
		"male_guest_seated", "female_guest_seated", "male_guest_walk", "female_guest_walk", "hooded_keeper",
		"security_black", "security_white", "party_chair", "legionnaire", "legionnaire_walk", "legionnaire_seated", "legionnaire_talk",
		"chef", "bartender", "salon-singer"];

	/** Marble copies of the cast, for pedestals: which character each was carved from. **/
	public static final STATUES = ["statue_lady" => "female_guest", "statue_gentleman" => "masked_guest", "statue_keeper" => "hooded_keeper"];

	/** Claude's frames (tools/build_claude.py) leave room for his kepi and a saluting arm. **/
	public static inline var LEGION_W = 80;

	public static inline var LEGION_H = 128;
	public static inline var LEGION_SEAT_W = 168;
	public static inline var LEGION_SEAT_H = 224;

	/** The sheet a guest on their rounds shows (world.MapData.ROUNDS). **/
	public static function sheetFor(art:String, pose:world.GuestRounds.Pose):String return switch pose {
		case Standing: art;
		case Walking: art + "_walk";
		case Seated: art + "_seated";
		case Talking: art + "_talk";
	}

	static inline function legion(name:String):Bool return StringTools.startsWith(name, "legionnaire");

	/** Whether a map guest's art is a sheet this can draw. **/
	public static function known(name:String):Bool return CHARACTERS.indexOf(name) >= 0 || STATUES.exists(name) || Masquerade.SHEETS.indexOf(name) >= 0 || Staff.SHEETS.indexOf(name) >= 0;

	/**
		`sheet` as a world texture, drawn finer when the render resolution calls
		for it (render.Resolution). `made` is the sheet, if it's there already.
	**/
	public static function texture(name:String, palette:Palette, ?made:IndexCanvas):h3d.mat.Texture {
		var w = frameWidth(name) * 5, h = frameHeight(name) * animationRows(name);
		return render.Resolution.texture(w, h, false, (pw, ph) -> (made != null && pw == w ? made : sheet(name, palette, Std.int(pw / w))).toIndexPixels(true));
	}

	/** A character's sheet, or its statue: the same figure by brightness alone, in ivory marble. **/
	public static function sheet(name:String, palette:Palette, scale:Int = 1):IndexCanvas {
		var model = STATUES.get(name);
		if (model == null) return characterSheet(name, palette, scale);
		var out = characterSheet(model, palette, scale);
		for (y in 0...out.height) for (x in 0...out.width) {
			var i = out.get(x, y);
			if (i == 0) continue;
			var c = palette.colors[i], light = (.3 * ((c >> 16) & 255) + .59 * ((c >> 8) & 255) + .11 * (c & 255)) / 255;
			out.set(x, y, Palette.index(Palette.IVORY, Std.int(Math.min(14, 5.5 + 10 * Math.sqrt(light)))));
		}
		return out;
	}

	public static inline function ensemble(name:String):Bool return Masquerade.matches(name) || Staff.matches(name);

	public static function frameWidth(name:String):Int {
		if (ensemble(name)) return StringTools.endsWith(name, "_seated") ? LEGION_SEAT_W : WALK_W;
		if (STATUES.exists(name)) return frameWidth(STATUES.get(name));
		if (name == "salon-singer") return 64;
		if (name == "party_chair") return 96;
		if (StringTools.startsWith(name, "security_")) return 64;
		if (name == "hooded_keeper") return 64;
		if (legion(name)) return StringTools.endsWith(name, "_seated") ? LEGION_SEAT_W : LEGION_W;
		return StringTools.endsWith(name, "_seated") ? 128 : walks(name) ? WALK_W : GUEST_W;
	}

	public static function frameHeight(name:String):Int {
		if (ensemble(name)) return StringTools.endsWith(name, "_seated") ? LEGION_SEAT_H : WALK_H;
		if (STATUES.exists(name)) return frameHeight(STATUES.get(name));
		if (name == "salon-singer") return 128;
		if (name == "chef") return 122;
		if (name == "party_chair") return 144;
		if (StringTools.startsWith(name, "security_")) return 128;
		if (name == "hooded_keeper") return 128;
		if (legion(name)) return StringTools.endsWith(name, "_seated") ? LEGION_SEAT_H : LEGION_H;
		return StringTools.endsWith(name, "_seated") ? 168 : walks(name) ? WALK_H : GUEST_H;
	}

	public static function density(name:String):Int {
		if (STATUES.exists(name)) return name == "statue_keeper" ? 64 : 54;
		if (name == "party_chair") return 128;
		return StringTools.endsWith(name, "_seated") ? 128 : 64;
	}

	public static function animationRows(name:String):Int {
		if (ensemble(name) && StringTools.endsWith(name, "_seated")) return 4;
		if (name == "legionnaire_talk") return 6;
		if (StringTools.startsWith(name, "security_")) return 2;
		return walks(name) || legion(name) ? WALK_STEPS : 1;
	}

	/** The rows a preview shows one after another, five and a half a second. **/
	public static function sequence(name:String):Array<Int> return switch name {
		case _ if (ensemble(name) && StringTools.endsWith(name, "_seated")): [2,3,0,0,0,0,0,1,1,1,1,1,0,0,0,0,3,2];
		case "legionnaire_talk": [0, 1, 2, 4, 2, 4, 3, 5, 3, 1, 0, 0];
		case "legionnaire": [0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 0, 0, 2, 3, 4, 4, 4, 5, 5, 4, 3, 2, 0, 0, 0, 1, 1, 1, 6, 6, 7, 7, 7, 6];
		case "legionnaire_seated": [2, 3, 0, 0, 0, 0, 1, 1, 1, 1, 0, 0, 4, 5, 5, 6, 6, 5, 6, 6, 4, 0, 0, 0, 7, 7, 7, 0, 0, 0, 3, 2];
		default: [for (i in 0...animationRows(name)) i];
	}

	/** Whether a sheet is a walk, with a row for each step. **/
	public static inline function walks(name:String):Bool return StringTools.endsWith(name, "_walk");

	/** Meters a walker covers in one round of its steps, left and right, so that a planted foot stays put. **/
	public static function stride(name:String):Float return name == "female_guest_walk" || StringTools.startsWith(name, "lady_") || StringTools.startsWith(name, "staff_f") ? 1.13 : 1.48;

	/** A character's sheet; `scale` imports it at a multiple of its frame size, for a finer render resolution. **/
	public static function characterSheet(name:String, palette:Palette, scale:Int = 1):IndexCanvas {
		if (Staff.SHEETS.indexOf(name) >= 0) return StaffArt.build(name, palette, scale);
		if (Masquerade.SHEETS.indexOf(name) >= 0) return MasqueradeArt.build(name, palette, scale);
		if (CHARACTERS.indexOf(name) < 0) throw 'Unknown character sheet: $name';
		// Walks and Claude come ready-made in the game's pixels (tools/build_walk.py, tools/build_claude.py).
		var sheet = walks(name) || legion(name) ? readyMade(name, palette, scale) : importSheet(FoyerArt.source('sprites/$name.png'), palette, 5,
			frameWidth(name) * scale, frameHeight(name) * scale, animationRows(name));
		// These sources' rear three-quarter is drawn from the opposite side.
		if (name == "salon-singer" || name == "female_guest" || name == "female_guest_seated" || name == "hooded_keeper" || name == "party_chair") {
			var original = sheet.copy(), w = frameWidth(name) * scale;
			for (y in 0...sheet.height) for (x in 0...w)
				sheet.set(3 * w + x, y, original.get(4 * w - 1 - x, y));
		}
		// These PNGs turn the ¾ and side views toward screen-right, but face
		// sprites expect screen-left (ProcArt, render.BuildSprite), so mirror
		// frames 1–3 in place. Otherwise a still guest seems to turn as you
		// walk around them, and walkers walk backwards. A mirrored walker leads
		// with the other foot, so those views run half a round ahead: then every
		// view shows the same foot forward (render.BuildSprite.strides).
		if (name != "hooded_keeper") {
			var original = sheet.copy(), w = frameWidth(name) * scale, ahead = walks(name) ? sheet.height >> 1 : 0;
			for (y in 0...sheet.height) for (f in 1...4) for (x in 0...w)
				sheet.set(f * w + x, y, original.get((f + 1) * w - 1 - x, (y + ahead) % sheet.height));
		}
		return sheet;
	}

	/** A sheet that needs no importing. The one for finer textures is a picture of its own, name_2x.png. **/
	static function readyMade(name:String, palette:Palette, scale:Int):IndexCanvas {
		// Keep the map's original art IDs while using the new pixel sheets.
		if (legion(name)) name = 'claude/$name';
		var finer = 'sprites/${name}_${scale}x.png';
		if (scale > 1 && hxd.Res.loader.exists(finer)) return FoyerArt.finished(finer, palette, true);
		return FoyerArt.finished('sprites/$name.png', palette, true).enlarged(scale);
	}

	/** The candle chandelier as a world texture. **/
	public static function chandelierTexture(palette:Palette):h3d.mat.Texture
		return render.Resolution.texture(96, 72, false, (pw, ph) -> chandelier(palette, Std.int(pw / 96)).toIndexPixels(true));

	public static function chandelier(palette:Palette, scale:Int = 1):IndexCanvas {
		return importSheet(hxd.Res.sprites.brass_chandelier.getPixels(), palette, 1, 96 * scale, 72 * scale);
	}

	/**
		Equal source cells, centered silhouettes, common scale and grounded feet.
		Nearest sampling and binary alpha avoid soft fringes in the shade LUT.
		The same importer accepts replacement PNGs without a separate asset tool.
	**/
	public static function importSheet(source:hxd.Pixels, palette:Palette, columns:Int, frameW:Int, frameH:Int, rows:Int = 1):IndexCanvas {
		if (columns < 1 || rows < 1 || frameW < 3 || frameH < 3 || source.width < columns || source.height < rows)
			throw "Invalid sprite sheet dimensions";
		var bounds = [];
		var scale = Math.POSITIVE_INFINITY;
		for (frame in 0...columns * rows) {
			// PNG generators may round canvas width; partition without losing pixels.
			var col = frame % columns, row = Std.int(frame / columns);
			var cellX = Std.int(col * source.width / columns);
			var cellW = Std.int((col + 1) * source.width / columns) - cellX;
			var cellY = Std.int(row * source.height / rows);
			var cellH = Std.int((row + 1) * source.height / rows) - cellY;
			var left = cellW, right = -1, top = cellH, bottom = -1;
			for (y in 0...cellH)
				for (x in 0...cellW)
					if ((source.getPixel(cellX + x, cellY + y) >>> 24) >= 128) {
						left = Std.int(Math.min(left, x));
						right = Std.int(Math.max(right, x));
						top = Std.int(Math.min(top, y));
						bottom = Std.int(Math.max(bottom, y));
					}
			if (right < left) throw 'Empty sprite frame $frame';
			var w = right - left + 1, h = bottom - top + 1;
			bounds.push({x: cellX + left, y: cellY + top, w: w, h: h});
			scale = Math.min(scale, Math.min((frameW - 2) / w, (frameH - 2) / h));
		}
		var out = new IndexCanvas(columns * frameW, rows * frameH);
		var colors = new Map<Int, Int>();
		for (frame in 0...columns * rows) {
			var b = bounds[frame];
			var w = Std.int(Math.max(1, Math.round(b.w * scale)));
			var h = Std.int(Math.max(1, Math.round(b.h * scale)));
			var dx = (frame % columns) * frameW + Std.int((frameW - w) / 2);
			var dy = Std.int(frame / columns) * frameH + frameH - 1 - h;
			for (y in 0...h)
				for (x in 0...w) {
					var c = source.getPixel(b.x + Std.int((x + 0.5) * b.w / w), b.y + Std.int((y + 0.5) * b.h / h));
					if ((c >>> 24) < 128) continue;
					var rgb = c & 0xFFFFFF;
					if (!colors.exists(rgb))
						colors.set(rgb, palette.nearest((c >> 16) & 255, (c >> 8) & 255, c & 255, 1));
					out.set(dx + x, dy + y, colors.get(rgb));
				}
		}
		return out;
	}
}
