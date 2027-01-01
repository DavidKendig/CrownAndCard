// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import world.Vehicles.PieceHow;
import world.Vehicles.Pieces;
import world.Vehicles.SheetMark;
import world.Vehicles.Spot;

/**
	The classic car in the drive (§4.1): a late-fifties American hardtop with tail fins, after Cadillac's Coupe de Ville of
	1959. Its length, width, height and wheelbase are the real one's; the rest is judged from photographs. It has no badges.

	Pure numbers, like world.Vehicles, which this is a part of.
**/
class Classic {
	public static inline var LENGTH = 5.715;
	public static inline var WIDTH = 2.037;
	public static inline var HEIGHT = 1.427;
	public static inline var WHEEL = .36;
	public static final AXLES = [1.93, -1.372];

	/** Half its width. **/
	static inline var HALF = WIDTH / 2;

	/** The body's underside, how far its sides draw in down to there, and how far down the skirts over the rear wheels hang. **/
	static inline var SILL = .24;

	static inline var LEAN = .05;
	static inline var SKIRT = .5;

	/** The air between the wheels and their arches. **/
	static inline var ARCH_GAP = .035;

	/** The top of the front bumper, and of the rear one, and the foot of the grille behind the front one. **/
	static inline var BUMPER_TOP = .46;

	static inline var REAR_TOP = .43;
	static inline var GRILLE_LOW = .44;

	/**
		The fenders and the hood, as lines over their left half from the nose back, each with the same seven points: on the
		side over the wheels, the fender's edge, its crown (two), the valley beside the hood, the hood and its middle. The last
		one is the foot of the windshield.
	**/
	static final HOOD:Array<Array<Spot>> = [
		line([2.56, .975, .785], [2.66, .925, .82], [2.72, .84, .842], [2.73, .72, .845], [2.7, .58, .825], [2.72, .35, .825], [2.76, 0, .822]),
		line([2.37, 1., .8], [2.37, .975, .865], [2.37, .87, .903], [2.37, .76, .903], [2.37, .64, .882], [2.37, .35, .907], [2.37, 0, .912]),
		line([1.45, 1.015, .8], [1.45, .995, .9], [1.45, .9, .935], [1.45, .78, .935], [1.45, .66, .92], [1.45, .35, .952], [1.45, 0, .962]),
		line([.62, HALF, .8], [.62, 1.003, .905], [.62, .945, .948], [.62, .865, .955], [.92, .74, .957], [1.12, .42, .967], [1.2, 0, .972])
	];

	/** The front under the edge of that, which overhangs it, from above. **/
	static final FACE = [{x: 2.45, y: .985}, {x: 2.56, y: .92}, {x: 2.6, y: .84}, {x: 2.61, y: .72}, {x: 2.61, y: .58}, {x: 2.63, y: .35}, {x: 2.66, y: 0.}];

	/**
		The side from the windshield back, as lines of five points: over the wheels, the body's edge, the hollow under the fin,
		the fin's edge and its foot on the inside.
	**/
	static final SIDE:Array<Array<Spot>> = [
		line([.62, HALF, .8], [.62, 1.003, .905], [.62, .974, .9265], [.62, .945, .948], [.62, .865, .955]),
		line([-.33, HALF, .8], [-.33, 1.003, .905], [-.33, .972, .93], [-.33, .945, .957], [-.33, .865, .955]),
		line([-1.25, 1.012, .75], [-1.25, .985, .845], [-1.25, .95, .89], [-1.25, .955, .985], [-1.25, .845, .955]),
		line([-2., 1., .69], [-2., .955, .775], [-2., .9, .84], [-2., .955, 1.025], [-2., .8, .89]),
		line([-2.4, .99, .635], [-2.4, .93, .715], [-2.4, .865, .8], [-2.43, .957, 1.06], [-2.4, .73, .765]),
		line([-2.62, .985, .6], [-2.62, .92, .675], [-2.62, .845, .78], [-2.75, .96, 1.085], [-2.68, .7, .62])
	];

	/** The lid of the trunk from the foot of the rear window to the tail. Its edges are the fins' feet, from the third line of `SIDE`. **/
	static final DECK:Array<Array<Spot>> = [
		line([-1.25, .845, .955], [-1.42, .7, .956], [-1.52, .42, .958], [-1.58, 0, .96]),
		line([-2., .8, .89], [-2., .6, .915], [-2., .35, .927], [-2., 0, .932]),
		line([-2.4, .73, .765], [-2.4, .55, .8], [-2.4, .32, .815], [-2.4, 0, .82]),
		line([-2.68, .7, .62], [-2.68, .52, .63], [-2.68, .3, .635], [-2.68, 0, .638])
	];

	/** The edge of the roof: over the windshield, over the doors and over the rear window. Each runs from the side to the middle. **/
	static final ROOF:Array<Array<Spot>> = [
		line([.4, .66, 1.345], [.44, .58, 1.375], [.5, .36, 1.395], [.52, 0, 1.402]),
		line([-.33, .67, 1.355], [-.33, .6, 1.398], [-.33, .38, 1.42], [-.33, 0, HEIGHT]),
		line([-.74, .655, 1.335], [-.8, .58, 1.37], [-.86, .36, 1.392], [-.88, 0, 1.4])
	];

	/** The bumpers from above, from the side to the middle. **/
	static final FRONT = [{x: 2.37, y: HALF}, {x: 2.56, y: 1.}, {x: 2.7, y: .93}, {x: 2.76, y: .8}, {x: 2.785, y: .58}, {x: 2.8, y: .35}, {x: 2.81, y: 0.}];

	static final REAR = [{x: -2.5, y: 1.}, {x: -2.66, y: .96}, {x: -2.74, y: .8}, {x: -2.78, y: .45}, {x: -2.8, y: 0.}];

	/** The round ends of the bumpers, the headlamps and the tail lamps: how far out and how high their middles are, and how big they are. **/
	static final PODS = [{x: LENGTH / 2, y: .6}, {x: 2.825, y: .83}];
	static inline var POD_Z = .39;
	static inline var POD_R = .118;
	static final TAIL_POD = {y: .86, z: .46, r: .155};
	static final HEADLAMPS = [.64, .83];
	static inline var HEADLAMP_Z = .684;
	static inline var HEADLAMP_R = .086;
	static final BULLETS = [.93, .825];
	static inline var BULLET_Z = .85;
	static inline var BULLET_R = .052;

	static function line(...points:Array<Float>):Array<Spot> return [for (p in points) {x: p[0], y: p[1], z: p[2]}];

	static inline function p(x:Float, y:Float, z:Float):Spot return {x: x, y: y, z: z};

	/** Everything there is to see of it. **/
	public static function build(b:Pieces):Void {
		b.wheels(.08, .12);
		var over = [for (l in [HOOD[1], HOOD[2]].concat(SIDE)) l[0]];
		b.flank([for (q in over) {x: q.x, z: q.z}], x -> width(over, x), LEAN, SILL, SKIRT, ARCH_GAP);
		for (s in [1, -1]) {
			inline function on(q:Spot) return p(q.x, s * q.y, q.z);
			/** The skin between two lines. **/
			function between(f:Array<Spot>, r:Array<Spot>, k:Int, ?how:PieceHow) b.skin(on(f[k - 1]), on(r[k - 1]), on(r[k]), on(f[k]), null, how);
			for (i in 1...HOOD.length) for (k in 1...7) between(HOOD[i - 1], HOOD[i], k);
			// The fins look inward over the trunk.
			for (i in 1...SIDE.length) for (k in 1...5) between(SIDE[i - 1], SIDE[i], k, k < 4 ? null : {out: p(0, -s * .5, 1)});
			for (i in 1...DECK.length) for (k in 1...4) between(DECK[i - 1], DECK[i], k);
			for (i in 1...ROOF.length) for (k in 1...4) between(ROOF[i - 1], ROOF[i], k);
			// Glass all round: the windshield and the rear window bend round the corners.
			var cowl = HOOD[3].slice(3);
			for (k in 1...4) {
				between(ROOF[0], cowl, k);
				between(ROOF[2], DECK[0], k);
			}

			// The tail's end: the fin, and the side under it.
			var end = SIDE[SIDE.length - 1], back = {out: p(-1, 0, 0)};
			for (k in 1...4) b.face("rear", on(end[4]), on(end[k - 1]), on(end[k]), on(end[k]), back);
			nose(b, s);
			bumper(b, s, FRONT, 1, [{z: .27, inward: .05}, {z: .32, inward: 0}, {z: .42, inward: 0}, {z: BUMPER_TOP, inward: .03}], FACE);
			bumper(b, s, REAR, -1, [{z: .22, inward: .07}, {z: .28, inward: 0}, {z: .38, inward: 0}, {z: REAR_TOP, inward: .04}], [for (q in REAR) {x: -2.6, y: Math.min(q.y, .9)}]);
			for (q in PODS) b.tube(p(2.5, s * q.y, POD_Z), POD_R + .012, p(q.x, s * q.y, POD_Z), POD_R, 10, false);
			b.tube(p(-2.5, s * TAIL_POD.y, TAIL_POD.z), TAIL_POD.r - .045, p(-LENGTH / 2, s * TAIL_POD.y, TAIL_POD.z), TAIL_POD.r, 12);
			// Two pointed lamps on each fin. The outer one's stem runs far forward along it.
			for (y in BULLETS) {
				var far = y == BULLETS[0];
				b.tube(p(far ? -1.75 : -2.45, s * (far ? .9 : y), BULLET_Z), .01, p(-2.6, s * y, BULLET_Z), BULLET_R + .006, 8, false);
				b.tube(p(-2.6, s * y, BULLET_Z), BULLET_R + .006, p(-2.7, s * y, BULLET_Z), BULLET_R + .006, 8, false);
				b.tube(p(-2.7, s * y, BULLET_Z), BULLET_R, p(-2.84, s * y, BULLET_Z), .012, 8, false);
			}
			b.box(.4, s > 0 ? .9 : -1.06, .95, .44, s > 0 ? 1.06 : -.9, .97, true);
			b.box(.4, s > 0 ? .98 : -1.1, .97, .45, s > 0 ? 1.1 : -.98, 1.07, true);
		}
		for (i in 1...3) b.sides(ROOF[i - 1][0], ROOF[i][0], SIDE[i][4], SIDE[i - 1][4]);
		// Between the rear bumper and the trunk, and out to the sides behind the round ends.
		var foot = SIDE[SIDE.length - 1][0], lid = DECK[DECK.length - 1][0], back = {out: p(-1, 0, 0)};
		b.face("rear", p(-2.66, .72, .38), p(-2.66, -.72, .38), p(-2.68, -.7, .638), p(-2.68, .7, .638), back);
		for (s in [1, -1]) b.face("rear", p(-2.66, s * .72, .38), p(foot.x, s * foot.y, .38), p(foot.x, s * foot.y, foot.z), p(lid.x, s * lid.y, lid.z), back);
	}

	/** Half the body's width over the wheels. **/
	static function width(line:Array<Spot>, x:Float):Float {
		for (i in 1...line.length) if (x >= line[i].x) return line[i].y + (line[i - 1].y - line[i].y) * Math.min(1, (x - line[i].x) / (line[i - 1].x - line[i].x));
		return line[line.length - 1].y;
	}

	/** The front between the bumper and the hood's edge, with its four lamps. **/
	static function nose(b:Pieces, s:Int):Void {
		var edge = HOOD[0], side = HOOD[1][0], top = [for (k => q in FACE) k == 0 ? edge[0] : p(q.x, q.y, edge[k].z - .02)];
		inline function on(q:Spot) return p(q.x, s * q.y, q.z);
		b.skin(on(side), on(edge[0]), p(FACE[0].x, s * FACE[0].y, GRILLE_LOW), p(side.x, s * (side.y - LEAN * (side.z - GRILLE_LOW) / (side.z - SILL)), GRILLE_LOW));
		for (k in 1...FACE.length) {
			var l = FACE[k - 1], r = FACE[k];
			b.skin(p(l.x, s * l.y, GRILLE_LOW), p(r.x, s * r.y, GRILLE_LOW), on(top[k]), on(top[k - 1]), k == 1 ? "front" : null);
			b.face(null, on(top[k - 1]), on(top[k]), on(edge[k]), on(edge[k - 1]), {out: p(0, 0, -1)});
		}
		for (y in HEADLAMPS) b.tube(p(2.55, s * y, HEADLAMP_Z), HEADLAMP_R, p(2.675, s * y, HEADLAMP_Z), HEADLAMP_R, 10, false);
	}

	/** One half of a bumper along `line`, rounded off by `levels`, with its top reaching in to `to`. **/
	static function bumper(b:Pieces, s:Int, line:Array<{x:Float, y:Float}>, ahead:Int, levels:Array<{z:Float, inward:Float}>, to:Array<{x:Float, y:Float}>):Void {
		inline function at(i:Int, l:{z:Float, inward:Float}) return p(line[i].x - ahead * l.inward * (1 - line[i].y * .6), s * line[i].y * (1 - l.inward), l.z);
		for (i in 1...line.length) {
			for (k in 1...levels.length) b.skin(at(i - 1, levels[k - 1]), at(i, levels[k - 1]), at(i, levels[k]), at(i - 1, levels[k]));
			var top = levels[levels.length - 1];
			b.face(ahead > 0 ? "front" : "rear", at(i - 1, top), at(i, top), p(to[i].x, s * to[i].y, top.z - .04), p(to[i - 1].x, s * to[i - 1].y, top.z - .04), {at: q -> p(q.x, q.y, top.z), out: p(0, 0, 1)});
		}
	}

	// --- What's on it: its glass, lamps and chrome, as outlines in the views they show in ---

	/** In the order to paint them. **/
	public static function marks():Array<SheetMark> {
		var out:Array<SheetMark> = [], type = Vehicles.get("classic");
		function add(view:String, kind:String, points:Array<Spot>) out.push({view: view, kind: kind, points: [for (q in points) Vehicles.within(type, view, q)]});
		/** On both sides, by length and height. **/
		function side(kind:String, points:Array<Array<Float>>) for (view in ["left", "right"]) add(view, kind, [for (q in points) p(q[0], 0, q[1])]);
		/** In the front, the rear or the top view, on both sides of the middle, by how far out and, from above, by length. **/
		function ends(view:String, kind:String, points:Array<Array<Float>>) for (s in [1, -1]) add(view, kind, [for (q in points) view == "top" ? p(q[0], s * q[1], 0) : p(0, s * q[0], q[1])]);
		inline function disc(y:Float, z:Float, r:Float) return [for (i in 0...20) [y + r * Math.cos(i * Math.PI / 10), z + r * Math.sin(i * Math.PI / 10)]];
		/** A strip along a line, this wide. **/
		function strip(line:Array<Array<Float>>, wide:Float):Array<Array<Float>> {
			var back = [for (q in line) [q[0], q[1] - wide]];
			back.reverse();
			return line.concat(back);
		}

		// Whitewall tires with chrome hubcaps.
		for (c in [{kind: "lamp", r: .84}, {kind: "trim", r: .62}, {kind: "chrome", r: .57}, {kind: "trim", r: .3}, {kind: "chrome", r: .24}])
			out.push({view: "wheel", kind: c.kind, points: [for (q in disc(WHEEL, WHEEL, WHEEL * c.r)) {x: q[0], y: q[1]}]});

		// The side: the gaps round the door and the skirt, and a strip of chrome from the front wheel to the tail.
		for (x in [.58, -.37]) side("seam", [[x, .26], [x + .016, .26], [x + .016, .945], [x, .945]]);
		side("seam", [[-.84, .5], [-.9, .575], [-1.84, .55], [-1.9, .48], [-1.875, .48], [-1.825, .53], [-.91, .555], [-.865, .5]]);
		side("chrome", strip([[1.46, .705], [-.4, .665], [-2.56, .575]], .028));
		side("chrome", strip([[-.16, .87], [-.32, .868]], .03));
		// Its glass has thin frames, and no post between the front and the back.
		side("chrome", [[.66, .955], [.41, 1.35], [-.33, 1.36], [-.75, 1.34], [-1.27, .955]]);
		side("glass", [[.56, .975], [.36, 1.325], [-.315, 1.333], [-.315, .975]]);
		side("glass", [[-.345, .975], [-.345, 1.333], [-.71, 1.313], [-1.16, .975]]);
		side("glass", [[.94, .972], [.66, .972], [.43, 1.33], [.46, 1.36]]);
		side("chrome", strip([[-.33, .972], [-1.25, 1.], [-2., 1.04], [-2.43, 1.075], [-2.76, 1.103]], .041));
		side("chrome", [[2.37, .2], [LENGTH / 2, .2], [LENGTH / 2, .53], [2.48, .53], [2.48, BUMPER_TOP], [2.37, BUMPER_TOP]]);
		side("chrome", [[-2.5, .2], [-LENGTH / 2, .2], [-LENGTH / 2, .62], [-2.56, .62], [-2.52, .45]]);
		side("chrome", [[2.55, .58], [2.68, .58], [2.68, .775], [2.55, .775]]);
		side("chrome", [[-2.6, BULLET_Z - .07], [-2.7, BULLET_Z - .07], [-2.7, BULLET_Z + .07], [-2.6, BULLET_Z + .07]]);
		side("tail", [[-2.7, BULLET_Z - .07], [-LENGTH / 2, BULLET_Z - .07], [-LENGTH / 2, BULLET_Z + .07], [-2.7, BULLET_Z + .07]]);

		// The front: a wide grille of small studs in two tiers, four headlamps, and the bumper with its round ends.
		ends("front", "grille", [[0, GRILLE_LOW], [.94, GRILLE_LOW], [.94, .565], [.53, .575], [.52, .78], [0, .775]]);
		for (row in 0...7) for (i in 0...(row < 3 ? 15 : 9)) {
			var y = .03 + i * .06, z = .475 + row * .044 + (row > 2 ? .03 : 0);
			ends("front", "trim", [[y, z], [y + .03, z], [y + .03, z + .021], [y, z + .021]]);
		}
		ends("front", "chrome", [[0, .625], [.53, .625], [.53, .65], [0, .65]]);
		ends("front", "chrome", [[.53, .562], [.96, .552], [.96, .575], [.53, .585]]);
		for (y in HEADLAMPS) {
			ends("front", "chrome", disc(y, HEADLAMP_Z, HEADLAMP_R + .005));
			ends("front", "trim", disc(y, HEADLAMP_Z, HEADLAMP_R - .01));
			ends("front", "lamp", disc(y, HEADLAMP_Z, HEADLAMP_R - .028));
		}
		ends("front", "chrome", [[0, .2], [HALF, .2], [HALF, BUMPER_TOP + .015], [0, BUMPER_TOP + .015]]);
		for (q in PODS) {
			ends("front", "chrome", disc(q.y, POD_Z, POD_R + .01));
			ends("front", "trim", disc(q.y, POD_Z, POD_R - .018));
			ends("front", "lamp", disc(q.y, POD_Z, POD_R - .038));
		}
		ends("front", "lamp", [[0, .29], [.15, .29], [.15, .41], [0, .41]]);

		// The rear: a second grille over the bumper, which ends in two round pods, and the fins' chrome edges with the lamps.
		ends("rear", "chrome", [[0, .2], [HALF, .2], [HALF, REAR_TOP + .015], [0, REAR_TOP + .015]]);
		ends("rear", "grille", [[0, REAR_TOP + .015], [.72, REAR_TOP + .015], [.72, .575], [0, .59]]);
		for (i in 0...10) ends("rear", "chrome", [[.03 + i * .07, REAR_TOP], [.055 + i * .07, REAR_TOP], [.055 + i * .07, .6], [.03 + i * .07, .6]]);
		ends("rear", "chrome", [[0, .5], [.72, .5], [.72, .515], [0, .515]]);
		ends("rear", "chrome", [[0, .59], [.72, .575], [.72, .615], [0, .63]]);
		ends("rear", "chrome", [[.7, .62], [.72, REAR_TOP], [.985, REAR_TOP], [.985, .6], [.92, .675], [.845, .78], [.96, 1.085]]);
		ends("rear", "chrome", disc(TAIL_POD.y, TAIL_POD.z, TAIL_POD.r));
		ends("rear", "grille", disc(TAIL_POD.y, TAIL_POD.z, TAIL_POD.r - .04));
		ends("rear", "lamp", disc(TAIL_POD.y, TAIL_POD.z, TAIL_POD.r - .08));
		for (y in BULLETS) ends("rear", "tail", disc(y, BULLET_Z, BULLET_R + .004));
		ends("rear", "lamp", [[0, .25], [.15, .25], [.15, .38], [0, .38]]);

		// From above: the glass, the strips along the hood, the trunk's lid and the bumpers.
		ends("top", "chrome", [[1.22, 0], [1.14, .43], [.93, .755], [.4, .6], [.5, .36], [.52, 0]]);
		ends("top", "glass", [[1.185, 0], [1.105, .41], [.91, .715], [.47, .56], [.53, .35], [.55, 0]]);
		ends("top", "chrome", [[-1.6, 0], [-1.54, .43], [-1.43, .715], [-.77, .6], [-.86, .36], [-.88, 0]]);
		ends("top", "glass", [[-1.565, 0], [-1.505, .41], [-1.4, .68], [-.84, .56], [-.89, .35], [-.91, 0]]);
		ends("top", "chrome", [[2.66, .59], [1.45, .67], [.98, .75], [.98, .725], [1.45, .645], [2.66, .565]]);
		ends("top", "seam", [[-1.66, .66], [-2.66, .6], [-2.66, .575], [-1.66, .635]]);
		ends("top", "chrome", [for (q in FRONT) [q.x + .04, q.y]].concat([[2.765, 0], [2.735, .72], [2.725, .84], [2.665, .925], [2.56, .975], [2.37, 1.]]));
		ends("top", "chrome", [[-2.62, .7], [-2.62, HALF], [-LENGTH / 2, HALF], [-LENGTH / 2, 0], [-2.685, 0], [-2.685, .7]]);
		return out;
	}
}
