// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

/**
	A caged lift between two storeys (§4.2). The platform is a walkable prop
	whose height follows the ride, so the usual collision keeps riders on it.
	It opens east at the top. At the bottom it opens east, and north too when
	there's a room on that side.
	Anchor: the middle of its 2.6 m square platform.
**/
class Lift {
	public static inline var HALF = 1.3;
	public static inline var THICKNESS = 0.06;

	/** Meters per second. **/
	static inline var SPEED = 1.4;

	public final x:Float;
	public final y:Float;
	public final bottom:Float;
	public final top:Float;

	/** The platform's height now, and where it's heading. **/
	public var z(default, null):Float;

	public var target(default, null):Float;
	public var moving(get, never):Bool;

	final platform:GridMap.Prop;

	/** Doors that open while the platform is at their floor. **/
	public final gates:Array<{prop:GridMap.Prop, floor:Float}> = [];

	/** Lattice that never opens, where the shaft has no landing. **/
	public final screens:Array<{prop:GridMap.Prop, floor:Float}> = [];

	public function new(map:GridMap, x:Float, y:Float, bottom:Float, top:Float) {
		this.x = x;
		this.y = y;
		this.bottom = bottom;
		this.top = top;
		z = target = bottom;
		platform = {x0: x - HALF, y0: y - HALF, x1: x + HALF, y1: y + HALF, baseZ: bottom, height: bottom + THICKNESS, topTex: "brass", sideTex: "brass",
			walkable: true, hidden: true, kind: "lift"};
		map.props.push(platform);
		// Behind a wall it needs no way out.
		var north = opensNorth = Lambda.exists(map.stackAt(Math.floor(x), Math.floor(y + HALF + .5)), s -> Math.abs(s.floorZ - bottom) < GridMap.STEP);
		for (floor in [bottom, top]) {
			gates.push(lattice(map, x + HALF, y - HALF, x + HALF + .1, y + HALF, floor));
			(floor == bottom && north ? gates : screens).push(lattice(map, x - HALF, y + HALF, x + HALF, y + HALF + .1, floor));
		}
		// The upper landing starts at the next cell, so a sill reaches out to it from the platform's edge.
		var edge = x + HALF, landing = Math.ceil(edge - .001);
		if (top > bottom && landing - edge > .001) map.props.push({x0: edge, y0: y - HALF, x1: landing, y1: y + HALF, baseZ: top - .12, height: top + .01,
			topTex: "brass", sideTex: "tableWood", walkable: true});
		place();
	}

	function lattice(map:GridMap, x0:Float, y0:Float, x1:Float, y1:Float, floor:Float):{prop:GridMap.Prop, floor:Float} {
		var p:GridMap.Prop = {x0: x0, y0: y0, x1: x1, y1: y1, baseZ: floor, height: floor + 2, topTex: "brass", sideTex: "brass", hidden: true, kind: "liftGate"};
		map.props.push(p);
		return {prop: p, floor: floor};
	}

	inline function get_moving():Bool return z != target;

	/** Whether someone is standing on the platform. **/
	public function carries(px:Float, py:Float, pz:Float):Bool
		return Math.abs(px - x) < HALF && Math.abs(py - y) < HALF && Math.abs(pz - z) < .5;

	/** Whether it opens to the north at the bottom. **/
	public final opensNorth:Bool;

	/** The landing someone is waiting at, close enough to press the call button (or at the bottom of the empty shaft). **/
	public function callableFrom(px:Float, py:Float, pz:Float):Null<Float> {
		if (carries(px, py, pz)) return null;
		var east = px > x - HALF && px < x + HALF + 1.3 && Math.abs(py - y) < HALF + .4;
		var north = opensNorth && py > y - HALF && py < y + HALF + 1.3 && Math.abs(px - x) < HALF + .4;
		if (Math.abs(pz - bottom) < .5 && (east || north)) return bottom;
		if (Math.abs(pz - top) < .5 && east) return top;
		return null;
	}

	/** Sends the platform to a storey. **/
	public function send(to:Float):Void {
		target = to;
		place();
	}

	/** Rides to the other storey. **/
	public function ride():Void send(z > (bottom + top) / 2 ? bottom : top);

	/** Moves the platform; returns how far it went, for whoever rides it. **/
	public function update(dt:Float):Float {
		if (z == target) return 0;
		var step = SPEED * dt, before = z;
		z = Math.abs(target - z) <= step ? target : z + (target > z ? step : -step);
		place();
		return z - before;
	}

	function place():Void {
		platform.baseZ = z;
		platform.height = z + THICKNESS;
		for (g in gates) g.prop.solid = moving || g.floor != z;
	}
}
