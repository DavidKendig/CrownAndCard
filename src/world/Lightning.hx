// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import rng.IRng;

enum abstract StrikeKind(Int) to Int {
	/** A bolt just past the grounds: huge, blinding, its thunder almost on top of it. **/
	var Near = 0;

	/** A bolt a kilometer or so off. **/
	var Middle = 1;

	/** Lightning that crawls along the cloud base and never lands. **/
	var Crawler = 2;

	/** Too far to see the bolt: the clouds light up from inside. **/
	var Sheet = 3;
}

/** One lightning strike: where it is, how it flickers and when its thunder lands. **/
class Strike {
	/** Seconds the bolt takes to feel its way down before the return stroke. **/
	public static inline var LEADER = .11;

	/** Meters per second, for the wait between flash and thunder. **/
	public static inline var SOUND = 343.0;

	public final kind:StrikeKind;

	/** Compass direction in radians, 0 = east, counter-clockwise. **/
	public final azimuth:Float;

	/** Height of the light's middle above the horizon, in radians. **/
	public final elevation:Float;

	/** Meters from the manor. **/
	public final distance:Float;

	/** Brightness of the first return stroke, 0–1. **/
	public final power:Float;

	/** Size of the bolt on the sky; 1 fills it from the clouds to the horizon. **/
	public final scale:Float;

	public final variant:Int;
	public final mirrored:Bool;

	/** Return strokes down the same channel. Never more than three, so no second has more than three flashes (§11.4). **/
	public final strokes:Array<{at:Float, power:Float}>;

	public function new(kind:StrikeKind, azimuth:Float, rng:IRng) {
		inline function between(a:Float, b:Float) return a + (b - a) * rng.nextFloat();
		this.kind = kind;
		this.azimuth = azimuth;
		variant = rng.below(1 << 16);
		mirrored = rng.below(2) == 0;
		switch kind {
			case Near: distance = between(120, 420); power = 1; scale = between(1.05, 1.25); elevation = between(.62, .8);
			case Middle: distance = between(600, 1700); power = between(.72, .88); scale = between(.7, .95); elevation = between(.5, .7);
			case Crawler: distance = between(900, 2100); power = between(.6, .8); scale = between(1.2, 1.5); elevation = between(.7, .9);
			case Sheet: distance = between(2200, 3400); power = between(.38, .55); scale = 0; elevation = between(.3, .55);
		}
		strokes = [{at: LEADER, power: power}];
		// Most channels are used again, a little weaker each time: the flicker of a real strike.
		var again = kind == Near ? 1 + rng.below(2) : rng.below(3), at = LEADER;
		for (i in 0...again) {
			at += between(.13, .3);
			strokes.push({at: at, power: power * between(.45, .8) * (1 - i * .2)});
		}
	}

	/** How far down the bolt has reached, 0–1. **/
	public function leader(age:Float):Float return Math.max(0, Math.min(1, age / LEADER));

	/** Light from the strike, 0–1: a spike for each stroke, over the glow the channel keeps for a moment. **/
	public function light(age:Float):Float {
		if (age < 0) return 0;
		if (age < LEADER) return power * .1 * leader(age);
		var sum = 0.;
		for (s in strokes) if (age >= s.at) {
			var t = age - s.at;
			sum = Math.max(sum, s.power * (.62 * Math.exp(-t / .05) + .38 * Math.exp(-t / .24)));
		}
		return sum < .012 ? 0 : sum;
	}

	public function over(age:Float):Bool return age > LEADER && light(age) == 0;

	/** Seconds from the first return stroke to its thunder. **/
	public var thunderDelay(get, never):Float;

	inline function get_thunderDelay():Float return distance / SOUND;
}

/** Decides when the next strike comes and what kind it is. Cosmetic, so it runs on the FX generator (§7.2). **/
class StormClock {
	/** Seconds of calm between strikes. **/
	public static inline var MIN_GAP = 10.0;

	public static inline var MAX_GAP = 28.0;

	final rng:IRng;
	var wait:Float;
	var last:Null<StrikeKind> = null;

	public function new(rng:IRng, first = 6.0) {
		this.rng = rng;
		wait = first;
	}

	/** Puts the next strike off, after one that came out of turn. **/
	public function postpone():Void wait = Math.max(wait, MIN_GAP);

	/** The kind of strike due this frame, or null. **/
	public function update(dt:Float):Null<StrikeKind> {
		wait -= dt;
		if (wait > 0) return null;
		wait = MIN_GAP + rng.nextFloat() * (MAX_GAP - MIN_GAP);
		var roll = rng.nextFloat(), kind = roll < .24 ? Near : roll < .6 ? Middle : roll < .78 ? Crawler : Sheet;
		// Two on top of the house in a row would wear thin.
		if (kind == Near && last == Near) kind = Middle;
		return last = kind;
	}
}
