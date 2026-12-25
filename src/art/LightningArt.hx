// SPDX-License-Identifier: AGPL-3.0-or-later
package art;

import haxe.io.Bytes;
import rng.IRng;

/** Draws lightning bolts and storm clouds for the sky shader. **/
class LightningArt {
	public static inline var WIDTH = 320;
	public static inline var HEIGHT = 448;

	/** Size of a bolt's picture on a plane one meter from the eye: about one texel per pixel at the default field of view. **/
	public static inline var SPAN_X = 1.0;

	public static inline var SPAN_Y = 1.4;

	public static inline var CLOUDS = 256;

	final rng:IRng;
	final heat = Bytes.alloc(WIDTH * HEIGHT);
	final reach = Bytes.alloc(WIDTH * HEIGHT);
	final order = Bytes.alloc(WIDTH * HEIGHT);

	public function new(rng:IRng) this.rng = rng;

	/** A bolt from the clouds to the ground, or one that crawls along under them. **/
	public function bolt(crawler:Bool):h3d.mat.Texture {
		heat.fill(0, heat.length, 0);
		reach.fill(0, reach.length, 255);
		order.fill(0, order.length, 0);
		if (crawler) {
			var y = HEIGHT * spread(.6, .07);
			channel(8, y, WIDTH - 8, y + HEIGHT * spread(0, .1), 0, 1, 0, 1);
		} else {
			var x = WIDTH * spread(.5, .12);
			channel(x, -6, x + WIDTH * spread(0, .2), HEIGHT + 4, 0, 1, 0, 1);
		}
		var px = hxd.Pixels.alloc(WIDTH, HEIGHT, hxd.PixelFormat.RGBA);
		for (y in 0...HEIGHT) for (x in 0...WIDTH) {
			var i = y * WIDTH + x;
			px.setPixel(x, y, 0xFF000000 | heat.get(i) << 16 | reach.get(i) << 8 | order.get(i));
		}
		var tex = h3d.mat.Texture.fromPixels(px);
		tex.filter = Nearest;
		tex.wrap = Clamp;
		return tex;
	}

	inline function spread(mid:Float, by:Float):Float return mid + (rng.nextFloat() * 2 - 1) * by;

	/** One channel of the bolt, with its own forks. `start` and `end` say when the leader passes through, 0–1. **/
	function channel(x0:Float, y0:Float, x1:Float, y1:Float, depth:Int, power:Float, start:Float, end:Float):Void {
		var points = jagged(x0, y0, x1, y1);
		var last = points.length - 1, turn = Math.atan2(y1 - y0, x1 - x0), length = Math.sqrt((x1 - x0) * (x1 - x0) + (y1 - y0) * (y1 - y0));
		for (i in 0...last) {
			var t = i / last, fade = depth == 0 ? 1. : 1 - t * .45;
			stroke(points[i], points[i + 1], depth, power * fade, start + (end - start) * t);
		}
		if (depth >= 3) return;
		var forks = depth == 0 ? 7 + rng.below(5) : depth == 1 ? 1 + rng.below(4) : rng.below(3);
		for (_ in 0...forks) {
			// Forks leave more often in the upper half, and lean the way the parent was going.
			var t = depth == 0 ? .04 + Math.pow(rng.nextFloat(), 1.3) * .8 : .15 + rng.nextFloat() * .7;
			var p = points[Std.int(t * last)];
			var angle = turn + (rng.below(2) == 0 ? -1 : 1) * (.35 + rng.nextFloat() * .75);
			var far = length * (1 - t * .6) * (depth == 0 ? .16 + rng.nextFloat() * .34 : .25 + rng.nextFloat() * .4);
			if (far < 9) continue;
			var from = start + (end - start) * t;
			channel(p.x, p.y, p.x + Math.cos(angle) * far, p.y + Math.sin(angle) * far, depth + 1, power * (depth == 0 ? .8 : .86), from,
				Math.min(1, from + far / length * (end - start)));
		}
	}

	/** A line kinked at every scale by displacing midpoints. **/
	function jagged(x0:Float, y0:Float, x1:Float, y1:Float):Array<{x:Float, y:Float}> {
		var points = [{x: x0, y: y0}, {x: x1, y: y1}];
		var length = Math.sqrt((x1 - x0) * (x1 - x0) + (y1 - y0) * (y1 - y0)), size = length;
		var nx = -(y1 - y0) / length, ny = (x1 - x0) / length, sway = length * .085;
		while (size > 3.2) {
			var next = [];
			for (i in 0...points.length - 1) {
				var a = points[i], b = points[i + 1], off = (rng.nextFloat() * 2 - 1) * sway, slip = (rng.nextFloat() - .5) * size * .22;
				next.push(a);
				next.push({x: (a.x + b.x) / 2 + nx * off - ny * slip, y: (a.y + b.y) / 2 + ny * off + nx * slip});
			}
			next.push(points[points.length - 1]);
			points = next;
			size /= 2;
			sway *= .56;
		}
		return points;
	}

	/** Paints a segment: a white-hot core and a halo that falls away from it. **/
	function stroke(a:{x:Float, y:Float}, b:{x:Float, y:Float}, depth:Int, power:Float, at:Float):Void {
		var core = [1.35, .75, .5, .4][depth], halo = [9., 4.5, 3., 2.2][depth] * power, r = Std.int(halo * 2.6) + 2;
		var dx = b.x - a.x, dy = b.y - a.y, square = dx * dx + dy * dy;
		if (square == 0) return;
		var early = Std.int(Math.max(0, Math.min(1, at)) * 250), tier = depth == 0 ? 0 : 110 + depth * 48;
		for (y in Math.floor(Math.min(a.y, b.y)) - r...Math.ceil(Math.max(a.y, b.y)) + r + 1) {
			if (y < 0 || y >= HEIGHT) continue;
			for (x in Math.floor(Math.min(a.x, b.x)) - r...Math.ceil(Math.max(a.x, b.x)) + r + 1) {
				if (x < 0 || x >= WIDTH) continue;
				var px = x + .5 - a.x, py = y + .5 - a.y, t = Math.max(0, Math.min(1, (px * dx + py * dy) / square));
				var ex = px - dx * t, ey = py - dy * t, d = Math.sqrt(ex * ex + ey * ey);
				var h = d <= core ? .8 + .2 * power : .7 * power * Math.exp(-(d - core) / halo);
				var value = Std.int(h * 255), i = y * WIDTH + x;
				if (value <= heat.get(i)) continue;
				heat.set(i, value);
				reach.set(i, early);
				order.set(i, tier);
			}
		}
	}

	/** Tiling cloud: broad banks in red, wisps in green. **/
	public function clouds():h3d.mat.Texture {
		var thick = fractal(4, 5), wisps = fractal(9, 4);
		var px = hxd.Pixels.alloc(CLOUDS, CLOUDS, hxd.PixelFormat.RGBA);
		for (i in 0...CLOUDS * CLOUDS)
			px.setPixel(i % CLOUDS, Std.int(i / CLOUDS), 0xFF000000 | Std.int(thick[i] * 255) << 16 | Std.int(wisps[i] * 255) << 8);
		var tex = h3d.mat.Texture.fromPixels(px);
		tex.filter = Nearest;
		tex.wrap = Repeat;
		return tex;
	}

	/** Tiling value noise, stretched to fill 0–1. **/
	function fractal(cells:Int, octaves:Int):Array<Float> {
		var out = [for (_ in 0...CLOUDS * CLOUDS) 0.], weight = 1., n = cells;
		for (_ in 0...octaves) {
			var grid = [for (_ in 0...n * n) rng.nextFloat()];
			for (y in 0...CLOUDS) {
				var gy = y / CLOUDS * n, y0 = Std.int(gy), fy = ease(gy - y0), y1 = (y0 + 1) % n;
				for (x in 0...CLOUDS) {
					var gx = x / CLOUDS * n, x0 = Std.int(gx), fx = ease(gx - x0), x1 = (x0 + 1) % n;
					var top = grid[y0 * n + x0] * (1 - fx) + grid[y0 * n + x1] * fx, low = grid[y1 * n + x0] * (1 - fx) + grid[y1 * n + x1] * fx;
					out[y * CLOUDS + x] += (top * (1 - fy) + low * fy) * weight;
				}
			}
			weight *= .52;
			n *= 2;
		}
		var least = Math.POSITIVE_INFINITY, most = Math.NEGATIVE_INFINITY;
		for (v in out) {
			least = Math.min(least, v);
			most = Math.max(most, v);
		}
		return [for (v in out) (v - least) / (most - least)];
	}

	static inline function ease(t:Float):Float return t * t * (3 - 2 * t);
}
