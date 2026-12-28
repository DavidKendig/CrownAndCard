// SPDX-License-Identifier: AGPL-3.0-or-later
package ui;

import games.mahjong.MahjongGame;
import ui.MahjongLayout;
import utest.Assert;
import utest.Test;

/** Where the tiles lie on the Mahjong table: which way round, in whose corner, and never on top of each other. **/
class MahjongLayoutTest extends Test {
	/** 4:3, 16:9 and 21:9. **/
	static final WIDTHS = [480, 640, 853];

	static function pung(kind:Int, from:Int):Meld return {type: Pung, kind: kind, from: from, called: kind, added: false};

	static function kong(kind:Int, from:Int, added = false):Meld return {type: Kong, kind: kind, from: from, called: kind, added: added};

	static function near(a:Float, b:Float, ?pos:haxe.PosInfos):Void Assert.floatEquals(a, b, .001, null, pos);

	/** The one tile lying across the others of a meld. **/
	static function across(tiles:Array<PlacedTile>, seat:Int):PlacedTile {
		var out = tiles.filter(t -> t.turn != seat);
		Assert.equals(1, out.length);
		return out[0];
	}

	function testEverySizeIsWholePixels() {
		for (size in [Hand, Table, Compact, Flower]) for (lines in [480, 720]) for (side in [size.width, size.height]) {
			var pixels = side * lines / 360;
			near(Math.round(pixels), pixels);
		}
	}

	/** Seen from the table's middle, each player's tiles stand the right way up for that player. **/
	function testMeldsFaceTheirPlayer() {
		var l = new MahjongLayout(640);
		for (seat in 0...4) {
			var tiles = l.melds(seat, Riichi, [pung(5, (seat + 3) % 4)], 600);
			Assert.equals(3, tiles.length);
			Assert.equals(2, tiles.filter(t -> t.turn == seat).length);
			// The sideways tile is turned a quarter to the left of the others.
			Assert.equals((seat + 1) % 4, across(tiles, seat).turn);
		}
	}

	/** The sideways tile points at the player it came from: on the screen that's the end of the meld nearest their seat. **/
	function testTheSidewaysTileIsAtTheDiscardersEnd() {
		var l = new MahjongLayout(640);
		for (seat in 0...4) for (by in 1...4) {
			var tiles = l.melds(seat, Riichi, [pung(5, (seat + by) % 4)], 600);
			var a = across(tiles, seat);
			// How far along the meld, from the left end as its owner sees it.
			var along = [a.x - lowest(tiles, t -> t.x), highest(tiles, t -> t.y + t.h) - a.y - a.h, highest(tiles, t -> t.x + t.w) - a.x - a.w, a.y - lowest(tiles, t -> t.y)][seat];
			near(by == 3 ? 0 : by == 2 ? Table.width : 2 * Table.width, along);
		}
	}

	/** Every row of melds stands on the edge nearest its player, sideways tiles too. **/
	function testMeldsStandOnTheirPlayersEdge() {
		var l = new MahjongLayout(640);
		for (seat in 0...4) for (t in l.melds(seat, Riichi, [pung(5, (seat + 2) % 4), pung(8, (seat + 3) % 4)], 600))
			near([MahjongLayout.HAND_Y + Hand.height, l.right, 27, l.left][seat], [t.y + t.h, t.x + t.w, t.y, t.x][seat]);
	}

	/** The first meld lies nearest the player's right-hand corner, the next to its left (WRC 8.12). **/
	function testTheFirstMeldIsNearestTheCorner() {
		var l = new MahjongLayout(640);
		for (seat in 0...4) {
			var tiles = l.melds(seat, Riichi, [pung(5, (seat + 3) % 4), pung(8, (seat + 3) % 4)], 600);
			var first = tiles.filter(t -> t.kind == 5), second = tiles.filter(t -> t.kind == 8);
			switch seat {
				case 0:
					near(600, highest(first, t -> t.x + t.w));
					Assert.isTrue(highest(second, t -> t.x + t.w) < lowest(first, t -> t.x));
				case 1:
					Assert.isTrue(highest(first, t -> t.y + t.h) < lowest(second, t -> t.y));
				case 2:
					near(l.left, lowest(first, t -> t.x));
					Assert.isTrue(highest(first, t -> t.x + t.w) < lowest(second, t -> t.x));
				default:
					Assert.isTrue(highest(second, t -> t.y + t.h) < lowest(first, t -> t.y));
			}
		}
	}

	/** Riichi lays the fourth tile of an added kong against the sideways one, on the table's side. **/
	function testAnAddedKongsTileTouchesTheSidewaysOne() {
		var l = new MahjongLayout(640);
		for (seat in 0...4) {
			var turned = l.melds(seat, Riichi, [kong(5, (seat + 2) % 4, true)], 600).filter(t -> t.turn != seat);
			Assert.equals(2, turned.length);
			var a = turned[0], b = turned[1];
			near([a.x, a.x - b.w, a.x, a.x + a.w][seat], b.x);
			near([a.y - b.h, a.y, a.y + a.h, a.y][seat], b.y);
		}
	}

	/** A riichi tile takes more room in its row and leaves the rows under it alone. **/
	function testPondRows() {
		var l = new MahjongLayout(640);
		var pond = l.pond(0, [for (i in 0...20) {kind: i, faceUp: true, sideways: i == 7, stacked: false}]);
		for (i in 0...20) {
			Assert.equals(i == 7 ? 1 : 0, pond[i].turn);
			near(l.pondY(0) + (Std.int(i / 6) + 1) * Table.height, pond[i].y + pond[i].h);
			if (i % 6 == 0) near(l.pondX(0), pond[i].x);
			else near(pond[i - 1].x + pond[i - 1].w + 1.5, pond[i].x);
		}
		near(Table.height, pond[7].w);
		near(Table.width, pond[7].h);
	}

	/** The busiest table there can be: ponds of 24 with a riichi tile, and three open melds for everyone, whatever they're made of. **/
	function testNothingOverlapsWithThreeMeldsEach() {
		for (w in WIDTHS) for (variant in [Riichi, Classic]) for (mix in 0...4) busy(w, variant, seat -> [
			mix % 2 == 0 ? pung(27, (seat + 3) % 4) : kong(27, (seat + 1) % 4),
			{type: Chow, kind: 3, from: (seat + 3) % 4, called: 4, added: false},
			mix < 2 ? pung(31, (seat + 2) % 4) : kong(31, (seat + 1 + mix) % 4, true),
		]);
	}

	/** Four kongs for one player, the longest row there is, beside the others' pungs. **/
	function testFourKongsFit() {
		for (w in WIDTHS) for (who in 0...4) busy(w, Riichi, seat -> seat == who
			? [kong(27, (seat + 1) % 4), kong(28, (seat + 2) % 4), {type: ClosedKong, kind: 29, from: -1, called: -1, added: false}, kong(30, (seat + 3) % 4)]
			: [pung(9, (seat + 3) % 4)]);
	}

	/** Scoring lines go two to a row, but not where that would run off a narrow screen. **/
	function testLinesArePairedWhereTheyFit() {
		function rows(lines:Array<String>) return MahjongLayout.paired(lines, " + ", s -> s.length <= 11).join("|");
		Assert.equals("a + b|c + d|e", rows(["a", "b", "c", "d", "e"]));
		Assert.equals("a|long one|long two|b + c", rows(["a", "long one", "long two", "b", "c"]));
		Assert.equals("a + b|much longer than a row", rows(["a", "b", "much longer than a row"]));
	}

	function busy(w:Int, variant:Variant, melds:Int->Array<Meld>):Void {
		var l = new MahjongLayout(w);
		var tiles:Array<PlacedTile> = [];
		for (s in 1...4) tiles = tiles.concat(l.melds(s, variant, melds(s)));
		var yours = melds(0), count = 14 - 3 * yours.length;
		var hand = l.hand(count, true, variant, yours);
		tiles = tiles.concat(l.melds(0, variant, yours, hand.corner));
		for (x in hand.x) tiles.push({kind: 0, faceUp: true, x: x, y: MahjongLayout.HAND_Y - MahjongLayout.LIFT, w: Hand.width, h: Hand.height, turn: 0});
		for (s in 0...4) tiles = tiles.concat(l.pond(s, [for (i in 0...24) {kind: i, faceUp: true, sideways: variant == Riichi && i == 9, stacked: false}]));
		for (i in 0...5) tiles.push({kind: 0, faceUp: false, x: l.doraX(i), y: l.pondY(2), w: l.size.width, h: l.size.height, turn: 0});
		var trouble = "";
		for (i in 0...tiles.length) {
			var a = tiles[i];
			if (a.x < 0 || a.y < 25 || a.x + a.w > w || a.y + a.h > 341) trouble = 'off the table: $a';
			for (b in tiles.slice(i + 1)) if (a.x < b.x + b.w - .01 && b.x < a.x + a.w - .01 && a.y < b.y + b.h - .01 && b.y < a.y + a.h - .01)
				trouble = '$a lies on $b';
		}
		Assert.equals("", trouble, '$variant, $w wide: $trouble');
	}

	static function lowest(tiles:Array<PlacedTile>, f:PlacedTile->Float):Float {
		var out = Math.POSITIVE_INFINITY;
		for (t in tiles) out = Math.min(out, f(t));
		return out;
	}

	static function highest(tiles:Array<PlacedTile>, f:PlacedTile->Float):Float return -lowest(tiles, t -> -f(t));
}
