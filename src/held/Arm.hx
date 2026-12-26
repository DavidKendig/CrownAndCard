// SPDX-License-Identifier: AGPL-3.0-or-later
package held;

/**
	The arm that carries whatever the player holds. It follows the body a
	moment late, which smooths out its stops and starts, and tells how hard the
	hand is being pushed about.
**/
class Arm {
	/** Where the hand is: ahead of the eye and to its right, in meters. **/
	static inline var AHEAD = .35;

	static inline var ASIDE = .14;

	/** Seconds the hand takes to catch up, in two stages. **/
	static inline var LATE = .16;

	/** A careful wrist takes up the rest. **/
	static inline var FELT = .12;

	/** The hardest push it passes on, in meters per second squared. The closer to it, the more the wrist gives. **/
	static inline var MOST = 4.0;

	/** How hard each step jogs the glass while walking: sideways and ahead. **/
	static inline var JOG_ASIDE = .35;

	static inline var JOG_AHEAD = .3;

	/** The hand's push in the player's own directions: right, ahead and up. **/
	public var right(default, null):Float = 0;

	public var ahead(default, null):Float = 0;
	public var up(default, null):Float = 0;

	/** How fast the hand moves to the right and up. **/
	public var driftRight(default, null):Float = 0;

	public var driftUp(default, null):Float = 0;

	var known = false;
	final at = [0., 0., 0.];
	final near = [0., 0., 0.];
	final hand = [0., 0., 0.];

	public function new() {}

	/** The body is at (x, y, z) now, facing `yaw`. `walking` (0 to 1) is how much it's in stride, and `stride` where in it, in radians. **/
	public function follow(dt:Float, x:Float, y:Float, z:Float, yaw:Float, walking = 0.0, stride = 0.0):Void {
		if (dt <= 0) return;
		var fx = Math.cos(yaw), fy = Math.sin(yaw), now = [x + fx * AHEAD + fy * ASIDE, y + fy * AHEAD - fx * ASIDE, z];
		var push = [0., 0., 0.], jump = 0.;
		for (i in 0...3) jump = Math.max(jump, Math.abs(now[i] - at[i]));
		// Being put somewhere else isn't moving there.
		if (!known || jump > 1) for (i in 0...3) near[i] = hand[i] = 0;
		else {
			var k = 1 - Math.exp(-dt / LATE);
			for (i in 0...3) {
				near[i] += ((now[i] - at[i]) / dt - near[i]) * k;
				var before = hand[i];
				hand[i] += (near[i] - hand[i]) * k;
				push[i] = (hand[i] - before) / dt * FELT;
			}
		}
		known = true;
		for (i in 0...3) at[i] = now[i];
		right = push[0] * fy - push[1] * fx;
		ahead = push[0] * fx + push[1] * fy;
		var felt = give(Math.sqrt(right * right + ahead * ahead));
		right = right * felt + walking * JOG_ASIDE * Math.sin(stride);
		ahead = ahead * felt + walking * JOG_AHEAD * Math.sin(stride * 2);
		up = push[2] * give(Math.abs(push[2]));
		driftRight = hand[0] * fy - hand[1] * fx;
		driftUp = hand[2];
	}

	/** The part of a push that reaches the glass. **/
	static inline function give(push:Float):Float return 1 / Math.sqrt(1 + push * push / (MOST * MOST));
}
