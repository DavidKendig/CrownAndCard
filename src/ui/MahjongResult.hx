// SPDX-License-Identifier: AGPL-3.0-or-later
package ui;

import games.mahjong.MahjongGame;
import games.mahjong.Tiles;
import render.Resolution;
import ui.MahjongLayout;

/** A face-up tile's box on the screen, for the name shown under the mouse. **/
typedef TileSpot = {x:Float, y:Float, w:Float, h:Float, kind:Int, dora:Bool};

/**
	What the table sees at the end of a Mahjong hand (§6.4). A winner turns
	their hand up with the winning tile set apart, the melds as they lay on the
	table and, in Riichi, the dora and ura-dora indicators, then the score. At a
	drawn Riichi hand every ready player shows theirs and the others leave
	theirs face down. The hands that stay closed are never told.
**/
class MahjongResult extends h2d.Object {
	static inline var TILE_GAP = 1.5;
	static inline var LINE = 12;

	/** From the hand to the winning tile, and to the melds. **/
	static inline var APART = 7.5;

	/** More scoring lines than this go two to a row, where there's room. **/
	static inline var FEW_LINES = 6;

	public final spots:Array<TileSpot> = [];

	final tiles:TileFaces;
	var shown:Null<HandResult> = null;
	var width = 0;
	var version = -1;
	var bottom = 0.0;

	/** While laying out, how far down the rows have come and how wide the widest is; after that, the height of the sheet. **/
	var down = 0.0;

	var widest = 0.0;
	var sheetWidth = 0.0;

	public function new(tiles:TileFaces) {
		super();
		this.tiles = tiles;
	}

	/** Shows the result of the hand on a screen `w` wide. Returns where its choices go. **/
	public function show(game:MahjongGame, names:Array<String>, w:Int):Float {
		visible = true;
		if (shown != game.result || width != w || version != Resolution.version) {
			shown = game.result;
			width = w;
			version = Resolution.version;
			build(game, names);
		}
		return bottom;
	}

	/** Whether the sheet lies over a line of the table's text, which then has to go: half a line would stick out. **/
	public function covers(t:h2d.Text):Bool
		return t.x < width / 2 + sheetWidth / 2 && t.x + t.textWidth > width / 2 - sheetWidth / 2 && t.y < y + down && t.y + t.textHeight > y;

	function build(game:MahjongGame, names:Array<String>):Void {
		removeChildren();
		spots.resize(0);
		var sheet = new h2d.Graphics(this);
		down = 8;
		widest = 236;
		var r = shown, size = new MahjongLayout(width).size;
		line(r.title.toUpperCase(), TableKit.GOLD);
		down += 4;
		if (r.winner >= 0) won(game, size) else drawn(game, names, size);
		var changes = [for (i in 0...4) if (r.deltas[i] != 0) '${names[i]} ${r.deltas[i] > 0 ? "+" : ""}${r.deltas[i]}'];
		wrapped(changes, "     ", TableKit.CREAM);
		down += 28;
		var top = Resolution.snap(Math.max(20, 166 - down / 2));
		sheetWidth = widest + 24;
		TableKit.panel(sheet, width / 2 - sheetWidth / 2, 0, sheetWidth, down, 1);
		setPosition(0, top);
		for (s in spots) s.y += top;
		bottom = top + down - 23;
	}

	function won(game:MahjongGame, size:TileSize):Void {
		var r = shown, p = game.players[r.winner];
		var hand = p.hand.copy();
		if (r.from < 0) hand.remove(r.tile);
		var step = size.width + TILE_GAP, meldRow = MahjongLayout.rowLength(game.variant, r.winner, p.melds, size);
		var total = (hand.length + 1) * step - TILE_GAP + APART + (p.melds.length > 0 ? APART + meldRow : 0);
		var x = width / 2 - total / 2, base = down + rowHeight(p.melds, game.variant, size);
		for (k in hand) {
			upright(k, true, x, base, size);
			x += step;
		}
		upright(r.tile, true, x + APART, base, size);
		TileFaces.outline(new h2d.Graphics(this), Resolution.snap(x + APART), Resolution.snap(base - size.height), size.width, size.height);
		lay(MahjongLayout.row(game.variant, r.winner, p.melds, size, x + 2 * APART + size.width + meldRow, base), size);
		widest = Math.max(widest, total);
		down = base + 6;
		if (game.variant == Riichi) {
			var groups = [{label: "Dora", kinds: game.indicators.slice(0, game.doraShown)}];
			if (r.ura.length > 0) groups.push({label: "Ura-dora", kinds: r.ura});
			labeled(groups, Compact, true);
		} else if (p.flowers.length > 0) labeled([{label: "Flowers", kinds: p.flowers}], Flower, false);
		var rows = r.lines.length > FEW_LINES ? MahjongLayout.paired(r.lines, "   ·   ", fits) : r.lines;
		for (l in rows) line(l, TableKit.CREAM);
		line(r.value, TableKit.GOLD);
		if (r.bonus != "") line(r.bonus, TableKit.CREAM);
		down += 4;
	}

	function drawn(game:MahjongGame, names:Array<String>, size:TileSize):Void {
		if (game.variant == Classic) {
			line("Nobody scores and nobody shows a hand.", TableKit.CREAM);
			if (game.phase != GameOver) line(game.dealer == 0 ? "You deal again." : '${names[game.dealer]} deals again.', TableKit.CREAM);
			return;
		}
		var step = size.width + TILE_GAP, labelWidth = 100;
		var total = labelWidth + 13 * step;
		for (p in game.players) total = Math.max(total, labelWidth + p.hand.length * step + APART + MahjongLayout.rowLength(Riichi, 0, p.melds, size));
		var left = width / 2 - total / 2, ready = 0;
		for (s in 0...4) {
			var p = game.players[s], up = shown.shown[s], base = down + rowHeight(p.melds, Riichi, size);
			if (up) ready++;
			text(names[s], left, base - size.height, TableKit.CREAM);
			text(up ? "Ready" : "Not ready", left, base - size.height + 11, up ? TableKit.GOLD : TableKit.DIM);
			var x = left + labelWidth;
			for (k in p.hand) {
				upright(k, up, x, base, size);
				x += step;
			}
			lay(MahjongLayout.row(Riichi, s, p.melds, size, x + APART + MahjongLayout.rowLength(Riichi, s, p.melds, size), base), size);
			down = base + 4;
		}
		widest = Math.max(widest, total);
		down += 2;
		if (ready == 0 || ready == 4) line(ready == 0 ? "Nobody is ready: no points change hands." : "Everyone is ready: no points change hands.", TableKit.CREAM);
	}

	/** Room for a row of tiles, with a fourth tile laid on top of a kong's sideways one. **/
	static function rowHeight(melds:Array<Meld>, variant:Variant, size:TileSize):Float {
		if (variant == Riichi) for (m in melds) if (m.added) return 2 * size.width;
		return size.height;
	}

	/** Small rows of tiles, each after its name, next to each other. **/
	function labeled(groups:Array<{label:String, kinds:Array<Int>}>, size:TileSize, dora:Bool):Void {
		var step = size.width + TILE_GAP;
		var texts = [for (g in groups) text(g.label, 0, down + size.height / 2 - 6, TableKit.DIM)];
		var total = -12.0;
		for (i in 0...groups.length) total += texts[i].textWidth + 5 + groups[i].kinds.length * step - TILE_GAP + 12;
		var x = width / 2 - total / 2;
		for (i in 0...groups.length) {
			texts[i].x = Math.round(x);
			x += texts[i].textWidth + 5;
			for (k in groups[i].kinds) {
				upright(k, true, x, down + size.height, size, dora);
				x += step;
			}
			x += 12 - TILE_GAP;
		}
		widest = Math.max(widest, total);
		down += size.height + 5;
	}

	/** Parts on one line, or on two when one is too long for the screen. **/
	function wrapped(parts:Array<String>, between:String, color:Int):Void {
		if (parts.length == 0) return;
		var all = parts.join(between);
		if (fits(all)) line(all, color);
		else {
			line(parts.slice(0, 2).join(between), color);
			line(parts.slice(2).join(between), color);
		}
	}

	/** Whether a line fits on the screen with some of the table on both sides. **/
	function fits(s:String):Bool {
		var t = text(s, 0, 0, TableKit.CREAM);
		t.remove();
		return t.textWidth <= width - 60;
	}

	function line(s:String, color:Int):Void center(text(s, 0, down, color));

	function center(t:h2d.Text):Void {
		t.x = Math.round(width / 2 - t.textWidth / 2);
		widest = Math.max(widest, t.textWidth);
		down += LINE;
	}

	function text(s:String, x:Float, y:Float, color:Int):h2d.Text {
		var t = TableKit.text(this, color);
		t.text = s;
		t.setPosition(Math.round(x), Math.round(y));
		return t;
	}

	/** One upright tile standing on `base`. **/
	function upright(kind:Int, faceUp:Bool, x:Float, base:Float, size:TileSize, dora = false):Void
		lay([{kind: kind, faceUp: faceUp, x: x, y: base - size.height, w: size.width, h: size.height, turn: 0}], size, dora);

	function lay(placed:Array<PlacedTile>, size:TileSize, dora = false):Void {
		for (t in placed) {
			var b = new h2d.Bitmap(t.faceUp ? tiles.face(t.kind, size, t.turn) : tiles.back(size, t.turn), this);
			b.setPosition(Resolution.snap(t.x), Resolution.snap(t.y));
			if (t.faceUp) spots.push({x: b.x, y: b.y, w: t.w, h: t.h, kind: t.kind, dora: dora});
		}
	}
}
