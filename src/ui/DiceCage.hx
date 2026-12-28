// SPDX-License-Identifier: AGPL-3.0-or-later
package ui;

import games.chuckaluck.CageMotion;
import render.Palette;
import render.Resolution;

/**
	The chuck-a-luck birdcage (§6.4): a brass hourglass of wires between two
	plates, hung by its waist on a stand, with the dice inside. It turns over
	in depth, so it's drawn from its shape for every frame, at the frame's own
	pixels and in the palette's colors, each pixel keeping what's nearest.
**/
class DiceCage extends h2d.Bitmap {
	/** The picture's size in grid units, and where the cage's waist is in it. **/
	public static inline var WIDTH = 140;

	public static inline var HEIGHT = 170;
	static inline var WAIST_X = 70;
	static inline var WAIST_Y = 79;

	/** The cage is seen from a little above. **/
	static final LOW = Math.cos(.42);

	static final HIGH = Math.sin(.42);

	/** Toward the light, on the screen: right, up and out of it. **/
	static final LIGHT = [-.47, .6, .65];

	static inline var WIRES = 12;
	static inline var POST = 54.;
	static inline var FLOOR = -81.;

	public final motion = new CageMotion();

	final colors = Palette.standard().colors;
	var version = -1;
	var wide = 0;
	var high = 0;

	/** Frame pixels to a grid unit. **/
	var fine = 1.;
	var ink:haxe.io.Bytes;
	var depth:haxe.ds.Vector<Float>;

	/** The stand by itself, which every frame starts from. **/
	var standInk:haxe.io.Bytes;

	var standDepth:haxe.ds.Vector<Float>;

	public function new(parent:h2d.Object) super(null, parent);

	/** Moves the throw on and shows it. **/
	public function update(dt:Float):Void {
		var moving = motion.active;
		motion.update(dt);
		if (moving || version != Resolution.version) paint();
	}

	/** Brings the dice to rest at once. **/
	public function finish():Void if (motion.active) {
		motion.finish();
		paint();
	}

	/** Draws the cage as it stands. **/
	function paint():Void {
		if (version != Resolution.version) {
			version = Resolution.version;
			fine = Resolution.density;
			wide = Resolution.px(WIDTH);
			high = Resolution.px(HEIGHT);
			ink = haxe.io.Bytes.alloc(wide * high * 4);
			depth = new haxe.ds.Vector(wide * high);
			for (i in 0...depth.length) depth[i] = -1e9;
			stand();
			standInk = ink.sub(0, ink.length);
			standDepth = depth.copy();
			if (tile == null) {
				var texture = new h3d.mat.Texture(wide, high);
				texture.filter = Nearest;
				tile = h2d.Tile.fromTexture(texture);
			} else tile.getTexture().resize(wide, high);
			tile.scaleToSize(WIDTH, HEIGHT);
		}
		ink.blit(0, standInk, 0, ink.length);
		haxe.ds.Vector.blit(standDepth, 0, depth, 0, depth.length);
		cage(motion.turn);
		for (d in motion.dice) die(d);
		tile.getTexture().uploadPixels(new hxd.Pixels(wide, high, ink, hxd.PixelFormat.RGBA));
	}

	// --- What stands there -----------------------------------------------------------

	function stand():Void {
		// The mahogany foot, its top edged in brass.
		for (py in 0...high) for (px in 0...wide) {
			var x = (px + .5) / fine - WAIST_X, up = WAIST_Y - (py + .5) / fine;
			for (layer in 0...8) {
				var z = FLOOR - layer, y = (up - z * LOW) / HIGH, r = Math.pow(Math.abs(x) / 63, 4) + Math.pow(Math.abs(y) / 20, 4);
				if (r > 1) continue;
				var grain = Math.sin(y * 1.7 + Math.sin(x * .07) * 2.2) * .8;
				dot(px, py, (z * HIGH - y * LOW) * fine, layer > 0 ? Palette.index(Palette.WOOD, layer < 2 ? 7 : 3) : r > .8 ? Palette.index(Palette.GOLD, 9) : Palette.index(Palette.WOOD, Math.round(5 + grain)));
				break;
			}
		}
		for (side in [-1, 1]) {
			var x = side * POST, z = FLOOR;
			// A turned post, with collars, and a ball on top of the bearing.
			while (z < 0) {
				var s = (z - FLOOR) / -FLOOR;
				ball(x, 0, z, s < .06 ? 5 : s < .1 ? 3.4 : Math.abs(s - .5) < .025 ? 4 : Math.abs(s - .5) < .1 ? 3.2 : s > .92 ? 4 : 2.3);
				z += .4;
			}
			ball(x, 0, 0, 5);
			ball(x, 0, 7.5, 3.4);
		}
	}

	function cage(turn:Float):Void {
		var sin = Math.sin(turn), cos = Math.cos(turn), half = CageMotion.HALF, step = .75 / fine;
		/** A brass bead at a place on the cage: `along` its length from the waist, `out` from its middle. **/
		inline function bead(along:Float, x:Float, y:Float, r:Float) ball(x, y * cos - along * sin, y * sin + along * cos, r);
		for (side in [-1, 1]) plate(side * half, sin, cos, side);
		for (i in 0...WIRES) {
			var a = (i + .5) * Math.PI * 2 / WIRES, ca = Math.cos(a), sa = Math.sin(a), h = -half;
			while (h < half) {
				var r = CageMotion.radius(h);
				bead(h, ca * r, sa * r, 1.05);
				h += step;
			}
		}
		for (ring in [{at: half, r: 2.4}, {at: half * .52, r: 1.05}, {at: 0., r: 2.6}, {at: -half * .52, r: 1.05}, {at: -half, r: 2.4}]) {
			var r = CageMotion.radius(ring.at), n = Math.ceil(r * Math.PI * 2 / step);
			for (i in 0...n) bead(ring.at, Math.cos(i / n * Math.PI * 2) * r, Math.sin(i / n * Math.PI * 2) * r, ring.r);
		}
		// The axle through the bearings, and the crank that turns it.
		var x = CageMotion.WAIST;
		while (x < POST + 7) {
			ball(x, 0, 0, 1.9);
			if (x < POST) ball(-x, 0, 0, 1.9);
			x += step;
		}
		var arm = 0.;
		while (arm < 15) {
			ball(x, -arm * sin, arm * cos, 1.4);
			arm += step;
		}
		for (i in 0...5) ball(x + i, -arm * sin, arm * cos, 3, Palette.WOOD, 4, 12);
	}

	/** One of the cage's ends: spun brass outside, red baize inside for the dice to fall on. **/
	function plate(along:Float, sin:Float, cos:Float, side:Int):Void {
		// Its middle, the way it faces, and how much it faces the player.
		var my = -along * sin, mz = along * cos, ny = -side * sin, nz = side * cos, facing = nz * HIGH - ny * LOW, r = CageMotion.END;
		if (Math.abs(facing) < .02) return;
		var up = my * HIGH + mz * LOW, near = mz * HIGH - my * LOW;
		var outside = facing > 0, light = Math.abs(LIGHT[1] * (ny * HIGH + nz * LOW) + LIGHT[2] * facing);
		for (py in clampY((WAIST_Y - up - r) * fine)...clampY((WAIST_Y - up + r) * fine + 1)) for (px in clampX((WAIST_X - r) * fine)...clampX((WAIST_X + r) * fine + 1)) {
			var x = (px + .5) / fine - WAIST_X, u = WAIST_Y - (py + .5) / fine - up;
			// Along the line of sight to the plate; `v` is the way across it that isn't x.
			var toward = -u * (ny * HIGH + nz * LOW) / facing, v = (u * HIGH - toward * LOW) * nz - (u * LOW + toward * HIGH) * ny;
			var out = Math.sqrt(x * x + v * v) / r;
			if (out > 1) continue;
			var shade:Float;
			if (outside) {
				var a = Math.atan2(v, x);
				shade = 4 + 4 * light + 2 * Math.cos(2 * a + 1.2);
				if (Math.abs(out - .7) < .035 || Math.abs(out - .24) < .04) shade -= 3;
				else if (out < .2) shade += 3;
				else if (out > .74 && Math.abs(((a / Math.PI * 6) % 1 + 1) % 1 - .5) < .1 && Math.abs(out - .85) < .06) shade += 4;
			} else shade = 3 + 3.4 * light * (1 - .45 * out * out);
			dot(px, py, (near + toward) * fine, Palette.index(outside ? Palette.GOLD : Palette.RED, step16(shade)));
		}
	}

	// --- Dice --------------------------------------------------------------------------

	/** Where the pips are on each face, in thirds of it from the middle. **/
	static final PIPS:Array<Array<{x:Int, y:Int}>> = [
		[], [{x: 0, y: 0}], [{x: -1, y: -1}, {x: 1, y: 1}], [{x: -1, y: -1}, {x: 0, y: 0}, {x: 1, y: 1}],
		[{x: -1, y: -1}, {x: 1, y: -1}, {x: -1, y: 1}, {x: 1, y: 1}], [{x: -1, y: -1}, {x: 1, y: -1}, {x: 0, y: 0}, {x: -1, y: 1}, {x: 1, y: 1}],
		[{x: -1, y: -1}, {x: -1, y: 0}, {x: -1, y: 1}, {x: 1, y: -1}, {x: 1, y: 0}, {x: 1, y: 1}]
	];

	function die(d:CageDie):Void {
		var axes = [for (a in [[1., 0., 0.], [0., 1., 0.], [0., 0., 1.]]) CageMotion.rotate(d.q, a)];
		// Values up each axis and down it (CageDie.q).
		for (i in 0...3) for (side in [1, -1]) {
			var n = [for (k in axes[i]) k * side], value = side > 0 ? [2, 3, 1][i] : [5, 4, 6][i];
			if (n[2] * HIGH - n[1] * LOW > .01) face(d, n, axes[(i + 1) % 3], axes[(i + 2) % 3], value);
		}
	}

	function face(d:CageDie, n:Array<Float>, a:Array<Float>, b:Array<Float>, value:Int):Void {
		var size = CageMotion.DIE, half = size / 2;
		var x = d.x + n[0] * half, y = d.y + n[1] * half, z = d.z + n[2] * half;
		var up = y * HIGH + z * LOW, near = z * HIGH - y * LOW;
		var aUp = a[1] * HIGH + a[2] * LOW, bUp = b[1] * HIGH + b[2] * LOW, aNear = a[2] * HIGH - a[1] * LOW, bNear = b[2] * HIGH - b[1] * LOW;
		var area = a[0] * bUp - b[0] * aUp;
		if (Math.abs(area) < .02) return;
		var light = LIGHT[0] * n[0] + LIGHT[1] * (n[1] * HIGH + n[2] * LOW) + LIGHT[2] * (n[2] * HIGH - n[1] * LOW);
		var ivory = Palette.index(Palette.IVORY, step16(8 + 7 * light)), edge = ivory - 2, pip = Palette.index(Palette.NIGHT, 1);
		var reachX = (Math.abs(a[0]) + Math.abs(b[0])) * half, reachY = (Math.abs(aUp) + Math.abs(bUp)) * half;
		for (py in clampY((WAIST_Y - up - reachY) * fine)...clampY((WAIST_Y - up + reachY) * fine + 1))
			for (px in clampX((WAIST_X + x - reachX) * fine)...clampX((WAIST_X + x + reachX) * fine + 1)) {
				var dx = (px + .5) / fine - WAIST_X - x, du = WAIST_Y - (py + .5) / fine - up;
				var s = (dx * bUp - du * b[0]) / area / size, t = (du * a[0] - dx * aUp) / area / size;
				var ds = Math.abs(s) - .36, dt = Math.abs(t) - .36;
				if (ds > .14 || dt > .14 || (ds > 0 && dt > 0 && ds * ds + dt * dt > .0196)) continue;
				var color = ds > .09 || dt > .09 ? edge : ivory;
				for (p in PIPS[value]) {
					var ps = s - p.x * .25, pt = t - p.y * .25;
					if (ps * ps + pt * pt < .0121) color = pip;
				}
				dot(px, py, (near + (s * aNear + t * bNear) * size) * fine, color);
			}
	}

	// --- Pixels ------------------------------------------------------------------------

	/** A polished ball at (x, y, z) from the waist: strung close together, they make the wires. **/
	function ball(x:Float, y:Float, z:Float, r:Float, ramp = Palette.GOLD, dark = 2, bright = 14):Void {
		var cx = (WAIST_X + x) * fine, cy = (WAIST_Y - y * HIGH - z * LOW) * fine, near = (z * HIGH - y * LOW) * fine;
		r *= fine;
		for (py in clampY(cy - r)...clampY(cy + r + 1)) for (px in clampX(cx - r)...clampX(cx + r + 1)) {
			var dx = (px + .5 - cx) / r, dy = (cy - py - .5) / r, flat = dx * dx + dy * dy;
			if (flat > 1) continue;
			var out = Math.sqrt(1 - flat), light = Math.max(0, dx * LIGHT[0] + dy * LIGHT[1] + out * LIGHT[2]);
			dot(px, py, near + out * r, Palette.index(ramp, Std.int(dark + (bright - dark + .99) * light * light)));
		}
	}

	/** Colors a pixel unless something nearer is there. **/
	inline function dot(px:Int, py:Int, near:Float, index:Int):Void {
		var i = py * wide + px;
		if (near > depth[i]) {
			depth[i] = near;
			var c = colors[index];
			ink.setInt32(i * 4, 0xFF000000 | ((c & 255) << 16) | (c & 0xFF00) | ((c >> 16) & 255));
		}
	}

	static inline function step16(v:Float):Int return Std.int(Math.max(0, Math.min(15, Math.round(v))));

	inline function clampX(v:Float):Int return Std.int(Math.max(0, Math.min(wide, v)));

	inline function clampY(v:Float):Int return Std.int(Math.max(0, Math.min(high, v)));
}
