// SPDX-License-Identifier: AGPL-3.0-or-later
package ui;

import art.CardArt;
import art.FoyerArt;
import cards.Card;
import games.PlayLog;
import render.Palette;
import render.Resolution;

/**
	The Video Poker machine's cards (§6.4): 56×78 grid units, twice the area
	of those on the tables, with a rank to read at a glance and one large
	pip. The card, the pips and the court portraits come from the authored
	faces (res/cards/faces), the index from PixelGlyphs as in ui.CardFaces.
**/
class MachineCards {
	public static inline var W = 56;
	public static inline var H = 78;

	final palette:Palette;
	final faces:Array<Null<h2d.Tile>> = [];
	var backTile:Null<h2d.Tile>;

	public function new(palette:Palette) this.palette = palette;

	public function face(card:Card):h2d.Tile {
		var t = faces[card.index];
		if (t == null) faces[card.index] = t = Resolution.tile(W, H, (pw, ph) -> draw(card, pw, ph));
		return t;
	}

	public function back():h2d.Tile {
		if (backTile == null) backTile = Resolution.tile(W, H, (pw, ph) -> FoyerArt.resized(source("cards/back.png"), palette, pw, ph));
		return backTile;
	}

	static function source(path:String):hxd.Pixels return hxd.Res.load(path).toImage().getPixels();

	function draw(card:Card, pw:Int, ph:Int):hxd.Pixels {
		var d = Resolution.density, court = card.rank >= Card.JACK && card.rank <= Card.KING;
		var ace = source(CardArt.path(Card.of(Card.ACE, card.suit)));
		// The ace's card, with its face wiped clean inside the border.
		var px = FoyerArt.resized(ace, palette, pw, ph), clean = px.getPixel(pw >> 1, Std.int(ph * .1)), rim = Math.round(3 * d);
		for (y in rim...ph - rim) for (x in rim...pw - rim) px.setPixel(x, y, clean);
		// Its pip, on 74 of the picture's 200 columns, tells the ink as well: above the middle, where a club has a gap.
		var pip = part(ace, 63, 103, 74, 74, 34, 34), ink = pip.getPixel(pip.width >> 1, Std.int(pip.height * .36));
		if (court) lay(part(source(CardArt.path(card)), 47, 34, 106, 212, 33, 66), px, 19, 6);
		else lay(pip, px, 17, 35);
		var big = Math.round(2.2 * d), small = Math.round(1.4 * d);
		PixelGlyphs.drawText(px, card.rank == 10 ? "|0" : PlayLog.rank(card.rank), Math.round(4.5 * d), Math.round(5 * d), ink, big);
		PixelGlyphs.drawSuit(px, card.suit, Math.round(4.5 * d), Math.round(8 * d) + PixelGlyphs.CHAR_H * big, ink, false, small);
		return px;
	}

	/** A piece of an authored picture, `w` × `h` grid units in size. **/
	function part(from:hxd.Pixels, x:Int, y:Int, sw:Int, sh:Int, w:Int, h:Int):hxd.Pixels
		return FoyerArt.resized(from.sub(x, y, sw, sh), palette, Resolution.px(w), Resolution.px(h));

	static function lay(piece:hxd.Pixels, on:hxd.Pixels, x:Int, y:Int):Void
		on.blit(Resolution.px(x), Resolution.px(y), piece, 0, 0, piece.width, piece.height);
}
