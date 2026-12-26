// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

/** The turned pieces of the garden chess set, marble against mahogany. **/
class GardenChessArt {
	/** A piece's turned outline as (radius, height) from its foot up. **/
	static function profile(piece:String):Array<{r:Float, z:Float}> {
		var h = GardenChess.height(piece), base = [{r: .2, z: 0.}, {r: .2, z: .05}, {r: .15, z: .1}, {r: .16, z: .13}];
		var head = switch piece {
			case "p": [{r: .07, z: h * .6}, {r: .11, z: h * .65}, {r: .06, z: h * .68}, {r: .105, z: h * .84}, {r: .06, z: h * .97}, {r: 0, z: h}];
			case "r": [{r: .1, z: h * .7}, {r: .14, z: h * .76}, {r: .14, z: h}, {r: .09, z: h}, {r: .09, z: h - .06}, {r: 0, z: h - .06}];
			case "n": [{r: .09, z: h * .4}, {r: .13, z: h * .46}, {r: .07, z: h * .5}, {r: .06, z: h * .55}];
			case "b": [{r: .065, z: h * .62}, {r: .12, z: h * .66}, {r: .06, z: h * .69}, {r: .1, z: h * .8}, {r: .05, z: h * .93}, {r: .03, z: h * .97}, {r: 0, z: h}];
			case "q": [{r: .07, z: h * .64}, {r: .13, z: h * .69}, {r: .07, z: h * .72}, {r: .14, z: h * .92}, {r: .08, z: h * .93}, {r: .04, z: h}, {r: 0, z: h}];
			default: [{r: .075, z: h * .64}, {r: .135, z: h * .68}, {r: .075, z: h * .71}, {r: .13, z: h * .86}, {r: .07, z: h * .89}, {r: 0, z: h * .9}];
		}
		return base.concat(head);
	}

	/** `base` is the height of the floor it stands on. **/
	public static function build(mesh:WorldMesh, ax:Float, ay:Float, shade:Float, base = 0.):Void {
		for (m in GardenChess.PIECES) {
			var p = GardenChess.place(m, ax, ay), tex = m.white ? "creamStone" : "banisterWood", s = m.white ? shade - 1 : shade + 1, h = GardenChess.height(m.piece);
			mesh.get(tex).lathe(p.x, p.y, [for (q in profile(m.piece)) {r: q.r, z: base + q.z + .02}], 10, s, mesh.span(tex)[0], mesh.span(tex)[1]);
			if (m.piece == "n") {
				// A blocky horse's head looking up the board.
				var d = m.white ? 1 : -1;
				inline function part(y0:Float, y1:Float, z0:Float, z1:Float, half:Float)
					mesh.box(tex, tex, p.x - half, p.y + Math.min(y0 * d, y1 * d), base + z0, p.x + half, p.y + Math.max(y0 * d, y1 * d), base + z1, s);
				part(-.1, .05, h * .52, h * .96, .055);
				part(.0, .17, h * .72, h * .9, .05);
				part(-.08, -.03, h * .94, h * 1.02, .045);
			}
			if (m.piece == "k") {
				mesh.box(tex, tex, p.x - .018, p.y - .018, base + h * .9, p.x + .018, p.y + .018, base + h + .02, s);
				mesh.box(tex, tex, p.x - .05, p.y - .018, base + h * .94, p.x + .05, p.y + .018, base + h * .98, s);
			}
		}
	}
}
