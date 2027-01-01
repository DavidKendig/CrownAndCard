// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import world.Vehicles.SheetMark;
import world.Vehicles.Pieces;
import world.Vehicles.Spot;

/**
	The van in the drive (§4.1): a full-size passenger van after Ford's Transit, with the medium roof and the extended
	body, and an open back that people can walk into. Lengths, heights, axles and overhangs are the real one's (Ford's
	2026 specifications; they sell the extended body with the high roof only, so this is a little of both). Inside it's
	empty, a few centimeters taller and without a sill over the doors, so that everyone fits.

	Pure numbers, like world.Vehicles, which this is a part of.
**/
class Van {
	public static inline var LENGTH = 6.703;
	public static inline var WIDTH = 2.065;
	public static inline var HEIGHT = 2.52;
	public static inline var WHEEL = .36;
	public static final AXLES = [2.328, -1.421];

	// --- Where people walk ---

	/** The hold: from the line of its rear doors to the bulkhead, half its inner width, its floor and its ceiling. **/
	public static inline var HOLD_REAR = -3.27;

	public static inline var HOLD_FRONT = 1.;
	public static inline var HOLD_HALF = .9;
	public static inline var HOLD_FLOOR = .63;
	public static inline var HOLD_TOP = 2.41;

	/** Two steps lead up into it: one folded out behind the bumper, and the bumper itself, whose tread reaches in past the doors. **/
	static inline var STEP_REAR = -3.66;

	static inline var STEP_HALF = .7;
	static inline var STEP_TOP = .21;
	static inline var TREAD_TOP = .42;
	static inline var TREAD_IN = -3.04;

	/** The boxes over the rear wheels stick up into it: how far in from the middle they begin, and their height. **/
	static inline var BOX_IN = .68;

	static inline var BOX_TOP = .92;

	/** Half the opening at the back, and how far in the posts beside it reach. **/
	static inline var OPEN_HALF = .76;

	static inline var POST_IN = -2.85;

	/** The rear doors: how far they stand open, from shut, and half the width of both. **/
	static inline var SWUNG = 1.95;

	static inline var DOOR_HALF = .78;
	static inline var DOOR_THICK = .05;
	public static inline var DOOR_LOW = .44;
	public static inline var DOOR_HIGH = 2.42;

	/** Half the inner width by height, and the opening at the back by height. **/
	static final INNER = [{z: HOLD_FLOOR, y: HOLD_HALF}, {z: 1.34, y: HOLD_HALF}, {z: 1.98, y: .84}, {z: 2.24, y: .77}, {z: HOLD_TOP, y: .62}];

	// --- Its body ---

	/** Where the painted body ends and the gray plastic below begins, in front; the widest part of the body; its underside. **/
	static inline var BUMPER_TOP = .74;

	static inline var WAIST = .82;
	static inline var SILL = .3;

	/**
		The body above its waist, as lines over its left half from the nose back. Each has the same seven points: on the
		waist, the belt under the windows, their top, the gutter, the roof's shoulder, its flat part and the middle.
	**/
	static final LINES:Array<Array<Spot>> = [
		// The foot of the grille, on the bumper.
		line([3.14, .92, BUMPER_TOP], [3.145, .915, BUMPER_TOP], [3.17, .88, BUMPER_TOP], [3.2, .82, BUMPER_TOP], [3.27, .68, BUMPER_TOP], [3.31, .4, BUMPER_TOP], [3.325, 0, BUMPER_TOP]),
		// The front edge of the hood.
		line([3.12, .9, WAIST], [3.1, .9, 1.], [3.12, .86, 1.08], [3.15, .8, 1.1], [3.22, .66, 1.12], [3.27, .38, 1.125], [3.285, 0, 1.13]),
		line([2.85, 1.01, WAIST], [2.8, 1., 1.17], [2.82, .95, 1.24], [2.84, .88, 1.27], [2.88, .72, 1.29], [2.92, .4, 1.31], [2.93, 0, 1.315]),
		// The foot of the windshield, and its top.
		line([2.33, 1.0325, WAIST], [2.2, 1.015, 1.36], [2.24, .97, 1.4], [2.28, .93, 1.41], [2.42, .78, 1.42], [2.52, .42, 1.43], [2.55, 0, 1.435]),
		line([1.4, 1.0325, WAIST], [1.4, 1.02, 1.34], [1.42, .93, 1.98], [1.42, .84, 2.2], [1.5, .7, 2.23], [1.56, .4, 2.25], [1.58, 0, 2.255]),
		// The roof goes on rising over the front seats.
		line([.95, 1.0325, WAIST], [.95, 1.02, 1.34], [.95, .935, 1.98], [.95, .875, 2.24], [1., .745, 2.42], [1.02, .42, 2.48], [1.03, 0, 2.495]),
		around(.2), around(-.9), around(-2.), around(-3.05),
		line([HOLD_REAR, 1.007, WAIST], [HOLD_REAR, .9945, 1.34], [HOLD_REAR, .912, 1.98], [HOLD_REAR, .853, 2.24], [HOLD_REAR, .73, 2.42], [HOLD_REAR, .41, 2.485], [HOLD_REAR, 0, 2.5])
	];

	/** Which two of them the windshield is between. **/
	static inline var COWL = 3;

	/** The front bumper from above, from the wheel arch to the middle, and the body it stands out from. **/
	static final BUMPER = [{x: 2.768, y: 1.035}, {x: 2.95, y: 1.025}, {x: 3.14, y: .95}, {x: 3.27, y: .74}, {x: 3.335, y: .42}, {x: LENGTH / 2, y: 0.}];

	static final BEHIND = [{x: 2.768, y: 1.0135}, {x: 2.85, y: 1.01}, {x: 3.14, y: .92}, {x: 3.27, y: .68}, {x: 3.31, y: .4}, {x: 3.325, y: 0.}];

	static function line(...points:Array<Float>):Array<Spot> return [for (p in points) {x: p[0], y: p[1], z: p[2]}];

	static function around(x:Float):Array<Spot> return line([x, 1.0325, WAIST], [x, 1.02, 1.34], [x, .935, 1.98], [x, .875, 2.24], [x, .745, 2.43], [x, .42, 2.51], [x, 0, HEIGHT]);

	static inline function p(x:Float, y:Float, z:Float):Spot return {x: x, y: y, z: z};

	/** Half the body's width at its waist. **/
	static function waist(x:Float):Float {
		for (i in 1...LINES.length) {
			var a = LINES[i - 1][0], b = LINES[i][0];
			if (x >= b.x) return a.y + (b.y - a.y) * Math.max(0, Math.min(1, (a.x - x) / (a.x - b.x)));
		}
		return LINES[LINES.length - 1][0].y;
	}

	/** Everything there is to see of it. **/
	public static function build(b:Pieces):Void {
		b.wheels();
		// Above the waist.
		for (i in 1...LINES.length) for (k in 1...7) {
			var f = LINES[i - 1], r = LINES[i];
			for (s in [1, -1]) {
				inline function on(q:Spot) return p(q.x, s * q.y, q.z);
				// The windshield belongs to the front, though it lies nearly as flat as the hood.
				b.skin(on(f[k - 1]), on(r[k - 1]), on(r[k]), on(f[k]), i == COWL + 1 && k > 3 ? "front" : null);
			}
		}
		// Below it, with the wheels cut out. The sills draw in a little.
		b.flank([for (x in [AXLES[0] + WHEEL + Pieces.ARCH_GAP, 1.4, .2, -.9, -2., -3.05, HOLD_REAR]) {x: x, z: WAIST}], waist, .045, SILL);
		for (s in [1, -1]) {
			inline function at(q:{x:Float, y:Float}, z:Float, inward = 0.) return p(q.x - inward, s * q.y * (1 - inward), z);
			b.skin(at(BEHIND[0], BUMPER_TOP), at(BEHIND[1], BUMPER_TOP), p(2.85, s * 1.01, WAIST), at(BEHIND[0], WAIST));
			b.skin(at(BEHIND[1], BUMPER_TOP), at(BEHIND[2], BUMPER_TOP), p(3.12, s * .9, WAIST), p(2.85, s * 1.01, WAIST));
			for (i in 1...BUMPER.length) {
				b.skin(at(BUMPER[i - 1], .26, .03), at(BUMPER[i], .26, .03), at(BUMPER[i], BUMPER_TOP), at(BUMPER[i - 1], BUMPER_TOP));
				// The ledge on top takes its picture from just under the bumper's edge: on the top view it would be a hairline.
				b.face(i < 3 ? (s > 0 ? "left" : "right") : "front", at(BUMPER[i - 1], BUMPER_TOP - .03), at(BUMPER[i], BUMPER_TOP - .03), at(BEHIND[i], BUMPER_TOP - .03), at(BEHIND[i - 1], BUMPER_TOP - .03),
					{at: q -> p(q.x, q.y, BUMPER_TOP), out: p(0, 0, 1)});
			}
			// Mirrors on two arms, and a board under the doors.
			b.box(1.93, s > 0 ? 1.06 : -1.237, 1.3, 2.07, s > 0 ? 1.237 : -1.06, 1.66, true);
			for (z in [1.35, 1.53]) b.box(1.98, s > 0 ? .96 : -1.06, z, 2.03, s > 0 ? 1.06 : -.96, z + .05, true);
			b.box(-.92, s > 0 ? .93 : -1.03, .26, 1.84, s > 0 ? 1.03 : -.93, .3, true);
			b.box(-3.42, s * .43 - .03, STEP_TOP - .05, -3.34, s * .43 + .03, .3, true);
		}
		b.box(-LENGTH / 2, -1., .26, HOLD_REAR, 1., TREAD_TOP);
		b.box(STEP_REAR, -STEP_HALF, STEP_TOP - .05, -3.36, STEP_HALF, STEP_TOP, true);
		// The brake light over the doors.
		b.box(HOLD_REAR - .04, -.14, 2.43, HOLD_REAR + .03, .14, 2.5, true);
		back(b);
		hold(b);
		doors(b);
	}

	/** Its open back: the posts with the lamps, and a header. **/
	static function back(b:Pieces):Void {
		var end = LINES[LINES.length - 1], x = HOLD_REAR, back = {out: p(-1, 0, 0)};
		var post = [{z: TREAD_TOP, open: OPEN_HALF, y: .972}].concat([for (k in 0...5) {z: end[k].z, open: k < 4 ? OPEN_HALF : .62, y: end[k].y}]);
		for (s in [1, -1]) {
			for (i in 1...post.length) {
				var l = post[i - 1], h = post[i], top = Math.min(h.z, HOLD_TOP);
				b.face("rear", p(x, s * l.open, l.z), p(x, s * l.y, l.z), p(x, s * h.y, h.z), p(x, s * h.open, top), back);
			}
			b.face("rear", p(x, s * .62, HOLD_TOP), p(x, s * end[4].y, end[4].z), p(x, s * end[5].y, end[5].z), p(x, s * end[5].y, HOLD_TOP), back);
			b.face("rear", p(x, s * end[5].y, HOLD_TOP), p(x, s * end[5].y, end[5].z), p(x, 0, end[6].z), p(x, 0, HOLD_TOP), back);
		}
	}

	/** The inside. **/
	static function hold(b:Pieces):Void {
		var w0 = AXLES[1] - WHEEL - .1, w1 = AXLES[1] + WHEEL + .1, inside = {inside: true}, top = INNER[4];
		/** Half the width on line `k` of the walls: they're closer together at the posts. **/
		function half(x:Float, k:Int):Float return Math.min(INNER[k].y, x <= TREAD_IN ? OPEN_HALF : x < POST_IN ? OPEN_HALF + (HOLD_HALF - OPEN_HALF) * (x - TREAD_IN) / (POST_IN - TREAD_IN) : HOLD_HALF);
		var cuts = [HOLD_REAR, TREAD_IN, POST_IN, w0, w1, HOLD_FRONT];
		for (i in 1...cuts.length) {
			var x0 = cuts[i - 1], x1 = cuts[i], boxed = x0 == w0;
			for (s in [1, -1]) for (k in 1...INNER.length) {
				var z0 = boxed && k == 1 ? BOX_TOP : INNER[k - 1].z, z1 = INNER[k].z;
				b.face(s > 0 ? "holdLeft" : "holdRight", p(x0, s * half(x0, k - 1), z0), p(x1, s * half(x1, k - 1), z0), p(x1, s * half(x1, k), z1), p(x0, s * half(x0, k), z1), inside);
			}
			b.face("holdTop", p(x0, top.y, top.z), p(x1, top.y, top.z), p(x1, -top.y, top.z), p(x0, -top.y, top.z), inside);
			if (i == 1) continue;
			var a = boxed ? BOX_IN : half(x0, 0), c = boxed ? BOX_IN : half(x1, 0);
			b.face("holdFloor", p(x0, a, HOLD_FLOOR), p(x1, c, HOLD_FLOOR), p(x1, -c, HOLD_FLOOR), p(x0, -a, HOLD_FLOOR), inside);
		}
		// The tread behind the doors, a step lower.
		b.face("holdFloor", p(HOLD_REAR, OPEN_HALF, TREAD_TOP), p(TREAD_IN, OPEN_HALF, TREAD_TOP), p(TREAD_IN, -OPEN_HALF, TREAD_TOP), p(HOLD_REAR, -OPEN_HALF, TREAD_TOP), inside);
		b.face("doors", p(TREAD_IN, OPEN_HALF, TREAD_TOP), p(TREAD_IN, -OPEN_HALF, TREAD_TOP), p(TREAD_IN, -OPEN_HALF, HOLD_FLOOR), p(TREAD_IN, OPEN_HALF, HOLD_FLOOR), {inside: true, out: p(-1, 0, 0)});
		for (k in 1...INNER.length) b.face("holdFront", p(HOLD_FRONT, INNER[k - 1].y, INNER[k - 1].z), p(HOLD_FRONT, -INNER[k - 1].y, INNER[k - 1].z), p(HOLD_FRONT, -INNER[k].y, INNER[k].z),
			p(HOLD_FRONT, INNER[k].y, INNER[k].z), inside);
		for (s in [1, -1]) {
			b.face(s > 0 ? "holdLeft" : "holdRight", p(HOLD_REAR, s * OPEN_HALF, TREAD_TOP), p(TREAD_IN, s * OPEN_HALF, TREAD_TOP), p(TREAD_IN, s * OPEN_HALF, HOLD_FLOOR), p(HOLD_REAR, s * OPEN_HALF, HOLD_FLOOR), inside);
			b.face(s > 0 ? "holdLeft" : "holdRight", p(w0, s * BOX_IN, HOLD_FLOOR), p(w1, s * BOX_IN, HOLD_FLOOR), p(w1, s * BOX_IN, BOX_TOP), p(w0, s * BOX_IN, BOX_TOP), inside);
			b.face("holdFloor", p(w0, s * BOX_IN, BOX_TOP), p(w1, s * BOX_IN, BOX_TOP), p(w1, s * HOLD_HALF, BOX_TOP), p(w0, s * HOLD_HALF, BOX_TOP), inside);
			for (x in [w0, w1]) b.face("holdFront", p(x, s * BOX_IN, HOLD_FLOOR), p(x, s * HOLD_HALF, HOLD_FLOOR), p(x, s * HOLD_HALF, BOX_TOP), p(x, s * BOX_IN, BOX_TOP),
				{inside: true, out: p(x == w0 ? -1 : 1, 0, 0)});
		}
	}

	/** Two doors that meet in the middle when they're shut. Outside, they're the middle of the rear view. **/
	static function doors(b:Pieces):Void {
		var rear = HOLD_REAR, out = rear - DOOR_THICK, side = [{z: DOOR_LOW, y: DOOR_HALF}, {z: 1.34, y: DOOR_HALF}, {z: 2.24, y: DOOR_HALF}, {z: DOOR_HIGH, y: .64}];
		for (s in [1, -1]) {
			var swing = {at: q -> swung(q, s)}, inner = {at: swing.at, out: p(Math.cos(SWUNG), -s * Math.sin(SWUNG), 0)};
			for (i in 1...side.length) {
				var l = side[i - 1], h = side[i], a = s * l.y, c = s * h.y;
				b.face("rear", p(out, a, l.z), p(out, 0, l.z), p(out, 0, h.z), p(out, c, h.z), swing);
				b.face("doors", p(rear, a, l.z), p(rear, 0, l.z), p(rear, 0, h.z), p(rear, c, h.z), inner);
				b.face("rear", p(out, a, l.z), p(rear, a, l.z), p(rear, c, h.z), p(out, c, h.z), swing);
				b.face("rear", p(out, 0, l.z), p(rear, 0, l.z), p(rear, 0, h.z), p(out, 0, h.z), swing);
			}
			for (e in [side[0], side[side.length - 1]]) b.face("rear", p(out, s * e.y, e.z), p(out, 0, e.z), p(rear, 0, e.z), p(rear, s * e.y, e.z), swing);
		}
	}

	/** A point of a rear door (`s` is 1 for the left one), swung open round its hinge. **/
	static function swung(p:Spot, s:Int):Spot {
		var hinge = s * DOOR_HALF, c = Math.cos(SWUNG), n = Math.sin(SWUNG), x = p.x - HOLD_REAR, y = (p.y - hinge) * s;
		return {x: HOLD_REAR + x * c + y * n, y: hinge + s * (y * c - x * n), z: p.z};
	}

	// --- What's on it: its windows, lamps and plastic, as outlines in the views they show in ---

	/** In the order to paint them. **/
	public static function marks():Array<SheetMark> {
		var out:Array<SheetMark> = [];
		function side(kind:String, points:Array<Array<Float>>, ?views:Array<String>)
			for (view in (views == null ? ["left", "right"] : views)) out.push({view: view, kind: kind, points: [for (q in points) Vehicles.within(Vehicles.get("van"), view, p(q[0], 0, q[1]))]});
		/** Across it, on both sides of the middle. **/
		function ends(view:String, kind:String, points:Array<Array<Float>>)
			for (s in [1, -1]) out.push({view: view, kind: kind, points: [for (q in points) Vehicles.within(Vehicles.get("van"), view, p(0, s * q[0], q[1]))]});
		inline function upright(x:Float, z0:Float, z1:Float) return [[x - .012, z0], [x + .012, z0], [x + .012, z1], [x - .012, z1]];
		inline function level(z:Float, x0:Float, x1:Float) return [[x0, z - .012], [x1, z - .012], [x1, z + .012], [x0, z + .012]];

		// Gray plastic: the bumpers, a band along the doors, and round the wheels.
		side("trim", [[2.76, .2], [LENGTH / 2, .2], [LENGTH / 2, BUMPER_TOP], [2.76, BUMPER_TOP]]);
		side("trim", [[1.99, .53], [1.99, .8], [-1.09, .8], [-1.09, .53]]);
		side("trim", [[-1.75, .2], [-1.75, .8], [-LENGTH / 2, .8], [-LENGTH / 2, .2]]);
		for (a in AXLES) {
			var ring = [for (r in [WHEEL + .2, WHEEL + .05]) for (i in 0...11) {
				var t = Math.PI * (r > WHEEL + .1 ? i : 10 - i) / 10;
				[a + r * Math.cos(t), WHEEL - .02 + r * Math.sin(t)];
			}];
			side("trim", [[a + WHEEL + .2, .26]].concat(ring.slice(0, 11)).concat([[a - WHEEL - .2, .26], [a - WHEEL - .05, .26]]).concat(ring.slice(11)).concat([[a + WHEEL + .05, .26]]));
		}
		// The rear bumper's tread.
		out.push({view: "top", kind: "trim", points: [for (q in [[-LENGTH / 2, 1.02], [HOLD_REAR, 1.02], [HOLD_REAR, -1.02], [-LENGTH / 2, -1.02]]) Vehicles.within(Vehicles.get("van"), "top", p(q[0], q[1], 0))]});
		ends("front", "trim", [[0, .2], [WIDTH / 2, .2], [WIDTH / 2, BUMPER_TOP], [0, BUMPER_TOP]]);
		ends("rear", "trim", [[0, .2], [WIDTH / 2, .2], [WIDTH / 2, .8], [0, .8]]);

		// The gaps round the doors, and the rail of the sliding one.
		side("seam", upright(.97, SILL, 2.08));
		side("seam", upright(-.53, SILL, 2.38));
		side("seam", [[2.06, .88], [2.085, .88], [2.21, 1.33], [2.185, 1.33]]);
		side("seam", level(1.37, -2.05, -.53), ["right"]);
		side("seam", level(2.385, -3.05, .9));
		side("grille", [[1.05, 1.22], [1.24, 1.22], [1.24, 1.27], [1.05, 1.27]]);
		side("grille", [[.72, 1.22], [.9, 1.22], [.9, 1.27], [.72, 1.27]], ["right"]);

		// Glass: the front doors', with a small pane ahead of each, and three more along each side.
		side("glass", [[2.1, 1.39], [1.64, 1.76], [1.64, 1.34], [2., 1.35]]);
		side("glass", [[1.6, 1.79], [1.43, 1.93], [1.36, 2.03], [1.09, 2.05], [1.05, 2.01], [1.05, 1.5], [1.09, 1.46], [1.38, 1.35], [1.6, 1.34]]);
		side("glass", [[.86, 1.53], [.8, 1.47], [-.51, 1.47], [-.51, 2.2], [.8, 2.2], [.86, 2.14]]);
		side("glass", [[-.55, 1.47], [-1.53, 1.47], [-1.53, 2.2], [-.55, 2.2]]);
		side("glass", [[-1.57, 1.47], [-2.62, 1.47], [-2.8, 1.58], [-2.88, 1.74], [-2.88, 2.12], [-2.8, 2.2], [-1.57, 2.2]]);
		ends("front", "glass", [[0, 1.46], [.84, 1.46], [.89, 1.5], [.81, 2.15], [.77, 2.19], [0, 2.21]]);
		for (view in ["rear", "doors"]) ends(view, "glass", [[.04, 1.42], [.56, 1.42], [.7, 1.56], [.7, 2.06], [.63, 2.14], [.04, 2.14]]);
		for (view in ["holdLeft", "holdRight"]) for (x in [[.82, -.49], [-.57, -1.51], [-1.59, -2.72]])
			out.push({view: view, kind: "glass", points: [for (q in [[x[0], 1.49], [x[1], 1.49], [x[1], 2.18], [x[0], 2.18]]) Vehicles.within(Vehicles.get("van"), view, p(q[0], 0, q[1]))]});
		ends("holdFront", "glass", [[0, 1.5], [.5, 1.5], [.5, 2.02], [0, 2.02]]);

		// The grille in its frame, with an intake and the fog lamps in the bumper under it.
		ends("front", "trim", [[0, .74], [.4, .74], [.53, .95], [.45, 1.1], [0, 1.1]]);
		ends("front", "grille", [[0, .78], [.37, .78], [.485, .95], [.42, 1.06], [0, 1.06]]);
		ends("front", "grille", [[0, .36], [.42, .36], [.48, .47], [0, .47]]);
		ends("front", "grille", [[.72, .46], [.96, .48], [.98, .62], [.7, .62]]);
		ends("front", "lamp", [[.79, .51], [.93, .52], [.93, .58], [.78, .58]]);
		// The headlamps reach back round the corners.
		ends("front", "grille", [[.54, .98], [.64, .93], [.94, .95], [.94, 1.1], [.8, 1.11], [.53, 1.08]]);
		side("grille", [[3.2, .93], [3.2, 1.1], [3.08, 1.11], [2.62, 1.27], [2.86, .98], [3.08, .94]]);
		ends("front", "lamp", [[.57, .99], [.66, .96], [.94, .98], [.94, 1.07], [.8, 1.08], [.56, 1.05]]);
		side("lamp", [[3.2, .96], [3.2, 1.07], [3.08, 1.08], [2.69, 1.21], [2.88, 1.01], [3.08, .97]]);

		// Tall tail lamps on the rear corners, a handle and a number plate.
		ends("rear", "tail", [[.815, .85], [WIDTH / 2, .85], [WIDTH / 2, 1.46], [.9, 1.52], [.815, 1.48]]);
		ends("rear", "lamp", [[.835, 1.], [WIDTH / 2, 1.06], [WIDTH / 2, 1.2], [.835, 1.26]]);
		side("tail", [[-3.16, .85], [-LENGTH / 2, .85], [-LENGTH / 2, 1.5], [-3.16, 1.44]]);
		out.push({view: "rear", kind: "grille", points: [for (q in [[-.06, 1.14], [-.28, 1.14], [-.28, 1.19], [-.06, 1.19]]) Vehicles.within(Vehicles.get("van"), "rear", p(0, q[0], q[1]))]});
		out.push({view: "rear", kind: "lamp", points: [for (q in [[-.24, .56], [-.54, .56], [-.54, .71], [-.24, .71]]) Vehicles.within(Vehicles.get("van"), "rear", p(0, q[0], q[1]))]});
		ends("rear", "seam", [[0, .44], [.012, .44], [.012, 2.42], [0, 2.42]]);
		return out;
	}

	// --- In the way ---

	/** What people bump into and stand on. `part` adds a box square to it. **/
	public static function solids(part:(x0:Float, y0:Float, x1:Float, y1:Float, base:Float, top:Float, walkable:Bool) -> Void):Void {
		var w = WIDTH / 2;
		part(HOLD_FRONT, -w, 2.85, w, 0, HEIGHT, false);
		part(2.85, -.95, LENGTH / 2, .95, 0, HEIGHT, false);
		part(TREAD_IN, -w, HOLD_FRONT, w, 0, HOLD_FLOOR, true);
		part(-LENGTH / 2, -OPEN_HALF, TREAD_IN, OPEN_HALF, 0, TREAD_TOP, true);
		part(-LENGTH / 2, -1, HOLD_REAR, 1, 0, TREAD_TOP, true);
		part(STEP_REAR, -STEP_HALF, -LENGTH / 2, STEP_HALF, 0, STEP_TOP, true);
		part(HOLD_REAR, -w, HOLD_FRONT, w, HOLD_TOP, HEIGHT, false);
		for (s in [1, -1]) {
			// Straight from end to end, so that nobody catches on the wheel boxes or the posts on the way out.
			part(HOLD_REAR, s > 0 ? OPEN_HALF : -w, HOLD_FRONT, s > 0 ? w : -OPEN_HALF, 0, HEIGHT, false);
		}
	}

	/**
		What's in the way at an angle to it: the open doors, each from its hinge to its edge, and guards that lead people round
		the mirrors, which are as high as their eyes.
	**/
	public static function slanted():Array<{a:Spot, b:Spot, wide:Float}> {
		var out = [];
		for (s in [1, -1]) {
			out.push({a: swung(p(HOLD_REAR - DOOR_THICK / 2, s * DOOR_HALF, 0), s), b: swung(p(HOLD_REAR - DOOR_THICK / 2, 0, 0), s), wide: DOOR_THICK / 2});
			out.push({a: p(1.1, s * 1.02, 0), b: p(1.95, s * 1.215, 0), wide: .025});
			out.push({a: p(2.05, s * 1.215, 0), b: p(3.33, s * .93, 0), wide: .025});
		}
		return out;
	}
}
