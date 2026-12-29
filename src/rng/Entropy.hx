// SPDX-License-Identifier: AGPL-3.0-or-later
package rng;

import haxe.crypto.Sha256;
import haxe.io.Bytes;

/**
	Unpredictable seed bytes from the operating system (§7.6).
**/
class Entropy {
	/**
		False if the operating system gave no random bytes and the seed was
		pieced together from clocks and timing noise instead. That's enough to
		keep two evenings apart, not to stop someone who sets out to guess it.
	**/
	public static var isStrong(default, null) = true;

	public static function bytes(count:Int):Bytes {
		if (count == 0) return Bytes.alloc(0);
		if (count < 0) throw "Negative random byte count";
		#if js // the unit tests under Node
		var data = new js.lib.Uint8Array(count);
		js.Syntax.code("globalThis.crypto.getRandomValues({0})", data);
		return Bytes.ofData(data.buffer);
		#elseif sys
		var strong = fromSystem(count);
		if (strong != null) return strong;
		// A standalone development runtime may be missing the Windows bridge.
		isStrong = false;
		return fallback(count);
		#else
		#error "Entropy: no random source for this target"
		#end
	}

	#if sys
	#if (hl && !hlc)
	@:hlNative("?cc_entropy", "fill") static function fill(bytes:hl.Bytes, count:Int):Int return 0;
	#end

	static function fromSystem(count:Int):Null<Bytes> {
		if (Sys.systemName() == "Windows") {
			#if (hl && !hlc)
			if (hl.Api.isPrimLoaded(fill)) {
				var out = Bytes.alloc(count);
				if (fill(out.getData(), out.length) == 1) return out;
			}
			#end
			return null;
		}
		try {
			var file = sys.io.File.read("/dev/urandom");
			var out = try file.read(count) catch (_:Dynamic) null;
			file.close();
			return out;
		} catch (_:Dynamic) {
			return null;
		}
	}

	/** What the fallback found to go by, gathered once: it takes some 16 ms. **/
	static var found:Null<Bytes> = null;

	/** Makes back-to-back fallback seeds differ even within the same timer tick. **/
	static var fallbackCalls = 0;

	/**
		The clock alone would leave only as many shuffles as there are
		milliseconds in the evening. So this adds what else differs from one
		start to the next: the launcher's one-time address in the arguments,
		where Windows put the program's memory, and how far the program gets in
		each of 16 milliseconds, which the rest of the PC decides.
	**/
	static function gather():Bytes {
		var parts = [Sys.args().join(" "), '${Sys.time()}', '${Sys.cpuTime()}', '${Date.now().getTime()}'];
		#if hl
		for (size in [16, 4096, 1 << 20]) parts.push(Std.string(new hl.Bytes(size).address()));
		#end
		for (_ in 0...16) {
			var from = Sys.time(), steps = 0;
			// Never more than a moment, whatever the clock does.
			while (Math.abs(Sys.time() - from) < .001 && steps < 1000000) steps++;
			parts.push('$steps ${Sys.time()}');
		}
		return Sha256.make(Bytes.ofString(parts.join("|")));
	}

	static function fallback(count:Int):Bytes {
		if (found == null) found = gather();
		var out = Bytes.alloc(count);
		var seed = '${found.toHex()}|${fallbackCalls++}|${Sys.time()}|${Sys.cpuTime()}|${haxe.Timer.stamp()}';
		var filled = 0;
		var round = 0;
		while (filled < count) {
			var block = Sha256.make(Bytes.ofString('$seed|$round'));
			var n = count - filled < block.length ? count - filled : block.length;
			out.blit(filled, block, 0, n);
			filled += n;
			round++;
		}
		return out;
	}
	#end
}
