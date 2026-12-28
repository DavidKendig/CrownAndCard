// SPDX-License-Identifier: AGPL-3.0-or-later
package games.mahjong;

/** A set inside a concealed hand: a pung (three alike) or a chow (a run starting at `kind`). **/
typedef HandSet = {kind:Int, chow:Bool};

/** One way to read a complete hand's concealed tiles: sets plus a pair. **/
typedef Decomposition = {pair:Int, sets:Array<HandSet>};

/**
	Hand reading shared by both rule sets: complete hands (four sets and a
	pair, seven pairs, thirteen orphans), waits and shanten (how many tile
	changes the hand is from ready; 0 is ready, -1 complete). All functions
	take counts per kind (Tiles.counts) and how many sets are already melded.
**/
class Analysis {
	static final ORPHANS = [0, 8, 9, 17, 18, 26, 27, 28, 29, 30, 31, 32, 33];

	/** Every way to split the concealed tiles into (4 - melds) sets and a pair. **/
	public static function decompositions(counts:Array<Int>, melds:Int):Array<Decomposition> {
		var out:Array<Decomposition> = [];
		var c = counts.copy();
		var total = 0;
		for (n in c) total += n;
		if (total != (4 - melds) * 3 + 2) return out;
		for (p in 0...Tiles.KINDS) if (c[p] >= 2) {
			c[p] -= 2;
			var sets:Array<HandSet> = [];
			collect(c, 0, sets, s -> out.push({pair: p, sets: s.copy()}));
			c[p] += 2;
		}
		return out;
	}

	static function collect(c:Array<Int>, from:Int, sets:Array<HandSet>, found:Array<HandSet>->Void):Void {
		var i = from;
		while (i < Tiles.KINDS && c[i] == 0) i++;
		if (i >= Tiles.KINDS) {
			found(sets);
			return;
		}
		if (c[i] >= 3) {
			c[i] -= 3;
			sets.push({kind: i, chow: false});
			collect(c, i, sets, found);
			sets.pop();
			c[i] += 3;
		}
		if (Tiles.isSuited(i) && Tiles.rank(i) <= 7 && c[i + 1] > 0 && c[i + 2] > 0) {
			c[i]--;
			c[i + 1]--;
			c[i + 2]--;
			sets.push({kind: i, chow: true});
			collect(c, i, sets, found);
			sets.pop();
			c[i]++;
			c[i + 1]++;
			c[i + 2]++;
		}
	}

	/** Seven different pairs (a closed hand only). **/
	public static function isSevenPairs(counts:Array<Int>, melds:Int):Bool {
		if (melds > 0) return false;
		var pairs = 0;
		for (n in counts) {
			if (n == 2) pairs++;
			else if (n != 0) return false;
		}
		return pairs == 7;
	}

	/** One of each terminal and honor, plus a second of any one of them. **/
	public static function isThirteenOrphans(counts:Array<Int>, melds:Int):Bool {
		if (melds > 0) return false;
		var pair = false;
		for (k in 0...Tiles.KINDS) {
			var orphan = ORPHANS.indexOf(k) >= 0;
			if (!orphan && counts[k] > 0) return false;
			if (orphan && counts[k] == 0) return false;
			if (counts[k] == 2) {
				if (pair) return false;
				pair = true;
			}
			if (counts[k] > 2) return false;
		}
		return pair;
	}

	public static function isComplete(counts:Array<Int>, melds:Int):Bool {
		return decompositions(counts, melds).length > 0 || isSevenPairs(counts, melds) || isThirteenOrphans(counts, melds);
	}

	/**
		Kinds that would complete a 13-tile (or 13 - 3n) hand. A kind the player already
		holds four of, the tiles in their melds (`melded`) included, can't be waited on:
		there is no fifth, so a hand with no other wait isn't ready.
	**/
	public static function waits(counts:Array<Int>, melds:Int, ?melded:Array<Int>):Array<Int> {
		var out = [];
		for (k in 0...Tiles.KINDS) {
			if (counts[k] + (melded == null ? 0 : melded[k]) >= 4) continue;
			counts[k]++;
			if (isComplete(counts, melds)) out.push(k);
			counts[k]--;
		}
		return out;
	}

	/** Tiles from ready: -1 complete, 0 ready (tenpai), and so on. **/
	public static function shanten(counts:Array<Int>, melds:Int):Int {
		var best = standardShanten(counts, melds);
		if (melds == 0) {
			best = Std.int(Math.min(best, sevenPairsShanten(counts)));
			best = Std.int(Math.min(best, orphansShanten(counts)));
		}
		return best;
	}

	public static function sevenPairsShanten(counts:Array<Int>):Int {
		var pairs = 0, kinds = 0;
		for (n in counts) if (n > 0) {
			kinds++;
			if (n >= 2) pairs++;
		}
		return 6 - pairs + Std.int(Math.max(0, 7 - kinds));
	}

	public static function orphansShanten(counts:Array<Int>):Int {
		var kinds = 0, pair = false;
		for (k in ORPHANS) if (counts[k] > 0) {
			kinds++;
			if (counts[k] >= 2) pair = true;
		}
		return 13 - kinds - (pair ? 1 : 0);
	}

	/**
		Four sets and a pair: 2 × (sets needed - sets) - partial sets - pair (-1
		complete, 0 ready), with partials capped by the sets still needed. Sets never
		cross suits, so each suit is split by itself and the best mix of the four wins.
	**/
	public static function standardShanten(counts:Array<Int>, melds:Int):Int {
		var need = 4 - melds;
		var mix = splits(counts, 0, 9);
		for (suit in 1...4) {
			var more = splits(counts, suit * 9, suit < 3 ? 9 : 7);
			var next = [for (_ in 0...10) -1];
			for (a in 0...10) if (mix[a] >= 0) for (b in 0...10) if (more[b] >= 0) {
				var pair = Std.int(a / 5) + Std.int(b / 5), sets = a % 5 + b % 5;
				if (pair > 1 || sets > need) continue;
				var at = pair * 5 + sets;
				if (mix[a] + more[b] > next[at]) next[at] = mix[a] + more[b];
			}
			mix = next;
		}
		var best = 8;
		for (i in 0...10) if (mix[i] >= 0) {
			var left = need - i % 5;
			var s = 2 * left - Std.int(Math.min(mix[i], left)) - Std.int(i / 5);
			if (s < best) best = s;
		}
		return best;
	}

	static final known = new Map<Int, Array<Int>>();

	/**
		The most partial sets (pairs and two tiles of a run) the `n` kinds from `first`
		make beside each number of whole sets, without a pair for the hand (entries
		0-4) and with one (5-9); -1 where there's no such split. Remembered: the same
		few suits come up over and over.
	**/
	static function splits(counts:Array<Int>, first:Int, n:Int):Array<Int> {
		var key = n;
		for (i in first...first + n) key = key * 5 + counts[i];
		var out = known.get(key);
		if (out != null) return out;
		out = [for (_ in 0...10) -1];
		var c = counts.slice(first, first + n).concat([0, 0]), run = n == 9;
		function search(i:Int, sets:Int, partials:Int, pair:Int):Void {
			while (i < n && c[i] == 0) i++;
			if (i >= n) {
				var at = pair * 5 + sets;
				if (partials > out[at]) out[at] = partials;
				return;
			}
			if (c[i] >= 3 && sets < 4) {
				c[i] -= 3;
				search(i, sets + 1, partials, pair);
				c[i] += 3;
			}
			if (c[i] >= 2) {
				c[i] -= 2;
				if (pair == 0) search(i, sets, partials, 1);
				search(i, sets, partials + 1, pair);
				c[i] += 2;
			}
			if (run) for (gap in 1...3) if (c[i + gap] > 0) {
				c[i]--;
				c[i + gap]--;
				search(i, sets, partials + 1, pair);
				if (gap == 1 && c[i + 2] > 0 && sets < 4) {
					c[i + 2]--;
					search(i, sets + 1, partials, pair);
					c[i + 2]++;
				}
				c[i]++;
				c[i + gap]++;
			}
			// Leave this tile as a loose single.
			c[i]--;
			search(i, sets, partials, pair);
			c[i]++;
		}
		search(0, 0, 0, 0);
		known.set(key, out);
		return out;
	}
}
