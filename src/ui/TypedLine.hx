// SPDX-License-Identifier: AGPL-3.0-or-later
package ui;

/**
	A line typed at the Private Party table (§13.13): a join code, or this PC's
	public address. Keys come from the window's events one by one, so none is
	lost between frames.

	Only Backspace repeats. The key that chose the page is often still down when
	the page opens, and its repeats mustn't type anything or send an empty line.
**/
class TypedLine {
	static inline var LONGEST = 24;

	public var text(default, null) = "";

	/** An address has only digits and dots. **/
	var address = false;

	var pressed = "";

	public function new() {}

	public function start(address:Bool):Void {
		this.address = address;
		text = pressed = "";
	}

	/** A key by the name browsers give it: "Enter", "Escape", "Backspace", or the character it types. **/
	public function key(name:String, repeat = false):Void {
		if (name == "Backspace") text = text.substr(0, text.length - 1);
		else if (repeat) return;
		else if (name == "Enter" || name == "Escape") pressed = name;
		else if (name.length == 1) type(name);
	}

	public function paste(line:String):Void for (i in 0...line.length) type(line.charAt(i));

	function type(c:String):Void {
		var ok = address ? "0123456789.".indexOf(c) >= 0 : ~/^[0-9A-Za-z\- ]$/.match(c);
		if (ok && text.length < LONGEST) text += address ? c : c.toUpperCase();
	}

	/** "Enter" or "Escape" if one was pressed since the last call, else "". **/
	public function take():String {
		var key = pressed;
		pressed = "";
		return key;
	}
}
