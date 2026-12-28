// SPDX-License-Identifier: AGPL-3.0-or-later
package games.bigsix;

/**
	How the Big Six wheel turns: choreography only, toward a stop that's
	already drawn (§7.7). The attendant pulls the wheel round, it runs down
	as its pins drag at the leather pointer, and it comes to rest with the
	chosen stop under the pointer.
**/
class BigSixMotion {
	/** Seconds from the pull to rest. **/
	public static inline var DURATION = 7.0;

	/** The turn from one stop to the next. **/
	public static final STEP = Math.PI * 2 / BigSix.WHEEL.length;

	/** Where in a stop the pointer may come to rest, 0 where it comes in and 1 where it goes out: clear of the pins at either end. **/
	public static inline var FIRST_REST = .14;

	public static inline var LAST_REST = .82;

	/** From here to the end of a stop, the next pin is pushing the pointer. **/
	static inline var CATCH = .86;

	/** How long the pull takes, and how sharply the wheel slows afterward. **/
	static inline var PULL = .5;

	static inline var DRAG = 2.3;

	public var active(default, null) = false;
	public var elapsed(default, null) = 0.;

	/** How far the wheel has turned clockwise since the Crown stood squarely under the pointer. **/
	public var turn(default, null) = 0.;

	/** How far it turned in the last update, for its blur. **/
	public var travel(default, null) = 0.;

	/** How far the pointer is bent the way the wheel turns: 1 as a pin slips past, below 0 as it springs back. **/
	public var bend(default, null) = 0.;

	var origin = 0.;
	var speed = 0.;
	var sinceFlick = 10.;

	public function new() {}

	/** Sets the wheel off toward `stop`, to rest `place` of the way through it (FIRST_REST to LAST_REST). **/
	public function start(stop:Int, place:Float):Void {
		var full = Math.PI * 2;
		origin = turn %= full;
		// Turning clockwise brings the stops up in falling order.
		var target = (place - .5 - stop) * STEP;
		var distance = (target - origin) % full;
		if (distance < 0) distance += full;
		distance += full * 3;
		speed = distance / (PULL / 2 + (DURATION - PULL) / DRAG);
		elapsed = 0;
		active = true;
	}

	public function update(dt:Float):Void {
		var before = turn, passed = pins(turn);
		if (active) {
			elapsed = Math.min(DURATION, elapsed + dt);
			turn = origin + covered(elapsed);
			if (elapsed >= DURATION) active = false;
		}
		travel = turn - before;
		sinceFlick = pins(turn) > passed ? 0 : sinceFlick + dt;
		var push = (through() - CATCH) / (1 - CATCH), spring = Math.exp(-13 * sinceFlick) * Math.cos(36 * sinceFlick);
		bend = push > 0 ? Math.max(push, spring) : spring;
	}

	/** Brings the wheel to rest at once. **/
	public function finish():Void if (active) {
		update(DURATION);
		travel = 0;
		sinceFlick = 10;
		bend = 0;
	}

	/** The stop under the pointer. **/
	public function under():Int {
		var n = BigSix.WHEEL.length;
		return ((-pins(turn)) % n + n) % n;
	}

	/** How far through that stop the pointer is, 0 to 1. **/
	public function through():Float return turn / STEP + .5 - pins(turn);

	/** Pins that have passed the pointer. **/
	static function pins(turn:Float):Int return Math.floor(turn / STEP + .5);

	function covered(t:Float):Float {
		if (t < PULL) return speed * t * t / (2 * PULL);
		var left = DURATION - PULL;
		return speed * (PULL / 2 + left / DRAG * (1 - Math.pow(1 - (t - PULL) / left, DRAG)));
	}
}
