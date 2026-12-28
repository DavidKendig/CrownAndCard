// SPDX-License-Identifier: AGPL-3.0-or-later
package art;

import render.IndexCanvas;
import render.Palette;
import world.Masquerade;

/** In-game art review: includes the player body before mirrors are implemented. */
class SpritePreview extends h2d.Object {
	final sheets:Array<h2d.Tile>;
	final sequences = [for (id in SpriteArt.CHARACTERS) SpriteArt.sequence(id)];
	final actor:h2d.Bitmap;
	final label:h2d.Text;
	final toggle:h2d.Object;
	var selection = 0;
	var angle = 0;
	var animationTime = 0.0;
	final palette:Palette;
	var mask = -1;
	var group = 0; // original cast, dresses, tuxedos, staff
	var dress = 0;
	var pose = 0;
	var guestTile:h2d.Tile;
	var guestId:String;
	var guestOrder:Array<Int>;
	static final NAMES = ["Player", "Male guest standing", "Female guest standing", "Male staff", "Female staff",
		"Male guest seated", "Female guest seated", "Male guest walking", "Female guest walking", "Hooded keeper",
		"Guard in black", "Guard in white", "Chair", "Claude Van Darn saluting", "Claude Van Darn walking", "Claude Van Darn sitting", "Claude Van Darn talking",
		"Chef", "Bartender", "Salon singer"];

	public function new(art:Map<String, IndexCanvas>, palette:Palette, parent:h2d.Object) {
		super(parent);
		this.palette = palette;
		sheets = [for (id in SpriteArt.CHARACTERS) art.get(id).toColorTile(palette)];
		var bg = new h2d.Graphics(this);
		bg.beginFill(0x090d1b, 0.97);
		bg.drawRect(0, 0, 280, 302);
		bg.endFill();
		actor = new h2d.Bitmap(null, this);
		actor.setScale(2);
		actor.y = 22;
		label = new h2d.Text(hxd.res.DefaultFont.get(), this);
		label.x = 8;
		label.y = 248;
		label.textColor = 0xE8D8A8;
		button(this, "C: Next", 8, 264, () -> next());
		button(this, "R: Rotate", 92, 264, () -> nextAngle());
		button(this, "F2: Close", 184, 264, () -> visible = false);
		button(this, "H: Cast", 8, 282, toggleGuests);
		button(this, "J: Dress", 92, 282, nextDress);
		button(this, "K: Pose", 184, 282, nextPose);
		toggle = new h2d.Object(parent);
		toggle.x = 6;
		toggle.y = 338;
		button(toggle, "F2: Sprites", 0, 0, () -> visible = !visible);
		visible = false;
		refresh();
	}

	function refresh() {
		var frame = angle <= 4 ? angle : 8 - angle;
		var id = SpriteArt.CHARACTERS[selection];
		var title = NAMES[selection], tile = sheets[selection], order = sequences[selection];
		if (mask >= 0) {
			var base = group == 3 ? world.Staff.ALL[mask] : group == 2 ? Masquerade.GENTS[mask] : 'lady_${Masquerade.MASKS[mask]}_${Masquerade.COLORS[dress]}';
			id = base + Masquerade.POSES[pose];
			// Only allocate the combination shown.
			if (id != guestId) {
				if (guestTile != null) guestTile.getTexture().dispose();
				guestTile = SpriteArt.characterSheet(id, palette).toColorTile(palette);
				guestOrder = SpriteArt.sequence(id);
				guestId = id;
				animationTime = 0;
			}
			title = '${mask+1}/${guestCount()} ' + id.substr(group == 3 ? 0 : 5).split("_").join(" ");
			tile = guestTile;
			order = guestOrder;
		}
		var w = SpriteArt.frameWidth(id), h = SpriteArt.frameHeight(id);
		var rows = SpriteArt.animationRows(id), row = order[Std.int(animationTime * 5.5) % order.length];
		// Mirrored walkers lead with the other foot, as in render.BuildSprite.
		if (angle > 4 && SpriteArt.walks(id)) row = (row + (rows >> 1)) % rows;
		var scale = 128 / SpriteArt.density(id);
		actor.tile = tile.sub(frame * w, row * h, w, h);
		actor.scaleX = angle <= 4 ? scale : -scale;
		actor.scaleY = scale;
		actor.x = 140 + (angle <= 4 ? -1 : 1) * w * scale / 2;
		actor.y = 246 - h * scale;
		label.text = '$title  ${angle + 1}/8';
	}

	static function button(parent:h2d.Object, text:String, x:Int, y:Int, action:Void->Void) {
		var label = new h2d.Text(hxd.res.DefaultFont.get(), parent);
		label.text = text;
		label.textColor = 0xE8D8A8;
		label.setPosition(x, y);
		label.dropShadow = {dx: 1, dy: 1, color: 0, alpha: 1};
		var hit = new h2d.Interactive(label.textWidth, 16, label);
		// A captured mouse clicks where it was last free, which can be right here. The press
		// decides: by the release the game has captured the mouse either way.
		var free = false;
		hit.onPush = _ -> free = hxd.Window.getInstance().mouseMode == Absolute;
		hit.onClick = _ -> if (free) action();
	}

	/** Hides the preview and its F2 button (while the player is seated at a table). **/
	public function hideToggle(hidden:Bool):Void {
		toggle.visible = !hidden;
		if (hidden) visible = false;
	}

	function guestCount():Int return group == 3 ? world.Staff.ALL.length : group == 2 ? Masquerade.GENTS.length : Masquerade.MASKS.length;

	function toggleGuests() {
		group = (group + 1) % 4;
		mask = group == 0 ? -1 : 0;
		refresh();
	}

	function nextDress() {
		if (group != 1) mask = 0;
		group = 1;
		dress = (dress + 1) % Masquerade.COLORS.length;
		refresh();
	}

	function nextPose() {
		if (mask < 0) { mask = 0; group = 1; }
		pose = (pose + 1) % Masquerade.POSES.length;
		refresh();
	}

	function next() {
		if (mask >= 0) {
			var count = guestCount();
			mask = (mask + (hxd.Key.isDown(hxd.Key.SHIFT) ? count - 1 : 1)) % count;
		}
		else selection = (selection + 1) % sheets.length;
		animationTime = 0;
		refresh();
	}

	function nextAngle() {
		angle = (angle + 1) % 8;
		refresh();
	}

	public function update(width:Int, dt:Float) {
		if (hxd.Key.isPressed(hxd.Key.F2)) visible = !visible;
		if (!visible) return;
		if (hxd.Key.isPressed(hxd.Key.H)) toggleGuests();
		if (hxd.Key.isPressed(hxd.Key.J)) nextDress();
		if (hxd.Key.isPressed(hxd.Key.K)) nextPose();
		animationTime += dt;
		if (SpriteArt.animationRows(mask >= 0 ? guestId : SpriteArt.CHARACTERS[selection]) > 1) refresh();
		x = Math.floor((width - 280) / 2);
		y = 12; // so that its buttons end above the prompt (ui.EntranceUI)
		if (hxd.Key.isPressed(hxd.Key.C)) {
			next();
		}
		if (hxd.Key.isPressed(hxd.Key.R)) {
			nextAngle();
		}
	}
}

