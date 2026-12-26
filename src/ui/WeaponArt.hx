// SPDX-License-Identifier: AGPL-3.0-or-later
package ui;

import world.Weapon;

/**
	One weapon's first-person sprites, a grid unit to a pixel, shown with render.EvenPixels.
	The sheets are large, so they load when the rack shows the weapon, and drop leaves only
	the one in use in memory.
**/
class WeaponArt {
	// The layout of tools/weapons/guns.py: every frame's height, the wide frames that a reload or an aimed weapon fills,
	// and the held frames with the crosshair's column in them.
	public static inline var FRAME_H = 408;
	public static inline var WIDE = 860;
	public static inline var HELD = 580;
	public static inline var CENTER = 160;

	/** The muzzle in a held frame, then in an aimed one. **/
	public static final MUZZLES = ["m16a4" => [189, 207, 0, 0], "m60" => [189, 209, 430, 215], "m9" => [200, 230, 430, 205], "p90" => [189, 215, 430, 240]];

	public final weapon:Weapon;
	/** At rest, then four frames of a shot: flash, action open, action closing and settling. The last frame, if any, is the empty weapon. **/
	public var held(default, null):Null<Array<h2d.Tile>>;
	/** A whole reload, spread over Weapon.reload. **/
	public var reload(default, null):Null<Array<h2d.Tile>>;
	/** The held frames again, seen over the sights. The rifle has an optic instead. **/
	public var aimed(default, null):Null<Array<h2d.Tile>>;
	public final scope:Null<h2d.Tile>;
	public final flash:h2d.Tile;
	public final muzzle:Array<Int>;
	/** Seconds each frame of a shot shows. Automatic fire shows two for every round. **/
	public final pace:Float;
	public var ready(get, never):Bool;
	inline function get_ready():Bool return held != null && reload != null && (aimed != null || scope != null);

	final textures:Array<h3d.mat.Texture> = [];
	var dropped = false;

	static function heldName(w:Weapon):String return w == Weapon.M16A4 ? "m16a4_v2" : w.id;
	static function reloadName(w:Weapon):String return w == Weapon.M16A4 ? "m16a4_reload_v2" : w.id + "_reload";
	static function sightName(w:Weapon):String return w.id + (w == Weapon.M16A4 ? "_scope" : "_aim");

	/** An unfinished sprite set must not prevent the manor or the rest of the rack from loading. **/
	public static function available(w:Weapon):Bool {
		for (name in [w.id + "_profile", heldName(w), reloadName(w), sightName(w), w.id + "_flash"])
			if (!hxd.Res.loader.exists('sprites/$name.png')) return false;
		return true;
	}

	public function new(weapon:Weapon) {
		this.weapon = weapon;
		muzzle = MUZZLES[weapon.id];
		pace = weapon.auto ? weapon.cycle / 2 : .055;
		flash = hxd.Res.load('sprites/${weapon.id}_flash.png').toTile();
		var rifle = weapon == Weapon.M16A4;
		scope = rifle ? hxd.Res.load('sprites/${sightName(weapon)}.png').toTile() : null;
		sheet(heldName(weapon), HELD, t -> held = t);
		sheet(reloadName(weapon), WIDE, t -> reload = t);
		if (!rifle) sheet(sightName(weapon), WIDE, t -> aimed = t);
	}

	/** The rack menu's side view. **/
	public static function profile(weapon:Weapon):h2d.Tile return hxd.Res.load('sprites/${weapon.id}_profile.png').toTile();

	function sheet(name:String, width:Int, then:Array<h2d.Tile>->Void):Void {
		var image = hxd.Res.load('sprites/$name.png').toImage();
		#if js
		// Haxe's own decoder would hold the game up for a second. The browser's works in the background.
		image.entry.loadBitmap(loaded -> if (!dropped) {
			var bitmap = loaded.toBitmap(), texture = new h3d.mat.Texture(bitmap.width, bitmap.height);
			texture.uploadBitmap(bitmap);
			bitmap.dispose();
			texture.realloc = () -> image.entry.loadBitmap(again -> {
				texture.alloc();
				texture.uploadBitmap(again.toBitmap());
			});
			then(cut(texture, width));
		});
		#else
		// Heaps keeps the texture. After a drop it would only load again when it's first drawn: a reload, in the middle of it.
		var texture = image.toTexture();
		@:privateAccess texture.checkAlloc();
		then(cut(texture, width));
		#end
	}

	function cut(texture:h3d.mat.Texture, width:Int):Array<h2d.Tile> {
		texture.filter = Nearest;
		textures.push(texture);
		var all = h2d.Tile.fromTexture(texture);
		return [for (y in 0...Std.int(texture.height / FRAME_H)) for (x in 0...Std.int(texture.width / width)) all.sub(x * width, y * FRAME_H, width, FRAME_H)];
	}

	public function drop():Void {
		dropped = true;
		for (t in textures) t.dispose();
	}

	/** Which held or aimed frame shows, this long after a shot. **/
	public function frame(since:Float, empty:Bool):Int {
		var shot = 1 + Std.int(since / pace);
		return empty && held.length > 5 && shot > 2 ? 5 : shot < 5 ? shot : 0;
	}
}
