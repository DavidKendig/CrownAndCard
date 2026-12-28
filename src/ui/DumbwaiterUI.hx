// SPDX-License-Identifier: AGPL-3.0-or-later
package ui;

import ui.ButtonGlyph;
import ui.TableKit;
import world.Dumbwaiter;

/** The bell push in a dumbwaiter: a choice of floors, the highest at the top. **/
class DumbwaiterUI extends h2d.Object {
	public var open(get, never):Bool;

	inline function get_open():Bool return visible;

	/** A floor was chosen. **/
	public var onSend:(Dumbwaiter, Landing) -> Void = (_, _) -> {};

	final panel:h2d.Graphics;
	final title:h2d.Text;
	final choices:ChoiceRow;
	final hints:HintBar;
	final input = new MenuInput();
	var car:Null<Dumbwaiter>;
	var stops:Array<Landing> = [];

	public function new(parent:h2d.Object) {
		super(parent);
		panel = new h2d.Graphics(this);
		title = TableKit.text(this, TableKit.GOLD);
		title.text = "DUMBWAITER";
		choices = new ChoiceRow(this, true);
		choices.onChoose = i -> {
			visible = false;
			// The last one is to stay.
			if (i < stops.length) onSend(car, stops[i]);
		};
		hints = new HintBar(this);
		visible = false;
	}

	/** Opens it for someone in the car. **/
	public function show(car:Dumbwaiter, pad:hxd.Pad):Void {
		this.car = car;
		stops = car.stops();
		choices.set([]); // starts on a floor each time, not on "Stay here" because that was the last answer
		// The floor it's at can't be chosen, unless its hatch is shut because the one across from it is open.
		choices.set([for (l in stops) l.room].concat(["Stay here"]), [for (l in stops) l != car.bound].concat([true]));
		hxd.Window.getInstance().mouseMode = Absolute;
		visible = true;
		input.open(pad);
	}

	/** Runs before movement, so the press that opens it can't also choose. **/
	public function update(w:Int, pad:hxd.Pad):Void {
		if (!open) return;
		input.update(pad);
		if (input.back) {
			visible = false;
			return;
		}
		choices.handle(input);
		if (!open) return;
		var cx = Math.floor(w / 2), tall = choices.height + 62, top = Math.round((360 - tall) / 2);
		panel.clear();
		TableKit.panel(panel, cx - 100, top, 200, tall, .96);
		title.setPosition(cx - Math.round(title.textWidth / 2), top + 10);
		choices.layout(cx, top + 30, 160);
		hints.show([{glyph: Confirm, label: "Go"}, {glyph: Back, label: "Back"}], cx, top + tall - 24);
	}
}
