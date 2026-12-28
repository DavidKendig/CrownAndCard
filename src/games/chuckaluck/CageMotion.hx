// SPDX-License-Identifier: AGPL-3.0-or-later
package games.chuckaluck;

/** One die in the cage: its middle, measured from the cage's waist (x right, y away from the player, z up), and how it's turned. **/
typedef CageDie = {
	var x:Float;
	var y:Float;
	var z:Float;

	/** Unit quaternion (w, x, y, z) from the die to the room. The die's own faces: 1 up its z axis, 2 along x and 3 along y; opposite faces add to 7. **/
	var q:Array<Float>;
}

/**
	The birdcage and its dice: choreography only (§7.7). The cage turns end
	over end twice, and the three dice fall through its waist as solid cubes
	would. The whole throw is worked out when it starts. Then each die gets a
	fixed turn that puts the face already drawn on top where it comes to
	rest, blended in while it tumbles, so nothing jumps.
**/
class CageMotion {
	/** Half the cage's length, its radius at the ends and at the waist, and a die's edge, in grid units. **/
	public static inline var HALF = 62.;

	public static inline var END = 42.;
	public static inline var WAIST = 21.;
	public static inline var DIE = 19.;

	/** Moments a second the throw is worked out and played back at. **/
	static inline var RATE = 240;

	/** When each half turn starts and ends. **/
	static final TURNS = [{from: 0.05, to: .85}, {from: 1.15, to: 1.95}];

	static inline var GRAVITY = 1500.;
	static inline var BOUNCE = .3;
	static inline var GRIP = .35;

	/** The dice keep this far apart, middle to middle, so none ends up on another. **/
	static inline var APART = DIE * 1.36;

	/** The shortest a throw may be, the longest it may take to settle, and how long the dice lie flat before it counts. **/
	static inline var LEAST = 2.4;

	static inline var MOST = 7.;
	static inline var STILL = .15;

	/** Seconds over which a die eases into its fixed turn, and onto its face at the end. **/
	static inline var BLEND = .8;

	static inline var LAY = .12;

	public var active(default, null) = false;
	public var elapsed(default, null) = 0.;

	/** How far the cage has turned over, toward the player. **/
	public var turn(default, null) = 0.;

	public final dice:Array<CageDie> = [];

	/** Every moment of the throw under way, a list of the dice for each. **/
	var throwPath:Array<Array<CageDie>> = [];

	public function new() rest([for (_ in 0...ChuckALuck.DICE) 1]);

	/** Lays the dice on the cage's floor showing `values`, as if they had been thrown before. **/
	public function rest(values:Array<Int>):Void {
		active = false;
		turn = 0;
		dice.resize(0);
		for (i => v in values) {
			var a = .6 + i * Math.PI * 2 / values.length, yaw = .5 + i * 1.3;
			dice.push({x: Math.cos(a) * 20, y: Math.sin(a) * 20, z: DIE / 2 - HALF, q: mul([Math.cos(yaw / 2), 0, 0, Math.sin(yaw / 2)], between(axisOf(v), [0, 0, 1]))});
		}
	}

	/** Throws the dice from where they lie, to come to rest showing `values`. `rng` only varies the throw. **/
	public function start(values:Array<Int>, rng:rng.IRng):Void {
		var bodies = [for (d in dice) new Cube(d)];
		// A nudge for each, so the same roll never falls the same way twice.
		for (b in bodies) for (i in 0...3) {
			b.v[i] += (rng.nextFloat() - .5) * 60;
			b.w[i] += (rng.nextFloat() - .5) * 14;
		}
		throwPath = [[for (b in bodies) b.pose()]];
		var step = 0, still = 0;
		while (still < STILL * RATE && step < MOST * RATE) {
			step++;
			advance(bodies, step / RATE);
			throwPath.push([for (b in bodies) b.pose()]);
			var calm = step >= LEAST * RATE;
			for (b in bodies) if (!b.lies()) calm = false;
			still = calm ? still + 1 : 0;
		}
		layFlat(values);
		elapsed = 0;
		active = true;
		show(0);
	}

	public function update(dt:Float):Void if (active) {
		elapsed += dt;
		var at = Std.int(elapsed * RATE), end = throwPath.length - 1;
		show(at < end ? at : end);
		if (at >= end) {
			active = false;
			turn = 0; // two half turns: the cage looks as it did
		}
	}

	/** Brings the dice to rest at once. **/
	public function finish():Void update(MOST + 1);

	/** The number on top of a die. **/
	public static function top(d:CageDie):Int {
		var best = 1, high = -2.;
		for (v in 1...7) {
			var z = rotate(d.q, axisOf(v))[2];
			if (z > high) {
				high = z;
				best = v;
			}
		}
		return best;
	}

	function show(at:Int):Void {
		turn = turnAt(at / RATE);
		for (i => d in throwPath[at]) dice[i] = d;
	}

	/** The cage's turn after `t` seconds: each half turn starts and ends gently. **/
	static function turnAt(t:Float):Float {
		var all = 0.;
		for (h in TURNS) {
			var s = Math.max(0, Math.min(1, (t - h.from) / (h.to - h.from)));
			all += Math.PI * s * s * (3 - 2 * s);
		}
		return all;
	}

	/** How wide the cage is at `along` its length from the waist: an hourglass. **/
	public static function radius(along:Float):Float {
		var s = Math.min(1, Math.abs(along) / HALF);
		return WAIST + (END - WAIST) * s * s * (3 - 2 * s);
	}

	/** How fast it widens there. **/
	static function flare(along:Float):Float {
		var s = Math.min(1, Math.abs(along) / HALF);
		return (along < 0 ? -1 : 1) * (END - WAIST) * 6 * s * (1 - s) / HALF;
	}

	// --- The throw ---------------------------------------------------------------

	static function advance(bodies:Array<Cube>, t:Float):Void {
		var dt = 1 / RATE, angle = turnAt(t), spin = (angle - turnAt(t - dt)) / dt;
		// The cage's own axis; it turns about x, its top coming toward the player.
		var ay = -Math.sin(angle), az = Math.cos(angle);
		for (b in bodies) {
			b.v[2] -= GRAVITY * dt;
			b.move(dt);
		}
		for (i in 0...bodies.length) for (j in i + 1...bodies.length) bodies[i].part(bodies[j], APART);
		for (b in bodies) for (cx in 0...2) for (cy in 0...2) for (cz in 0...2) {
			var r = rotate(b.q, [(cx - .5) * DIE, (cy - .5) * DIE, (cz - .5) * DIE]);
			var x = b.p[0] + r[0], y = b.p[1] + r[1], z = b.p[2] + r[2], along = y * ay + z * az;
			// The wall turns at this speed here.
			var wall = [0, -spin * z, spin * y];
			if (Math.abs(along) > HALF) {
				var side = along > 0 ? -1. : 1.;
				b.meet(r, [0, ay * side, az * side], Math.abs(along) - HALF, wall, BOUNCE, GRIP);
			}
			var ry = y - along * ay, rz = z - along * az, out = Math.sqrt(x * x + ry * ry + rz * rz), wide = radius(along);
			if (out > wide) {
				var f = flare(along), n = 1 / Math.sqrt(1 + f * f);
				b.meet(r, [-x / out * n, (-ry / out + f * ay) * n, (-rz / out + f * az) * n], (out - wide) * n, wall, BOUNCE, GRIP * .5);
			}
		}
	}

	/** Lays each die square on its lowest face and turns it so that its value ends on top. **/
	function layFlat(values:Array<Int>):Void {
		var end = throwPath.length - 1, lay = Std.int(LAY * RATE), blend = Std.int(BLEND * RATE);
		for (i => v in values) {
			var last = throwPath[end][i];
			// The die's own axis that points most nearly up.
			var up = axisOf(top(last)), tilt = between(rotate(last.q, up), [0, 0, 1]);
			var fixed = between(axisOf(v), up);
			for (at => moment in throwPath) {
				var d = moment[i];
				var q = mul(d.q, slerp([1, 0, 0, 0], fixed, ease(at / blend)));
				var down = ease((at - end + lay) / lay);
				if (down > 0) {
					q = mul(slerp([1, 0, 0, 0], tilt, down), q);
					d.z += (DIE / 2 - HALF - d.z) * down;
				}
				d.q = q;
			}
		}
	}

	static function ease(s:Float):Float {
		s = Math.max(0, Math.min(1, s));
		return s * s * (3 - 2 * s);
	}

	// --- Turning -------------------------------------------------------------------

	/** The way a die's face points on the die itself. **/
	static function axisOf(value:Int):Array<Float>
		return switch value {
			case 1: [0, 0, 1];
			case 6: [0, 0, -1];
			case 2: [1, 0, 0];
			case 5: [-1, 0, 0];
			case 3: [0, 1, 0];
			default: [0, -1, 0];
		}

	@:allow(games.chuckaluck)
	static function mul(a:Array<Float>, b:Array<Float>):Array<Float>
		return [
			a[0] * b[0] - a[1] * b[1] - a[2] * b[2] - a[3] * b[3],
			a[0] * b[1] + a[1] * b[0] + a[2] * b[3] - a[3] * b[2],
			a[0] * b[2] - a[1] * b[3] + a[2] * b[0] + a[3] * b[1],
			a[0] * b[3] + a[1] * b[2] - a[2] * b[1] + a[3] * b[0]
		];

	/** A vector turned by a quaternion. **/
	public static function rotate(q:Array<Float>, v:Array<Float>):Array<Float> {
		var w = q[0], x = q[1], y = q[2], z = q[3];
		var tx = 2 * (y * v[2] - z * v[1]), ty = 2 * (z * v[0] - x * v[2]), tz = 2 * (x * v[1] - y * v[0]);
		return [v[0] + w * tx + y * tz - z * ty, v[1] + w * ty + z * tx - x * tz, v[2] + w * tz + x * ty - y * tx];
	}

	/** The shortest turn that takes one unit vector to another. **/
	static function between(a:Array<Float>, b:Array<Float>):Array<Float> {
		var dot = a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
		// Opposite: half a turn about any axis square to it.
		if (dot < -.999999) return Math.abs(a[0]) < .5 ? unit([0, 0, -a[2], a[1]]) : unit([0, -a[1], a[0], 0]);
		return unit([1 + dot, a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]);
	}

	@:allow(games.chuckaluck)
	static function unit(q:Array<Float>):Array<Float> {
		var n = Math.sqrt(q[0] * q[0] + q[1] * q[1] + q[2] * q[2] + q[3] * q[3]);
		return [for (v in q) v / n];
	}

	static function slerp(a:Array<Float>, b:Array<Float>, t:Float):Array<Float> {
		var dot = a[0] * b[0] + a[1] * b[1] + a[2] * b[2] + a[3] * b[3], sign = dot < 0 ? -1. : 1.;
		var angle = Math.acos(Math.min(1, dot * sign));
		if (angle < 1e-4) return b;
		var ka = Math.sin((1 - t) * angle), kb = Math.sin(t * angle) * sign;
		return unit([for (i in 0...4) a[i] * ka + b[i] * kb]);
	}
}

/** A die as a solid cube of mass 1. **/
private class Cube {
	/** One over a cube's resistance to being turned, the same about every axis. **/
	static inline var EASE = 6 / (CageMotion.DIE * CageMotion.DIE);

	public final p:Array<Float>;
	public final v = [0., 0., 0.];
	public final w = [0., 0., 0.];
	public var q:Array<Float>;

	public function new(d:CageDie) {
		p = [d.x, d.y, d.z];
		q = d.q;
	}

	public function pose():CageDie return {x: p[0], y: p[1], z: p[2], q: q};

	public function move(dt:Float):Void {
		for (i in 0...3) {
			p[i] += v[i] * dt;
			w[i] *= 1 - .6 * dt;
		}
		var s = CageMotion.mul([0, w[0], w[1], w[2]], q);
		q = CageMotion.unit([for (i in 0...4) q[i] + s[i] * dt / 2]);
	}

	/** Lying on the cage's floor, hardly moving. **/
	public function lies():Bool
		return p[2] < 0 && v[0] * v[0] + v[1] * v[1] + v[2] * v[2] < 150 && w[0] * w[0] + w[1] * w[1] + w[2] * w[2] < 1.5;

	/** A corner at `r` from the middle has gone `depth` into a wall facing `n` that moves at `wall`: pushes it back out. **/
	public function meet(r:Array<Float>, n:Array<Float>, depth:Float, wall:Array<Float>, bounce:Float, grip:Float):Void {
		for (i in 0...3) p[i] += n[i] * depth * .25;
		var at = [
			v[0] + w[1] * r[2] - w[2] * r[1] - wall[0],
			v[1] + w[2] * r[0] - w[0] * r[2] - wall[1],
			v[2] + w[0] * r[1] - w[1] * r[0] - wall[2]
		];
		var into = dot(at, n);
		if (into >= 0) return;
		// Slow touches don't bounce, or the dice would never lie still.
		var push = push(r, n, -(1 + (into < -60 ? bounce : 0)) * into);
		var slide = [for (i in 0...3) at[i] - into * n[i]], speed = Math.sqrt(dot(slide, slide));
		if (speed < 1e-6) return;
		var against = [for (s in slide) -s / speed];
		push = Math.min(push * grip, stops(r, against, speed));
		impulse(r, against, push);
	}

	/** Changes the speed of the corner at `r` by `change` along `n`; returns how hard a push that took. **/
	function push(r:Array<Float>, n:Array<Float>, change:Float):Float {
		var hard = stops(r, n, change);
		impulse(r, n, hard);
		return hard;
	}

	function stops(r:Array<Float>, n:Array<Float>, change:Float):Float {
		var c = cross(r, n);
		return change / (1 + dot(c, c) * EASE);
	}

	function impulse(r:Array<Float>, n:Array<Float>, hard:Float):Void {
		var c = cross(r, n);
		for (i in 0...3) {
			v[i] += n[i] * hard;
			w[i] += c[i] * hard * EASE;
		}
	}

	/** Keeps two dice `apart`, middle to middle; they knock each other away as balls would. **/
	public function part(o:Cube, apart:Float):Void {
		var d = [for (i in 0...3) o.p[i] - p[i]], far = Math.sqrt(dot(d, d));
		if (far >= apart || far < 1e-6) return;
		var n = [for (k in d) k / far], closing = 0.;
		for (i in 0...3) closing += (o.v[i] - v[i]) * n[i];
		for (i in 0...3) {
			var back = n[i] * (apart - far) * .25, knock = closing < 0 ? n[i] * closing * .65 : 0;
			p[i] -= back;
			o.p[i] += back;
			v[i] += knock;
			o.v[i] -= knock;
		}
	}

	static inline function dot(a:Array<Float>, b:Array<Float>):Float return a[0] * b[0] + a[1] * b[1] + a[2] * b[2];

	static inline function cross(a:Array<Float>, b:Array<Float>):Array<Float>
		return [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];
}
