// SPDX-License-Identifier: AGPL-3.0-or-later
package ui;

import cards.Card;

/**
	The baccarat squeeze (§6.4): one card, large and face down, whose corner is bent up to show what's under it a
	little at a time. The fold always runs at 45°, so the turned part shows the face a quarter turn round, picture
	pixel for picture pixel (§5.7 allows no live rotation). The corner that lifts is the face's lower left, the one
	without an index: the pips come first, then the row above them, and the index only at the very end.
**/
class SqueezeCard extends h2d.Object {
	public static inline var W = 100;
	public static inline var H = 140;

	static final faces = new Map<Int, h2d.Tile>();
	static var back:Null<h2d.Tile> = null;

	final g:h2d.Graphics;

	public function new(parent:h2d.Object) {
		super(parent);
		g = new h2d.Graphics(this);
	}

	static function tile(path:String):h2d.Tile return art.FoyerArt.surfaceTile(path, render.Palette.standard(), W, H, 0, 1, true);

	static function face(card:Card):h2d.Tile {
		if (!faces.exists(card.index)) faces.set(card.index, tile(art.CardArt.path(card)));
		return faces.get(card.index);
	}

	/** Draws `card` with its corner folded over from `bend` units along both edges: 0 lies flat, and `W` or more is right across. **/
	public function show(card:Card, bend:Float):Void {
		if (back == null) back = tile("cards/back.png");
		g.clear();
		// The fold is the line x + y = fold; what's beyond it is turned over it.
		var fold = W + H - bend;
		var flat = clip(fold, false), lifted = clip(fold, true);
		// The card lies a little above the cloth.
		polygon([for (p in flat) {x: p.x + 2, y: p.y + 3}], 0x000000, .35);
		picture(back, flat, p -> p, p -> 1);
		if (lifted.length < 3) return;
		inline function over(p:Spot):Spot return {x: fold - p.y, y: fold - p.x};
		polygon([for (p in lifted) {x: over(p).x + 3, y: over(p).y + 3}], 0x000000, .4);
		// Seen from below, the face is mirrored; folded over, it reads the right way again. It's darkest in the bend.
		picture(face(card), [for (p in lifted) over(p)], p -> {x: W - (fold - p.y), y: fold - p.x}, p -> 1 - .4 * Math.max(0, 1 - (fold - p.x - p.y) / 26));
	}

	/** Face up. **/
	public function open(card:Card):Void {
		g.clear();
		var all = clip(W + H, false);
		polygon([for (p in all) {x: p.x + 2, y: p.y + 3}], 0x000000, .35);
		picture(face(card), all, p -> p, p -> 1);
	}

	/** The part of the card on one side of the fold. **/
	static function clip(fold:Float, beyond:Bool):Array<Spot> {
		var corners:Array<Spot> = [{x: 0, y: 0}, {x: W, y: 0}, {x: W, y: H}, {x: 0, y: H}], out = [];
		for (i in 0...4) {
			var a = corners[i], b = corners[(i + 1) % 4], da = a.x + a.y - fold, db = b.x + b.y - fold;
			if (da == 0 || da > 0 == beyond) out.push(a);
			if (da * db < 0) out.push({x: a.x + (b.x - a.x) * da / (da - db), y: a.y + (b.y - a.y) * da / (da - db)});
		}
		return out;
	}

	function polygon(points:Array<Spot>, color:Int, alpha:Float):Void {
		g.beginFill(color, alpha);
		for (p in points) g.lineTo(p.x, p.y);
		g.endFill();
	}

	/** `points` filled from `tile`: `at` says which spot of the picture lies at each, and `light` how bright it is there. **/
	function picture(tile:h2d.Tile, points:Array<Spot>, at:Spot->Spot, light:Spot->Float):Void {
		g.beginTileFill(0, 0, 1, 1, tile);
		for (p in points) {
			var s = at(p), l = light(p);
			g.addVertex(p.x, p.y, l, l, l, 1, s.x / W, s.y / H);
		}
		g.endFill();
	}
}

private typedef Spot = {x:Float, y:Float};
