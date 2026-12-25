// SPDX-License-Identifier: AGPL-3.0-or-later
package core;

/**
	Build setup for the web version, run from build-js.hxml. Heaps leaves Ogg
	files out of web builds because it can't decode them there, but OggSound can.
**/
class EmbedOgg {
	#if macro
	public static function setup():Void {
		hxd.res.Config.ignoredExtensions.remove("ogg");
		// The menu music belongs to the launcher, which plays it from its own file.
		hxd.res.Config.ignoredDirs.set("music", true);
	}
	#end
}
