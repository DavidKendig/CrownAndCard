// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import world.GridMap.Block;

/** A point on a vehicle, in meters: `x` forward from its middle, `y` to its left, `z` up from the ground. **/
typedef Spot = {x:Float, y:Float, z:Float}

/** One of the pictures on a vehicle's sheet: a flat view of it, straight on, and where that lies on the sheet in meters. **/
typedef SheetView = {name:String, label:String, x:Float, y:Float, w:Float, h:Float}

/** One flat piece of a vehicle: four corners, and where each lies on the sheet (0 to 1). Without a view it's bare and dark. **/
typedef Face = {
	var points:Array<Spot>;
	var uv:Array<{u:Float, v:Float}>;
	var view:Null<String>;

	/** Inside the van, out of the weather. **/
	var inside:Bool;
}

/** The outline of a car: a hood, a cabin and a trunk. Lengths run forward from the middle. **/
typedef CarShape = {
	/** Where the body begins and ends, inside the bumpers, and how high its ends are. **/
	var nose:Float;

	var noseZ:Float;
	var tail:Float;
	var tailZ:Float;

	/** The foot of the windshield and of the rear window, on the body's waist. **/
	var cowl:Float;

	var deck:Float;
	var waist:Float;

	/** The roof. **/
	var front:Float;

	var rear:Float;

	/** A radiator shell stands on its nose. **/
	var grille:Bool;
}

typedef VehicleType = {
	/** Its skin is the picture `res/vehicles/<id>.png`. **/
	var id:String;

	var label:String;
	var length:Float;
	var width:Float;
	var height:Float;

	/** The wheels' radius and the two axles. **/
	var wheel:Float;

	var axles:Array<Float>;

	/** Null for the van, which has a shape of its own. **/
	var car:Null<CarShape>;
}

/**
	The vehicles that stand in the drive (§5.9): plain boxy chassis, made of flat pieces like the house, for a picture to
	be draped over. Each type has one sheet with the flat views of it that a blueprint has: both sides, front, rear and
	top, a wheel, and the inside of the van. Every piece takes the view it faces most, so a picture painted over the views
	falls into place (`tools/manor/vehicle_sheets.py` draws the empty sheets).

	Pure numbers: the drawing is in world.FrontDriveArt.
**/
class Vehicles {
	public static final TYPES:Array<VehicleType> = [
		{
			id: "limo", label: "Stretch limousine", length: 8.4, width: 1.94, height: 1.5, wheel: .35, axles: [3.05, -2.75],
			car: {nose: 4.08, noseZ: .82, tail: -4.08, tailZ: .9, cowl: 2.3, deck: -3.2, waist: .96, front: 1.62, rear: -2.62, grille: true}
		},
		{
			id: "sedan", label: "Town car", length: 5.5, width: 1.94, height: 1.46, wheel: .35, axles: [1.68, -1.62],
			car: {nose: 2.63, noseZ: .82, tail: -2.63, tailZ: .9, cowl: .98, deck: -1.72, waist: .95, front: .32, rear: -1.12, grille: true}
		},
		{
			id: "coupe", label: "Coupe", length: 4.6, width: 1.86, height: 1.26, wheel: .34, axles: [1.42, -1.34],
			car: {nose: 2.2, noseZ: .66, tail: -2.2, tailZ: .86, cowl: .72, deck: -1.6, waist: .84, front: -.02, rear: -.78, grille: false}
		},
		{id: "van", label: "Delivery van", length: 6, width: 2.06, height: 2.56, wheel: .37, axles: [2.05, -1.55], car: null},
	];

	public static function get(id:String):VehicleType {
		for (t in TYPES) if (t.id == id) return t;
		throw 'No vehicle called "$id"';
	}

	/** Clear air under the body. **/
	static inline var CLEAR = .26;

	/** Between the views on a sheet. **/
	static inline var GAP = .1;

	// --- The van: a cab, and a hold people can walk into from behind ---

	/** The hold: from its rear edge to the bulkhead, half its inner width, its floor and its ceiling. **/
	public static inline var HOLD_REAR = -2.65;

	public static inline var HOLD_FRONT = 1.;
	public static inline var HOLD_HALF = .92;
	public static inline var HOLD_FLOOR = .5;
	public static inline var HOLD_TOP = 2.42;

	/** The boxes over the rear wheels stick up into it: how far in from the middle they begin, and their height. **/
	static inline var BOX_IN = .69;

	static inline var BOX_TOP = .84;

	/** The rear bumper is a step up into it, deep enough to stand on. **/
	static inline var STEP_REAR = -3.;

	static inline var STEP_HALF = .86;
	static inline var STEP_TOP = .25;

	/** How far the rear doors stand open, from shut. **/
	static inline var SWUNG = 1.95;

	static inline var DOOR_THICK = .05;
	static inline var DOOR_LOW = .5;
	static inline var DOOR_HIGH = 2.46;

	// --- The sheet ---

	/** The views on a type's sheet. The first one is at its top left. **/
	public static function views(t:VehicleType):Array<SheetView> {
		var out:Array<SheetView> = [], y = GAP, l = t.length, w = t.width, h = t.height, right = l + 2 * GAP, hold = HOLD_FRONT - HOLD_REAR, tall = HOLD_TOP - HOLD_FLOOR;
		function row(high:Float, ...views:SheetView) {
			for (v in views) {
				v.y = y;
				out.push(v);
			}
			y += high + GAP;
		}
		inline function view(name:String, label:String, x:Float, w:Float, h:Float):SheetView return {name: name, label: label, x: x, y: 0, w: w, h: h};
		row(h, view("left", "LEFT SIDE", GAP, l, h), view("front", "FRONT", right, w, h));
		row(h, view("right", "RIGHT SIDE", GAP, l, h), view("rear", "REAR", right, w, h));
		row(w, view("top", "TOP", GAP, l, w), view("wheel", "WHEEL", right, t.wheel * 2, t.wheel * 2));
		if (t.car == null) {
			var second = hold + 2 * GAP;
			row(tall, view("holdLeft", "INSIDE, LEFT WALL", GAP, hold, tall), view("holdRight", "INSIDE, RIGHT WALL", second, hold, tall));
			row(HOLD_HALF * 2, view("holdFloor", "INSIDE, FLOOR", GAP, hold, HOLD_HALF * 2), view("holdTop", "INSIDE, CEILING", second, hold, HOLD_HALF * 2));
			row(DOOR_HIGH - DOOR_LOW, view("holdFront", "INSIDE, FRONT WALL", GAP, HOLD_HALF * 2, tall),
				view("doors", "INSIDE OF THE REAR DOORS", second, w, DOOR_HIGH - DOOR_LOW));
		}
		return out;
	}

	/** The sheet's size in meters. **/
	public static function sheet(t:VehicleType):{w:Float, h:Float} {
		var w = 0., h = 0.;
		for (v in views(t)) {
			w = Math.max(w, v.x + v.w + GAP);
			h = Math.max(h, v.y + v.h + GAP);
		}
		return {w: w, h: h};
	}

	/**
		Where a point lies in a view, in meters from the view's top left corner. Both sides read the right way round
		from where someone stands: the left one with the nose to the left, the right one with it to the right. The top has the
		nose to the left.
	**/
	static function within(t:VehicleType, view:String, p:Spot):{x:Float, y:Float} {
		var l = t.length / 2, w = t.width / 2;
		return switch view {
			case "left": {x: l - p.x, y: t.height - p.z};
			case "right": {x: p.x + l, y: t.height - p.z};
			case "front": {x: p.y + w, y: t.height - p.z};
			case "rear": {x: w - p.y, y: t.height - p.z};
			case "top": {x: l - p.x, y: p.y + w};
			case "holdLeft": {x: p.x - HOLD_REAR, y: HOLD_TOP - p.z};
			case "holdRight": {x: HOLD_FRONT - p.x, y: HOLD_TOP - p.z};
			case "holdFloor": {x: HOLD_FRONT - p.x, y: p.y + HOLD_HALF};
			// Seen from below.
			case "holdTop": {x: HOLD_FRONT - p.x, y: HOLD_HALF - p.y};
			case "holdFront": {x: HOLD_HALF - p.y, y: HOLD_TOP - p.z};
			case "doors": {x: p.y + w, y: DOOR_HIGH - p.z};
			default: throw 'No view called "$view"';
		}
	}

	/** The windows, as outlines in the views they show in: for telling glass from metal on the empty sheets. **/
	public static function glass(t:VehicleType):Array<{view:String, points:Array<{x:Float, y:Float}>}> {
		var out = [];
		function pane(view:String, ...points:Spot) out.push({view: view, points: [for (p in points) within(t, view, p)]});
		inline function p(x:Float, y:Float, z:Float):Spot return {x: x, y: y, z: z};
		var c = t.car;
		if (c == null) {
			for (view in ["left", "right"]) pane(view, p(2.1, 0, 1.36), p(1.62, 0, 2.2), p(1.12, 0, 2.2), p(1.12, 0, 1.36));
			pane("front", p(0, -.92, 1.36), p(0, .92, 1.36), p(0, .86, 2.22), p(0, -.86, 2.22));
			for (view in ["rear", "doors"]) for (s in [-1, 1]) pane(view, p(0, s * .18, 1.5), p(0, s * .84, 1.5), p(0, s * .84, 2.2), p(0, s * .18, 2.2));
			return out;
		}
		var gw = t.width / 2 - .04, rw = roofHalf(t), low = c.waist + .05, high = t.height - .09;
		// Along the sloping ends of the cabin.
		inline function slope(foot:Float, top:Float, z:Float) return foot + (top - foot) * (z - c.waist) / (t.height - c.waist);
		var doors = Math.max(2, Math.round((c.front - c.rear) / 1.15)), a = slope(c.cowl, c.front, high) - .1, b = slope(c.deck, c.rear, high) + .1;
		for (view in ["left", "right"]) for (i in 0...Std.int(doors)) {
			var x0 = a + (b - a) * i / doors - (i == 0 ? 0 : .04), x1 = a + (b - a) * (i + 1) / doors + (i == doors - 1 ? 0 : .04);
			var f0 = i == 0 ? slope(c.cowl, c.front, low) - .12 : x0, f1 = i == doors - 1 ? slope(c.deck, c.rear, low) + .12 : x1;
			pane(view, p(f0, 0, low), p(x0, 0, high), p(x1, 0, high), p(f1, 0, low));
		}
		for (end in [{foot: c.cowl, top: c.front}, {foot: c.deck, top: c.rear}]) {
			var f = end.foot + (end.top - end.foot) * .1, g = end.foot + (end.top - end.foot) * .92;
			pane("top", p(f, -gw + .1, 0), p(f, gw - .1, 0), p(g, rw - .06, 0), p(g, -rw + .06, 0));
		}
		return out;
	}

	static inline function roofHalf(t:VehicleType):Float return t.width / 2 - .24;

	// --- Its pieces ---

	/** Everything there is to see of a vehicle. **/
	public static function faces(t:VehicleType):Array<Face> {
		var out:Array<Face> = [], size = sheet(t), sheetViews = [for (v in views(t)) v.name => v], half = t.width / 2;
		inline function p(x:Float, y:Float, z:Float):Spot return {x: x, y: y, z: z};

		/** One piece. `at` moves its corners after they've found their place on the sheet: the van's open doors. **/
		function face(view:Null<String>, a:Spot, b:Spot, c:Spot, d:Spot, inside = false, ?at:Spot->Spot) {
			var points = [a, b, c, d], v = view == null ? null : sheetViews.get(view);
			var uv = [for (q in points) {
				if (v == null) {u: 0., v: 0.} else {
					var w = within(t, view, q);
					{u: (v.x + Math.max(.004, Math.min(v.w - .004, w.x))) / size.w, v: (v.y + Math.max(.004, Math.min(v.h - .004, w.y))) / size.h};
				}
			}];
			out.push({points: at == null ? points : points.map(at), uv: uv, view: view, inside: inside});
		}
		/** One on each side, mirrored. **/
		function sides(a:Spot, b:Spot, c:Spot, d:Spot)
			for (s in [1, -1]) face(s > 0 ? "left" : "right", p(a.x, s * a.y, a.z), p(b.x, s * b.y, b.z), p(c.x, s * c.y, c.z), p(d.x, s * d.y, d.z));
		/** Across the vehicle, from one height and width to another, in stretches of a meter or so. **/
		function across(x0:Float, z0:Float, w0:Float, x1:Float, z1:Float, w1:Float) {
			var view = Math.abs(x1 - x0) >= Math.abs(z1 - z0) ? "top" : x0 + x1 > 0 ? "front" : "rear", n = pieces(Math.sqrt((x1 - x0) * (x1 - x0) + (z1 - z0) * (z1 - z0)));
			for (i in 0...n) {
				var k = i / n, m = (i + 1) / n;
				var xa = x0 + (x1 - x0) * k, xb = x0 + (x1 - x0) * m, za = z0 + (z1 - z0) * k, zb = z0 + (z1 - z0) * m, wa = w0 + (w1 - w0) * k, wb = w0 + (w1 - w0) * m;
				face(view, p(xa, wa, za), p(xa, -wa, za), p(xb, -wb, zb), p(xb, wb, zb));
			}
		}
		/** A box on it, square to it. A plain one takes nothing from the sheet. **/
		function box(x0:Float, y0:Float, z0:Float, x1:Float, y1:Float, z1:Float, plain = false) {
			inline function side(view:Null<String>, a:Spot, b:Spot, c:Spot, d:Spot) face(plain ? null : view, a, b, c, d);
			side("top", p(x0, y0, z1), p(x1, y0, z1), p(x1, y1, z1), p(x0, y1, z1));
			side(null, p(x0, y0, z0), p(x1, y0, z0), p(x1, y1, z0), p(x0, y1, z0));
			side("front", p(x1, y0, z0), p(x1, y1, z0), p(x1, y1, z1), p(x1, y0, z1));
			side("rear", p(x0, y0, z0), p(x0, y1, z0), p(x0, y1, z1), p(x0, y0, z1));
			side("left", p(x0, y1, z0), p(x1, y1, z0), p(x1, y1, z1), p(x0, y1, z1));
			side("right", p(x0, y0, z0), p(x1, y0, z0), p(x1, y0, z1), p(x0, y0, z1));
		}
		/** The side of the body from its underside, with the wheels cut out, up to a line through `line`, nose first. **/
		function flank(line:Array<{x:Float, z:Float}>) {
			var cuts = [for (q in line) q.x], from = line[0].x, to = line[line.length - 1].x, r = t.wheel, arch = r + .08;
			for (a in t.axles) for (k in ARCH) cuts.push(a + k * arch);
			var whole = pieces(from - to);
			for (i in 1...whole) cuts.push(from + (to - from) * i / whole);
			cuts.sort((a, b) -> a > b ? -1 : a < b ? 1 : 0);
			function top(x:Float) {
				for (i in 1...line.length) if (x >= line[i].x) return line[i - 1].z + (line[i].z - line[i - 1].z) * (line[i - 1].x - x) / (line[i - 1].x - line[i].x);
				return line[line.length - 1].z;
			}
			for (i in 1...cuts.length) {
				var x0 = cuts[i - 1], x1 = cuts[i];
				if (x0 - x1 < .001) continue;
				var axle = Lambda.find(t.axles, a -> Math.abs((x0 + x1) / 2 - a) < arch);
				// On a low hood the arch stays under it.
				inline function under(x:Float) return axle == null ? CLEAR : Math.min(top(x) - .03, r + Math.sqrt(Math.max(0, arch * arch - (x - axle) * (x - axle))));
				var z0 = under(x0), z1 = under(x1);
				sides(p(x0, half, top(x0)), p(x1, half, top(x1)), p(x1, half, z1), p(x0, half, z0));
				// The inside of a wheel arch.
				if (axle != null) for (s in [1, -1]) face(null, p(x0, s * half, z0), p(x1, s * half, z1), p(x1, s * (half - .32), z1), p(x0, s * (half - .32), z0));
			}
			for (a in t.axles) for (s in [1, -1])
				face(null, p(a - arch, s * (half - .32), CLEAR), p(a + arch, s * (half - .32), CLEAR), p(a + arch, s * (half - .32), Math.min(r + arch, top(a + arch) - .03)),
					p(a - arch, s * (half - .32), Math.min(r + arch, top(a - arch) - .03)));
			// The underside runs between the wheels.
			face(null, p(from, half - .32, CLEAR), p(from, .32 - half, CLEAR), p(to, .32 - half, CLEAR), p(to, half - .32, CLEAR));
		}

		for (a in t.axles) for (s in [1, -1]) wheel(t, a, s, size, sheetViews.get("wheel"), out);
		var c = t.car;
		if (c != null) {
			var gw = half - .04, rw = roofHalf(t), h = t.height;
			flank([{x: c.nose, z: c.noseZ}, {x: c.cowl, z: c.waist}, {x: c.deck, z: c.waist}, {x: c.tail, z: c.tailZ}]);
			across(c.nose, CLEAR, half, c.nose, c.noseZ, half);
			across(c.nose, c.noseZ, half, c.cowl, c.waist, half);
			across(c.cowl, c.waist, gw, c.front, h, rw);
			across(c.front, h, rw, c.rear, h, rw);
			across(c.rear, h, rw, c.deck, c.waist, gw);
			across(c.deck, c.waist, half, c.tail, c.tailZ, half);
			across(c.tail, c.tailZ, half, c.tail, CLEAR, half);
			// The cabin's sides lean in. A narrow ledge runs along their foot.
			for (s in [1, -1]) face("top", p(c.cowl, s * gw, c.waist), p(c.deck, s * gw, c.waist), p(c.deck, s * half, c.waist), p(c.cowl, s * half, c.waist));
			sides(p(c.cowl, gw, c.waist), p(c.front, rw, h), p(c.front, gw, c.waist), p(c.cowl, gw, c.waist));
			sides(p(c.deck, gw, c.waist), p(c.rear, rw, h), p(c.rear, gw, c.waist), p(c.deck, gw, c.waist));
			var n = pieces(c.front - c.rear);
			for (i in 0...n) {
				var x0 = c.front + (c.rear - c.front) * i / n, x1 = c.front + (c.rear - c.front) * (i + 1) / n;
				sides(p(x0, rw, h), p(x1, rw, h), p(x1, gw, c.waist), p(x0, gw, c.waist));
			}
			var l = t.length / 2;
			box(c.nose, -half, .36, l, half, .56);
			box(-l, -half, .38, c.tail, half, .58);
			if (c.grille) box(c.nose - .1, -.4, .5, c.nose + .06, .4, c.noseZ + .08);
			for (s in [1, -1]) box(c.cowl - .3, s > 0 ? half - .03 : -half - .16, c.waist - .02, c.cowl - .16, s > 0 ? half + .16 : -half + .03, c.waist + .13, true);
			return out;
		}

		// The van.
		var nose = 2.9, top = t.height, w = HOLD_HALF, rear = HOLD_REAR;
		flank([{x: nose, z: 1.08}, {x: 2.3, z: 1.26}, {x: 1.72, z: 2.3}, {x: 1.42, z: 2.52}, {x: rear, z: top}]);
		across(nose, CLEAR, half, nose, 1.08, half);
		across(nose, 1.08, half, 2.3, 1.26, half);
		across(2.3, 1.26, half, 1.72, 2.3, half);
		across(1.72, 2.3, half, 1.42, 2.52, half);
		across(1.42, 2.52, half, rear, top, half);
		box(nose, -half, .34, t.length / 2, half, .58);
		box(STEP_REAR, -STEP_HALF, .12, rear, STEP_HALF, STEP_TOP);
		for (s in [1, -1]) box(1.86, s > 0 ? half - .02 : -half - .2, 1.3, 1.98, s > 0 ? half + .2 : -half + .02, 1.62, true);
		// Its open back: posts, a header and a sill round the hold.
		for (s in [1, -1]) face("rear", p(rear, s * w, CLEAR), p(rear, s * half, CLEAR), p(rear, s * half, top), p(rear, s * w, top));
		face("rear", p(rear, w, HOLD_TOP), p(rear, -w, HOLD_TOP), p(rear, -w, top), p(rear, w, top));
		face("rear", p(rear, w, CLEAR), p(rear, -w, CLEAR), p(rear, -w, HOLD_FLOOR), p(rear, w, HOLD_FLOOR));
		// What holds the step.
		face("rear", p(rear, STEP_HALF, STEP_TOP - .05), p(rear, -STEP_HALF, STEP_TOP - .05), p(rear, -STEP_HALF, CLEAR), p(rear, STEP_HALF, CLEAR));
		// The boxes over the rear wheels take a piece out of its walls and its floor.
		var box0 = t.axles[1] - t.wheel - .1, box1 = t.axles[1] + t.wheel + .1, cuts = [rear, box0, box1, (box1 + HOLD_FRONT) / 2, HOLD_FRONT];
		for (i in 1...cuts.length) {
			var x0 = cuts[i - 1], x1 = cuts[i], boxed = x0 == box0, foot = boxed ? BOX_TOP : HOLD_FLOOR, reach = boxed ? BOX_IN : w;
			for (s in [1, -1]) for (j in 0...2) {
				var z0 = foot + (HOLD_TOP - foot) * j / 2, z1 = foot + (HOLD_TOP - foot) * (j + 1) / 2;
				face(s > 0 ? "holdLeft" : "holdRight", p(x0, s * w, z0), p(x1, s * w, z0), p(x1, s * w, z1), p(x0, s * w, z1), true);
			}
			face("holdFloor", p(x0, reach, HOLD_FLOOR), p(x1, reach, HOLD_FLOOR), p(x1, -reach, HOLD_FLOOR), p(x0, -reach, HOLD_FLOOR), true);
			face("holdTop", p(x0, w, HOLD_TOP), p(x1, w, HOLD_TOP), p(x1, -w, HOLD_TOP), p(x0, -w, HOLD_TOP), true);
		}
		face("holdFront", p(HOLD_FRONT, w, HOLD_FLOOR), p(HOLD_FRONT, -w, HOLD_FLOOR), p(HOLD_FRONT, -w, HOLD_TOP), p(HOLD_FRONT, w, HOLD_TOP), true);
		for (s in [1, -1]) {
			face(s > 0 ? "holdLeft" : "holdRight", p(box0, s * BOX_IN, HOLD_FLOOR), p(box1, s * BOX_IN, HOLD_FLOOR), p(box1, s * BOX_IN, BOX_TOP), p(box0, s * BOX_IN, BOX_TOP), true);
			face("holdFloor", p(box0, s * BOX_IN, BOX_TOP), p(box1, s * BOX_IN, BOX_TOP), p(box1, s * w, BOX_TOP), p(box0, s * w, BOX_TOP), true);
			for (x in [box0, box1]) face("holdFront", p(x, s * BOX_IN, HOLD_FLOOR), p(x, s * w, HOLD_FLOOR), p(x, s * w, BOX_TOP), p(x, s * BOX_IN, BOX_TOP), true);
		}
		// Two doors that meet in the middle when they're shut. Outside, they're the middle of the rear view.
		for (s in [1, -1]) {
			var swing = q -> swung(q, s), out = rear - DOOR_THICK, a = s * half, b = 0.;
			for (j in 0...2) {
				var z0 = DOOR_LOW + (DOOR_HIGH - DOOR_LOW) * j / 2, z1 = DOOR_LOW + (DOOR_HIGH - DOOR_LOW) * (j + 1) / 2;
				face("rear", p(out, a, z0), p(out, b, z0), p(out, b, z1), p(out, a, z1), swing);
				face("doors", p(rear, a, z0), p(rear, b, z0), p(rear, b, z1), p(rear, a, z1), swing);
				for (y in [a, b]) face("rear", p(out, y, z0), p(rear, y, z0), p(rear, y, z1), p(out, y, z1), swing);
			}
			for (z in [DOOR_LOW, DOOR_HIGH]) face("rear", p(out, a, z), p(out, b, z), p(rear, b, z), p(rear, a, z), swing);
		}
		return out;
	}

	/** Where a wheel arch is cut, as parts of its radius. **/
	static final ARCH = [-1., -.87, -.5, 0, .5, .87, 1];

	static inline function pieces(length:Float):Int return Std.int(Math.max(1, Math.round(length / 1.1)));

	/** A point of a rear door (`s` is 1 for the left one), swung open round its hinge. **/
	static function swung(p:Spot, s:Int):Spot {
		var hinge = s * get("van").width / 2, c = Math.cos(SWUNG), n = Math.sin(SWUNG), x = p.x - HOLD_REAR, y = (p.y - hinge) * s;
		return {x: HOLD_REAR + x * c + y * n, y: hinge + s * (y * c - x * n), z: p.z};
	}

	static inline var SPOKES = 14;

	static function wheel(t:VehicleType, axle:Float, s:Int, size:{w:Float, h:Float}, v:SheetView, out:Array<Face>):Void {
		var r = t.wheel, outer = s * (t.width / 2 - .02), inner = s * (t.width / 2 - .25);
		inline function on(a:Float, k:Float) return {u: (v.x + r - s * r * k * Math.cos(a)) / size.w, v: (v.y + r - r * k * Math.sin(a)) / size.h};
		inline function rim(a:Float, y:Float, k = 1.):Spot return {x: axle + r * k * Math.cos(a), y: y, z: r + r * k * Math.sin(a)};
		for (i in 0...SPOKES) {
			var a = i * Math.PI * 2 / SPOKES, b = (i + 1) * Math.PI * 2 / SPOKES;
			// The hub lies a little deeper than the tire.
			out.push({points: [rim(a, outer), rim(b, outer), rim(b, outer, .66), rim(a, outer, .66)], uv: [on(a, .98), on(b, .98), on(b, .66), on(a, .66)], view: "wheel", inside: false});
			out.push({points: [rim(a, outer, .66), rim(b, outer, .66), {x: axle, y: outer - s * .05, z: r}, {x: axle, y: outer - s * .05, z: r}],
				uv: [on(a, .66), on(b, .66), on(0, 0), on(0, 0)], view: "wheel", inside: false});
			// The tread is as dark as the tire's edge.
			out.push({points: [rim(a, outer), rim(b, outer), rim(b, inner), rim(a, inner)], uv: [on(a, .98), on(b, .98), on(b, .94), on(a, .94)], view: "wheel", inside: false});
		}
	}

	// --- In the way ---

	/** What people bump into and stand on, for a vehicle whose middle is at (x, y) with its nose toward `angle`. **/
	public static function solids(t:VehicleType, x:Float, y:Float, angle:Float):Array<Block> {
		var out:Array<Block> = [];
		function part(x0:Float, y0:Float, x1:Float, y1:Float, base:Float, top:Float, walkable = false) {
			var at = placed(x, y, angle, (x0 + x1) / 2, (y0 + y1) / 2);
			out.push({x: at.x, y: at.y, angle: angle, long: (x1 - x0) / 2, wide: (y1 - y0) / 2, base: base, top: top, walkable: walkable, kind: t.id});
		}
		var l = t.length / 2, w = t.width / 2;
		if (t.car != null) {
			part(-l, -w, l, w, 0, t.height);
			return out;
		}
		part(HOLD_FRONT, -w, l, w, 0, t.height);
		for (s in [1, -1]) part(HOLD_REAR, s > 0 ? HOLD_HALF : -w, HOLD_FRONT, s > 0 ? w : -HOLD_HALF, 0, t.height);
		part(HOLD_REAR, -w, HOLD_FRONT, w, 0, HOLD_FLOOR, true);
		part(STEP_REAR, -STEP_HALF, HOLD_REAR, STEP_HALF, 0, STEP_TOP, true);
		for (s in [1, -1]) part(t.axles[1] - t.wheel - .1, s > 0 ? BOX_IN : -HOLD_HALF, t.axles[1] + t.wheel + .1, s > 0 ? HOLD_HALF : -BOX_IN, 0, BOX_TOP);
		part(HOLD_REAR, -w, HOLD_FRONT, w, HOLD_TOP, t.height);
		for (s in [1, -1]) {
			var a = swung({x: HOLD_REAR - DOOR_THICK / 2, y: s * w, z: 0}, s), b = swung({x: HOLD_REAR - DOOR_THICK / 2, y: 0, z: 0}, s);
			var at = placed(x, y, angle, (a.x + b.x) / 2, (a.y + b.y) / 2);
			out.push({x: at.x, y: at.y, angle: angle + Math.atan2(b.y - a.y, b.x - a.x), long: w / 2, wide: DOOR_THICK / 2, base: DOOR_LOW, top: DOOR_HIGH, kind: t.id});
		}
		return out;
	}

	/** The roof over a van's hold. **/
	public static function roof(t:VehicleType, x:Float, y:Float, angle:Float):Block {
		var at = placed(x, y, angle, (HOLD_REAR + HOLD_FRONT) / 2, 0);
		return {x: at.x, y: at.y, angle: angle, long: (HOLD_FRONT - HOLD_REAR) / 2, wide: t.width / 2, base: HOLD_TOP, top: t.height, kind: t.id};
	}

	/** Where a point of a vehicle is in the world. **/
	public static inline function placed(x:Float, y:Float, angle:Float, forward:Float, left:Float):{x:Float, y:Float} {
		var c = Math.cos(angle), s = Math.sin(angle);
		return {x: x + forward * c - left * s, y: y + forward * s + left * c};
	}
}
