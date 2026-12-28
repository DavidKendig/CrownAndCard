// SPDX-License-Identifier: AGPL-3.0-or-later
package games.mahjong;

import games.mahjong.MahjongGame;

/** One decision on your own turn. **/
enum TurnChoice {
	Win;
	DeclareKong(kind:Int);
	Discard(tile:Int, riichi:Bool);
}

/**
	Normal-difficulty Mahjong opponents (§9.3). Tile efficiency: discard to
	the lowest shanten, then keep the most tiles that improve the hand, and
	shed isolated honors and terminals first. Far from ready while someone is
	in riichi, it throws safe tiles (that player's own discards). It always
	takes a win, declares riichi when ready, and calls only to get closer to
	ready (in Riichi, only when the call keeps a yaku in reach).
	It decides from a SeatView, so from nothing its seat can't see.
	Deterministic: no random stream needed.
**/
class MahjongAi {
	public static function turn(v:SeatView):TurnChoice {
		if (v.canWin) return Win;
		var melds = v.melds.length, counts = Tiles.counts(v.hand);
		for (k in v.kongs) {
			// Kong only when it doesn't set the hand back.
			var c = counts.copy(), closed = c[k] == 4;
			c[k] -= closed ? 4 : 1;
			if (Analysis.shanten(c, melds + (closed ? 1 : 0)) <= Analysis.shanten(counts, melds)) return DeclareKong(k);
		}
		if (v.seats[v.seat].riichi) return Discard(v.drawn, false);
		var tile = bestDiscard(v);
		if (v.riichi.indexOf(tile) < 0) return Discard(tile, false);
		// Riichi only while a winning tile may still turn up.
		counts[tile]--;
		return Discard(tile, ukeire(counts, melds, 0, visibleCounts(v)) > 0);
	}

	public static function bestDiscard(v:SeatView):Int {
		var melds = v.melds.length;
		var counts = Tiles.counts(v.hand);
		var visible = visibleCounts(v);
		var threat = false;
		for (s in 0...4) if (s != v.seat && v.seats[s].riichi) threat = true;
		var farFromReady = threat && afterBestDiscard(counts, melds, []) >= 2;
		var best = v.legal[0], bestShanten = 99, bestUkeire = -1, bestSafe = false, bestIsolation = -1;
		for (t in v.legal) {
			counts[t]--;
			var sh = Analysis.shanten(counts, melds);
			var uk = sh <= 2 ? ukeire(counts, melds, sh, visible) : 0;
			counts[t]++;
			var safe = threat && isSafe(v, t);
			var iso = isolation(counts, t);
			// Far from ready against a riichi: safety first.
			var better = if (farFromReady && safe != bestSafe) safe
				else if (sh != bestShanten) sh < bestShanten
				else if (uk != bestUkeire) uk > bestUkeire
				else iso > bestIsolation;
			if (better) {
				best = t;
				bestShanten = sh;
				bestUkeire = uk;
				bestSafe = safe;
				bestIsolation = iso;
			}
		}
		return best;
	}

	/** The lowest shanten one discard can leave, `barred` tiles aside. **/
	static function afterBestDiscard(counts:Array<Int>, melds:Int, barred:Array<Int>):Int {
		var best = 99;
		for (k in 0...Tiles.KINDS) if (counts[k] > 0 && barred.indexOf(k) < 0) {
			counts[k]--;
			best = Std.int(Math.min(best, Analysis.shanten(counts, melds)));
			counts[k]++;
		}
		return best;
	}

	/** How many unseen tiles would lower the shanten. **/
	static function ukeire(counts:Array<Int>, melds:Int, current:Int, visible:Array<Int>):Int {
		var total = 0;
		for (k in 0...Tiles.KINDS) {
			var left = 4 - visible[k] - counts[k];
			if (left <= 0) continue;
			counts[k]++;
			if (Analysis.shanten(counts, melds) < current) total += left;
			counts[k]--;
		}
		return total;
	}

	/** Loose tiles go first: honors and terminals with no neighbors score highest. **/
	static function isolation(counts:Array<Int>, t:Int):Int {
		var score = 0;
		if (counts[t] > 1) return 0;
		if (Tiles.isHonor(t)) score += 3;
		else {
			if (Tiles.isTerminal(t)) score += 1;
			for (d in [-2, -1, 1, 2]) {
				var n = t + d;
				if (n >= 0 && Tiles.isSuited(n) && Tiles.suit(n) == Tiles.suit(t) && counts[n] > 0) score -= 1;
			}
			score += 2;
		}
		return score;
	}

	/** Whether everyone in riichi has discarded the tile themselves, so they can't win on it. **/
	static function isSafe(v:SeatView, t:Int):Bool {
		for (s in 0...4) if (s != v.seat && v.seats[s].riichi && v.seats[s].discards.indexOf(t) < 0) return false;
		return true;
	}

	/** Tiles lying face up: the ponds, the melds (a claimed discard is counted there) and the dora indicators. **/
	static function visibleCounts(v:SeatView):Array<Int> {
		var c = [for (_ in 0...Tiles.KINDS) 0];
		for (q in v.seats) {
			for (i in 0...q.discards.length) if (!q.claimed[i]) c[q.discards[i]]++;
			for (m in q.melds) switch m.type {
				case Chow:
					c[m.kind]++;
					c[m.kind + 1]++;
					c[m.kind + 2]++;
				case Pung:
					c[m.kind] += 3;
				default:
					c[m.kind] += 4;
			}
		}
		for (t in v.indicators) c[t]++;
		return c;
	}

	/** Which claim (if any) to make on the tile on offer. **/
	public static function claim(v:SeatView):Null<Claim> {
		if (v.claims.indexOf(Ron) >= 0) return Ron;
		var t = v.offered, melds = v.melds.length;
		var counts = Tiles.counts(v.hand);
		var best:Null<Claim> = null, bestShanten = Analysis.shanten(counts, melds);
		for (o in v.claims) {
			var c = counts.copy();
			switch o {
				case Pon:
					c[t] -= 2;
				case Chi(low):
					for (k in [low, low + 1, low + 2]) if (k != t) c[k]--;
				default:
					continue; // exposed kongs aren't worth it for this AI
			}
			// After calling, one tile goes (not one the call bars).
			var after = afterBestDiscard(c, melds + 1, MahjongGame.barredBy(v.variant, o, t));
			if (after >= bestShanten) continue;
			if (v.variant == Riichi && !keepsYaku(v, o, t)) continue;
			best = o;
			bestShanten = after;
		}
		return best;
	}

	/** Riichi: an open hand needs a yaku. This AI goes for a value pung, or all simples. **/
	static function keepsYaku(v:SeatView, o:Claim, t:Int):Bool {
		function valued(k:Int) return Tiles.isDragon(k) || k == v.seatWind || k == v.roundWind;
		if (o == Pon && valued(t)) return true;
		for (m in v.melds) if (m.type != Chow && valued(m.kind)) return true;
		// All simples: every tile in hand and melds simple (allowing one stray to discard).
		var strays = 0;
		for (k in v.hand) if (!Tiles.isSimple(k)) strays++;
		for (m in v.melds) if (m.type == Chow ? (Tiles.rank(m.kind) == 1 || Tiles.rank(m.kind) == 7) : !Tiles.isSimple(m.kind)) return false;
		var callOk = switch o {
			case Chi(low): Tiles.rank(low) >= 2 && Tiles.rank(low) <= 6;
			default: Tiles.isSimple(t);
		}
		return callOk && strays <= 1;
	}
}
