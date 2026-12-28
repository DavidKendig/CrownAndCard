// SPDX-License-Identifier: AGPL-3.0-or-later
package art;

import render.IndexCanvas;
import render.Palette;
import world.Masquerade;

/** Dress and tuxedo guests share poses within each costume. Apply outfit
	colors before adding the painted heads and chairs. */
class MasqueradeArt {
	static final RAMPS = [Palette.RED, Palette.FLAME, Palette.GOLD, Palette.FELT, Palette.NIGHT, Palette.NAVY, Palette.PURPLE];
	static final LIFT = [3, 2, 5, 3, 7, 2, 4];
	static final bases = new Map<String, IndexCanvas>();
	static var heads:IndexCanvas;
	static var tuxedoHeads:IndexCanvas;

	// The waistcoat shares warm highlights with the hands. Restrict the tint
	// to the cuffs and exposed skin, in unscaled frame coordinates.
	static function tuxedoSkin(x:Int, y:Int, view:Int, row:Int, seated:Bool):Bool {
		if (!seated) {
			if (y < 24 || y >= 57) return true;
			return y >= 51 && (view >= 2 || (view == 0 ? x < 29 || x >= 43 : x < 26 || x >= 40));
		}
		if (row == 1 && y >= 88 && y < 110) {
			// The raised hand crosses the shirt on its way to the bow tie.
			return switch view {
				case 0: x >= 68 && x < 86;
				case 1: x >= 72 && x < 90;
				case 2: x >= 47 && x < 68;
				default: true;
			};
		}
		if (row >= 2) return y < 70 || y >= 126;
		return y < 91 || y >= 141 && (view > 1 || (view == 0 ? x < 73 || x >= 95 : x < 56 || x >= 73));
	}

	@:allow(art.StaffArt)
	static function body(palette:Palette, scale:Int, pose:String):IndexCanvas {
		var key = pose + scale;
		if (!bases.exists(key)) {
			var base = StringTools.endsWith(pose, "_seated") ? FoyerArt.surface('sprites/$pose.png', palette,
				5 * SpriteArt.LEGION_SEAT_W * scale, 4 * SpriteArt.LEGION_SEAT_H * scale, 0, 1, true)
				: StringTools.endsWith(pose, "_staff_walk") ? FoyerArt.surface('sprites/$pose.png', palette,
					5 * SpriteArt.WALK_W * scale, SpriteArt.WALK_STEPS * SpriteArt.WALK_H * scale, 0, 1, true)
				: SpriteArt.characterSheet(pose, palette, scale);
			bases.set(key, base);
		}
		return bases.get(key);
	}

	public static function build(id:String, palette:Palette, scale:Int):IndexCanvas {
		var parts = id.split("_"), tuxedo = Masquerade.tuxedo(id);
		var mask = (tuxedo ? Masquerade.TUXEDOS : Masquerade.MASKS).indexOf(parts[1]);
		var color = tuxedo ? -1 : Masquerade.COLORS.indexOf(parts[2]);
		var silver = switch parts[1] {
			case "crane", "midnight", "seashell", "lightning", "kingfisher": true;
			default: false;
		};
		// The source uses both the skin ramp and warm ochres for arms and necks.
		var ochreShade = switch parts[1] {
			case "amber": 6;
			case "laurel": 5;
			case "kingfisher", "flame": 4;
			case "seashell": 3;
			case "dragonfly": 2;
			case "orchid", "lightning": 1;
			default: 0;
		};
		var skinShade = switch parts[1] {
			case "raven": 5;
			case "solar", "bolt": 4;
			case "emerald": 3;
			case "sunray": 2;
			case "peacock", "lotus", "midnight", "marigold": 1;
			default: ochreShade;
		};
		var seated = StringTools.endsWith(id, "_seated"), walking = SpriteArt.walks(id);
		var w = SpriteArt.frameWidth(id) * scale, h = SpriteArt.frameHeight(id) * scale, rows = SpriteArt.animationRows(id);
		var out = new IndexCanvas(w * 5, h * rows);
		if (tuxedo && tuxedoHeads == null) tuxedoHeads = FoyerArt.finished("sprites/tuxedo_heads.png", palette, true);
		if (!tuxedo && heads == null) heads = FoyerArt.finished("sprites/masquerade_heads.png", palette, true);
		var atlas = tuxedo ? tuxedoHeads : heads;
		var pose = tuxedo ? (seated ? "tuxedo_seated" : walking ? "male_guest_walk" : "masked_guest")
			: (seated ? "masquerade_seated" : walking ? "female_guest_walk" : "female_guest");
		var base = body(palette, scale, pose);
		var chair = seated ? body(palette, scale, "party_chair") : null;
		var bw = Std.int(base.width / 5), bh = Std.int(base.height / rows);
		var size = (seated ? 48 : 24) * scale;
		var neck = tuxedo ? [27,27,28,26] : [32,32,37,35];
		for (r in 0...rows) for (v in 0...5) {
			// The original still and walk are already facing game-left.
			var mirror = v > 0 && v < 4;
			var dx = v * w, dy = r * h, top = bh;
			for (y in 0...bh) for (x in 0...bw) {
				var i = base.get(v * bw + (seated && mirror ? bw-1-x : x), r * bh + y);
				if (i == 0) continue;
				if (y < top) top = y;
				if (tuxedo) {
					// Turn the old guest's navy tailcoat into charcoal, preserving satin highlights.
					var ramp = Palette.rampOf(i);
					if (ramp == Palette.NAVY || ramp == Palette.NIGHT) {
						var s = Palette.stepOf(i);
						i = s <= 2 ? Palette.index(Palette.NIGHT, 0) : Palette.index(Palette.STONE, 1 + ((s - 3) >> 1));
					} else if (skinShade > 0 && (ramp == Palette.SKIN || ramp == Palette.WOOD)
						&& tuxedoSkin(Std.int((x + ((w-bw) >> 1)) / scale), Std.int((y+h-bh) / scale), v, r, seated)) {
						// The hands and neck use both warm ramps in the tuxedo paintings.
						i = Palette.index(Palette.WOOD, Std.int(Math.max(0, Palette.stepOf(i) - skinShade)));
					}
				} else if (Palette.rampOf(i) == Palette.TEAL) {
					var s = Palette.stepOf(i);
					var step = s + Math.round(LIFT[color] * Math.min(1, s / 3));
					i = Palette.index(RAMPS[color], Std.int(Math.min(15, step)));
				} else if (silver && Palette.rampOf(i) == Palette.GOLD) {
					i = Palette.index(Palette.STONE, Palette.stepOf(i));
				} else if (skinShade > 0 && Palette.rampOf(i) == Palette.SKIN) {
					i = Palette.index(Palette.SKIN, Std.int(Math.max(0, Palette.stepOf(i) - skinShade)));
				} else if (ochreShade > 0 && Palette.rampOf(i) == Palette.WOOD && (y < bh * .65 || y > bh * .9)) {
					i = Palette.index(Palette.WOOD, Std.int(Math.max(0, Palette.stepOf(i) - ochreShade)));
				}
				out.set(dx + ((w-bw) >> 1) + x, dy + h-bh + y, i);
			}
			// Locate each pose's neck, so the face follows the walk's vertical
			// motion and the forward lean as the guest sits down.
			var cut = dy + h-bh + top + (seated ? neck[r] : 15) * scale;
			var sample = tuxedo && seated ? cut - 6*scale : cut;
			var sum = 0., n = 0;
			for (x in dx...dx+w) if (out.get(x, sample) != 0) { sum += x + .5; n++; }
			if (n == 0) throw 'Missing neck in $id, view $v, row $r';
			// The near-seated pose leans over one shoulder. Center on the
			// neck instead of the combined outline of the shoulder and chin.
			var lean = seated && r == 3 && !tuxedo;
			var shift = lean ? [1,-5,-7,-3,0][v] : 0;
			if (tuxedo && seated) shift = [0,1,3,2,0][v];
			var left = Math.round(sum / n) - (size >> 1) + shift * scale;
			out.fillRect(dx, dy, w, cut-dy, 0);
			var overlap = tuxedo && seated ? [5,5,9,11][r] : lean ? 3 : 1;
			addHead(out, atlas, mask, v, left, cut+overlap*scale-size, size);
			if (seated) addChair(out, chair, v, dx+(w >> 1), dy+h);
		}
		return out;
	}

	@:allow(art.StaffArt)
	static function addHead(out:IndexCanvas, atlas:IndexCanvas, mask:Int, v:Int, left:Int, top:Int, size:Int) {
		var mirror = v > 0 && v < 4;
		for (y in 0...size) for (x in 0...size) {
			var sx = Std.int(((mirror ? size-1-x : x)+.5)*96/size);
			var i = atlas.get(v*96+sx, mask*96+Std.int((y+.5)*96/size));
			if (i != 0) out.set(left+x, top+y, i);
		}
	}

	@:allow(art.StaffArt)
	static function addChair(out:IndexCanvas, chair:IndexCanvas, v:Int, center:Int, bottom:Int) {
		var cw = Std.int(chair.width/5), cx = center-(cw >> 1), cy = bottom-chair.height;
		for (y in 0...chair.height) for (x in 0...cw) {
			var i = chair.get(v*cw+x,y);
			if (i != 0 && (v >= 3 || out.get(cx+x,cy+y) == 0)) out.set(cx+x,cy+y,i);
		}
	}
}
