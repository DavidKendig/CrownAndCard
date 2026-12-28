// SPDX-License-Identifier: AGPL-3.0-or-later
package ui;

import games.bigsix.BigSixMotion;
import render.Palette;
import render.Resolution;

/**
	The ballroom's Big Six wheel (§6.4), turning under its leather pointer.
	Its middle is this object's origin, and the counter hides it from `below`
	down. The painting is turned and brought to the frame's pixels and the
	palette's colors anew for every frame (`TurnedPainting`), so it stays as
	crisp as a drawn frame (§5.7), and it smears at speed instead of flickering.
**/
class BigSixWheel extends h2d.Object {
	/** In grid units. **/
	public static inline var RADIUS = 136.;

	/** The ring of stops, in parts of the radius. **/
	static inline var RING_IN = .628;

	static inline var RING_OUT = .824;

	/** How far the pointer's tip gives way to a pin. **/
	static inline var GIVE = 10.;

	public final motion = new BigSixMotion();

	/** Frames the stop under the pointer, this brightly (0 to 1). **/
	public var glow = 0.;

	final painting:TurnedPainting;
	final front:h2d.Graphics;
	final gold = [for (step in [3, 6, 9, 13]) Palette.standard().colors[Palette.index(Palette.GOLD, step)]];
	final leather = [for (step in [1, 5, 8, 11]) Palette.standard().colors[Palette.index(Palette.WOOD, step)]];

	public function new(below:Float, parent:h2d.Object) {
		super(parent);
		var shown = h2d.Tile.fromColor(0xFFFFFF);
		shown.scaleToSize(RADIUS * 2, RADIUS + below);
		shown.dx = shown.dy = -RADIUS;
		var disc = new h2d.Bitmap(shown, this);
		painting = disc.addShader(new TurnedPainting((RADIUS + below) / (RADIUS * 2)));
		front = new h2d.Graphics(this);
	}

	public function update(dt:Float):Void {
		motion.update(dt);
		painting.pose(motion.turn, motion.travel, RADIUS * 2);
		front.clear();
		if (glow > 0) frameStop();
		drawPointer();
	}

	function frameStop():Void {
		var middle = (motion.through() - .5) * BigSixMotion.STEP - Math.PI / 2, half = BigSixMotion.STEP / 2;
		front.lineStyle(2, gold[3], glow);
		var steps = 4;
		for (i in 0...steps + 1) {
			var a = middle - half + 2 * half * i / steps, r = RING_OUT * RADIUS;
			if (i == 0) front.moveTo(Math.cos(a) * r, Math.sin(a) * r) else front.lineTo(Math.cos(a) * r, Math.sin(a) * r);
		}
		for (i in 0...steps + 1) {
			var a = middle + half - 2 * half * i / steps, r = RING_IN * RADIUS;
			front.lineTo(Math.cos(a) * r, Math.sin(a) * r);
		}
		var a = middle - half;
		front.lineTo(Math.cos(a) * RING_OUT * RADIUS, Math.sin(a) * RING_OUT * RADIUS);
		front.lineStyle();
	}

	/** A leather tongue hanging over the rim from a brass arm; the pins catch it near the top, and it bends from there down. **/
	function drawPointer():Void {
		var top = -RADIUS - 6, long = 6 + RADIUS * (1 - RING_OUT) + 4, bend = Math.max(-.35, motion.bend) * GIVE;
		function tongue(color:Int, wide:Float, end:Float, shift = 0.) {
			front.beginFill(color);
			for (i in 0...13) {
				// Down one side and up the other, to a point.
				var s = (i <= 6 ? i : 12 - i) / 6, side = i < 6 ? -1 : i > 6 ? 1 : 0;
				var x = Math.pow(s, 1.5) * bend + side * wide * (s > .7 ? 1 - (s - .7) * 2.2 : 1) + shift, y = top + s * (long + end);
				if (i == 0) front.moveTo(x, y) else front.lineTo(x, y);
			}
			front.endFill();
		}
		tongue(leather[0], 5, 1.5);
		tongue(leather[1], 3.8, 0);
		tongue(leather[2], 1.5, -7, -1);
		function brass(x:Float, y:Float, w:Float, h:Float) {
			front.beginFill(gold[0]);
			front.drawRect(x, y, w, h);
			front.beginFill(gold[2]);
			front.drawRect(x + .75, y + .75, w - 1.5, h - 2.25);
			front.beginFill(gold[3]);
			front.drawRect(x + 1.5, y + .75, w - 3, .75);
			front.endFill();
		}
		brass(-3, top - 60, 6, 56);
		brass(-9, top - 6, 18, 9);
	}
}

/** Shows a round painting turned by any angle, averaged over a frame pixel (and over the way it has just turned), in the palette's colors. **/
private class TurnedPainting extends hxsl.Shader {
	static var SRC = {
		@param var painting:Sampler2D;

		/** The nearest palette color to each of 32 x 32 x 32: red across, green down, a block for each blue. **/
		@param var nearest:Sampler2D;

		@param var turn:Float;
		@param var travel:Float;

		/** The part of its height that shows, from the top. **/
		@param var shown:Float;

		/** The mip level that averages about a frame pixel. **/
		@param var level:Float;

		var calculatedUV:Vec2;
		var pixelColor:Vec4;

		function fragment() {
			var at = vec2(calculatedUV.x, calculatedUV.y * shown) * 2. - 1.;
			if (dot(at, at) > .996) discard;
			var sum = vec3(0., 0., 0.);
			for (i in 0...8) {
				var a = turn - travel * float(i) / 8.;
				var s = sin(a), c = cos(a);
				sum += painting.getLod(vec2(at.x * c + at.y * s, at.y * c - at.x * s) * .5 + .5, level).rgb;
			}
			var color = floor(sum / 8. * 31. + .5);
			pixelColor = vec4(nearest.getLod(vec2((color.b * 32. + color.r + .5) / 1024., (color.g + .5) / 32.), 0.).rgb, 1.);
		}
	}

	public function new(shown:Float) {
		super();
		this.shown = shown;
		var px = hxd.Res.load("big-six/wheel.png").toImage().getPixels();
		painting = new h3d.mat.Texture(px.width, px.height, [MipMapped]);
		painting.uploadPixels(px);
		painting.filter = Linear;
		painting.mipMap = Linear;
		nearest = colors();
	}

	public function pose(turn:Float, travel:Float, across:Float):Void {
		this.turn = turn;
		// More than a couple of stops is one even smear.
		this.travel = Math.min(travel, BigSixMotion.STEP * 2);
		// A little under a pixel, or the figures go soft.
		level = Math.max(0, Math.log(painting.width / (across * Resolution.density)) / Math.log(2) - .35);
	}

	/** Only the painting's own ramps: a blend of two of its colors shouldn't turn up as pink or olive. **/
	static function colors():h3d.mat.Texture {
		var palette = Palette.standard(), px = hxd.Pixels.alloc(1024, 32, hxd.PixelFormat.RGBA);
		var ramps = [Palette.WOOD, Palette.DARK_WOOD, Palette.RED, Palette.GOLD, Palette.FELT, Palette.NAVY, Palette.IVORY, Palette.PURPLE, Palette.NIGHT];
		for (b in 0...32) for (g in 0...32) for (r in 0...32) {
			var red = r * 255 / 31, green = g * 255 / 31, blue = b * 255 / 31, best = 0, off = Math.POSITIVE_INFINITY;
			for (ramp in ramps) {
				var i = palette.nearest(red, green, blue, Palette.index(ramp, 0), Palette.index(ramp, Palette.RAMP_STEPS)), c = palette.colors[i];
				var dr = ((c >> 16) & 255) - red, dg = ((c >> 8) & 255) - green, db = (c & 255) - blue, d = 2 * dr * dr + 4 * dg * dg + 3 * db * db;
				if (d < off) {
					off = d;
					best = c;
				}
			}
			px.setPixel(b * 32 + r, g, 0xFF000000 | best);
		}
		var texture = h3d.mat.Texture.fromPixels(px);
		texture.filter = Nearest;
		return texture;
	}
}
