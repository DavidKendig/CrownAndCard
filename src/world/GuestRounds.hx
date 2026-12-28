// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import world.MapData.GuestDef;
import world.MapData.StopDef;

/** Which of a guest's sheets shows (art.SpriteArt.sheetFor). **/
enum abstract Pose(Int) {
	var Standing;
	var Walking;
	var Seated;
	var Talking;
}

/** Rows of a sheet to show one after another, each for some seconds. **/
typedef Clip = Array<{row:Int, seconds:Float}>;

private enum State {
	/** On the way to the stop. **/
	Going;

	/** There, turning the way it faces. **/
	Turning;

	Staying;
	SittingDown;
	GettingUp;
}

/**
	A guest who goes from stop to stop, over and over, and stands or sits a
	while at each. Claude greets the player with a salute and a few words
	standing, with a nod seated. Seated guests adjust a necklace or bow tie.
**/
class GuestRounds {
	/** Meters a second, and radians a second. **/
	public static inline var SPEED = .9;

	public static inline var TURN = 5.;

	/** How far in front of a chair's middle a guest stands before sitting down on it. **/
	public static inline var REACH = .38;

	/** The player is near within this many meters, and gone again beyond the second. **/
	public static inline var NEAR = 3.4;

	public static inline var GONE = 5.5;

	/** No closer to the player than this. **/
	static inline var ROOM = .75;

	/** The first two rows of the standing and seated sheets breathe. **/
	static inline var IN = 1.5;

	static inline var OUT = 1.9;

	// The standing sheet's rows from 2 on: the hand comes up (2, 3) to a salute (4), with a nod (5); both hands go to the sash (6) and tug the tunic down (7).
	static final SALUTE:Clip = [{row: 2, seconds: .1}, {row: 3, seconds: .1}, {row: 4, seconds: .75}, {row: 5, seconds: .4}, {row: 4, seconds: .35}, {row: 3, seconds: .1}, {row: 2, seconds: .13}];
	static final TIDY:Clip = [{row: 6, seconds: .35}, {row: 7, seconds: .7}, {row: 6, seconds: .2}];

	// Change mouth shapes during the open palm (2, 4) and raised finger (3, 5).
	static final TALK:Clip = [{row: 0, seconds: .12}, {row: 1, seconds: .18}, {row: 2, seconds: .12}, {row: 4, seconds: .13},
		{row: 2, seconds: .14}, {row: 4, seconds: .18}, {row: 3, seconds: .16}, {row: 5, seconds: .14}, {row: 3, seconds: .17},
		{row: 1, seconds: .16}, {row: 0, seconds: .15}];

	// The seated sheet's: halfway down (2), nearly there (3); the hand goes (4) to the mustache (5) and twirls it (6); a nod (7).
	static final SIT:Clip = [{row: 2, seconds: .26}, {row: 3, seconds: .24}];
	static final RISE:Clip = [{row: 3, seconds: .24}, {row: 2, seconds: .28}];
	static final TWIRL:Clip = [{row: 4, seconds: .15}, {row: 5, seconds: .45}, {row: 6, seconds: .3}, {row: 5, seconds: .3}, {row: 6, seconds: .55}, {row: 4, seconds: .15}];
	static final NOD:Clip = [{row: 7, seconds: .55}];

	/** Leave time for the gesture before the guest moves on. **/
	static inline var TIDY_AFTER = 5.;
	static inline var TWIRL_AFTER = 7.;

	public var x(default, null):Float;
	public var y(default, null):Float;

	/** Radians. **/
	public var facing(default, null):Float;

	public var pose(default, null):Pose = Standing;
	public var row(default, null):Int = 0;

	/** The stop being gone to or stayed at. **/
	public var stop(default, null):Int = 0;

	/** Whether the player has had their greeting since they came near. **/
	public var greeted(default, null) = false;

	final stops:Array<StopDef>;
	final regularRounds:Bool;

	/** Meters covered by one round of the walk's steps. **/
	final stride:Float;

	final walkRows:Int;
	var state = Going;
	var distance = 0.;

	/** Seconds left at this stop, and since the last clip or the start of standing or sitting. **/
	var left = 0.;

	var rest = 0.;
	var clip:Null<Clip> = null;
	var clipTime = 0.;

	public function new(guest:GuestDef, stride:Float, walkRows:Int) {
		stops = guest.stops;
		regularRounds = guest.art != "legionnaire";
		this.stride = stride;
		this.walkRows = walkRows;
		x = guest.x;
		y = guest.y;
		facing = guest.facing * Math.PI / 180;
	}

	/** The stop whose chair is taken, or -1. **/
	public function chairTaken():Int return pose == Seated ? stop : -1;

	/** Where to stand for a stop: in front of its chair, if it has one. **/
	public static function spot(s:StopDef):{x:Float, y:Float} {
		if (s.sits != true) return {x: s.x, y: s.y};
		var a = s.facing * Math.PI / 180;
		return {x: s.x + Math.cos(a) * REACH, y: s.y + Math.sin(a) * REACH};
	}

	/** `sameRoom` is whether the player is in the guest's room: they aren't noticed through a wall. **/
	public function update(dt:Float, playerX:Float, playerY:Float, sameRoom = true):Void {
		dt = Math.max(0, Math.min(dt, .1));
		if (stops.length == 0) return;
		var dx = playerX - x, dy = playerY - y, away = Math.sqrt(dx * dx + dy * dy);
		var near = sameRoom && away < NEAR;
		if (!sameRoom || away > GONE) greeted = false;
		var toPlayer = Math.atan2(dy, dx);
		rest += dt;
		if (clip != null) {
			clipTime += dt;
			if (state == Staying) left -= dt;
			if (near && (clip == SALUTE || clip == TALK)) turn(toPlayer, dt);
			if ((clip != TALK || greeted) && showClip()) return;
			if (clip == SALUTE && near && greeted) {
				pose = Talking;
				play(TALK);
				return;
			}
			if (pose == Talking) stand();
			clip = null;
			rest = 0;
			switch state {
				case SittingDown:
					state = Staying;
				case GettingUp:
					var from = spot(stops[stop]);
					x = from.x;
					y = from.y;
					pose = Standing;
					next();
				default:
			}
		}
		var s = stops[stop];
		if (!regularRounds && (pose == Standing || pose == Walking)) if (near && !greeted) {
			// Stops where they are, turns to the player and salutes.
			stand();
			if (turn(toPlayer, dt)) {
				greeted = true;
				play(SALUTE);
			}
			return;
		}
		switch state {
			case Going:
				var to = spot(s), tx = to.x - x, ty = to.y - y, far = Math.sqrt(tx * tx + ty * ty);
				if (far < .02) { // no turning about for a hair's breadth
					x = to.x;
					y = to.y;
					state = Turning;
					stand();
					return;
				}
				var way = Math.atan2(ty, tx);
				if (!turn(way, dt) && Math.cos(way - facing) < .7) {
					stand();
					return;
				}
				if (sameRoom && away < ROOM && Math.cos(toPlayer - way) > .3) {
					stand();
					return;
				}
				if (pose != Walking) distance = stride / 4; // from the passing step, the one most like standing
				var step = Math.min(far, dt * SPEED);
				x += tx / far * step;
				y += ty / far * step;
				distance += step;
				pose = Walking;
				row = Std.int(distance / stride * walkRows) % walkRows;
				if (step == far) {
					x = to.x;
					y = to.y;
				}
			case Turning:
				stand();
				if (s.seconds <= 0 && s.sits != true) next();
				else if (turn(s.facing * Math.PI / 180, dt)) {
					left = s.seconds;
					rest = 0;
					if (s.sits == true) {
						state = SittingDown;
						x = s.x;
						y = s.y;
						pose = Seated;
						play(SIT);
					} else state = Staying;
				}
			case Staying:
				left -= dt;
				breathe();
				if (pose == Standing) turn(near ? toPlayer : s.facing * Math.PI / 180, dt);
				else if (!regularRounds && near && !greeted) {
					greeted = true;
					play(NOD);
					return;
				}
				if (left <= 0) {
					if (pose == Seated) {
						state = GettingUp;
						play(RISE);
					} else next();
				} else if (!regularRounds && left > 2 && rest > (pose == Seated ? TWIRL_AFTER : TIDY_AFTER)) {
					play(pose == Seated ? TWIRL : TIDY);
				}
			default:
		}
	}

	function next():Void {
		stop = (stop + 1) % stops.length;
		state = Going;
	}

	function stand():Void {
		if (pose != Standing) rest = 0;
		pose = Standing;
		breathe();
	}

	function breathe():Void {
		if (regularRounds) row = pose == Seated ? Masquerade.seatedRow(rest + 2) : 0;
		else row = rest % (IN + OUT) < OUT ? 0 : 1;
	}

	function play(c:Clip):Void {
		clip = c;
		clipTime = 0;
		showClip();
	}

	/** Shows the clip's row for now. False when it's over. **/
	function showClip():Bool {
		var t = clipTime;
		for (c in clip) {
			if (t < c.seconds) {
				row = c.row;
				return true;
			}
			t -= c.seconds;
		}
		return false;
	}

	/** Turns the short way. True once facing there. **/
	function turn(to:Float, dt:Float):Bool {
		var d = to - facing;
		d -= Math.PI * 2 * Math.round(d / (Math.PI * 2));
		var step = TURN * dt;
		facing += d > step ? step : d < -step ? -step : d;
		return Math.abs(d) <= step;
	}

	/** What's wrong with a guest's rounds on a map, if anything: a wall or a prop in the way, or a chair of their own. **/
	public static function problem(map:GridMap, g:GuestDef):Null<{text:String, x:Float, y:Float}> {
		if (g.stops == null || g.stops.length == 0) return null;
		var z = g.z == null ? 0. : g.z, from = {x: g.x, y: g.y};
		// Once from where the guest starts, then all the way round.
		for (i in 0...g.stops.length + 1) {
			var to = spot(g.stops[i % g.stops.length]), dx = to.x - from.x, dy = to.y - from.y, n = Math.ceil(Math.sqrt(dx * dx + dy * dy) / .1);
			for (k in 0...n + 1) {
				var x = n == 0 ? to.x : from.x + dx * k / n, y = n == 0 ? to.y : from.y + dy * k / n;
				if (map.blocked(x, y, .2, z)) return {text: '${g.name} walks into something on the way to stop ${i % g.stops.length + 1}.', x: x, y: y};
				for (s in g.stops) if (s.sits == true && Math.sqrt((x - s.x) * (x - s.x) + (y - s.y) * (y - s.y)) < REACH - .08)
					return {text: '${g.name} walks through a chair on the way to stop ${i % g.stops.length + 1}.', x: x, y: y};
			}
			from = to;
		}
		return null;
	}
}
