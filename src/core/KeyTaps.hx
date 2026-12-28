// SPDX-License-Identifier: AGPL-3.0-or-later
package core;

import hxd.Key;

/**
	Keeps quick key taps. Heaps only remembers how a key was left when a frame
	starts, so one that was pressed and let go between two frames was never
	pressed as far as `Key.isPressed` knows. A tap takes some 60 ms: at 15
	frames a second, or in any hitch, menus and tables missed it.

	Such a key is down for one frame and let go in the next.
**/
@:access(hxd.Key)
class KeyTaps {
	/** Keys that are down, and the frame each was last pressed in, by key code. A key held down reports itself over and over. **/
	final held:Array<Bool> = [];

	final pressed:Array<Int> = [];

	/** Keys pressed and let go since the last frame. **/
	var tapped:Array<Int> = [];

	/** Those the last frame saw as down though they weren't any more. **/
	var shown:Array<Int> = [];

	public function new() {
		// Heaps may listen before or after this, so what it made of the events is only put right in `update`.
		hxd.Window.getInstance().addEventTarget(listen);
	}

	/** Call once a frame, before anything reads the keys. **/
	public function update():Void {
		var now = Key.getFrame() - 1;
		// Let go now, unless it was pressed once more, which Heaps took for a key still down.
		for (code in shown) if (Key.keyPressed[code] > 0) Key.keyPressed[code] = pressed[code] == now ? now : -now;
		shown = [for (code in tapped) if (Key.keyPressed[code] == -now) code];
		for (code in shown) Key.keyPressed[code] = now;
		tapped = [];
	}

	function listen(e:hxd.Event):Void {
		switch e.kind {
			case EKeyDown if (held[e.keyCode] != true):
				held[e.keyCode] = true;
				pressed[e.keyCode] = Key.getFrame();
			case EKeyUp:
				held[e.keyCode] = false;
				if (pressed[e.keyCode] == Key.getFrame()) tapped.push(e.keyCode);
			case EFocusLost:
				held.resize(0); // nobody says when they're let go elsewhere
			default:
		}
	}
}
