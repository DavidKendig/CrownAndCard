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

	/** Roughly which way it looks. Without it, away from the vehicle's middle or, inside, toward it. **/
	var out:Null<Spot>;
}

/** What else there is to say of a piece. `at` moves its corners after they've found their place on the sheet: the van's open doors. **/
typedef PieceHow = {?inside:Bool, ?at:Spot->Spot, ?out:Spot}

/** A part of a vehicle that isn't body: a window, a lamp, a gap. Its outline is in meters from the top left corner of a view. **/
typedef SheetMark = {view:String, kind:String, points:Array<{x:Float, y:Float}>}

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

	/** Null for those with a shape of their own (`world.Van` and `world.Classic`). **/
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
		{id: "classic", label: "Fifties coupe", length: Classic.LENGTH, width: Classic.WIDTH, height: Classic.HEIGHT, wheel: Classic.WHEEL, axles: Classic.AXLES, car: null},
		{id: "van", label: "Delivery van", length: Van.LENGTH, width: Van.WIDTH, height: Van.HEIGHT, wheel: Van.WHEEL, axles: Van.AXLES, car: null},
	];

	public static function get(id:String):VehicleType {
		for (t in TYPES) if (t.id == id) return t;
		throw 'No vehicle called "$id"';
	}

	/** Whether people can walk into it. **/
	public static inline function open(t:VehicleType):Bool return t.id == "van";

	/** Clear air under the body. **/
	public static inline var CLEAR = .26;

	/** Between the views on a sheet. **/
	static inline var GAP = .1;

	// --- The sheet ---

	/** The views on a type's sheet. The first one is at its top left. **/
	public static function views(t:VehicleType):Array<SheetView> {
		var out:Array<SheetView> = [], y = GAP, l = t.length, w = t.width, h = t.height, right = l + 2 * GAP, hold = Van.HOLD_FRONT - Van.HOLD_REAR, tall = Van.HOLD_TOP - Van.HOLD_FLOOR, across = Van.HOLD_HALF * 2;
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
		if (open(t)) {
			var second = hold + 2 * GAP;
			row(tall, view("holdLeft", "INSIDE, LEFT WALL", GAP, hold, tall), view("holdRight", "INSIDE, RIGHT WALL", second, hold, tall));
			row(across, view("holdFloor", "INSIDE, FLOOR", GAP, hold, across), view("holdTop", "INSIDE, CEILING", second, hold, across));
			row(Van.DOOR_HIGH - Van.DOOR_LOW, view("holdFront", "INSIDE, FRONT WALL", GAP, across, tall),
				view("doors", "INSIDE OF THE REAR DOORS", second, w, Van.DOOR_HIGH - Van.DOOR_LOW));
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
	public static function within(t:VehicleType, view:String, p:Spot):{x:Float, y:Float} {
		var l = t.length / 2, w = t.width / 2;
		return switch view {
			case "left": {x: l - p.x, y: t.height - p.z};
			case "right": {x: p.x + l, y: t.height - p.z};
			case "front": {x: p.y + w, y: t.height - p.z};
			case "rear": {x: w - p.y, y: t.height - p.z};
			case "top": {x: l - p.x, y: p.y + w};
			case "holdLeft": {x: p.x - Van.HOLD_REAR, y: Van.HOLD_TOP - p.z};
			case "holdRight": {x: Van.HOLD_FRONT - p.x, y: Van.HOLD_TOP - p.z};
			case "holdFloor": {x: Van.HOLD_FRONT - p.x, y: p.y + Van.HOLD_HALF};
			// Seen from below.
			case "holdTop": {x: Van.HOLD_FRONT - p.x, y: Van.HOLD_HALF - p.y};
			case "holdFront": {x: Van.HOLD_HALF - p.y, y: Van.HOLD_TOP - p.z};
			case "doors": {x: p.y + w, y: Van.DOOR_HIGH - p.z};
			default: throw 'No view called "$view"';
		}
	}

	/** What isn't body, in the order to paint it: for telling glass from metal on the empty sheets. **/
	public static function marks(t:VehicleType):Array<SheetMark> {
		var c = t.car, out:Array<SheetMark> = [];
		if (c == null) return open(t) ? Van.marks() : Classic.marks();
		function pane(view:String, ...points:Spot) out.push({view: view, kind: "glass", points: [for (p in points) within(t, view, p)]});
		inline function p(x:Float, y:Float, z:Float):Spot return {x: x, y: y, z: z};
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
		var b = new Pieces(t), half = t.width / 2, c = t.car;
		if (c == null) {
			if (open(t)) Van.build(b) else Classic.build(b);
			return b.faces;
		}
		b.wheels();
		inline function p(x:Float, y:Float, z:Float):Spot return {x: x, y: y, z: z};
		var gw = half - .04, rw = roofHalf(t), h = t.height;
		b.flank([{x: c.nose, z: c.noseZ}, {x: c.cowl, z: c.waist}, {x: c.deck, z: c.waist}, {x: c.tail, z: c.tailZ}]);
		b.across(c.nose, CLEAR, half, c.nose, c.noseZ, half);
		b.across(c.nose, c.noseZ, half, c.cowl, c.waist, half);
		b.across(c.cowl, c.waist, gw, c.front, h, rw);
		b.across(c.front, h, rw, c.rear, h, rw);
		b.across(c.rear, h, rw, c.deck, c.waist, gw);
		b.across(c.deck, c.waist, half, c.tail, c.tailZ, half);
		b.across(c.tail, c.tailZ, half, c.tail, CLEAR, half);
		// The cabin's sides lean in. A narrow ledge runs along their foot.
		for (s in [1, -1]) b.face("top", p(c.cowl, s * gw, c.waist), p(c.deck, s * gw, c.waist), p(c.deck, s * half, c.waist), p(c.cowl, s * half, c.waist));
		b.sides(p(c.cowl, gw, c.waist), p(c.front, rw, h), p(c.front, gw, c.waist), p(c.cowl, gw, c.waist));
		b.sides(p(c.deck, gw, c.waist), p(c.rear, rw, h), p(c.rear, gw, c.waist), p(c.deck, gw, c.waist));
		var n = Pieces.count(c.front - c.rear);
		for (i in 0...n) {
			var x0 = c.front + (c.rear - c.front) * i / n, x1 = c.front + (c.rear - c.front) * (i + 1) / n;
			b.sides(p(x0, rw, h), p(x1, rw, h), p(x1, gw, c.waist), p(x0, gw, c.waist));
		}
		var l = t.length / 2;
		b.box(c.nose, -half, .36, l, half, .56);
		b.box(-l, -half, .38, c.tail, half, .58);
		if (c.grille) b.box(c.nose - .1, -.4, .5, c.nose + .06, .4, c.noseZ + .08);
		for (s in [1, -1]) b.box(c.cowl - .3, s > 0 ? half - .03 : -half - .16, c.waist - .02, c.cowl - .16, s > 0 ? half + .16 : -half + .03, c.waist + .13, true);
		return b.faces;
	}

	// --- In the way ---

	/** What people bump into and stand on, for a vehicle whose middle is at (x, y) with its nose toward `angle`. **/
	public static function solids(t:VehicleType, x:Float, y:Float, angle:Float):Array<Block> {
		var out:Array<Block> = [];
		function part(x0:Float, y0:Float, x1:Float, y1:Float, base:Float, top:Float, walkable:Bool) {
			var at = placed(x, y, angle, (x0 + x1) / 2, (y0 + y1) / 2);
			out.push({x: at.x, y: at.y, angle: angle, long: (x1 - x0) / 2, wide: (y1 - y0) / 2, base: base, top: top, walkable: walkable, kind: t.id});
		}
		var l = t.length / 2, w = t.width / 2;
		if (!open(t)) {
			part(-l, -w, l, w, 0, t.height, false);
			return out;
		}
		Van.solids(part);
		for (d in Van.slanted()) {
			var at = placed(x, y, angle, (d.a.x + d.b.x) / 2, (d.a.y + d.b.y) / 2), dx = d.b.x - d.a.x, dy = d.b.y - d.a.y;
			out.push({x: at.x, y: at.y, angle: angle + Math.atan2(dy, dx), long: Math.sqrt(dx * dx + dy * dy) / 2, wide: d.wide, base: Van.DOOR_LOW, top: Van.DOOR_HIGH, kind: t.id});
		}
		return out;
	}

	/** The roof over a van's hold. **/
	public static function roof(t:VehicleType, x:Float, y:Float, angle:Float):Block {
		var at = placed(x, y, angle, (Van.HOLD_REAR + Van.HOLD_FRONT) / 2, 0);
		return {x: at.x, y: at.y, angle: angle, long: (Van.HOLD_FRONT - Van.HOLD_REAR) / 2, wide: t.width / 2, base: Van.HOLD_TOP, top: t.height, kind: t.id};
	}

	/** Where a point of a vehicle is in the world. **/
	public static inline function placed(x:Float, y:Float, angle:Float, forward:Float, left:Float):{x:Float, y:Float} {
		var c = Math.cos(angle), s = Math.sin(angle);
		return {x: x + forward * c - left * s, y: y + forward * s + left * c};
	}
}

/** Collects the flat pieces of a vehicle, and finds each its place on the sheet. **/
class Pieces {
	/** How much wider than its wheel a wheel arch is, unless that's said. **/
	public static inline var ARCH_GAP = .08;

	/** How deep the arches are. **/
	static inline var ARCH_DEEP = .32;

	/** Where a wheel arch is cut, as parts of its radius. **/
	static final ARCH = [-1., -.87, -.5, 0, .5, .87, 1];

	static inline var SPOKES = 14;

	public final faces:Array<Face> = [];

	final t:VehicleType;
	final size:{w:Float, h:Float};
	final views:Map<String, SheetView>;
	final half:Float;

	public function new(t:VehicleType) {
		this.t = t;
		size = Vehicles.sheet(t);
		views = [for (v in Vehicles.views(t)) v.name => v];
		half = t.width / 2;
	}

	static inline function p(x:Float, y:Float, z:Float):Spot return {x: x, y: y, z: z};

	/** Into how many pieces of a meter or so a length goes. **/
	public static inline function count(length:Float):Int return Std.int(Math.max(1, Math.round(length / 1.1)));

	/** One piece. **/
	public function face(view:Null<String>, a:Spot, b:Spot, c:Spot, d:Spot, ?how:PieceHow):Void {
		var points = [a, b, c, d], v = view == null ? null : views.get(view);
		var uv = [for (q in points) {
			if (v == null) {u: 0., v: 0.} else {
				var w = Vehicles.within(t, view, q);
				{u: (v.x + Math.max(.004, Math.min(v.w - .004, w.x))) / size.w, v: (v.y + Math.max(.004, Math.min(v.h - .004, w.y))) / size.h};
			}
		}];
		if (how == null) how = {};
		faces.push({points: how.at == null ? points : points.map(how.at), uv: uv, view: view, inside: how.inside == true, out: how.out});
	}

	/** One in the view it faces most, unless that's said. **/
	public function skin(a:Spot, b:Spot, c:Spot, d:Spot, ?view:String, ?how:PieceHow):Void {
		if (view == null) {
			var ux = c.x - a.x, uy = c.y - a.y, uz = c.z - a.z, vx = d.x - b.x, vy = d.y - b.y, vz = d.z - b.z;
			var nx = Math.abs(uy * vz - uz * vy), ny = Math.abs(uz * vx - ux * vz), nz = Math.abs(ux * vy - uy * vx);
			view = nz >= nx && nz >= ny ? "top" : ny >= nx ? (a.y + b.y + c.y + d.y > 0 ? "left" : "right") : a.x + c.x > 0 ? "front" : "rear";
		}
		face(view, a, b, c, d, how);
	}

	/** One on each side, mirrored. **/
	public function sides(a:Spot, b:Spot, c:Spot, d:Spot):Void
		for (s in [1, -1]) face(s > 0 ? "left" : "right", p(a.x, s * a.y, a.z), p(b.x, s * b.y, b.z), p(c.x, s * c.y, c.z), p(d.x, s * d.y, d.z));

	/** Across the vehicle, from one height and width to another, in stretches of a meter or so. **/
	public function across(x0:Float, z0:Float, w0:Float, x1:Float, z1:Float, w1:Float):Void {
		var view = Math.abs(x1 - x0) >= Math.abs(z1 - z0) ? "top" : x0 + x1 > 0 ? "front" : "rear", n = count(Math.sqrt((x1 - x0) * (x1 - x0) + (z1 - z0) * (z1 - z0)));
		for (i in 0...n) {
			var k = i / n, m = (i + 1) / n;
			var xa = x0 + (x1 - x0) * k, xb = x0 + (x1 - x0) * m, za = z0 + (z1 - z0) * k, zb = z0 + (z1 - z0) * m, wa = w0 + (w1 - w0) * k, wb = w0 + (w1 - w0) * m;
			face(view, p(xa, wa, za), p(xa, -wa, za), p(xb, -wb, zb), p(xb, wb, zb));
		}
	}

	/** A box on it, square to it. A plain one takes nothing from the sheet. **/
	public function box(x0:Float, y0:Float, z0:Float, x1:Float, y1:Float, z1:Float, plain = false):Void {
		inline function side(view:Null<String>, out:Spot, a:Spot, b:Spot, c:Spot, d:Spot) face(plain ? null : view, a, b, c, d, {out: out});
		side("top", p(0, 0, 1), p(x0, y0, z1), p(x1, y0, z1), p(x1, y1, z1), p(x0, y1, z1));
		side(null, p(0, 0, -1), p(x0, y0, z0), p(x1, y0, z0), p(x1, y1, z0), p(x0, y1, z0));
		side("front", p(1, 0, 0), p(x1, y0, z0), p(x1, y1, z0), p(x1, y1, z1), p(x1, y0, z1));
		side("rear", p(-1, 0, 0), p(x0, y0, z0), p(x0, y1, z0), p(x0, y1, z1), p(x0, y0, z1));
		side("left", p(0, 1, 0), p(x0, y1, z0), p(x1, y1, z0), p(x1, y1, z1), p(x0, y1, z1));
		side("right", p(0, -1, 0), p(x0, y0, z0), p(x1, y0, z0), p(x1, y0, z1), p(x0, y0, z1));
	}

	/**
		A round piece from `a` to `b`, which lie ahead of each other, this big at either end and closed at `b`. With `above`
		its upper side takes the top view and its underside is bare. Without, both take the side views.
	**/
	public function tube(a:Spot, r0:Float, b:Spot, r1:Float, sides:Int, above = true):Void {
		for (i in 0...sides) {
			var t0 = (i - .5) * Math.PI * 2 / sides, t1 = (i + .5) * Math.PI * 2 / sides, y = Math.cos(i * Math.PI * 2 / sides), z = Math.sin(i * Math.PI * 2 / sides);
			inline function rim(c:Spot, r:Float, t:Float) return p(c.x, c.y + r * Math.cos(t), c.z + r * Math.sin(t));
			face(!above || Math.abs(y) >= Math.abs(z) ? (y > 0 ? "left" : "right") : z > 0 ? "top" : null, rim(a, r0, t0), rim(a, r0, t1), rim(b, r1, t1), rim(b, r1, t0), {out: p(0, y, z)});
			face(b.x > a.x ? "front" : "rear", b, b, rim(b, r1, t0), rim(b, r1, t1), {out: p(b.x - a.x, 0, 0)});
		}
	}

	/**
		The side of the body from its underside, `clear` of the ground, with the wheels cut out, up to a line through `line`, nose
		first. It's as wide as the vehicle, or `wide` by length, and draws in by `lean` toward its foot.
		A `skirt` hangs over the rear wheels down to that height. The arches stand `gap` off the wheels.
	**/
	public function flank(line:Array<{x:Float, z:Float}>, ?wide:Float->Float, lean = 0., clear = Vehicles.CLEAR, skirt = 9., gap = ARCH_GAP):Void {
		var cuts = [for (q in line) q.x], from = line[0].x, to = line[line.length - 1].x, r = t.wheel, arch = r + gap, deep = half - ARCH_DEEP;
		for (a in t.axles) for (k in ARCH) cuts.push(a + k * arch);
		var whole = count(from - to);
		for (i in 1...whole) cuts.push(from + (to - from) * i / whole);
		cuts.sort((a, b) -> a > b ? -1 : a < b ? 1 : 0);
		function top(x:Float) {
			for (i in 1...line.length) if (x >= line[i].x) return line[i - 1].z + (line[i].z - line[i - 1].z) * (line[i - 1].x - x) / (line[i - 1].x - line[i].x);
			return line[line.length - 1].z;
		}
		inline function high(x:Float) return wide == null ? half : wide(x);
		/** Its width at a height between its foot and its top. **/
		inline function at(x:Float, z:Float) return high(x) - lean * (top(x) - z) / (top(x) - clear);
		for (i in 1...cuts.length) {
			var x0 = cuts[i - 1], x1 = cuts[i];
			if (x0 - x1 < .001) continue;
			var axle = Lambda.find(t.axles, a -> Math.abs((x0 + x1) / 2 - a) < arch);
			// On a low hood the arch stays under it.
			inline function under(x:Float) return axle == null ? clear : Math.min(axle < 0 ? Math.min(skirt, top(x) - .03) : top(x) - .03, r + Math.sqrt(Math.max(0, arch * arch - (x - axle) * (x - axle))));
			var z0 = under(x0), z1 = under(x1), y0 = at(x0, z0), y1 = at(x1, z1);
			sides(p(x0, high(x0), top(x0)), p(x1, high(x1), top(x1)), p(x1, y1, z1), p(x0, y0, z0));
			// The inside of a wheel arch.
			if (axle != null) for (s in [1, -1]) face(null, p(x0, s * y0, z0), p(x1, s * y1, z1), p(x1, s * deep, z1), p(x0, s * deep, z0), {out: p(axle - (x0 + x1) / 2, 0, r - (z0 + z1) / 2)});
		}
		for (a in t.axles) for (s in [1, -1])
			face(null, p(a - arch, s * deep, clear), p(a + arch, s * deep, clear), p(a + arch, s * deep, Math.min(r + arch, top(a + arch) - .03)), p(a - arch, s * deep, Math.min(r + arch, top(a - arch) - .03)));
		// The underside runs between the wheels.
		face(null, p(from, deep, clear), p(from, -deep, clear), p(to, -deep, clear), p(to, deep, clear));
	}

	/** All four, the front and the rear ones this far in from the vehicle's side. **/
	public function wheels(front = .02, rear = .02):Void for (a in t.axles) for (s in [1, -1]) wheel(a, s, a > 0 ? front : rear);

	function wheel(axle:Float, s:Int, inset:Float):Void {
		var r = t.wheel, v = views.get("wheel"), outer = s * (half - inset), inner = s * (half - inset - .23);
		inline function on(a:Float, k:Float) return {u: (v.x + r - s * r * k * Math.cos(a)) / size.w, v: (v.y + r - r * k * Math.sin(a)) / size.h};
		inline function rim(a:Float, y:Float, k = 1.):Spot return p(axle + r * k * Math.cos(a), y, r + r * k * Math.sin(a));
		inline function add(points:Array<Spot>, uv:Array<{u:Float, v:Float}>, out:Spot) faces.push({points: points, uv: uv, view: "wheel", inside: false, out: out});
		var side = p(0, s, 0);
		for (i in 0...SPOKES) {
			var a = i * Math.PI * 2 / SPOKES, b = (i + 1) * Math.PI * 2 / SPOKES;
			// The hub lies a little deeper than the tire.
			add([rim(a, outer), rim(b, outer), rim(b, outer, .66), rim(a, outer, .66)], [on(a, .98), on(b, .98), on(b, .66), on(a, .66)], side);
			add([rim(a, outer, .66), rim(b, outer, .66), p(axle, outer - s * .05, r), p(axle, outer - s * .05, r)], [on(a, .66), on(b, .66), on(0, 0), on(0, 0)], side);
			// The tread is as dark as the tire's edge.
			add([rim(a, outer), rim(b, outer), rim(b, inner), rim(a, inner)], [on(a, .98), on(b, .98), on(b, .94), on(a, .94)], p(Math.cos((a + b) / 2), 0, Math.sin((a + b) / 2)));
		}
	}
}
