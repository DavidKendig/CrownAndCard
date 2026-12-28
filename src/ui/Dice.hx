// SPDX-License-Identifier: AGPL-3.0-or-later
package ui;

/** Ivory dice, face on, for the seated dice games. **/
class Dice {
	/** Draws one die with its top left corner at (x, y). A `value` of 0 is a die whose face doesn't show. **/
	public static function draw(g:h2d.Graphics, x:Float, y:Float, size:Float, value:Int, color = 0xF4EFE0):Void {
		g.beginFill(color, 1);
		g.lineStyle(1, 0x1A1622, 1);
		g.drawRect(Math.round(x), Math.round(y), size, size);
		g.endFill();
		g.lineStyle();
		g.beginFill(0x1A1622, 1);
		for (p in pips(value)) g.drawCircle(x + size * p.fx, y + size * p.fy, size * .08);
		g.endFill();
	}

	static function pips(value:Int):Array<{fx:Float, fy:Float}> {
		return switch value {
			case 1: [{fx: .5, fy: .5}];
			case 2: [{fx: .25, fy: .25}, {fx: .75, fy: .75}];
			case 3: [{fx: .25, fy: .25}, {fx: .5, fy: .5}, {fx: .75, fy: .75}];
			case 4: [{fx: .25, fy: .25}, {fx: .75, fy: .25}, {fx: .25, fy: .75}, {fx: .75, fy: .75}];
			case 5: [{fx: .25, fy: .25}, {fx: .75, fy: .25}, {fx: .5, fy: .5}, {fx: .25, fy: .75}, {fx: .75, fy: .75}];
			case 6: [{fx: .25, fy: .2}, {fx: .75, fy: .2}, {fx: .25, fy: .5}, {fx: .75, fy: .5}, {fx: .25, fy: .8}, {fx: .75, fy: .8}];
			default: [];
		}
	}
}
