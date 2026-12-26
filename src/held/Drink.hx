// SPDX-License-Identifier: AGPL-3.0-or-later
package held;

import haxe.ds.Vector;

/**
	The drink in a round glass (§5.6), in meters and seconds. Its surface is a
	grid of heights that waves cross and bounce around in, so it leans when the
	glass speeds up, sloshes when it stops, settles, and spills over the rim.
	Nothing here draws: `ui.PlayerHand` does.

	In the glass, x runs right, y away from the holder, and z up from the
	lowest point of the bowl.
**/
class Drink {
	/** Cells across the surface. **/
	public static inline var CELLS = 20;

	/** How full a glass is poured: full enough to look it, and low enough for a walk. **/
	public static inline var POUR = .5;

	static inline var GRAVITY = 9.81;
	static inline var STEP = 1 / 240;

	/** How fast waves die down: a sway loses about two thirds of its height in a second. **/
	static inline var DAMPING = 2.2;

	/** Smooths out ripples as small as a cell. **/
	static inline var SMOOTHING = .02;

	/** The first sway of a round pool fits this many radians across its radius. **/
	static inline var SWAY = 1.841;

	/** The bowl's rim. **/
	public final radius:Float;

	public final depth:Float;

	/** A full glass, in cubic meters. **/
	public final capacity:Float;

	/** What's left in it. **/
	public var volume(default, null):Float = 0;

	/** How high the drink stands when it's still, and how wide it is there. **/
	public var level(default, null):Float = 0;

	public var spread(default, null):Float = 0;

	/** The slope of the whole surface to the right and away. **/
	public var tiltX(default, null):Float = 0;

	public var tiltY(default, null):Float = 0;

	/** Told of each spill: how much, and which way over the rim (a unit vector). **/
	public var onSpill:(amount:Float, x:Float, y:Float) -> Void = (_, _, _) -> {};

	/** The bowl's radius at even heights, from its lowest point to the rim. **/
	final profile:Array<Float>;

	/** What the bowl holds up to each of those heights. **/
	final holds:Array<Float>;

	/** Height over `level` and its speed, for cells across the surface. **/
	final height = new Vector<Float>(CELLS * CELLS);

	final speed = new Vector<Float>(CELLS * CELLS);
	final pull = new Vector<Float>(CELLS * CELLS);

	/** What the heights add to the lean of the whole surface. Reaches one cell past the glass, so it can be read up to the edge. **/
	final ripple = new Vector<Float>(CELLS * CELLS);

	/** The cells inside the round surface, and whether each is at the glass. **/
	final wet:Array<Int> = [];

	final isWet = new Vector<Bool>(CELLS * CELLS);
	final edge = new Vector<Bool>(CELLS * CELLS);

	/** The cells just outside the round surface, each with the ones inside that touch it. **/
	final halo:Array<{cell:Int, inside:Array<Int>}> = [];

	/** How high the bowl is under each cell, with the cells spread out to the rim. **/
	final bowl = new Vector<Float>(CELLS * CELLS);

	/** How far a leaning surface has to come down to hold the same drink. **/
	var sunk = 0.0;
	var spare = 0.0;

	/** A glass `depth` deep, with its inside radius at even heights from the bottom to the rim. **/
	public function new(profile:Array<Float>, depth:Float) {
		this.profile = profile;
		this.depth = depth;
		radius = profile[profile.length - 1];
		holds = [0];
		var slice = depth / (profile.length - 1);
		for (i in 1...profile.length) {
			var a = profile[i - 1], b = profile[i];
			holds.push(holds[i - 1] + Math.PI * slice * (a * a + a * b + b * b) / 3);
		}
		capacity = holds[holds.length - 1];
		for (i in 0...CELLS * CELLS) {
			var x = across(i % CELLS), y = across(Std.int(i / CELLS));
			isWet[i] = x * x + y * y <= 1;
			height[i] = speed[i] = pull[i] = ripple[i] = 0;
			if (isWet[i]) wet.push(i);
			var out = Math.sqrt(x * x + y * y) * radius, z = 0.;
			while (z < depth && radiusAt(z) < out) z += depth / 200;
			bowl[i] = z;
		}
		for (i in wet) {
			var cx = i % CELLS, cy = Std.int(i / CELLS);
			edge[i] = !inside(cx - 1, cy) || !inside(cx + 1, cy) || !inside(cx, cy - 1) || !inside(cx, cy + 1);
		}
		for (i in 0...CELLS * CELLS) if (!isWet[i]) {
			var cx = i % CELLS, cy = Std.int(i / CELLS);
			var touching = [for (y in cy - 1...cy + 2) for (x in cx - 1...cx + 2) if (inside(x, y)) y * CELLS + x];
			if (touching.length > 0) halo.push({cell: i, inside: touching});
		}
	}

	/** The coupe painted in res/sprites/player_hands_*.png: 9 cm across. tools/build_hand.py measures its shape. **/
	public static function coupe():Drink {
		var radius = .045;
		return new Drink([for (r in [0, .303, .581, .748, .84, .902, .945, .974, 1]) r * radius], .748 * radius);
	}

	/** A cell's middle, from -1 to 1. **/
	static inline function across(cell:Int):Float return (cell + .5) * 2 / CELLS - 1;

	inline function inside(cx:Int, cy:Int):Bool return cx >= 0 && cy >= 0 && cx < CELLS && cy < CELLS && isWet[cy * CELLS + cx];

	/** The inside radius of the bowl at a height. **/
	public function radiusAt(z:Float):Float {
		var at = Math.max(0, Math.min(1, z / depth)) * (profile.length - 1), i = Std.int(Math.min(profile.length - 2, at));
		return profile[i] + (profile[i + 1] - profile[i]) * (at - i);
	}

	/** Pours in part of a full glass (0 to 1), up to the rim. **/
	public function fill(part:Float):Void setVolume(volume + capacity * part);

	/** Takes out part of a full glass; returns how much of one there was to take. **/
	public function sip(part:Float):Float {
		var taken = Math.min(volume, capacity * part);
		setVolume(volume - taken);
		return taken / capacity;
	}

	/** How full the glass is, from 0 to 1. **/
	public inline function fullness():Float return volume / capacity;

	function setVolume(v:Float):Void {
		volume = Math.max(0, Math.min(capacity, v));
		var i = 1;
		while (i < holds.length - 1 && holds[i] < volume) i++;
		// Halving finds the height inside a slice, whose sides are straight.
		var slice = depth / (profile.length - 1), lo = 0., hi = 1., a = profile[i - 1];
		for (_ in 0...30) {
			var t = (lo + hi) / 2, b = a + (profile[i] - a) * t;
			if (holds[i - 1] + Math.PI * slice * t * (a * a + a * b + b * b) / 3 < volume) lo = t else hi = t;
		}
		level = (i - 1 + lo) * slice;
		var was = spread;
		spread = Math.max(1e-4, radiusAt(level));
		// Waves keep their slope when the surface gets narrower or wider, and are gone when the glass is empty.
		var keep = volume > 0 && was > 0 ? spread / was : 0;
		if (keep != 1) for (i in wet) {
			height[i] *= keep;
			speed[i] *= keep;
		}
		measure();
	}

	/** Lets time pass while the glass speeds up by (ax, ay, az) meters per second squared. **/
	public function update(dt:Float, ax:Float, ay:Float, az = 0.0):Void {
		spare = Math.min(.1, spare + dt);
		if (volume <= 0) {
			spare = 0;
			return;
		}
		var lost = 0., lostX = 0., lostY = 0.;
		while (spare >= STEP) {
			spare -= STEP;
			step(ax, ay, Math.max(2, GRAVITY + az));
			// Whatever stands above the rim is gone.
			var cell = 2 * spread / CELLS;
			for (i in wet) if (edge[i]) {
				var over = level + height[i] - depth;
				if (over <= 0) continue;
				height[i] -= over;
				if (speed[i] > 0) speed[i] = 0;
				lost += over * cell * cell;
				lostX += over * across(i % CELLS);
				lostY += over * across(Std.int(i / CELLS));
			}
			if (lost > 0) center();
		}
		if (lost > 0) {
			lost = Math.min(lost, volume);
			setVolume(volume - lost);
			var length = Math.sqrt(lostX * lostX + lostY * lostY);
			onSpill(lost, length < 1e-9 ? 0 : lostX / length, length < 1e-9 ? -1 : lostY / length);
		}
		measure();
	}

	/** One step of waves in a pool that leans against its own acceleration. No drink crosses the glass, so none is made or lost. **/
	function step(ax:Float, ay:Float, g:Float):Void {
		var cell = 2 * spread / CELLS, k = SWAY / spread;
		// Waves in a pool this shallow or this deep travel as fast as its first sway does.
		var deep = volume / (Math.PI * spread * spread), reach = Math.min(tanh(k * deep) / k * STEP * STEP / (cell * cell) * g, .2) / STEP / g;
		for (i in wet) {
			var cx = i % CELLS, cy = Std.int(i / CELLS), push = 0., drag = 0.;
			inline function from(x:Int, y:Int) if (inside(x, y)) {
				var j = y * CELLS + x;
				push += g * (height[j] - height[i]) + (ax * (x - cx) + ay * (y - cy)) * cell;
				drag += speed[j] - speed[i];
			}
			from(cx - 1, cy);
			from(cx + 1, cy);
			from(cx, cy - 1);
			from(cx, cy + 1);
			pull[i] = push * reach + drag * SMOOTHING;
		}
		var keep = 1 - DAMPING * STEP;
		for (i in wet) {
			speed[i] = (speed[i] + pull[i]) * keep;
			height[i] += speed[i] * STEP;
		}
	}

	static inline function tanh(x:Float):Float {
		var e = Math.exp(-2 * x);
		return (1 - e) / (1 + e);
	}

	/** Keeps the heights measured from the drink's own level, which neither rises nor sinks by itself. **/
	function center():Void {
		var high = 0., fast = 0.;
		for (i in wet) {
			high += height[i];
			fast += speed[i];
		}
		high /= wet.length;
		fast /= wet.length;
		for (i in wet) {
			height[i] -= high;
			speed[i] -= fast;
		}
	}

	function measure():Void {
		var sx = 0., sy = 0., n = 0.;
		for (i in wet) {
			var x = across(i % CELLS), y = across(Std.int(i / CELLS));
			sx += height[i] * x;
			sy += height[i] * y;
			n += x * x;
		}
		tiltX = sx / n / spread;
		tiltY = sy / n / spread;
		for (i in wet) ripple[i] = height[i] - (tiltX * across(i % CELLS) + tiltY * across(Std.int(i / CELLS))) * spread;
		for (h in halo) {
			var sum = 0.;
			for (i in h.inside) sum += ripple[i];
			ripple[h.cell] = sum / h.inside.length;
		}
		sink();
	}

	/**
		A leaning surface reaches further up one side of the bowl than it goes
		down the other. Lowers it until the glass holds no more than it should.
	**/
	function sink():Void {
		sunk = 0;
		if (volume <= 0 || Math.abs(tiltX) + Math.abs(tiltY) < 1e-3) return;
		var should = 0.;
		for (i in wet) should += Math.max(0, level - bowl[i]);
		for (_ in 0...6) {
			var holds = 0., under = 0;
			for (i in wet) {
				var deep = Math.min(depth, surface(across(i % CELLS) * radius, across(Std.int(i / CELLS)) * radius)) - bowl[i];
				if (deep <= 0) continue;
				holds += deep;
				under++;
			}
			if (under == 0 || holds <= should) break;
			sunk += (holds - should) / under;
		}
	}

	/** How high the drink stands at a point: the lean of the whole surface, plus the ripples on it. **/
	public function surface(x:Float, y:Float):Float {
		var gx = (x / spread + 1) * CELLS / 2 - .5, gy = (y / spread + 1) * CELLS / 2 - .5;
		var ix = Math.floor(gx), iy = Math.floor(gy), sum = 0.;
		for (j in 0...2) for (i in 0...2) {
			if (ix + i < 0 || iy + j < 0 || ix + i >= CELLS || iy + j >= CELLS) continue;
			sum += (i == 0 ? 1 - gx + ix : gx - ix) * (j == 0 ? 1 - gy + iy : gy - iy) * ripple[(iy + j) * CELLS + ix + i];
		}
		return level - sunk + tiltX * x + tiltY * y + sum;
	}
}
