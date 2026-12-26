// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import world.GridMap.Sector;
import world.MapData.DecalDef;
import world.MapData.FixtureDef;

typedef Impact = {x:Float, y:Float, z:Float, points:Int};

/** A rack lends weapons only inside its own room. All distances are in map meters. **/
class TargetRange {
	// Shared with FixtureArt. The painted faces look west.
	public static inline var FACE = .14;
	public static inline var CENTER = 1.32;
	public static inline var RADIUS = .6;

	final level:Level;
	final rack:Null<DecalDef>;
	final room:Null<Sector>;
	final targets:Array<FixtureDef>;
	/** The one on loan, or null while the rack holds them all. **/
	public var weapon(default, null):Null<Weapon>;
	public var equipped(get, never):Bool;
	inline function get_equipped():Bool return weapon != null;
	public var ammo(default, null) = 0;
	public var reloading(default, null) = 0.;
	public var kick(default, null) = 0.;
	/** How far the kick has pushed the aim sideways: a share of it, below 0 to the left. **/
	public var drift(default, null) = 0.;
	public var flash(default, null) = 0.;
	/** Seconds since the last shot. The action and the spent case follow it. **/
	public var since(default, null) = 9.;
	public var score(default, null) = 0;
	public var result(default, null) = "";
	public var onHit:Impact->Void = _ -> {};
	var delay = 0.;
	var flight = 0.;
	var impact:Null<Impact>;
	var feedback = 0.;
	var shots = 0;

	public function new(level:Level) {
		this.level = level;
		rack = level.data.decals == null ? null : Lambda.find(level.data.decals, d -> d.art == "rifle-rack" && d.flat != true);
		room = rack == null ? null : level.map.roomAt(rack.x, rack.y, rack.z);
		targets = [for (f in level.fixtures("target")) if (level.roomOf(f) == room) f];
		targets.sort((a,b) -> Reflect.compare(a.x, b.x));
	}

	public function atRack(x:Float, y:Float, feet:Float, yaw:Float):Bool {
		if (room == null || targets.length == 0 || level.map.roomAt(x,y,feet) != room) return false;
		var a = rack.facing * Math.PI / 180, nx = Math.cos(a), ny = Math.sin(a);
		var dx = x - rack.x, dy = y - rack.y, front = dx * nx + dy * ny;
		return front > 0 && front < 1.85 && Math.abs(dy * nx - dx * ny) <= Math.abs(rack.w) / 2
			&& Math.cos(yaw - a) < -.5;
	}

	public function take(x:Float, y:Float, feet:Float, yaw:Float, ?weapon:Weapon):Void {
		if (!equipped && atRack(x,y,feet,yaw)) {
			this.weapon = weapon == null ? Weapon.M16A4 : weapon;
			ammo = this.weapon.capacity;
		}
	}

	public function putBack():Void {
		weapon = null;
		ammo = score = shots = 0;
		since = 9;
		flash = kick = drift = reloading = delay = flight = feedback = 0;
		impact = null;
		result = "";
	}

	public function reload():Void {
		if (equipped && ammo < weapon.capacity && reloading <= 0) reloading = weapon.reload;
	}

	public function update(dt:Float, here:Null<Sector>):Void {
		if (!equipped) return;
		if (here != room) {
			putBack();
			return;
		}
		// The part of a frame left over goes to the next shot, or automatic fire would slow down with the frame rate.
		delay = Math.max(delay - dt, -dt);
		flash = Math.max(0, flash - dt);
		since += dt;
		kick *= Math.exp(-13 * dt);
		if (feedback > 0 && (feedback -= dt) <= 0) result = "";
		if (reloading > 0 && (reloading -= dt) <= 0) {
			ammo = weapon.capacity;
			reloading = 0;
		}
		if (flight > 0 && (flight -= dt) <= 0) {
			if (impact != null) {
				score += impact.points;
				onHit(impact);
			}
			result = impact == null ? "Miss" : impact.points == 5 ? "Bullseye  +5" : 'Hit  +${impact.points}';
			feedback = 1.15;
			impact = null;
		}
	}

	/** One shot, when the action is ready. Compute the intersection now, then wait for the round to arrive. **/
	public function fire(x:Float, y:Float, eye:Float, yaw:Float, pitch:Float):Bool {
		if (!equipped || reloading > 0 || delay > 0 || flight > 0 || ammo == 0) return false;
		var dx = Math.cos(yaw), dy = Math.sin(yaw);
		if (dx < .5 || x >= targets[targets.length - 1].x - FACE) {
			result = "Face the targets";
			feedback = 1;
			return false;
		}
		var slope = Math.tan(pitch), speed = weapon.speed * Math.cos(pitch);
		ammo--;
		delay += weapon.cycle;
		flash = .055;
		since = 0;
		kick += weapon.kick;
		// A steady wander, not chance: a burst sweeps from side to side.
		drift = weapon.drift * Math.sin(++shots * 2.4);
		if (!weapon.auto) result = "";
		impact = null;
		flight = .03;
		for (t in targets) {
			var tx = t.x - FACE, distance = (tx - x) / dx;
			if (distance <= 0) continue;
			var time = distance / speed, ty = y + dy * distance, tz = eye + slope * distance - 4.905 * time * time;
			var offset = ty - t.y, height = tz - CENTER - (t.z == null ? 0 : t.z);
			var radius = Math.sqrt(offset * offset + height * height);
			if (radius > RADIUS) continue;
			// Sample more finely than the thinnest lane divider, independent of frame rate.
			var steps = Math.ceil(distance / .025);
			for (i in 1...steps) {
				var d = distance * i / steps, seconds = d / speed;
				if (level.map.solidAt(x + dx*d, y + dy*d, eye + slope*d - 4.905*seconds*seconds)) return true;
			}
			flight = time;
			// Gold, red, blue, black and straw on target.png.
			impact = {x:tx, y:ty, z:tz, points:radius < .155 ? 5 : radius < .26 ? 4 : radius < .36 ? 3 : radius < .47 ? 2 : 1};
			break;
		}
		return true;
	}
}
