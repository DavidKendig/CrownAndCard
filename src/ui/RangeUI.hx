// SPDX-License-Identifier: AGPL-3.0-or-later
package ui;

import core.OggSound;
import hxd.Key;
import render.EvenPixels;
import render.LowResView;
import render.Resolution;
import ui.ButtonGlyph;
import ui.TableKit;
import world.PlayerController;
import world.TargetRange;
import world.Weapon;

/** Rack choices and first-person PNGs. The rifle's optic has a clear center over the magnified world; the others aim over their own sights. **/
class RangeUI extends h2d.Object {
	/** Bullet holes that stay on the targets. **/
	static inline var MARKS = 100;
	/** Shots that may sound at once. Automatic fire would otherwise use up every voice. **/
	static inline var VOICES = 5;

	public final range:TargetRange;
	public var open(get, never):Bool;
	inline function get_open():Bool return menu.visible;
	/** The weapon's sheets are decoded. Until then it stays below the view. **/
	public var ready(get, never):Bool;
	inline function get_ready():Bool return art != null && art.ready;

	final player:PlayerController;
	final settings:core.Settings;
	final menu:h2d.Object;
	final choices:ChoiceRow;
	final hints:HintBar;
	final input = new MenuInput();
	final hud:h2d.Object;
	final gun:h2d.Bitmap;
	/** The weapon in hand, or the one the rack menu shows. **/
	var art:Null<WeaponArt>;
	/** Seconds the menu has shown the same weapon. **/
	var looked = 0.;
	var shown = 0;
	final profile:h2d.Bitmap;
	final stocked:Array<Weapon>;
	final detail:h2d.Text;
	final leftEdge:h2d.Bitmap;
	final rightEdge:h2d.Bitmap;
	final flash:h2d.Bitmap;
	final scope:h2d.Bitmap;
	/** Keep the painted parts' pixels even at every render resolution. **/
	final even:Map<h2d.Bitmap, EvenPixels>;
	final shade:h2d.Graphics;
	var shaded = 0;
	final ammo:h2d.Text;
	final feedback:h2d.Text;
	final controls:h2d.Text;
	final marks:h3d.scene.Graphics;
	final hits:Array<Impact> = [];
	/** The render resolution the marks were last drawn for. **/
	var marked = -1;
	final voices:Array<hxd.snd.Channel> = [];
	var phase = 0.;
	var sway = 0.;
	/** 1 while the weapon is below the view, 0 once it is raised. **/
	var lift = 1.;
	/** A shot asked for with the mouse since the last frame, and whether its button is still held for the next ones. **/
	var click = false;
	var trigger = false;
	/** The walkthrough has its keys along the bottom of the view: the range's go above them and the prompt. **/
	public var raised = false;

	public function new(parent:h2d.Object, scene:h3d.scene.Scene, level:world.Level, player:PlayerController, settings:core.Settings) {
		super(parent);
		this.settings = settings;
		this.player = player;
		range = new TargetRange(level);
		marks = new h3d.scene.Graphics(scene);
		marks.visible = false;
		range.onHit = mark;
		hud = new h2d.Object(this);
		flash = new h2d.Bitmap(null, hud);
		gun = new h2d.Bitmap(null, hud);
		leftEdge = new h2d.Bitmap(null, gun);
		rightEdge = new h2d.Bitmap(null, gun);
		shade = new h2d.Graphics(hud);
		scope = new h2d.Bitmap(null, hud);
		ammo = TableKit.text(hud, TableKit.GOLD);
		feedback = TableKit.text(hud, TableKit.GOLD);
		controls = TableKit.text(hud);
		menu = new h2d.Object(this);
		var panel = new h2d.Graphics(menu);
		TableKit.panel(panel, -170, 78, 340, 204, .96);
		var title = TableKit.text(menu, TableKit.GOLD);
		title.text = "WEAPONS RACK";
		title.setPosition(-Math.round(title.textWidth / 2), 91);
		stocked = Weapon.ALL.filter(WeaponArt.available);
		profile = new h2d.Bitmap(null, menu);
		even = [for (part in [flash, gun, leftEdge, rightEdge, scope, profile]) part => part.addShader(new EvenPixels())];
		detail = TableKit.text(menu);
		choices = new ChoiceRow(menu);
		choices.set([for (w in stocked) w.name].concat(["Leave"]));
		choices.onChoose = i -> {
			menu.visible = false;
			if (i >= stocked.length) return;
			range.take(player.x, player.y, player.feetZ, player.yaw, stocked[i]);
			fetch(stocked[i]);
		};
		hints = new HintBar(menu);
		hud.visible = menu.visible = false;
		hxd.Window.getInstance().addEventTarget(pointer);
	}

	/** Puts a weapon's portrait in the menu. **/
	function show(i:Int):Void {
		shown = i;
		looked = 0;
		var w = stocked[i];
		profile.tile = WeaponArt.profile(w);
		profile.setPosition(-Math.round(profile.tile.width / 2), 149 - Math.round(profile.tile.height / 2));
		detail.text = '${w.title}   /   ${w.sights}   /   ${w.capacity} rounds';
		detail.setPosition(-Math.round(detail.textWidth / 2), 196);
	}

	/** Loads a weapon's sheets, and lets go of the last one's. **/
	function fetch(weapon:Weapon):Void {
		if (art != null && art.weapon == weapon) return;
		if (art != null) art.drop();
		art = new WeaponArt(weapon);
		gun.visible = false;
		sound(weapon).getData();
	}

	static function sound(weapon:Weapon):OggSound
		return OggSound.get(weapon == Weapon.M16A4 ? "audio/range-shot.ogg" : 'audio/range-${weapon.id}.ogg');

	public inline function atRack():Bool return stocked.length > 0 && range.atRack(player.x, player.y, player.feetZ, player.yaw);

	public function interact():Void {
		if (range.equipped) {
			range.putBack();
			return;
		}
		if (stocked.length == 0) return;
		hxd.Window.getInstance().mouseMode = Absolute;
		menu.visible = true;
		input.open(player.pad);
		choices.selected = shown;
		show(shown);
	}

	/** Run before movement, so the press that opens the rack can't also pick a weapon. **/
	public function updateMenu():Void {
		if (!open) return;
		input.update(player.pad);
		if (input.back || !atRack()) menu.visible = false;
		else choices.handle(input);
	}

	/** The captured mouse shoots. A click with a free one only takes the mouse back. A quick click can start and end between frames. **/
	function pointer(e:hxd.Event):Void {
		switch e.kind {
			case EPush if (e.button == 0):
				click = trigger = hud.visible && !InputMode.padRecent && captured();
			case ERelease if (e.button == 0):
				trigger = false;
			case EReleaseOutside, EFocusLost:
				trigger = click = false;
			default:
		}
	}

	static inline function captured():Bool return hxd.Window.getInstance().mouseMode != Absolute;

	/** Recoil moves the line of sight briefly without changing the player's resting aim. **/
	public function update(dt:Float, w:Int, free:Bool, room:Null<world.GridMap.Sector>):Void {
		var cx = Math.floor(w / 2);
		if (open) {
			menu.x = cx;
			choices.layout(0, 220, 58);
			even[profile].show(profile.tile);
			hints.show([{glyph:Confirm, label:"Choose"}, {glyph:Back, label:"Back"}], 0, 254);
			if (choices.selected != shown && choices.selected < stocked.length) show(choices.selected);
			// Passing by a weapon on the way to another shouldn't load it.
			if ((looked += dt) > .15) fetch(stocked[shown]);
		}
		range.update(dt, room);
		if (!range.equipped && hits.length > 0) {
			hits.resize(0);
			marks.clear();
			marks.visible = false;
		}
		if (hits.length > 0 && marked != Resolution.version) drawMarks();
		hud.visible = free && !open && range.equipped;
		if (!hud.visible) {
			trigger = click = false;
			player.zoom = 1;
			if (!range.equipped) lift = 1;
			return;
		}
		var weapon = range.weapon;
		var pad = player.pad;
		if ((Key.isPressed(Key.R) && !player.ghost) || (pad.connected && pad.isPressed(pad.config.X))) range.reload();
		var aiming = range.reloading == 0 && (Key.isDown(Key.MOUSE_RIGHT) || Key.isDown(Key.Z) || (pad.connected && pad.isDown(pad.config.LT)));
		player.zoom = aiming ? weapon.zoom : 1;
		var fire = click || Key.isPressed(Key.SPACE) || (pad.connected && pad.isPressed(pad.config.RT));
		if (weapon.auto && !fire) fire = Key.isDown(Key.SPACE) || (pad.connected && pad.isDown(pad.config.RT)) || (trigger && Key.isDown(Key.MOUSE_LEFT));
		click = false;
		if (fire && !atRack() && range.fire(player.x, player.y, player.eyeZ(), player.yaw + drift(), player.pitch + recoil())) {
			var gain = settings.masterVolume * settings.effectsVolume / 10000;
			if (gain > 0 && (!settings.muteInBackground || hxd.Window.getInstance().isFocused) && OggSound.audible()) {
				if (voices.length >= VOICES) voices.shift().stop();
				voices.push(sound(weapon).play(false, gain));
			}
		}
		drawGun(dt, cx, w, aiming);
	}

	function drawGun(dt:Float, cx:Int, w:Int, aiming:Bool):Void {
		phase += dt * 6.2;
		sway += ((player.isMoving ? 1 : 0) - sway) * (1 - Math.exp(-12 * dt));
		var motion = sway * player.bobAmount, changing = range.reloading > 0;
		lift = art.ready ? Math.max(0, lift - dt * 3.2) : 1;
		gun.visible = art.ready && (!aiming || art.scope == null);
		var done = 1 - range.reloading / range.weapon.reload, frame = 0, wide = changing || aiming;
		if (gun.visible) {
			frame = art.frame(range.since, range.ammo == 0);
			gun.tile = changing ? art.reload[Std.int(Math.min(art.reload.length - 1, done * art.reload.length))] : (aiming ? art.aimed : art.held)[frame];
		}
		// All sheets share the same sight line. An aimed weapon stays on it, and its frames show the recoil.
		gun.x = Resolution.snap(cx - (wide ? WeaponArt.WIDE / 2 : WeaponArt.CENTER) + (aiming ? 0 : Math.sin(phase) * 5 * motion + range.kick * 3));
		gun.y = Resolution.snap((aiming ? 0 : Math.abs(Math.cos(phase)) * 4 * motion - range.kick * 7) + lift * lift * 190);
		// Beyond 21:9 extend only the outside edges of the sleeve and stock.
		leftEdge.visible = wide && gun.x > 0;
		rightEdge.visible = wide && gun.x + WeaponArt.WIDE < w;
		if (gun.visible && leftEdge.visible) {
			leftEdge.tile = gun.tile.sub(0, 0, 1, WeaponArt.FRAME_H);
			leftEdge.x = -gun.x;
			leftEdge.scaleX = gun.x;
		}
		if (gun.visible && rightEdge.visible) {
			rightEdge.tile = gun.tile.sub(WeaponArt.WIDE - 1, 0, 1, WeaponArt.FRAME_H);
			rightEdge.x = WeaponArt.WIDE;
			rightEdge.scaleX = w - gun.x - WeaponArt.WIDE;
		}
		flash.visible = gun.visible && !changing && frame == 1;
		flash.tile = art.flash;
		flash.setPosition(gun.x + art.muzzle[aiming ? 2 : 0] - Math.round(flash.tile.width / 2), gun.y + art.muzzle[aiming ? 3 : 1] - Math.round(flash.tile.height / 2));
		scope.visible = shade.visible = aiming && art.scope != null;
		if (scope.visible) {
			scope.tile = art.scope;
			scope.x = cx - 216;
			if (shaded != w) dim(cx, w);
		}
		for (part in [flash, gun, leftEdge, rightEdge, scope]) if (part.visible && part.tile != null) even[part].show(part.tile, part.scaleX);
		ammo.text = changing ? "Reloading..." : range.ammo == 0 ? "Empty  /  Reload" : '${range.weapon.name}   ${range.ammo} / ${range.weapon.capacity}';
		ammo.setPosition(w - ammo.textWidth - 8, 6);
		feedback.text = range.result;
		feedback.setPosition(cx - Math.round(feedback.textWidth / 2), aiming ? 20 : 33);
		var hold = range.weapon.auto ? "Hold " : "";
		controls.text = 'Score  ${range.score}\n' + (InputMode.usingPad ? 'LT aim   ${hold}RT fire   X reload'
			: captured() ? 'Right click aim   ${hold == "" ? "Click" : "Hold click"} to fire   R reload' : 'Z aim   ${hold}Space fire   R reload');
		controls.setPosition(7, raised ? 284 : 321);
	}

	/** Darkens the room outside the optic. The edge of the round opening hides under the eyepiece. **/
	function dim(cx:Int, w:Int):Void {
		shaded = w;
		shade.clear();
		shade.beginFill(0x02030A, .85);
		var r = 126, mid = 180;
		shade.drawRect(0, 0, w, mid - r);
		shade.drawRect(0, mid + r, w, LowResView.HEIGHT - mid - r);
		var y = -r;
		while (y < r) {
			var half = Math.round(Math.sqrt(r * r - (y + 1) * (y + 1)));
			shade.drawRect(0, mid + y, cx - half, 2);
			shade.drawRect(cx + half, mid + y, w - cx - half, 2);
			y += 2;
		}
		shade.endFill();
	}

	public inline function recoil():Float return range.kick * .016;

	/** The kick's sideways part, in radians. **/
	public inline function drift():Float return range.kick * range.drift * .016;

	/** Small depth-tested tears on the actual face. **/
	function mark(hit:Impact):Void {
		hits.push(hit);
		if (hits.length > MARKS) hits.shift();
		drawMarks();
	}

	/** Line widths are in frame pixels, so they grow with the resolution. **/
	function drawMarks():Void {
		marked = Resolution.version;
		marks.clear();
		marks.visible = true;
		for (p in hits) {
			marks.lineStyle(2 * Resolution.density, 0xE8D8A8);
			marks.moveTo(p.x - .006, p.y, p.z - .024);
			marks.lineTo(p.x - .006, p.y, p.z + .024);
			marks.lineStyle(Resolution.density, 0x0E0D12);
			marks.moveTo(p.x - .008, p.y, p.z - .016);
			marks.lineTo(p.x - .008, p.y, p.z + .016);
		}
	}
}
