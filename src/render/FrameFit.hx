// SPDX-License-Identifier: AGPL-3.0-or-later
package render;

/**
	The frame's size on a whole screen (§5.2): `width` grid units across and
	360 down, at `scale` screen pixels per grid unit.
**/
class FrameFit {
	/** The narrowest frame, in grid units: 4:3. The tables, menus and hints are laid out to fit from here up. **/
	public static inline var NARROWEST = 480;

	/** `Resolution.GRID`, which can't be used here: this has to work without a window, for its test. **/
	static inline var LINES = 360;

	/**
		Fills the screen, the width following its shape. A screen narrower than 4:3, such as a monitor
		standing on its side, gets a 4:3 frame as wide as it is, with black above and below.
	**/
	public static function whole(screenW:Int, screenH:Int):{width:Int, scale:Float} {
		var w = Math.max(1, screenW), scale = Math.max(1, screenH) / LINES;
		if (w / scale < NARROWEST) return {width: NARROWEST, scale: w / NARROWEST};
		return {width: Math.ceil(w / scale), scale: scale};
	}
}
