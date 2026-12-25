// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import render.BuildShader.SceneLight;

/**
	Works out how much light reaches a point (§13.5). The shader handles eight
	lights, which was enough for the first manor; bigger maps bake theirs into
	the geometry through this instead. Walls and floors block it, so a lamp
	lights its own room and spills only through doorways.
**/
class LightField {
	static inline var BUCKET = 8;

	final map:GridMap;
	final buckets:Array<Array<SceneLight>>;
	final across:Int;

	public function new(map:GridMap, lights:Array<SceneLight>) {
		this.map = map;
		across = Math.ceil(map.width / BUCKET);
		var up = Math.ceil(map.height / BUCKET);
		buckets = [for (_ in 0...across * up) []];
		for (l in lights)
			for (by in 0...up) for (bx in 0...across) {
				var nx = Math.max(bx * BUCKET, Math.min(l.x, (bx + 1) * BUCKET)), ny = Math.max(by * BUCKET, Math.min(l.y, (by + 1) * BUCKET));
				if ((nx - l.x) * (nx - l.x) + (ny - l.y) * (ny - l.y) < l.radius * l.radius) buckets[by * across + bx].push(l);
			}
	}

	/** Shade levels the lights take away at a point. **/
	public function reduce(x:Float, y:Float, z:Float):Float {
		var bx = Std.int(x / BUCKET), by = Std.int(y / BUCKET);
		if (x < 0 || y < 0 || bx >= across || by * across + bx >= buckets.length) return 0;
		var sum = 0.0;
		for (l in buckets[by * across + bx]) {
			var dx = l.x - x, dy = l.y - y, dz = l.z - z, d2 = dx * dx + dy * dy + dz * dz;
			if (d2 >= l.radius * l.radius) continue;
			var d = Math.sqrt(d2);
			if (reaches(x, y, z, dx, dy, dz, d)) sum += l.power * (1 - d / l.radius);
		}
		return sum;
	}

	/** Whether nothing solid stands between a point and a light `d` away along (dx, dy, dz). **/
	function reaches(x:Float, y:Float, z:Float, dx:Float, dy:Float, dz:Float, d:Float):Bool {
		// The first stretch is skipped: points lie on walls and floors themselves.
		var t = .4;
		while (t < d - .1) {
			var k = t / d;
			if (!map.openAt(x + dx * k, y + dy * k, z + dz * k)) return false;
			t += .35; // thinner than any floor
		}
		return true;
	}
}
