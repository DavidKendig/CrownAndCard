// SPDX-License-Identifier: AGPL-3.0-or-later
package art;

import render.IndexCanvas;
import render.Palette;
import world.Masquerade;

/** One set of poses carries the masked guests. Color the silk, trim and skin
	before adding the painted heads and the chair so those keep their colors. */
class MasqueradeArt {
	static final RAMPS = [Palette.RED, Palette.FLAME, Palette.GOLD, Palette.FELT, Palette.NIGHT, Palette.NAVY, Palette.PURPLE];
	static final LIFT = [3, 2, 5, 3, 7, 2, 4];
	static final bases = new Map<String, IndexCanvas>();
	static var heads:IndexCanvas;

	static function body(palette:Palette, scale:Int, pose:String):IndexCanvas {
		var key = pose + scale;
		if (!bases.exists(key)) {
			var base = pose == "seat" ? FoyerArt.surface("sprites/masquerade_seated.png", palette,
				5 * SpriteArt.LEGION_SEAT_W * scale, 4 * SpriteArt.LEGION_SEAT_H * scale, 0, 1, true)
				: SpriteArt.characterSheet(pose, palette, scale);
			bases.set(key, base);
		}
		return bases.get(key);
	}

	public static function build(id:String, palette:Palette, scale:Int):IndexCanvas {
		var parts = id.split("_"), mask = Masquerade.MASKS.indexOf(parts[1]), color = Masquerade.COLORS.indexOf(parts[2]);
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
			case "sunray": 2;
			case "peacock", "lotus", "midnight", "marigold": 1;
			default: ochreShade;
		};
		var seated = parts[3] == "seated", walking = parts[3] == "walk";
		var w = SpriteArt.frameWidth(id) * scale, h = SpriteArt.frameHeight(id) * scale, rows = SpriteArt.animationRows(id);
		var out = new IndexCanvas(w * 5, h * rows);
		if (heads == null) heads = FoyerArt.finished("sprites/masquerade_heads.png", palette, true);
		var base = body(palette, scale, seated ? "seat" : walking ? "female_guest_walk" : "female_guest");
		var chair = seated ? body(palette, scale, "party_chair") : null;
		var bw = Std.int(base.width / 5), bh = Std.int(base.height / rows);
		var size = (seated ? 48 : 24) * scale;
		for (r in 0...rows) for (v in 0...5) {
			// The original still and walk are already facing game-left.
			var mirror = v > 0 && v < 4;
			var dx = v * w, dy = r * h, top = bh;
			for (y in 0...bh) for (x in 0...bw) {
				var i = base.get(v * bw + (seated && mirror ? bw-1-x : x), r * bh + y);
				if (i == 0) continue;
				if (y < top) top = y;
				if (Palette.rampOf(i) == Palette.TEAL) {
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
			// motion and the forward lean as the guest lowers herself.
			var cut = dy + h-bh + top + (seated ? [32,32,37,35][r] : 15) * scale;
			var sum = 0., n = 0;
			for (x in dx...dx+w) if (out.get(x, cut) != 0) { sum += x + .5; n++; }
			if (n == 0) throw 'Missing neck in $id, view $v, row $r';
			// The near-seated pose leans over one shoulder. Center on the
			// neck instead of the combined outline of the shoulder and chin.
			var lean = seated && r == 3;
			var left = Math.round(sum / n) - (size >> 1) + (lean ? [1,-5,-7,-3,0][v] * scale : 0);
			out.fillRect(dx, dy, w, cut-dy, 0);
			for (y in 0...size) for (x in 0...size) {
				var sx = Std.int(((mirror ? size-1-x : x)+.5)*96/size);
				var i = heads.get(v*96+sx, mask*96+Std.int((y+.5)*96/size));
				if (i != 0) out.set(left+x, cut+(lean ? 3 : 1)*scale-size+y, i);
			}
			if (seated) {
				var cw = 96*scale, cx = dx+((w-cw) >> 1), cy = dy+h-chair.height;
				for (y in 0...chair.height) for (x in 0...cw) {
					var i = chair.get(v*cw+x,y);
					if (i != 0 && (v >= 3 || out.get(cx+x,cy+y) == 0)) out.set(cx+x,cy+y,i);
				}
			}
		}
		return out;
	}
}
