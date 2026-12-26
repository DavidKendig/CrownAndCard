// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import core.OggSound;
import hxd.snd.Channel;
import hxd.snd.effect.LowPass;
import rng.IRng;
import world.Lightning.Strike;
import world.Lightning.StrikeKind;

/** Plays the storm: three beds of rain mixed for where the player is, and thunder after each strike. **/
class StormAudio {
	/** Recordings of each kind of thunder. **/
	static final THUNDER = ["near" => 3, "middle" => 3, "far" => 3];

	final open = new RainBed("audio/weather/rain-open.ogg", .82);
	final glass = new RainBed("audio/weather/rain-glass.ogg", .78);
	final indoors = new RainBed("audio/weather/rain-indoors.ogg", .7);
	final rng:IRng;
	final last = new Map<String, Int>();
	var coming:Array<{sound:OggSound, wait:Float, volume:Float, dulled:Float}> = [];
	var rolling:Array<{channel:Channel, muffle:LowPass, volume:Float, dulled:Float}> = [];

	public function new(rng:IRng) {
		this.rng = rng;
		// Decoding takes a moment, so it happens now and not in the middle of a flash.
		for (kind => count in THUNDER) for (i in 0...count) recording(kind, i).getData();
	}

	static function recording(kind:String, i:Int):OggSound return OggSound.get('audio/weather/thunder-$kind-${i + 1}.ogg');

	/** Sends the strike's thunder on its way. **/
	public function strike(s:Strike):Void {
		var kind = switch s.kind {
			case Near: "near";
			case Sheet: "far";
			default: s.distance > 1500 ? "far" : "middle";
		};
		var count = THUNDER.get(kind), pick = rng.below(count);
		if (last.exists(kind) && last.get(kind) == pick) pick = (pick + 1) % count;
		last.set(kind, pick);
		// Farther thunder is fainter, and the air takes its edge off.
		coming.push({sound: recording(kind, pick), wait: Strike.LEADER + s.thunderDelay, volume: kind == "near" ? 1 : kind == "middle" ? .85 : .7,
			dulled: Math.min(.16, s.distance / 20000)});
	}

	public function update(dt:Float, gain:Float, mix:StormMix):Void {
		// A gust every so often, so the rain never sits still.
		time += dt;
		var gust = 1 + .13 * Math.sin(time * .23) + .08 * Math.sin(time * .61 + 1.7);
		// Rain that starts because the player changed rooms has to be there as soon as the old room's is gone.
		var raining = open.playing || glass.playing || indoors.playing;
		open.update(dt, gain * mix.open * gust, 1, raining);
		glass.update(dt, gain * mix.glass * gust, 1, raining);
		indoors.update(dt, gain * mix.indoors * (1 + (gust - 1) * .6), .72 + .28 * mix.clarity, raining);
		for (t in coming.copy()) {
			t.wait -= dt;
			if (t.wait > 0) continue;
			coming.remove(t);
			if (gain <= 0 || !OggSound.audible()) continue;
			var muffle = new LowPass(), channel = t.sound.play(false, 0);
			channel.addEffect(muffle);
			rolling.push({channel: channel, muffle: muffle, volume: t.volume, dulled: t.dulled});
		}
		for (r in rolling.copy()) {
			if (r.channel.isReleased()) rolling.remove(r);
			else {
				r.channel.volume = gain * r.volume * (.35 + .65 * mix.clarity);
				r.muffle.gainHF = Math.max(.3, mix.clarity - r.dulled);
			}
		}
	}

	var time = 0.0;

	/** Falls silent at once, and forgets any thunder still on its way. **/
	public function stop():Void {
		for (bed in [open, glass, indoors]) bed.stop();
		for (r in rolling) r.channel.stop();
		rolling = [];
		coming = [];
	}
}

/** A stretch of rain that never ends: each pass fades into the next, so there's no seam to hear. **/
private class RainBed {
	static inline var FADE = 3.0;

	/** The fade when it takes over from another bed. The mix does most of it. **/
	static inline var TAKE_OVER = .15;

	final path:String;
	final level:Float;
	final muffle = new LowPass();
	var current:Null<Channel>;
	var ending:Null<Channel>;
	var fade = 0.0;
	var over = FADE;

	public var playing(get, never):Bool;

	inline function get_playing():Bool return current != null;

	public function new(path:String, level:Float) {
		this.path = path;
		this.level = level;
		OggSound.get(path).getData();
	}

	/** `raining`: another bed is playing already, or was a moment ago. **/
	public function update(dt:Float, volume:Float, clarity:Float, raining:Bool):Void {
		if (volume < .002) {
			if (current != null) stop();
			return;
		}
		if (current == null) {
			current = begin();
			fade = 0;
			over = raining ? TAKE_OVER : FADE;
		}
		if (current.isReleased() || (current.duration > FADE * 2 && current.position > current.duration - FADE)) {
			if (ending != null) ending.stop();
			ending = current.isReleased() ? null : current;
			current = begin();
			fade = 0;
			over = FADE;
		}
		// Equal power, so the rain doesn't dip in the middle of a crossfade.
		if (current.position > 0) fade = Math.min(1, fade + dt / over);
		muffle.gainHF = clarity;
		current.volume = volume * level * Math.sin(fade * Math.PI / 2);
		if (ending != null) {
			ending.volume = volume * level * Math.cos(fade * Math.PI / 2);
			if (fade >= 1 || ending.isReleased()) {
				ending.stop();
				ending = null;
			}
		}
	}

	function begin():Channel {
		var channel = OggSound.get(path).play(false, 0);
		channel.allowVirtual = false; // keeps its place through the silent start of a fade
		channel.addEffect(muffle);
		return channel;
	}

	public function stop():Void {
		if (current != null) current.stop();
		if (ending != null) ending.stop();
		current = ending = null;
	}
}
