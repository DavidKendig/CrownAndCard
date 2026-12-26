// SPDX-License-Identifier: AGPL-3.0-or-later
package core;

/**
	An Ogg Vorbis sound that also plays on the web. Heaps decodes Ogg itself on
	native builds; in the browser this hands the file to the browser's decoder.
**/
class OggSound extends hxd.res.Sound {
	static final loaded = new Map<String, OggSound>();

	/** Heaps queues a second of sound at a time and gets it ready over this many frames. The default, 16, stutters below 20 fps. **/
	static inline var FRAMES_PER_SECOND_QUEUED = 4;

	/** False while the browser holds all sound back, until the player first clicks or presses a key. **/
	public static function audible():Bool {
		#if js
		var audio = context();
		return audio != null && audio.state == RUNNING;
		#else
		return true;
		#end
	}

	#if js
	/** The browser's audio, or null where it has none or it's switched off. The game then plays on in silence. **/
	@:allow(core)
	static function context():Null<js.html.audio.AudioContext> return try hxd.snd.webaudio.Context.get() catch (_:Dynamic) null;
	#end

	public static function get(path:String):OggSound {
		hxd.snd.Manager.BUFFER_STREAM_SPLIT = FRAMES_PER_SECOND_QUEUED;
		var s = loaded.get(path);
		if (s == null) loaded.set(path, s = new OggSound(hxd.Res.load(path).entry));
		return s;
	}

	#if js
	override function getData():hxd.snd.Data {
		if (data == null) data = new BrowserOgg(entry.getBytes());
		return data;
	}
	#end
}

#if js
private class BrowserOgg extends hxd.snd.Data {
	/** "OggS", which starts every page. **/
	static inline var OGGS = 0x5367674F;

	var buffer:Null<haxe.io.Bytes>;
	var failed = false;
	var waiting:Null<() -> Void>;

	public function new(bytes:haxe.io.Bytes) {
		// The first page holds the format, the last one the length.
		var head = 28 + bytes.get(26);
		channels = bytes.get(head + 10);
		var rate = bytes.getInt32(head + 11), last = bytes.length - 27;
		while (last > 0 && bytes.getInt32(last) != OGGS) last--;
		sampleFormat = I16;
		// The device's own rate, or an even fraction of it: 192 kHz would only take more memory.
		var audio = OggSound.context();
		samplingRate = audio == null ? rate : Std.int(audio.sampleRate);
		while (samplingRate > 48000) samplingRate = samplingRate >> 1;
		samples = Math.ceil(bytes.getInt32(last + 6) * samplingRate / rate);
		if (audio == null) {
			failed = true;
			return;
		}
		var decoder = new js.html.audio.OfflineAudioContext(channels, 1, samplingRate);
		// The decoder takes the memory it's given, so it gets its own copy.
		decoder.decodeAudioData(bytes.sub(0, bytes.length).getData(), decoded, _ -> {
			trace("This browser can't play Ogg Vorbis, so the storm is silent.");
			failed = true;
			if (waiting != null) waiting();
		});
	}

	function decoded(audio:js.html.audio.AudioBuffer):Void {
		samples = audio.length;
		channels = audio.numberOfChannels;
		var out = new js.lib.Int16Array(samples * channels);
		for (c in 0...channels) {
			var from = audio.getChannelData(c);
			for (i in 0...samples) {
				var v = from[i] * 32767;
				out[i * channels + c] = v > 32767 ? 32767 : v < -32767 ? -32767 : Std.int(v);
			}
		}
		buffer = haxe.io.Bytes.ofData(out.buffer);
		if (waiting != null) waiting();
	}

	override function isLoading():Bool return buffer == null && !failed;

	override function load(onEnd:() -> Void):Void if (isLoading()) waiting = onEnd else onEnd();

	override function decodeBuffer(out:haxe.io.Bytes, outPos:Int, sampleStart:Int, sampleCount:Int):Void {
		var size = getBytesPerSample();
		if (buffer == null) out.fill(outPos, sampleCount * size, 0);
		else out.blit(outPos, buffer, sampleStart * size, sampleCount * size);
	}
}
#end
