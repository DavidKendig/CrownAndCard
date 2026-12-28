// SPDX-License-Identifier: AGPL-3.0-or-later
package games.mahjong;

import games.mahjong.MahjongGame;

/** One tile lying on the table: face up or down, upright or `sideways` (a quarter turn), or `stacked` on the sideways tile before it. **/
typedef LaidTile = {kind:Int, faceUp:Bool, sideways:Bool, stacked:Bool};

/**
	Which tiles lie sideways, face down or stacked: the part of the table every
	player has to be able to read. All of it is from the point of view of the
	player whose tiles they are.

	- Riichi: World Riichi Championship rules 2025, 8.0 (ponds), 8.9 (the riichi
	  discard) and 8.12 (melds).
	- Classic: the Zung Jung rules from Hong Kong, as the World Series of Mahjong
	  prints them, which spell out what Hong Kong tables do.
**/
class TileLayout {
	/** Tiles in one row of a pond. **/
	public static inline var ROW = 6;

	/**
		A meld from left to right. The called tile lies sideways at the end nearest
		the player it came from: first from the left, in the middle (second of four)
		from across, last from the right.

		- A run is only called from the left. Riichi puts the called tile first;
		  Classic keeps the run in order and turns it where it stands.
		- A kong made from a called pung keeps its sideways tile. Riichi lays the
		  fourth tile sideways too, touching it; Classic adds it upright at the end
		  away from it.
		- A closed kong turns nothing sideways and hides its two outer tiles, so
		  everyone sees which kong it is and that it counts as concealed.
	**/
	public static function meld(variant:Variant, m:Meld, seat:Int):Array<LaidTile> {
		var from = (m.from - seat + 4) % 4;
		return switch m.type {
			case Chow:
				var run = [m.kind, m.kind + 1, m.kind + 2];
				if (variant == Riichi) {
					run.remove(m.called);
					run.unshift(m.called);
				}
				[for (k in run) tile(k, k == m.called)];
			case ClosedKong:
				[for (i in 0...4) {kind: m.kind, faceUp: i == 1 || i == 2, sideways: false, stacked: false}];
			case Pung, Kong:
				var n = m.type == Pung || m.added ? 3 : 4;
				var turned = from == 3 ? 0 : from == 2 ? 1 : n - 1;
				var out = [for (i in 0...n) tile(m.kind, i == turned)];
				if (m.added) {
					if (variant == Riichi) out.insert(turned + 1, {kind: m.kind, faceUp: true, sideways: true, stacked: true});
					else if (turned == n - 1) out.unshift(tile(m.kind, false));
					else out.push(tile(m.kind, false));
				}
				out;
		}
	}

	static function tile(kind:Int, sideways:Bool):LaidTile return {kind: kind, faceUp: true, sideways: sideways, stacked: false};

	/** The discards still lying in front of a player, in order. Claimed ones have gone to a meld and the next discard took their place. **/
	public static function pond(p:MjPlayer):Array<LaidTile>
		return [for (i in 0...p.discards.length) if (!p.claimed[i]) tile(p.discards[i], p.sideways[i])];
}
