// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import utest.Assert;

class GridMapTest extends utest.Test {
	static inline var R = 0.25;
	static inline var STEP = 0.037; // one walking frame at 60 fps

	/** A 3 × 2 m room with walls all round: open cells span x 1..4, y 1..3. **/
	static function room():GridMap {
		var sector = {name: "Test", floorZ: 0.0, ceilZ: 3.0, floorTex: "", ceilTex: "", wallTex: "", upperTex: "", shade: 0.0};
		return new GridMap(["#####", "#aaa#", "#aaa#", "#####"], ["a" => sector]);
	}

	/** The bug that froze the player: spawning 5 cm inside the south wall. **/
	function testCanWalkOutOfAWallYouStartedIn() {
		var map = room();
		Assert.isTrue(map.blocked(2.5, 1.2, R));
		var p = map.slide(2.5, 1.2, 0, STEP, R);
		Assert.floatEquals(1.2 + STEP, p.y);
	}

	function testCannotWalkDeeperIntoAWall() {
		var p = room().slide(2.5, 1.2, 0, -STEP, R);
		Assert.floatEquals(1.2, p.y);
	}

	function testCanSlideAlongAWallWhileTouchingIt() {
		var p = room().slide(2.5, 1.2, STEP, 0, R);
		Assert.floatEquals(2.5 + STEP, p.x);
	}

	function testWallsStopYouFromOutside() {
		var map = room();
		var x = 2.0, y = 2.0;
		for (_ in 0...200) {
			var p = map.slide(x, y, STEP, 0, R);
			x = p.x;
			y = p.y;
		}
		Assert.isTrue(x <= 4 - R, 'walked into the east wall: x = $x');
		Assert.isTrue(x > 4 - R - STEP, 'stopped too early: x = $x');
	}

	function testDiagonalIntoAWallSlidesAlongIt() {
		var map = room();
		var x = 2.0, y = 2.5;
		for (_ in 0...40) {
			var p = map.slide(x, y, STEP, STEP, R);
			x = p.x;
			y = p.y;
		}
		Assert.isTrue(y <= 3 - R, 'went through the north wall: y = $y');
		Assert.isTrue(x > 3.0, 'did not slide east along the wall: x = $x');
	}

	function testPenetrationIsZeroWhenClear() {
		Assert.floatEquals(0, room().penetration(2.5, 2.0, R));
		Assert.floatEquals(0.05, room().penetration(2.5, 1.2, R), 1e-9);
	}

	/** A round footprint on a box that isn't square reaches past its long sides, into the next cells. **/
	function testRoundFootprintsOnLongBoxes() {
		var sector = {name: "Test", floorZ: 0.0, ceilZ: 3.0, floorTex: "", ceilTex: "", wallTex: "", upperTex: "", shade: 0.0};
		function around(wide:Float, deep:Float):GridMap {
			var map = new GridMap([for (_ in 0...9) "aaaaaaaaa"], ["a" => sector]);
			map.props.push({x0: 4.5 - wide / 2, y0: 4.5 - deep / 2, x1: 4.5 + wide / 2, y1: 4.5 + deep / 2, height: 1, topTex: "", sideTex: "", collisionRadius: 1});
			return map;
		}
		for (map in [around(2, .4), around(.4, 2), around(.4, .4)]) for (i in 0...16) {
			var x = Math.cos(i * Math.PI / 8), y = Math.sin(i * Math.PI / 8);
			Assert.isTrue(map.blocked(4.5 + x * 1.2, 4.5 + y * 1.2, R), 'let in at $x, $y');
			Assert.isFalse(map.blocked(4.5 + x * 1.3, 4.5 + y * 1.3, R), 'kept out at $x, $y');
		}
	}

	/** A prop that's moved is in the way where it stands now, and nowhere else. **/
	function testMovedPropsBlockWhereTheyStand() {
		var sector = {name: "Test", floorZ: 0.0, ceilZ: 3.0, floorTex: "", ceilTex: "", wallTex: "", upperTex: "", shade: 0.0};
		var map = new GridMap([for (_ in 0...9) "aaaaaaaaa"], ["a" => sector]);
		function post(x:Float, y:Float):GridMap.Prop {
			var p:GridMap.Prop = {x0: x - .2, y0: y - .2, x1: x + .2, y1: y + .2, height: 1, topTex: "", sideTex: "", collisionRadius: .19};
			map.props.push(p);
			return p;
		}
		var one = post(2, 2), other = post(2.5, 2.5);
		// Before the map has looked at its props at all, then after, across cells, within one, and out and back.
		map.moveProp(one, 3, 3);
		for (to in [{x: 4.5, y: 4.5}, {x: 4.6, y: 4.4}, {x: 7.02, y: 1.98}, {x: 2.3, y: 2.7}, {x: 6., y: 6.}]) {
			map.moveProp(one, to.x, to.y);
			Assert.floatEquals(to.x + .2, one.x1);
			for (gy in 0...18) for (gx in 0...18) {
				var x = gx * .5, y = gy * .5;
				function by(px:Float, py:Float) return (px - x) * (px - x) + (py - y) * (py - y) < (R + .19) * (R + .19);
				if (x > R && y > R) Assert.equals(by(to.x, to.y) || by(2.5, 2.5), map.blocked(x, y, R), 'at $x, $y');
			}
		}
		// One added since doesn't lose its place.
		post(5, 2);
		map.moveProp(other, 7, 7);
		Assert.isTrue(map.blocked(5, 2, R) && map.blocked(7, 7, R) && !map.blocked(2.5, 2.5, R));
	}
}
