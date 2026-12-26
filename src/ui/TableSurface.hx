// SPDX-License-Identifier: AGPL-3.0-or-later
package ui;

import render.LowResView;
import render.Resolution;

/**
	Authored table art (res/tabletops), in the master palette's colors. The
	640 × 360 pictures are brought to the frame's own pixels, across the width
	the screen has, so their lettering stays even at every render resolution
	(art.FoyerArt.resized). Screens call `fit` every frame.
**/
class TableSurface extends h2d.Bitmap {
	static final felts = new Map<String, Felt>();

	final felt:Felt;

	public function new(name:String, parent:h2d.Object) {
		felt = felts.exists(name) ? felts.get(name) : {name: name, tile: null, width: LowResView.WIDE, version: -1};
		paint(felt, felt.width);
		felts.set(name, felt);
		super(felt.tile, parent);
	}

	/** How far in from the screen's sides the painted wooden rail reaches, for text that has to stay on the felt. **/
	public static function inset(w:Int):Int return Std.int(Math.max(20, Math.round(w * 24 / 640)));

	/** Covers a screen `w` grid units wide. **/
	public function fit(w:Int):Void paint(felt, w);

	/** Redraws a table when the width or the render resolution has changed. Its tile stays the same object. **/
	static function paint(felt:Felt, w:Int):Void {
		if (felt.version == Resolution.version && felt.width == w) return;
		try {
			var source = hxd.Res.load('tabletops/${felt.name}.png').toImage().getPixels();
			var pixels = art.FoyerArt.resized(source, render.Palette.standard(), Resolution.px(w), Resolution.px(LowResView.HEIGHT));
			if (felt.tile == null) {
				var texture = h3d.mat.Texture.fromPixels(pixels);
				texture.filter = Nearest;
				felt.tile = h2d.Tile.fromTexture(texture);
			} else {
				var texture = felt.tile.getTexture();
				texture.resize(pixels.width, pixels.height);
				texture.uploadPixels(pixels);
			}
			felt.tile.scaleToSize(w, LowResView.HEIGHT);
			felt.width = w;
			felt.version = Resolution.version;
		} catch (error:Dynamic) {
			trace("Tabletop " + felt.name + ": " + Std.string(error) + "\n" + haxe.CallStack.toString(haxe.CallStack.exceptionStack()));
			throw error;
		}
	}
}

private typedef Felt = {name:String, tile:Null<h2d.Tile>, width:Int, version:Int};
