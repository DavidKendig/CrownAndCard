// SPDX-License-Identifier: AGPL-3.0-or-later
package ui;

import haxe.ds.Vector;
import held.Arm;
import held.Drink;
import render.LowResView;
import render.Palette;
import render.Resolution;
import rng.Xoshiro128ss;
import world.PlayerController;

/**
	The gloved hand at the bottom of the screen (§5.6). The hand and its empty
	glass are painted; the drink in the glass is drawn here from the moving
	surface in `held.Drink`, pixel by pixel, under the painted glass.

	The hand is as big as a real one 35 cm from the eye: the glass is 9 cm wide.
	The edge of the frame cuts the sleeve off.

	Sizes and places here are in grid units. The painting comes in one size per
	render resolution, and the drink is drawn at the frame's own pixels.
**/
class PlayerHand extends h2d.Object {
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

	/** The part of the picture the drink can show in, from its top left corner. **/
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

	/** Grid units per meter at the glass. **/
	final perMeter:Float;

	/** The view looks down on the glass by this angle. **/
	final sin = RIM_TALL / RIM_HALF;

	final cos:Float;

	/** The frame pixels the drink is drawn at, `across` by `down`, and the `Resolution.version` they were made for. **/
	var pixels:hxd.Pixels;

	var across = 0;
	var down = 0;
	var version = -1;

	/** Where the line of sight through each pixel enters and leaves the bowl, in meters away from its axis. **/
	var enters:Vector<Float>;

	var leaves:Vector<Float>;

	/** The surface's height at every grid unit across, from the near side to the far one. **/
	final heights = new Vector<Float>((BOWL_W + 1) * (DEEP + 1));

	static inline var DEEP = 40;

	final texture:h3d.mat.Texture;
	final glass:h2d.Tile;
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
		super(parent);
		this.palette = palette;
		perMeter = RIM_HALF / drink.radius;
		cos = Math.sqrt(1 - sin * sin);
		texture = new h3d.mat.Texture(BOWL_W, BOWL_H, null, RGBA);
		texture.filter = Nearest;
		texture.realloc = () -> texture.uploadPixels(pixels);
		glass = h2d.Tile.fromTexture(texture);
		hand = new h2d.Object(this);
		behind = new h2d.Object(hand);
		new h2d.Bitmap(glass, hand);
		new h2d.Bitmap(painting(), hand);
		before = new h2d.Object(hand);
		look();
		for (_ in 0...BUBBLES) bubbles.push({x: 0, y: 0, z: drink.depth * rng.nextFloat(), speed: 0});
		for (b in bubbles) seed(b);
		drink.fill(Drink.POUR);
		drink.onSpill = splash;
	}

	static var painted:Null<h2d.Tile>;

	/** The hand and its glass, painted for each render resolution by tools/build_hand.py. **/
	static function painting():h2d.Tile {
		if (painted == null) painted = Resolution.tile(WIDTH, HEIGHT, (_, _) -> hxd.Res.load('sprites/player_hands_${Resolution.lines}.png').toImage().getPixels(RGBA));
		return painted;
	}

	/** Makes the drink's pixels for the render resolution, and finds the stretch of the bowl behind each. **/
	function look():Void {
		version = Resolution.version;
		across = Resolution.px(BOWL_W);
		down = Resolution.px(BOWL_H);
		pixels = hxd.Pixels.alloc(across, down, RGBA);
		if (texture.width != across || texture.height != down) texture.resize(across, down);
		glass.scaleToSize(BOWL_W, BOWL_H);
		enters = new Vector<Float>(across * down);
		leaves = new Vector<Float>(across * down);
		for (py in 0...down) for (px in 0...across) {
			var x = (middleX(px) - RIM_X) / perMeter, step = .25 / perMeter, y = -drink.radius, first = 1., last = 0.;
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
			enters[py * across + px] = first;
			leaves[py * across + px] = last;
		}
	}

	/** A frame pixel's middle in grid units. **/
	inline function middleX(px:Int):Float return (px + .5) * BOWL_W / across;

	inline function middleY(py:Int):Float return (py + .5) * BOWL_H / down;

	/** How high over the bowl's lowest point a pixel's line of sight is, `y` meters behind the axis. **/
	inline function heightAt(py:Int, y:Float):Float return drink.depth + ((RIM_Y - middleY(py)) / perMeter - y * sin) / cos;

	/**
		Moves the hand with the player and lets the drink follow. Set `visible` first.
		`motion` (0 to 1) is the head bob setting: how much the hand itself sways.
	**/
	public function update(dt:Float, width:Int, player:PlayerController, motion:Float, setDown = false):Void {
		walking += ((visible && player.isMoving ? 1 : 0) - walking) * (1 - Math.exp(-dt * 12));
		phase += dt * PACE;
		arm.follow(dt, player.x, player.y, player.feetZ, player.yaw, walking, phase);
		if (!setDown) drink.update(dt, arm.right, arm.ahead, arm.up);
		var sway = Math.sin(phase) * 5 * walking - limit(arm.driftRight * 2.5, 8);
		var bob = Math.abs(Math.cos(phase)) * 4 * walking - limit(arm.driftUp * 2.5, 5);
		hand.x = Resolution.snap(width - WIDTH + HIDDEN_X + limit(sway * motion, HIDDEN_X - 1));
		hand.y = Resolution.snap(LowResView.HEIGHT - HEIGHT + HIDDEN_Y + limit(bob * motion, HIDDEN_Y - 1));
		if (!visible) {
			while (drops.length > 0) drops.pop().dot.remove();
			return;
		}
		if (version != Resolution.version) look();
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
			var turn = Math.atan2(y, x) + (rng.nextFloat() - .5) * 1.4, rx = Math.cos(turn), ry = Math.sin(turn), size = Resolution.px(rng.below(3) == 0 ? 2 : 1) / Resolution.density;
			var dot = new h2d.Bitmap(h2d.Tile.fromColor(color(Palette.GOLD, 11 + rng.below(4))), ry > 0 ? behind : before);
			dot.width = dot.height = size;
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
			d.dot.setPosition(Resolution.snap(d.x), Resolution.snap(d.y));
			if (d.y < HEIGHT) continue;
			d.dot.remove();
			drops.splice(i, 1);
		}
	}

	inline function color(ramp:Int, step:Int):Int return palette.colors[Palette.index(ramp, step)];

	function paint():Void {
		var full = drink.volume > 0, radius = drink.radius, slice = 2 * radius / DEEP;
		if (full) for (x in 0...BOWL_W + 1) for (i in 0...DEEP + 1)
			heights[x * (DEEP + 1) + i] = drink.surface((x - RIM_X) / perMeter, i * slice - radius);
		inline function top(px:Int, y:Float):Float {
			var ax = middleX(px), ay = y / slice + DEEP / 2, x = Std.int(ax), i = Std.int(Math.max(0, Math.min(DEEP - 1, ay)));
			var j = x * (DEEP + 1) + i, k = j + DEEP + 1, left = heights[j] + (heights[j + 1] - heights[j]) * (ay - i);
			return left + (heights[k] + (heights[k + 1] - heights[k]) * (ay - i) - left) * (ax - x);
		}
		for (py in 0...down) for (px in 0...across) {
			var i = py * across + px, from = enters[i], to = leaves[i];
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
					// Steps along the line of sight, and takes the point between the two steps that the surface lies between.
					var y = from, step = 3 / perMeter, gap = -under, met = false;
					while (!met && y < to) {
						var next = Math.min(to, y + step), left = heightAt(py, next) - top(px, next);
						met = left <= 0;
						y += (next - y) * (met ? gap / Math.max(gap - left, 1e-9) : 1);
						gap = left;
					}
					if (met) {
						// Down onto the surface: bright on the crests, where it leans to the light, and where it meets the glass behind.
						var crest = top(px, y) - drink.level - drink.tiltX * (middleX(px) - RIM_X) / perMeter - drink.tiltY * y;
						var light = to - y < 1.6 / perMeter ? 14. : 12.5 + limit((drink.tiltX - drink.tiltY) * 4, 1.4) + limit(crest * perMeter * .7, 2);
						tint = color(Palette.GOLD, Std.int(Math.min(light, 15)));
						alpha = 225;
					}
				}
			}
			put(px, py, tint, alpha);
		}
		var size = Resolution.pixelScale();
		if (full) for (b in bubbles) if (b.z < drink.surface(b.x, b.y)) {
			var left = Std.int((RIM_X + b.x * perMeter) * across / BOWL_W), high = Std.int((RIM_Y - ((b.z - drink.depth) * cos + b.y * sin) * perMeter) * down / BOWL_H);
			for (py in high...high + size) for (px in left...left + size)
				if (px >= 0 && py >= 0 && px < across && py < down && enters[py * across + px] <= leaves[py * across + px]) put(px, py, color(Palette.GOLD, 15), 235);
		}
		texture.uploadPixels(pixels);
	}

	inline function put(px:Int, py:Int, rgb:Int, alpha:Int):Void pixels.setPixel(px, py, alpha << 24 | (rgb & 0xFFFFFF));
}

private typedef Bubble = {x:Float, y:Float, z:Float, speed:Float};
private typedef Drop = {dot:h2d.Bitmap, x:Float, y:Float, right:Float, down:Float};
