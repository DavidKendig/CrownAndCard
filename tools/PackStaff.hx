// SPDX-License-Identifier: AGPL-3.0-or-later
import art.StaffPoses;
import render.IndexCanvas;

/** Pack the painted staff layers at twice game resolution.
	haxe -cp src -cp tools -lib heaps -main PackStaff -js bin/staff.js
	node bin/staff.js
**/
class PackStaff {
	static function main() {
		var heads = new IndexCanvas(480, world.Staff.ALL.length * 96);
		var heights = [68,66,66,68,64,68,65,67,75,66,68,70,69,66,74,66];
		var cuts = [[0,276,556,832,1122], [0,277,565,836,1122],
			[0,277,554,834,1122], [0,277,549,843,1122]];
		for (sex => name in ["male","female"]) {
			for (sheet in 0...2) {
				var px = PackMasquerade.source(name + sheet, "staff");
				for (row in 0...4) for (v in 0...5) {
					var i = sex*8 + sheet*4 + row;
					PackMasquerade.packHead(heads, px, cuts[sex*2+sheet], row, heights[i], i, v);
				}
			}
			pack(name, false);
			pack(name, true);
		}
		PackMasquerade.save("staff_heads", heads);
		js.Syntax.code("process.exit(0)");
	}

	static function pack(name:String, seated:Bool) {
		var male = name == "male";
		var px = PackMasquerade.source(name + (seated ? "-sit" : "-walk"), "staff");
		var lines = seated ? [0,381,706,1058,1402] : male ? [0,280,547,821,1091,1356,1620,1861,2048]
			: [0,257,512,768,1024,1278,1534,1790,2048];
		var columns = seated ? [0,227,443,671,898,1122] : [0,154,310,474,622,768];
		// Collar positions on the forward-leaning and seated paintings.
		var necks = male ? [[121,361,586,807,1012],[124,371,585,809,1002],[119,337,541,763,1008],[121,340,541,763,1007]]
			: [[122,351,586,807,1016],[122,361,586,806,1013],[120,337,538,757,1007],[122,335,538,757,1007]];
		var collars = male ? [70,450,778,1128] : [83,460,782,1130];
		var fw = seated ? 336 : 144, fh = seated ? 448 : 240, rows = lines.length-1;
		var out = new IndexCanvas(5*fw, rows*fh);
		for (row in 0...rows) for (v in 0...5) {
			// Mirrored views lead with the opposite foot (render.BuildSprite).
			var flip = v > 0 && v < 4;
			var r = seated ? [2,3,0,1][row] : flip ? (row+4)%8 : row;
			var b = PackMasquerade.cell(px, v, r, lines, columns);
			var collar = seated ? collars[r] : 0;
			var cx = seated ? necks[r][v] : 0;
			if (!seated) {
				// Anchor the step at the collar so swinging arms and feet don't shift the torso.
				var narrowest = b.w;
				for (y in b.y+Math.round(b.h*.127)...b.y+Math.round(b.h*.202)) {
					var left = b.x+b.w, right = b.x;
					for (x in b.x...b.x+b.w) if (px.getPixel(x,y) >>> 24 >= 128) {
						if (x < left) left = x;
						right = x;
					}
					if (right > left && right-left < narrowest) {
						narrowest = right-left;
						cx = Math.round((left+right)/2);
						collar = y;
					}
				}
				if (collar == 0) throw 'No collar at $name $row $v';
				if (male && r == 7 && (v == 1 || v == 2)) cx -= 3;
			}
			var top = StaffPoses.neckY(seated,row), h = fh-2-top;
			var factor = h/(b.y+b.h-collar);
			// The last two steps of the tailcoat sheet are vertically compressed.
			var stretch = !seated && male && r >= 6 ? (r == 7 ? .76 : .94) : 1.;
			var w = Math.round(b.w*factor*stretch);
			var neck = StaffPoses.neckX(seated,row,v);
			var dx = neck - Math.round((flip ? b.x+b.w-cx : cx-b.x)*factor*stretch);
			if (dx < 2 || dx+w > fw-2) throw 'Out of bounds: $name $seated $row $v $dx $w';
			for (y in 0...h) for (x in 0...w) {
				var sx = b.x+Std.int(((flip ? w-1-x : x)+.5)*b.w/w), sy = collar+Std.int((y+.5)/factor);
				// Trim the painted jaw along the lapel, preserving the far shoulder.
				var c = px.getPixel(sx,sy);
				if (seated && flip && sx > cx+10 && sy < collar+(r == 1 && v == 2 ? 25 : 18)
					&& (v != 1 || ((c >> 16) & 255) > (c & 255))) continue;
				if (!seated && male && (v == 1 || v == 2) && sx > cx+8 && sy < collar+(r == 7 ? 7 : 3)) continue;
				if (c >>> 24 >= 128) out.set(v*fw+dx+x, row*fh+top+y, PackMasquerade.palette.nearestRgb(c));
			}
		}
		PackMasquerade.save(name + (seated ? "_staff_seated" : "_staff_walk"), out);
	}
}
