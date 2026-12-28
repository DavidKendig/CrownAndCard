// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import world.GridMap.Prop;
import world.GridMap.Sector;

/** A side of the shaft that can have hatches. **/
enum abstract ShaftSide(Int) {
	var South = 0;
	var East = 1;
}

/** A hatch from the shaft into a room. **/
typedef Landing = {
	/** The height of the floor there. **/
	var floor:Float;

	var side:ShaftSide;

	/** The name of the room it leads to. **/
	var room:String;

	/** It leads to a secret room (`SecretRooms`): the hatch looks like the shaft's own paneling. **/
	var secret:Bool;

	/** How far the hatch is up: 0 shut, 1 out of the way. **/
	var up:Float;

	/** What keeps people out of the shaft while the hatch is shut, and riders in the car on its way past. **/
	var gate:Prop;
}

/**
	The kitchen's dumbwaiter (§4.2): a small wooden car in a shaft 2 m square,
	big enough to stand up in. It stops wherever a room lies against the south or
	the east side of its shaft, on any number of storeys. Only one hatch is ever
	open: the one the car last went to. A floor can have one on each side, and
	then nobody sees through the car from one room into the other.
	Anchor: the middle of the shaft.
**/
class Dumbwaiter {
	/** The shaft and the floor of the car, from the middle to each side. **/
	public static inline var HALF = 1.;

	public static inline var THICKNESS = .06;

	/** How far a hatch's sill reaches into the shaft. **/
	public static inline var SILL = .06;

	/** The height of a hatch, and the headroom a floor needs to get one. **/
	public static inline var TALL = 2.1;

	/** Meters per second. **/
	static inline var SPEED = 2.;

	/** How fast a hatch slides, in hatches per second, and how far up it lets people through. **/
	static inline var SLIDE = 2.2;

	static inline var PASSABLE = .85;

	/** How close to a hatch someone stands to call the car. Hatches can lie at the back of a doorway a meter deep. **/
	static inline var REACH = 1.9;

	public final x:Float;
	public final y:Float;

	/** Every hatch, lowest first. **/
	public final landings:Array<Landing> = [];

	/** The height of the car's floor now, and the hatch it's at or on its way to. **/
	public var z(default, null):Float;

	public var bound(default, null):Null<Landing>;
	public var moving(get, never):Bool;

	final platform:Prop;

	/**
		`start`: the floor it waits at first. `secret` tells which rooms are secret.
		Without a room beside the shaft it has no landings, and nothing is added to the map.
	**/
	public function new(map:GridMap, x:Float, y:Float, start:Float, secret:Sector->Bool) {
		this.x = x;
		this.y = y;
		for (side in [South, East]) {
			var out = outward(side), cx = Math.floor(x + out.x * (HALF + .5)), cy = Math.floor(y + out.y * (HALF + .5));
			// Out in a room there's no shaft for it to run in.
			for (s in map.stackAt(cx, cy))
				if (s != map.roomAt(x, y, s.floorZ + .1) && s.ceilZ - s.floorZ >= TALL - .001 && map.openAt(x, y, s.floorZ + .1) && map.openAt(x, y, s.floorZ + TALL - .001))
					landings.push({floor: s.floorZ, side: side, room: beyond(map, s, cx, cy, out), secret: secret(s), up: 0, gate: gate(side, s.floorZ, s.ceilZ)});
		}
		landings.sort((a, b) -> a.floor != b.floor ? Reflect.compare(a.floor, b.floor) : (cast a.side : Int) - (cast b.side : Int));
		for (l in landings) if (bound == null || !l.secret && (bound.secret || Math.abs(l.floor - start) < Math.abs(bound.floor - start))) bound = l;
		z = bound == null ? start : bound.floor;
		platform = {x0: x - HALF, y0: y - HALF, x1: x + HALF, y1: y + HALF, baseZ: z, height: z + THICKNESS, topTex: "tableWood", sideTex: "tableWood",
			walkable: true, hidden: true, kind: "dumbwaiter"};
		if (landings.length == 0) return;
		map.props.push(platform);
		for (l in landings) {
			map.props.push(l.gate);
			frame(map, l);
		}
		bound.up = 1;
		place();
	}

	static function outward(side:ShaftSide):{x:Int, y:Int} return side == South ? {x: 0, y: -1} : {x: 1, y: 0};

	/** A point in the room, `far` meters out from the middle of a hatch and `along` meters to one side. **/
	public function before(l:Landing, far:Float, along = 0.):{x:Float, y:Float} {
		var out = outward(l.side);
		return {x: x + out.x * (HALF + far) + Math.abs(out.y) * along, y: y + out.y * (HALF + far) + Math.abs(out.x) * along};
	}

	/** The name of the room behind a hatch, past the doorway if there's one. **/
	static function beyond(map:GridMap, s:Sector, cx:Int, cy:Int, out:{x:Int, y:Int}):String {
		for (n in map.stackAt(cx + out.x, cy + out.y)) if (n.floorZ == s.floorZ) return n.name;
		return s.name;
	}

	/** It's as high as the room, not the hatch: over a lower one, riders would walk off the car on its way past. **/
	function gate(side:ShaftSide, floor:Float, ceiling:Float):Prop {
		var e = HALF, t = .04;
		return side == South
			? {x0: x - e, y0: y - e - t, x1: x + e, y1: y - e + t, baseZ: floor, height: ceiling, topTex: "tableWood", sideTex: "tableWood", hidden: true, kind: "hatch"}
			: {x0: x + e - t, y0: y - e, x1: x + e + t, y1: y + e, baseZ: floor, height: ceiling, topTex: "tableWood", sideTex: "tableWood", hidden: true, kind: "hatch"};
	}

	/** The woodwork round a hatch, on the room's side: posts, a brass sill and strip, and paneling from the hatch up to the ceiling. **/
	function frame(map:GridMap, l:Landing):Void {
		var out = outward(l.side), room = map.roomAt(x + out.x * (HALF + .5), y + out.y * (HALF + .5), l.floor + .05), e = HALF;
		// `a` runs along the shaft's side and `from`, `to` lead out into the room.
		function part(a0:Float, a1:Float, from:Float, to:Float, low:Float, high:Float, tex:String, solid = false) {
			var p:Prop = l.side == South ? {x0: x + a0, y0: y - e - to, x1: x + a1, y1: y - e - from, height: high, topTex: tex, sideTex: tex}
				: {x0: x + e + from, y0: y + a0, x1: x + e + to, y1: y + a1, height: high, topTex: tex, sideTex: tex};
			p.baseZ = low;
			p.solid = solid;
			map.props.push(p);
		}
		var top = l.floor + TALL;
		// A sill in the shaft: the car's floor stops short of the hatches, to pass behind them.
		part(-e, e, -SILL, 0, l.floor - .1, l.floor + THICKNESS - .01, "tableWood");
		if (room.ceilZ > top + .02) part(-e, e, 0, .05, top, room.ceilZ, "tableWood");
		for (side in [-1, 1]) part(side < 0 ? -e : e - .07, side < 0 ? -e + .07 : e, 0, .08, l.floor, top, "tableWood");
		part(-e, e, 0, .09, top, Math.min(top + .09, room.ceilZ), "tableWood");
		// A secret room's side is plain. The others show brass.
		if (!l.secret) part(-e, e, .05, .1, top + .09, Math.min(top + .13, room.ceilZ), "brass");
	}

	inline function get_moving():Bool return bound != null && z != bound.floor;

	/** Whether someone is in the car. **/
	public function carries(px:Float, py:Float, pz:Float):Bool
		return Math.abs(px - x) < HALF && Math.abs(py - y) < HALF && Math.abs(pz - z) < .5;

	/** The hatch someone outside is standing at, or null. **/
	public function at(px:Float, py:Float, pz:Float):Null<Landing> {
		if (carries(px, py, pz)) return null;
		// At the bottom of the empty shaft (someone passed through its walls), the car comes to them.
		if (Math.abs(px - x) < HALF && Math.abs(py - y) < HALF)
			return Lambda.find(landings, l -> pz < l.floor + .5 && (l == landings[0] || pz > l.floor - .5));
		for (l in landings) {
			var out = outward(l.side), away = (px - x) * out.x + (py - y) * out.y - HALF, along = Math.abs((px - x) * out.y) + Math.abs((py - y) * out.x);
			if (Math.abs(pz - l.floor) < .5 && away > -.1 && away < REACH && along < HALF + .2) return l;
		}
		return null;
	}

	/**
		The shut hatch on this floor that someone in the car is facing, or null. A secret one has to be found: unless
		`secretsShow`, it's only there for someone who steps right up to the paneling and looks at it.
	**/
	public function facing(px:Float, py:Float, yaw:Float, secretsShow:Bool):Null<Landing> {
		if (moving) return null;
		for (l in landings) if (l != bound && Math.abs(l.floor - bound.floor) < GridMap.STEP) {
			var out = outward(l.side), hidden = l.secret && !secretsShow;
			if (hidden && (px - x) * out.x + (py - y) * out.y < .4) continue;
			if (Math.cos(yaw) * out.x + Math.sin(yaw) * out.y > (hidden ? .95 : .75)) return l;
		}
		return null;
	}

	/** The floors to choose from in the car, highest first. A floor's hatch into a secret room isn't among them. **/
	public function stops():Array<Landing> {
		var out = landings.filter(l -> !l.secret);
		out.reverse();
		return out;
	}

	/** Sends the car to a hatch, which opens once it's there. **/
	public function send(to:Landing):Void {
		bound = to;
		place();
	}

	/** Where someone in the car stands clear of the hatches, so that none shuts on them. **/
	public function clear(px:Float, py:Float):{x:Float, y:Float} {
		var e = HALF - .3;
		return {x: Math.max(x - e, Math.min(x + e, px)), y: Math.max(y - e, Math.min(y + e, py))};
	}

	/** Moves the car, and the hatches once it stands still; returns how far it went, for whoever rides it. **/
	public function update(dt:Float):Float {
		var step = SPEED * dt, before = z;
		z = Math.abs(bound.floor - z) <= step ? bound.floor : z + (bound.floor > z ? step : -step);
		for (l in landings) l.up = Math.max(0, Math.min(1, l.up + (l == bound && !moving ? dt : -dt) * SLIDE));
		place();
		return z - before;
	}

	function place():Void {
		platform.baseZ = z;
		platform.height = z + THICKNESS;
		for (l in landings) l.gate.solid = moving || l != bound || l.up < PASSABLE;
	}
}
