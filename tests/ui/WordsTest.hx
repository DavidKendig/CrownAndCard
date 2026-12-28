// SPDX-License-Identifier: AGPL-3.0-or-later
package ui;

import utest.Assert;

/** The game's font (hxd.res.DefaultFont) shows a "?" for a character it lacks, dashes and "…" among them. Words can't be drawn without a window, so this reads the code. **/
class WordsTest extends utest.Test {
	#if sys
	/** What the code uses beyond ASCII, and the font has. **/
	static inline final KNOWN = "·×°";

	/** A file's lines without their comments. **/
	static function code(path:String):Array<String> {
		var source = sys.io.File.getContent(path), out = new StringBuf(), i = 0;
		while (i < source.length) {
			var from = source.indexOf("/*", i), to = from < 0 ? -1 : source.indexOf("*/", from);
			out.add(source.substring(i, from < 0 ? source.length : from));
			i = to < 0 ? source.length : to + 2;
		}
		return [for (line in out.toString().split("\n")) line.split("//")[0]];
	}

	function testTheFontHasEveryCharacter() {
		var files = ["src/Main.hx"], read = 0;
		// Suits by their symbols (cards) only go to the game log, and Haxen (haxen) has the browser's fonts.
		for (folder in ["art", "core", "games", "held", "net", "ui", "world"]) {
			function look(at:String) for (name in sys.FileSystem.readDirectory(at)) {
				if (sys.FileSystem.isDirectory('$at/$name')) look('$at/$name');
				else if (StringTools.endsWith(name, ".hx")) files.push('$at/$name');
			}
			look('src/$folder');
		}
		for (path in files) for (line in code(path)) {
			read++;
			if (line.indexOf("GameLog.") >= 0 || line.indexOf("document.title") >= 0) continue;
			for (i in 0...line.length) if (line.charCodeAt(i) > 126 && KNOWN.indexOf(line.charAt(i)) < 0) {
				Assert.fail('$path: "${line.charAt(i)}" in ${StringTools.trim(line)}');
				break;
			}
		}
		Assert.isTrue(read > 10000, 'only read $read lines');
	}
	#else
	function testNothingToReadHere() Assert.pass();
	#end
}
