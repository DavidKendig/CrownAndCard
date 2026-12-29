// SPDX-License-Identifier: AGPL-3.0-or-later
package core;

/**
	An Ogg Vorbis sound, loaded once however often it plays.
**/
class OggSound extends hxd.res.Sound {
	static final loaded = new Map<String, OggSound>();

	/** Heaps queues a second of sound at a time and gets it ready over this many frames. The default, 16, stutters below 20 fps. **/
	static inline var FRAMES_PER_SECOND_QUEUED = 4;

	public static function get(path:String):OggSound {
		hxd.snd.Manager.BUFFER_STREAM_SPLIT = FRAMES_PER_SECOND_QUEUED;
		var s = loaded.get(path);
		if (s == null) loaded.set(path, s = new OggSound(hxd.Res.load(path).entry));
		return s;
	}
}
