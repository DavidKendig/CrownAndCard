// SPDX-License-Identifier: AGPL-3.0-or-later
package haxe.zip;

import js.lib.Uint16Array;
import js.lib.Uint8Array;

/**
	Unpacks zlib data in the browser build, in place of the Haxe library's own
	class of this name. The original goes bit by bit through method calls, and
	unpacking the pictures was half of the time the web build needed to start.
	This one looks codes up in tables. The native build has HashLink's own.
**/
class InflateImpl {
	static final LENGTHS = [3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258];
	static final LENGTH_BITS = [0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0];
	static final DISTANCES = [
		1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577
	];
	static final DISTANCE_BITS = [0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13];
	static final CODE_ORDER = [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15];

	/** Unpacks everything in `i`: a zlib header, deflate blocks, and a checksum that isn't checked. **/
	public static function run(i:haxe.io.Input, ?bufsize:Int):haxe.io.Bytes {
		var packed = i.readAll();
		return new InflateImpl(new Uint8Array(packed.getData(), 0, packed.length)).unpack();
	}

	final src:Uint8Array;
	var at = 0;
	var bits = 0;
	var count = 0;
	var out:Uint8Array;
	var size = 0;

	function new(src:Uint8Array) {
		this.src = src;
		out = new Uint8Array(Std.int(Math.max(1024, src.length * 4)));
	}

	function unpack():haxe.io.Bytes {
		if (src.length < 2 || src[0] & 15 != 8 || ((src[0] << 8) | src[1]) % 31 != 0) throw "Not zlib data";
		if (src[1] & 32 != 0) throw "Unsupported dictionary";
		at = 2;
		while (true) {
			var last = take(1);
			switch (take(2)) {
				case 0: stored();
				case 1: block(fixedCodes(), codes([for (_ in 0...30) 5]));
				case 2: dynamicBlock();
				default: throw "Invalid data";
			}
			if (last == 1) break;
		}
		return haxe.io.Bytes.ofData(out.slice(0, size).buffer);
	}

	/** Takes the next `n` bits (at most 16). **/
	function take(n:Int):Int {
		while (count < n) {
			if (at >= src.length) throw "Invalid data";
			bits |= src[at++] << count;
			count += 8;
		}
		var v = bits & ((1 << n) - 1);
		bits >>>= n;
		count -= n;
		return v;
	}

	function room(n:Int):Void {
		if (size + n <= out.length) return;
		var grown = new Uint8Array(Std.int(Math.max(out.length * 2, size + n)));
		grown.set(out);
		out = grown;
	}

	function stored():Void {
		at -= count >> 3; // `next` may have read whole bytes ahead
		bits = count = 0;
		if (at + 4 > src.length) throw "Invalid data";
		var n = src[at] | (src[at + 1] << 8);
		if (n != (~(src[at + 2] | (src[at + 3] << 8)) & 0xFFFF)) throw "Invalid data";
		at += 4;
		if (at + n > src.length) throw "Invalid data";
		room(n);
		out.set(src.subarray(at, at + n), size);
		at += n;
		size += n;
	}

	static function fixedCodes():Codes
		return codes([for (n in 0...288) n < 144 ? 8 : n < 256 ? 9 : n < 280 ? 7 : 8]);

	function dynamicBlock():Void {
		var literals = take(5) + 257, distances = take(5) + 1, sizes = take(4) + 4;
		var order = [for (_ in 0...19) 0];
		for (n in 0...sizes) order[CODE_ORDER[n]] = take(3);
		var lengthCodes = codes(order), lengths:Array<Int> = [], total = literals + distances;
		while (lengths.length < total) {
			var code = next(lengthCodes);
			if (code < 16) {
				lengths.push(code);
				continue;
			}
			if (code == 16 && lengths.length == 0) throw "Invalid data";
			var value = code == 16 ? lengths[lengths.length - 1] : 0;
			var times = switch (code) {
				case 16: 3 + take(2);
				case 17: 3 + take(3);
				default: 11 + take(7);
			}
			for (_ in 0...times) lengths.push(value);
		}
		if (lengths.length > total) throw "Invalid data";
		block(codes(lengths.slice(0, literals)), codes(lengths.slice(literals)));
	}

	/** Reads one code. Near the end of the data there may be fewer bits left than the longest code has. **/
	function next(c:Codes):Int {
		while (count < c.bits && at < src.length) {
			bits |= src[at++] << count;
			count += 8;
		}
		var entry = c.table[bits & c.mask], n = entry & 15;
		if (n == 0 || n > count) throw "Invalid data";
		bits >>>= n;
		count -= n;
		return entry >> 4;
	}

	function block(literals:Codes, distances:Codes):Void {
		while (true) {
			var code = next(literals);
			if (code < 256) {
				if (size == out.length) room(1);
				out[size++] = code;
				continue;
			}
			if (code == 256) return;
			code -= 257;
			if (code > 28) throw "Invalid data";
			var length = LENGTHS[code] + take(LENGTH_BITS[code]);
			var d = next(distances);
			if (d > 29) throw "Invalid data";
			var from = size - DISTANCES[d] - take(DISTANCE_BITS[d]);
			if (from < 0) throw "Invalid data";
			room(length);
			// Byte by byte: the copy may run into what it has just written.
			var to = size, end = size + length, out = out;
			while (to < end) out[to++] = out[from++];
			size = end;
		}
	}

	/** The lookup table for canonical codes of these lengths: each entry is the symbol × 16 plus its code's length. **/
	static function codes(lengths:Array<Int>):Codes {
		var longest = 1, counts = [for (_ in 0...16) 0];
		for (n in lengths) {
			counts[n]++;
			if (n > longest) longest = n;
		}
		counts[0] = 0;
		var starts = [0], code = 0;
		for (n in 1...16) {
			code = (code + counts[n - 1]) << 1;
			starts.push(code);
			if (counts[n] > 0 && code + counts[n] > 1 << n) throw "Invalid data";
		}
		var table = new Uint16Array(1 << longest);
		for (symbol in 0...lengths.length) {
			var n = lengths[symbol];
			if (n == 0) continue;
			var c = starts[n]++, reversed = 0;
			for (_ in 0...n) {
				reversed = (reversed << 1) | (c & 1);
				c >>= 1;
			}
			var entry = (symbol << 4) | n, step = 1 << n;
			while (reversed < table.length) {
				table[reversed] = entry;
				reversed += step;
			}
		}
		return {table: table, bits: longest, mask: (1 << longest) - 1};
	}
}

private typedef Codes = {final table:Uint16Array; final bits:Int; final mask:Int;}
