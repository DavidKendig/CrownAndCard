// SPDX-License-Identifier: AGPL-3.0-or-later
package ui;

import haxe.ds.Vector;
import held.Arm;
import held.Drink;
import render.LowResView;
import render.Palette;
import rng.Xoshiro128ss;
import world.PlayerController;

/**
	The gloved hand at the bottom of the screen (§5.6). The hand and its empty
	glass are painted; the drink in the glass is drawn here from the moving
	surface in `held.Drink`, pixel by pixel, under the painted glass.

	The hand is as big as a real one 35 cm from the eye: the glass is 9 cm wide.
	It's cut off at the edge of the picture, which can have black bars around it.
**/
class PlayerHand extends h2d.Mask {
	static inline var WIDTH = 223;
	static inline var HEIGHT = 173;

	/** How much of the sleeve hangs off the screen, so its cut end never sways into view. **/
	static inline var HIDDEN_X = 14;

	static inline var HIDDEN_Y = 12;

	/** The painted rim's middle, and half its width and height (from tools/build_hand.py). **/
	static inline var RIM_X = 41.0;

	static inline var RIM_Y = 12.4;
	static inline var RIM_HALF = 41.0;
	static inline var RIM_TALL = 11.3;

	/** The part of the picture the drink can show in. **/
	static inline var BOWL_W = 82;

	static inline var BOWL_H = 45;

	/** Steps a second, in radians: the pace the hand sways at. **/
	static inline var PACE = 6.2;

	static inline var BUBBLES = 16;
	static inline var DROPS = 24;

	/** How much of a full glass makes one drop. **/
	static inline var DROP = 1 / 1000;

	public final drink = Drink.coupe();

	final arm = new Arm();
	final palette:Palette;
	final rng = new Xoshiro128ss(613, 90, 4417, 2025);

	/** Pixels per meter at the glass. **/
	final perMeter:Float;

	/** The view looks down on the glass by this angle. **/
	final sin = RIM_TALL / RIM_HALF;

	final cos:Float;

	/** Where the line of sight through each pixel enters and leaves the bowl, in meters away from its axis. **/
	final enters = new Vector<Float>(BOWL_W * BOWL_H);

	final leaves = new Vector<Float>(BOWL_W * BOWL_H);

	/** The surface's height under each column of pixels, from the near side to the far one. **/
	final heights = new Vector<Float>(BOWL_W * (DEEP + 1));

	static inline var DEEP = 40;

	final pixels = hxd.Pixels.alloc(BOWL_W, BOWL_H, RGBA);
	final texture:h3d.mat.Texture;
	final bubbles:Array<Bubble> = [];
	final drops:Array<Drop> = [];
	final hand:h2d.Object;
	final behind:h2d.Object;
	final before:h2d.Object;
	var phase = 0.;
	var walking = 0.;

	/** Spilled, but not enough for a drop yet. **/
	var over = 0.;

	public function new(palette:Palette, ?parent:h2d.Object) {
		super(LowResView.WIDE, LowResView.HEIGHT, parent);
		this.palette = palette;
		perMeter = RIM_HALF / drink.radius;
		cos = Math.sqrt(1 - sin * sin);
		texture = new h3d.mat.Texture(BOWL_W, BOWL_H, null, RGBA);
		texture.realloc = () -> texture.uploadPixels(pixels);
		hand = new h2d.Object(this);
		behind = new h2d.Object(hand);
		new h2d.Bitmap(h2d.Tile.fromTexture(texture), hand);
		new h2d.Bitmap(hxd.Res.load("sprites/player_hands.png").toTile(), hand);
		before = new h2d.Object(hand);
		look();
		for (_ in 0...BUBBLES) bubbles.push({x: 0, y: 0, z: drink.depth * rng.nextFloat(), speed: 0});
		for (b in bubbles) seed(b);
		drink.fill(Drink.POUR);
		drink.onSpill = splash;
	}

	/** Finds the stretch of the bowl behind each pixel. **/
	function look():Void {
		for (py in 0...BOWL_H) for (px in 0...BOWL_W) {
			var x = (px + .5 - RIM_X) / perMeter, step = .25 / perMeter, y = -drink.radius, first = 1., last = 0.;
			while (y <= drink.radius) {
				var z = heightAt(py, y);
				if (z <= drink.depth && z >= 0) {
					var r = drink.radiusAt(z);
					if (x * x + y * y <= r * r) {
						if (first > last) first = y;
						last = y;
					}
				}
				y += step;
			}
			enters[py * BOWL_W + px] = first;
			leaves[py * BOWL_W + px] = last;
		}
	}

	/** How high over the bowl's lowest point a pixel's line of sight is, `y` meters behind the axis. **/
	inline function heightAt(py:Int, y:Float):Float return drink.depth + ((RIM_Y - py - .5) / perMeter - y * sin) / cos;

	/**
		Moves the hand with the player and lets the drink follow. Set `visible` first.
		`motion` (0 to 1) is the head bob setting: how much the hand itself sways.
	**/
	public function update(dt:Float, width:Int, player:PlayerController, motion:Float, setDown = false):Void {
		this.width = width;
		walking += ((visible && player.isMoving ? 1 : 0) - walking) * (1 - Math.exp(-dt * 12));
		phase += dt * PACE;
		arm.follow(dt, player.x, player.y, player.feetZ, player.yaw, walking, phase);
		if (!setDown) drink.update(dt, arm.right, arm.ahead, arm.up);
		var sway = Math.sin(phase) * 5 * walking - limit(arm.driftRight * 2.5, 8);
		var bob = Math.abs(Math.cos(phase)) * 4 * walking - limit(arm.driftUp * 2.5, 5);
		hand.x = width - WIDTH + HIDDEN_X + Math.round(limit(sway * motion, HIDDEN_X - 1));
		hand.y = LowResView.HEIGHT - HEIGHT + HIDDEN_Y + Math.round(limit(bob * motion, HIDDEN_Y - 1));
		if (!visible) {
			while (drops.length > 0) drops.pop().dot.remove();
			return;
		}
		rise(dt);
		fall(dt);
		paint();
	}

	static inline function limit(v:Float, most:Float):Float return Math.max(-most, Math.min(most, v));

	/** A bubble starts from one of a few spots low in the glass. **/
	function seed(b:Bubble):Void {
		var spot = rng.below(5), turn = spot * 2.4, out = .15 + spot * .11;
		b.x = Math.cos(turn) * out * drink.radius;
		b.y = Math.sin(turn) * out * drink.radius;
		b.speed = .012 + .014 * rng.nextFloat();
	}

	function rise(dt:Float):Void {
		for (b in bubbles) {
			b.z += b.speed * dt;
			if (b.z < drink.surface(b.x, b.y)) continue;
			seed(b);
			b.z = 0;
			while (b.z < drink.depth && drink.radiusAt(b.z) * drink.radiusAt(b.z) < b.x * b.x + b.y * b.y) b.z += .001;
		}
	}

	/** Drops fly off the rim where the drink went over it. **/
	function splash(amount:Float, x:Float, y:Float):Void {
		over += amount / drink.capacity;
		while (over >= DROP) {
			over -= DROP;
			if (!visible || drops.length >= DROPS) continue;
			var turn = Math.atan2(y, x) + (rng.nextFloat() - .5) * 1.4, rx = Math.cos(turn), ry = Math.sin(turn), size = rng.below(3) == 0 ? 2 : 1;
			var dot = new h2d.Bitmap(h2d.Tile.fromColor(color(Palette.GOLD, 11 + rng.below(4)), size, size), ry > 0 ? behind : before);
			var out = (.1 + .35 * rng.nextFloat()) * perMeter;
			drops.push({dot: dot, x: RIM_X + rx * RIM_HALF, y: RIM_Y - ry * RIM_TALL, right: rx * out, down: -(.1 + .4 * rng.nextFloat()) * perMeter});
		}
	}

	function fall(dt:Float):Void {
		var i = drops.length;
		while (i-- > 0) {
			var d = drops[i];
			d.down += 9.81 * perMeter * dt;
			d.x += d.right * dt;
			d.y += d.down * dt;
			d.dot.setPosition(Math.round(d.x), Math.round(d.y));
			if (d.y < HEIGHT) continue;
			d.dot.remove();
			drops.splice(i, 1);
		}
	}

	inline function color(ramp:Int, step:Int):Int return palette.colors[Palette.index(ramp, step)];

	function paint():Void {
		var full = drink.volume > 0, radius = drink.radius, slice = 2 * radius / DEEP;
		if (full) for (px in 0...BOWL_W) for (i in 0...DEEP + 1)
			heights[px * (DEEP + 1) + i] = drink.surface((px + .5 - RIM_X) / perMeter, i * slice - radius);
		inline function top(px:Int, y:Float):Float {
			var at = limit(y / slice + DEEP / 2, DEEP / 2) + 0., i = Std.int(Math.max(0, Math.min(DEEP - 1, at)));
			var a = heights[px * (DEEP + 1) + i], b = heights[px * (DEEP + 1) + i + 1];
			return a + (b - a) * (at - i);
		}
		for (py in 0...BOWL_H) for (px in 0...BOWL_W) {
			var i = py * BOWL_W + px, from = enters[i], to = leaves[i];
			if (from > to) {
				put(px, py, 0, 0);
				continue;
			}
			// Clear glass, until the line of sight meets the drink.
			var tint = color(Palette.IVORY, 14), alpha = 22;
			if (full) {
				var under = top(px, from) - heightAt(py, from);
				if (under > 0) {
					// Through the side of the glass: the more drink there is behind it, the deeper its color.
					var thick = (to - from) / (2 * radius);
					tint = color(Palette.GOLD, under * perMeter < 1.3 ? 14 : 12 - Std.int(thick * 4.5));
					alpha = 215;
				} else {
					var y = from, step = 1 / perMeter;
					while (y < to && heightAt(py, y) > top(px, y)) y += step;
					if (y < to) {
						// Down onto the surface: bright on the crests, where it leans to the light, and where it meets the glass behind.
						var crest = top(px, y) - drink.level - drink.tiltX * (px + .5 - RIM_X) / perMeter - drink.tiltY * y;
						var light = to - y < 1.6 * step ? 14. : 12.5 + limit((drink.tiltX - drink.tiltY) * 4, 1.4) + limit(crest * perMeter * .7, 2);
						tint = color(Palette.GOLD, Std.int(Math.min(light, 15)));
						alpha = 225;
					}
				}
			}
			put(px, py, tint, alpha);
		}
		if (full) for (b in bubbles) {
			var px = Std.int(RIM_X + b.x * perMeter), py = Std.int(RIM_Y - ((b.z - drink.depth) * cos + b.y * sin) * perMeter);
			if (px >= 0 && py >= 0 && px < BOWL_W && py < BOWL_H && enters[py * BOWL_W + px] <= leaves[py * BOWL_W + px]
				&& b.z < drink.surface(b.x, b.y)) put(px, py, color(Palette.GOLD, 15), 235);
		}
		texture.uploadPixels(pixels);
	}

	inline function put(px:Int, py:Int, rgb:Int, alpha:Int):Void pixels.setPixel(px, py, alpha << 24 | (rgb & 0xFFFFFF));
}

private typedef Bubble = {x:Float, y:Float, z:Float, speed:Float};
private typedef Drop = {dot:h2d.Bitmap, x:Float, y:Float, right:Float, down:Float};
