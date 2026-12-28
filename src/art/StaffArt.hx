// SPDX-License-Identifier: AGPL-3.0-or-later
package art;

import render.IndexCanvas;
import render.Palette;
import world.Staff;

/** Keep the house uniforms and their gestures consistent across the staff. */
class StaffArt {
	static var heads:IndexCanvas;
	static final SHADES = [0,1,5,2,0,3,5,0];

	public static function build(id:String, palette:Palette, scale:Int):IndexCanvas {
		if (heads == null) heads = FoyerArt.finished("sprites/staff_heads.png", palette, true);
		var key = id.split("_")[1], index = Staff.ALL.indexOf("staff_" + key);
		var woman = index >= Staff.MEN.length;
		var seated = StringTools.endsWith(id, "_seated"), walking = SpriteArt.walks(id);
		var pose = (woman ? "female_staff" : "male_staff") + (seated ? "_seated" : walking ? "_walk" : "");
		var base = MasqueradeArt.body(palette, scale, pose);
		var chair = seated ? MasqueradeArt.body(palette, scale, "party_chair") : null;
		var w = SpriteArt.frameWidth(id)*scale, h = SpriteArt.frameHeight(id)*scale, rows = SpriteArt.animationRows(id);
		var bw = Std.int(base.width/5), bh = Std.int(base.height/rows);
		var out = new IndexCanvas(5*w, rows*h);
		var size = (seated ? 48 : 24)*scale;
		for (r in 0...rows) for (v in 0...5) {
			var dx = v*w, dy = r*h;
			var cx = Math.round(StaffPoses.neckX(seated,r,v)*scale/2);
			var cut = Math.round(StaffPoses.neckY(seated,r)*scale/2);
			// The original standing uniforms have their own painted heads.
			if (!walking && !seated) {
				var top = 0;
				while (top < bh && center(base, v*bw, bw, top) < 0) top++;
				cx = ((w-bw) >> 1) + center(base, v*bw, bw, top+12*scale);
				cut = h-bh+top+(woman ? 17 : 15)*scale;
			}
			for (y in cut...h) for (x in 0...bw) {
				var i = base.get(v*bw+x,r*bh+y+bh-h);
				if (i == 0) continue;
				// Match the ankles below the skirt. Leave gold trim and gloves alone.
				if (woman && y > h*.83 && (Palette.rampOf(i) == Palette.SKIN || Palette.rampOf(i) == Palette.WOOD)) {
					var shade = SHADES[index-Staff.MEN.length];
					if (shade > 0) i = Palette.index(Palette.WOOD, Std.int(Math.max(0,Palette.stepOf(i)-shade)));
				}
				out.set(dx+((w-bw) >> 1)+x,dy+y,i);
			}
			MasqueradeArt.addHead(out,heads,index,v,dx+cx-(size >> 1),dy+cut+(seated ? 4 : 2)*scale-size,size);
			if (seated) MasqueradeArt.addChair(out,chair,v,dx+(w >> 1),dy+h);
		}
		return out;
	}

	static function center(base:IndexCanvas, start:Int, width:Int, y:Int):Int {
		var sum = 0., n = 0;
		for (x in 0...width) if (base.get(start+x,y) != 0) {sum += x+.5; n++;}
		return n == 0 ? -1 : Math.round(sum/n);
	}
}
