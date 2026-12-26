// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

/** Short, collision-checked stroll for the sprite spike; not the NPC schedule. */
class GuestWalkPath {
	public var x(default, null):Float;
	public var y(default, null):Float;
	public var facing(default, null):Float;

	/** Which of the walk's steps to show. **/
	public var phase(default, null):Int = 0;

	/** Steps in one round of the walk, and meters a second. **/
	public static inline var STEPS = 8;

	public static inline var SPEED = .9;

	/**
		The height of the floor the guest walks on; null for the first storey's.
		Down there the guest crosses low stages and rooms a little higher or lower,
		and only what's in the way of someone at ground level stops them.
	**/
	public final z:Null<Float>;

	final stride:Float;
	final startX:Float;
	final startY:Float;
	final endX:Float;
	final endY:Float;
	var returning = false;
	var distance = 0.0;

	/** `stride` is how far one round of steps goes, left and right. **/
	public function new(x:Float, y:Float, endX:Float, endY:Float, stride:Float = 1.48, ?z:Float) {
		this.stride = stride;
		this.z = z;
		this.x = startX = x;
		this.y = startY = y;
		this.endX = endX;
		this.endY = endY;
		facing = Math.atan2(endY - y, endX - x);
	}

	public function update(dt:Float, map:GridMap):Void {
		var dx = (returning ? startX : endX) - x;
		var dy = (returning ? startY : endY) - y;
		var remaining = Math.sqrt(dx * dx + dy * dy);
		if (remaining < 0.001) {
			returning = !returning;
			return;
		}
		var step = Math.min(remaining, Math.max(0, Math.min(dt, 0.1)) * SPEED);
		var nx = x + dx / remaining * step, ny = y + dy / remaining * step;
		if (z == null ? map.blocked(nx, ny, 0.25) && map.blocked(nx, ny, 0.25, 0) : map.blocked(nx, ny, 0.25, z)) return;
		x = nx;
		y = ny;
		facing = Math.atan2(dy, dx);
		distance += step;
		phase = Std.int(distance / stride * STEPS) % STEPS;
	}
}
