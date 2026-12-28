// SPDX-License-Identifier: AGPL-3.0-or-later
package ui;

import ui.ButtonGlyph;

/** Shared look for the seated-table screens: brass on navy, like the entrance dialogs. **/
class TableKit {
	public static inline var GOLD = 0xF4DBA5;
	public static inline var CREAM = 0xEFE6D2;
	public static inline var DIM = 0x9C927C;
	public static inline var GOOD = 0xA8E0A0;
	public static inline var BAD = 0xF09080;
	public static inline var BRASS = 0xC8A35E;
	public static inline var PANEL = 0x101524;

	public static function text(parent:h2d.Object, color:Int = CREAM):h2d.Text {
		var t = new h2d.Text(hxd.res.DefaultFont.get(), parent);
		t.textColor = color;
		t.dropShadow = {dx: 1, dy: 1, color: 0x000000, alpha: 1};
		return t;
	}

	/** A dark strip for behind a line of text, so it can be read over anything. Place it with `fitStrip`. **/
	public static function strip(parent:h2d.Object):h2d.Bitmap return new h2d.Bitmap(h2d.Tile.fromColor(PANEL, 1, 1, .6), parent);

	/** Puts a strip behind text that's centered on `middle`, with `before` pixels of room for something in front of it. **/
	public static function fitStrip(strip:h2d.Bitmap, text:h2d.Text, middle:Float, before = 0.0):Void {
		strip.visible = text.visible && text.text != "";
		strip.width = Math.round(text.textWidth + before) + 12;
		strip.height = Math.round(text.textHeight) + 2;
		strip.setPosition(Math.round(middle - strip.width / 2), Math.round(text.y) - 1);
	}

	/** A translucent navy panel with a brass rule, as used by the entrance dialogs. **/
	public static function panel(g:h2d.Graphics, x:Float, y:Float, w:Float, h:Float, alpha = .86):Void {
		g.beginFill(PANEL, alpha);
		g.lineStyle(1, BRASS, .9);
		g.drawRect(Math.round(x) + .5, Math.round(y) + .5, Math.round(w), Math.round(h));
		g.endFill();
		g.lineStyle();
	}
}

/**
	A row (or column) of choices: arrow keys, the d-pad or the stick move the
	highlight; F / A picks it; the mouse can hover and click.
**/
class ChoiceRow extends h2d.Object {
	/** A vertical list longer than this scrolls, keeping the highlight in view, instead of overflowing the panel. **/
	static inline var MAX_VISIBLE = 10;

	public var selected = 0;
	public var onChoose:Int->Void = _ -> {};

	/** Whether pointing at a choice highlights it. **/
	public var hover = true;

	final vertical:Bool;
	final bg:h2d.Graphics;
	var labels:Array<String> = [];
	var enabled:Array<Bool> = [];
	final texts:Array<h2d.Text> = [];
	final hits:Array<h2d.Interactive> = [];
	var widths:Array<Float> = [];
	var scrollStart = 0;

	public function new(parent:h2d.Object, vertical = false) {
		super(parent);
		this.vertical = vertical;
		bg = new h2d.Graphics(this);
	}

	/** Replaces the choices when they change; keeps the highlight on a usable one. **/
	public function set(options:Array<String>, ?usable:Array<Bool>):Void {
		var on = usable == null ? [for (_ in options) true] : usable;
		if (options.join("|") != labels.join("|") || on.join("|") != enabled.join("|")) {
			var keep = selected < labels.length ? labels[selected] : null, asMany = options.length == labels.length;
			labels = options.copy();
			enabled = on.copy();
			for (t in texts) t.remove();
			for (h in hits) h.remove();
			texts.resize(0);
			hits.resize(0);
			for (i in 0...labels.length) {
				var t = TableKit.text(this);
				t.text = labels[i]; // layout() measures the words before anything draws them
				texts.push(t);
				var hit = new h2d.Interactive(10, 10, this);
				hit.cursor = Button;
				// Not onOver: a button that comes up under a resting mouse gets that too, and the next key would choose it.
				hit.onMove = _ -> if (hover && enabled[i]) selected = i;
				hit.onClick = _ -> if (enabled[i]) {
					selected = i;
					onChoose(i);
				};
				hits.push(hit);
			}
			var again = keep == null ? -1 : labels.indexOf(keep);
			// "Raise to 4" that turned into "Raise to 6" is still the choice the player was on.
			if (again < 0 && asMany && selected < labels.length && sameButForNumbers(keep, labels[selected])) again = selected;
			selected = again >= 0 && enabled[again] ? again : first();
		}
	}

	function first():Int {
		for (i in 0...enabled.length) if (enabled[i]) return i;
		return 0;
	}

	/** Two labels that say the same thing about different amounts. Labels that are only a number don't count. **/
	public static function sameButForNumbers(a:Null<String>, b:Null<String>):Bool {
		if (a == null || b == null) return false;
		var words = ~/[0-9]+/g.replace(a, "#");
		return words != "#" && words == ~/[0-9]+/g.replace(b, "#");
	}

	public function handle(input:MenuInput):Void {
		if (labels.length == 0) return;
		var step = vertical ? (input.up ? -1 : input.down ? 1 : 0) : (input.left ? -1 : input.right ? 1 : 0);
		if (step != 0) for (_ in 0...labels.length) {
			selected = (selected + step + labels.length) % labels.length;
			if (enabled[selected]) break;
		}
		if (input.confirm && enabled[selected]) onChoose(selected);
	}

	/** Lays the buttons out centered on `cx`, starting at `y`. A long vertical list scrolls to keep the highlight in view. **/
	public function layout(cx:Float, y:Float, minWidth = 0.0):Void {
		bg.clear();
		var h = 17.0, gap = 6.0;
		var scrolling = vertical && labels.length > MAX_VISIBLE;
		if (scrolling) {
			if (selected < scrollStart) scrollStart = selected;
			if (selected >= scrollStart + MAX_VISIBLE) scrollStart = selected - MAX_VISIBLE + 1;
			scrollStart = Std.int(Math.max(0, Math.min(scrollStart, labels.length - MAX_VISIBLE)));
		} else scrollStart = 0;
		var visibleEnd = scrolling ? scrollStart + MAX_VISIBLE : labels.length;
		widths = [for (t in texts) Math.max(minWidth, t.textWidth + 16)];
		if (vertical) {
			var w = 0.0;
			for (v in widths) w = Math.max(w, v);
			for (i in 0...widths.length) widths[i] = w;
		}
		var total = 0.0;
		for (i in scrollStart...visibleEnd) total += widths[i];
		total += gap * Math.max(0, (visibleEnd - scrollStart) - 1);
		var x = vertical ? cx - widths[0] / 2 : cx - total / 2, yy = y;
		for (i in 0...texts.length) {
			if (i < scrollStart || i >= visibleEnd) {
				texts[i].visible = false;
				hits[i].width = hits[i].height = 0;
				continue;
			}
			var w = widths[i], sel = i == selected && enabled[i];
			var bx = Math.round(x), by = Math.round(yy);
			bg.beginFill(sel ? 0x3A2A10 : 0x0C1020, sel ? .95 : .8);
			bg.lineStyle(1, sel ? 0xF4DBA5 : 0x6E5A34, 1);
			bg.drawRect(bx + .5, by + .5, w, h);
			bg.endFill();
			bg.lineStyle();
			var t = texts[i];
			t.visible = true;
			t.text = labels[i];
			t.textColor = !enabled[i] ? 0x5A5448 : sel ? TableKit.GOLD : TableKit.CREAM;
			t.x = Math.round(bx + (w - t.textWidth) / 2);
			t.y = by + Math.round((h - t.textHeight) / 2);
			hits[i].x = bx;
			hits[i].y = by;
			hits[i].width = w;
			hits[i].height = h;
			if (vertical) yy += h + 4 else x += w + gap;
		}
	}

	public var height(get, never):Float;

	function get_height():Float return vertical ? Math.min(labels.length, MAX_VISIBLE) * 21 : 17;
}

/** A centered line of button prompts: glyph, label, glyph, label... **/
class HintBar extends h2d.Object {
	var key = "";

	public function new(parent:h2d.Object) {
		super(parent);
	}

	/** `items` pairs a glyph (or null for a plain note) with its label. **/
	public function show(items:Array<{glyph:Null<GlyphAction>, label:String}>, cx:Float, y:Float):Void {
		var pad = InputMode.usingPad;
		var k = pad + "|" + [for (i in items) (i.glyph == null ? "-" : Std.string(cast i.glyph)) + i.label].join("|");
		if (k != key) {
			key = k;
			removeChildren();
			var x = 0.0;
			for (i in items) {
				if (i.glyph != null) {
					var b = new h2d.Bitmap(ButtonGlyph.tile(i.glyph, pad), this);
					b.x = x;
					x += b.tile.width + 4;
				}
				var t = TableKit.text(this, TableKit.CREAM);
				t.text = i.label;
				t.x = x;
				t.y = Math.round((ButtonGlyph.HEIGHT - t.textHeight) / 2);
				x += t.textWidth + 12;
			}
			width = x - 12;
		}
		this.x = Math.round(cx - width / 2);
		this.y = Math.round(y);
	}

	var width = 0.0;
}
