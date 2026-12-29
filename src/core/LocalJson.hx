// SPDX-License-Identifier: AGPL-3.0-or-later
package core;

/** Bounds for maps and saves read from disk. The launcher also limits map uploads to 2 MiB. **/
class LocalJson {
	public static inline var MAX_BYTES = 2 * 1024 * 1024;

	#if sys
	public static function read(path:String):String {
		if (sys.FileSystem.isDirectory(path)) throw "Expected a file";
		var file = sys.io.File.read(path);
		var bytes = try {
			file.seek(0, SeekEnd);
			var size = file.tell();
			if (size < 0 || size > MAX_BYTES) throw "File exceeds 2 MiB";
			file.seek(0, SeekBegin);
			file.read(size);
		} catch (e:Dynamic) {
			file.close();
			throw e;
		}
		file.close();

		// HashLink decodes up to the first NUL and parses JSON recursively. Reject
		// truncated input and excessive nesting before reaching either operation.
		var depth = 0, quoted = false, escaped = false;
		for (i in 0...bytes.length) {
			var c = bytes.get(i);
			if (c == 0) throw "Unexpected NUL in JSON";
			if (escaped) escaped = false;
			else if (quoted && c == '\\'.code) escaped = true;
			else if (c == '"'.code) quoted = !quoted;
			else if (!quoted) {
				if (c == '['.code || c == '{'.code) {
					if (++depth > 64) throw "JSON nesting exceeds 64 levels";
				} else if (c == ']'.code || c == '}'.code) {
					if (--depth < 0) throw "Unexpected closing bracket";
				}
			}
		}
		return bytes.toString();
	}
	#end
}
