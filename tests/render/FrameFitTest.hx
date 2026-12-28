// SPDX-License-Identifier: AGPL-3.0-or-later
package render;

import utest.Assert;

class FrameFitTest extends utest.Test {
	function testTheUsualShapesAreFilled() {
		for (s in [{w: 1920, h: 1080, units: 640}, {w: 2560, h: 1440, units: 640}, {w: 1920, h: 1200, units: 576}, {w: 3440, h: 1440, units: 860}, {w: 1024, h: 768, units: 480}]) {
			var f = FrameFit.whole(s.w, s.h);
			Assert.equals(s.units, f.width);
			Assert.floatEquals(s.h / 360, f.scale);
			Assert.isTrue(f.width * f.scale >= s.w - .001, "no black at the sides");
		}
	}

	/** A monitor on its side used to get a frame wider than itself, with both ends cut off. **/
	function testNothingIsCutOffOnATallScreen() {
		for (s in [{w: 1080, h: 1920}, {w: 1280, h: 1024}, {w: 700, h: 1000}, {w: 1, h: 1}, {w: 0, h: 0}, {w: 1, h: 2000}]) {
			var f = FrameFit.whole(s.w, s.h);
			Assert.equals(480, f.width);
			Assert.floatEquals(Math.max(1, s.w), f.width * f.scale);
			Assert.isTrue(360 * f.scale <= Math.max(1, s.h) + .001 && f.scale > 0);
		}
	}
}
