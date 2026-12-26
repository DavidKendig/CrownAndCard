// SPDX-License-Identifier: AGPL-3.0-or-later
package held;

import utest.Assert;

/** The drink in the player's hand (§5.6). **/
class DrinkTest extends utest.Test {
	static function coupe(part = Drink.POUR):Drink {
		var d = Drink.coupe();
		d.fill(part);
		return d;
	}

	static function run(d:Drink, seconds:Float, ax:Float, ay = 0.0, fps = 60):Void
		for (_ in 0...Math.round(seconds * fps)) d.update(1 / fps, ax, ay);

	function testPouringAndSipping() {
		var d = coupe(.5);
		Assert.floatEquals(.5, d.fullness(), 1e-6);
		// Half of what a bowl holds stands above half its height.
		Assert.isTrue(d.level > .5 * d.depth && d.level < .75 * d.depth);
		Assert.floatEquals(.2, d.sip(.2), 1e-6);
		Assert.floatEquals(.3, d.fullness(), 1e-6);
		Assert.floatEquals(.3, d.sip(1), 1e-6);
		Assert.equals(0., d.volume);
		d.update(.016, 5, 5); // an empty glass has nothing to slosh
		d.fill(3);
		Assert.floatEquals(1, d.fullness(), 1e-6);
		Assert.floatEquals(d.depth, d.level, 1e-5);
	}

	function testStillDrinkIsFlat() {
		var d = coupe();
		run(d, 1, 0);
		for (x in [-.03, 0, .03]) for (y in [-.03, 0, .03]) Assert.floatEquals(d.level, d.surface(x, y), 1e-9);
	}

	/** Pushed to the right for good, the drink ends up leaning left by the push over gravity. **/
	function testLeansAgainstThePush() {
		var d = coupe(.4);
		for (i in 0...600) d.update(1 / 60, Math.min(1, i / 120) * 1.5, 0);
		Assert.floatEquals(-1.5 / 9.81, d.tiltX, .01);
		Assert.floatEquals(0, d.tiltY, 1e-6);
		Assert.isTrue(d.surface(-.03, 0) > d.level + .003 && d.surface(.03, 0) < d.level - .003);
		var away = coupe(.4);
		for (i in 0...600) away.update(1 / 60, 0, Math.min(1, i / 120) * -1.5);
		Assert.floatEquals(1.5 / 9.81, away.tiltY, .01);
	}

	/** After a nudge it sways at the pace a real pool this size does, then comes to rest. **/
	function testSwaysAndSettles() {
		var d = coupe(.5), was = 0., crossings = [];
		run(d, .1, 1.5);
		for (i in 0...120) {
			d.update(1 / 120, 0, 0);
			if (was != 0 && (was < 0) != (d.tiltX < 0)) crossings.push(i / 120);
			was = d.tiltX;
		}
		var k = 1.841 / d.spread, deep = d.volume / (Math.PI * d.spread * d.spread);
		var x = Math.exp(-2 * k * deep), pace = Math.sqrt(9.81 * k * (1 - x) / (1 + x)) / (2 * Math.PI);
		Assert.isTrue(crossings.length >= 3);
		var measured = (crossings.length - 1) / (crossings[crossings.length - 1] - crossings[0]) / 2;
		Assert.isTrue(Math.abs(measured / pace - 1) < .12, 'sways $measured times a second, not $pace');
		run(d, 6, 0);
		Assert.isTrue(Math.abs(d.surface(.03, 0) - d.level) < 1e-4);
	}

	function testGentleHandsSpillNothing() {
		var d = coupe(), full = d.volume, spills = 0;
		d.onSpill = (_, _, _) -> spills++;
		for (i in 0...1200) d.update(1 / 60, .5 * Math.sin(i * .21), .3 * Math.sin(i * .17));
		Assert.equals(0, spills);
		Assert.equals(full, d.volume);
	}

	/** Rough hands spill, and what's spilled is exactly what's missing. A glass that's low enough keeps the rest. **/
	function testRoughHandsSpill() {
		var d = coupe(.9), full = d.volume, spilled = 0., side = 0.;
		d.onSpill = (amount, x, y) -> {
			spilled += amount;
			side += x;
			Assert.floatEquals(1, Math.sqrt(x * x + y * y), 1e-6);
		};
		run(d, .5, 7);
		Assert.isTrue(spilled > 0);
		Assert.isTrue(side < 0, "it goes over the far side of the push");
		for (i in 0...3000) d.update(1 / 60, 3 * Math.sin(i * .25), 3 * Math.cos(i * .19), 2 * Math.sin(i));
		Assert.floatEquals(full, d.volume + spilled, 1e-12);
		Assert.isTrue(d.volume > 0 && d.fullness() < .9);
		// What's left stands where it should, and isn't stuck lower in the glass.
		run(d, 8, 0);
		for (x in [-.02, 0, .02]) Assert.floatEquals(d.level, d.surface(x, 0), 1e-5);
	}

	/** An emptied glass forgets its waves, and a surface that gets narrower doesn't get steeper. **/
	function testPouringWhileItSloshes() {
		var d = coupe();
		run(d, .15, 2);
		Assert.isTrue(d.tiltX < -.05);
		var lean = d.tiltX;
		d.sip(.25);
		Assert.floatEquals(lean, d.tiltX, .01);
		d.sip(1);
		d.fill(.3);
		for (x in [-.02, 0, .02]) Assert.floatEquals(d.level, d.surface(x, 0), 1e-9);
	}

	/** However hard it leans, the drink that shows is the drink there is. **/
	function testLeaningAddsNothing() {
		var d = Drink.coupe(), side = .0015;
		for (part in [.1, .3, .6]) {
			d.fill(part - d.fullness());
			for (i in 0...300) d.update(1 / 60, Math.min(1, i / 60) * 2.2, 0);
			var shown = 0.;
			for (i in -30...31) for (j in -30...31) {
				var x = i * side, y = j * side, out = Math.sqrt(x * x + y * y), z = 0.;
				if (out > d.radius) continue;
				while (d.radiusAt(z) < out && z < d.depth) z += .0002;
				shown += Math.max(0, Math.min(d.depth, d.surface(x, y)) - z) * side * side;
			}
			Assert.isTrue(Math.abs(shown / d.volume - 1) < .08, 'at $part it shows ${shown / d.volume} of it');
		}
	}

	/** Slow and fast screens see the same drink. **/
	function testAnyFrameRate() {
		var slow = coupe(), fast = coupe();
		run(slow, .5, 1.2, .4, 30);
		run(fast, .5, 1.2, .4, 240);
		Assert.floatEquals(fast.tiltX, slow.tiltX, .01);
		Assert.floatEquals(fast.tiltY, slow.tiltY, .01);
	}

	/** The most a carried drink spills in 20 seconds of moving like that, as a part of a full glass. **/
	static function carried(move:(t:Float) -> {ahead:Float, right:Float, turn:Float}):{spilled:Float, lean:Float} {
		var d = coupe(), arm = new Arm(), x = 0., y = 0., yaw = 0., lean = 0., full = d.fullness(), walking = 0.;
		for (i in 0...1200) {
			var m = move(i / 60);
			yaw += m.turn / 60;
			x += (Math.cos(yaw) * m.ahead + Math.sin(yaw) * m.right) / 60;
			y += (Math.sin(yaw) * m.ahead - Math.cos(yaw) * m.right) / 60;
			walking += ((m.ahead != 0 || m.right != 0 ? 1 : 0) - walking) * .18;
			arm.follow(1 / 60, x, y, 0, yaw, walking, i / 60 * 6.2);
			d.update(1 / 60, arm.right, arm.ahead, arm.up);
			lean = Math.max(lean, Math.sqrt(d.tiltX * d.tiltX + d.tiltY * d.tiltY));
		}
		return {spilled: full - d.fullness(), lean: lean};
	}

	/** Strolling and looking around sloshes the drink but doesn't spill it; dodging about at a run does. **/
	function testCarryingIt() {
		inline function dry(what:String, move) Assert.equals(0., carried(move).spilled, '$what spills');
		dry("walking left and right", t -> {ahead: 0, right: t % 1 < .5 ? 2.2 : -2.2, turn: 0});
		dry("walking and looking about", t -> {ahead: 2.2, right: 0, turn: t % 1 < .5 ? 2.8 : -2.8});
		dry("a quick look to the side", t -> {ahead: 0, right: 0, turn: t % 1 < .15 ? Math.PI / 2 / .15 : 0});
		dry("a quick look behind", t -> {ahead: 0, right: 0, turn: t % 1.5 < .3 ? Math.PI / .3 : 0});
		var stroll = carried(t -> {ahead: t % 2 < 1 ? 2.2 : 0, right: 0, turn: 0});
		Assert.equals(0., stroll.spilled);
		Assert.isTrue(stroll.lean > .08, 'only leans ${stroll.lean}');
		Assert.equals(0., carried(t -> {ahead: 0, right: 0, turn: t % 2 < 1 ? 2.4 : 0}).spilled);
		Assert.equals(0., carried(t -> {ahead: 2.2, right: 0, turn: t % 2 < 1 ? 2.4 : -2.4}).spilled);
		// Turning back at a walk, over and over, takes it to the very rim.
		Assert.isTrue(carried(t -> {ahead: t % 2 < 1 ? 2.2 : -2.2, right: 0, turn: 0}).spilled < .001);
		var run = carried(t -> {ahead: t % 3 < 1.5 ? 4.2 : 0, right: 0, turn: 0});
		Assert.isTrue(run.spilled < .06, 'running spills ${run.spilled}');
		var dodge = carried(t -> {ahead: 0, right: t % 1 < .5 ? 4.2 : -4.2, turn: 0});
		Assert.isTrue(dodge.spilled > .01 && dodge.spilled < .4, 'dodging spills ${dodge.spilled}');
	}

	function testArmFollowsTheBody() {
		var arm = new Arm(), x = 0.;
		inline function walk(seconds:Float, speed:Float, yaw = 0.0) for (_ in 0...Math.round(seconds * 60)) {
			x += speed / 60;
			arm.follow(1 / 60, x, 0, 0, yaw);
		}
		walk(.2, 0);
		Assert.equals(0., arm.ahead);
		walk(.1, 2.2); // facing east and walking east pushes ahead
		Assert.isTrue(arm.ahead > .3 && Math.abs(arm.right) < 1e-6);
		walk(3, 2.2); // at a steady pace there's no push left
		Assert.isTrue(Math.abs(arm.ahead) < .01);
		walk(.1, 0);
		Assert.isTrue(arm.ahead < -.3);
		walk(3, 0);
		// Facing north, east is to the right.
		arm.follow(1 / 60, x, 0, 0, Math.PI / 2);
		walk(3, 0, Math.PI / 2);
		walk(.1, 2.2, Math.PI / 2);
		Assert.isTrue(arm.right > .3 && Math.abs(arm.ahead) < 1e-6);
		// Riding a lift up, then being put on another storey.
		arm.follow(1 / 60, x, 0, .05, Math.PI / 2);
		Assert.isTrue(arm.up > 0);
		arm.follow(1 / 60, x, 0, 4.5, Math.PI / 2);
		Assert.equals(0., arm.up);
		Assert.equals(0., arm.right);
	}

	/** Turning on the spot swings the hand round: it's pulled inward, toward the player. **/
	function testTurningPullsInward() {
		var arm = new Arm(), yaw = 0.;
		for (_ in 0...180) {
			yaw += 3 / 60;
			arm.follow(1 / 60, 10, 10, 0, yaw);
		}
		Assert.isTrue(arm.ahead < -.05);
	}
}
