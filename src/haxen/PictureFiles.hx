// SPDX-License-Identifier: AGPL-3.0-or-later
package haxen;

/** Lists the pictures in res/manor when Haxen is built, because the page can't look in the folder. **/
class PictureFiles {
	/** File names without ".png", and the pictures' sizes in pixels. **/
	public static macro function list():haxe.macro.Expr {
		var names = [for (f in sys.FileSystem.readDirectory("res/manor")) if (StringTools.endsWith(f, ".png")) f.substr(0, f.length - 4)];
		names.sort(Reflect.compare);
		return macro $v{[for (n in names) {
			var file = sys.io.File.read('res/manor/$n.png');
			// A PNG's size comes right after its signature and the first chunk's name.
			file.bigEndian = true;
			file.seek(16, SeekBegin);
			var w = file.readInt32(), h = file.readInt32();
			file.close();
			{name: n, w: w, h: h};
		}]};
	}
}
