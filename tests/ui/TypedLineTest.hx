// SPDX-License-Identifier: AGPL-3.0-or-later
package ui;

import utest.Assert;

/** What's typed at the Private Party table (§13.13). **/
class TypedLineTest extends utest.Test {
	static function typed(address:Bool, keys:String):TypedLine {
		var line = new TypedLine();
		line.start(address);
		for (key in keys.split("")) line.key(key);
		return line;
	}

	function testCodesAndAddresses() {
		Assert.equals("ABCD-EFGH 9", typed(false, "abcd-EFGH! 9").text);
		Assert.equals("81.2.69.142", typed(true, "81.2x.69-.142").text);
		Assert.equals(24, typed(false, StringTools.rpad("", "a", 60)).text.length);
	}

	function testNamedKeys() {
		var line = typed(false, "ab");
		Assert.equals("", line.take());
		for (key in ["Shift", "ArrowUp", "F4", "Backspace"]) line.key(key);
		Assert.equals("A", line.text);
		line.key("Enter");
		Assert.equals("Enter", line.take());
		Assert.equals("", line.take());
		line.key("Escape");
		Assert.equals("Escape", line.take());
		Assert.equals("A", line.text);
	}

	/** The F or Enter that opened the page is still down. **/
	function testOnlyBackspaceRepeats() {
		var line = typed(false, "abc");
		for (key in ["f", "Enter", "Escape"]) line.key(key, true);
		Assert.equals("ABC", line.text);
		Assert.equals("", line.take());
		line.key("Backspace", true);
		line.key("Backspace", true);
		Assert.equals("A", line.text);
	}

	function testPasting() {
		var line = typed(false, "a");
		line.paste("bcd-efgh\r\n");
		Assert.equals("ABCD-EFGH", line.text);
		Assert.equals("", line.take());
	}

	/** Each page starts empty, and an Enter meant for the last one doesn't send it. **/
	function testStartingAgain() {
		var line = typed(false, "abc");
		line.key("Enter");
		line.start(true);
		Assert.equals("", line.text);
		Assert.equals("", line.take());
		line.key("a");
		line.key("1");
		Assert.equals("1", line.text);
	}
}
