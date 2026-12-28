// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import utest.Assert;
import world.GuestRounds.Pose;
import world.MapData.GuestDef;

/** A guest on their rounds: walking, standing, sitting down and greeting the player. **/
class GuestRoundsTest extends utest.Test {
	static inline var DT = 1 / 30;
	static inline var FAR = 1000.;

	/** From a chair facing east to a spot 4 m east of it and back. **/
	function guest():GuestDef return {
		name: "Claude", x: 3.38, y: 5, facing: 0, art: "legionnaire",
		stops: [{x: 3, y: 5, facing: 0, seconds: 10, sits: true}, {x: 7, y: 5, facing: 90, seconds: 12}]
	};

	function rounds():GuestRounds return new GuestRounds(guest(), 1.48, 8);

	/** Runs until something is true, and returns the seconds it took. **/
	function until(r:GuestRounds, done:Void->Bool, limit = 60., px = FAR, py = FAR):Float {
		var t = 0.;
		while (!done()) {
			if (t > limit) {
				Assert.fail('nothing happened in $limit seconds (pose ${r.pose}, row ${r.row}, stop ${r.stop})');
				break;
			}
			r.update(DT, px, py);
			t += DT;
		}
		return t;
	}

	function testSitsStandsAndWalks() {
		var r = rounds();
		// The chair is right behind him: he sits down at once, by way of the two rows in between.
		var down = [];
		until(r, () -> {
			if (r.pose == Seated && down[down.length - 1] != r.row) down.push(r.row);
			return r.pose == Seated && r.row < 2;
		});
		Assert.same([2, 3, 0], down);
		Assert.equals(3., r.x);
		Assert.equals(0, r.chairTaken());
		// He stays his ten seconds, breathing and twirling, then gets up the way he sat down.
		var seen = new Map<Int, Bool>(), stayed = until(r, () -> {
			seen.set(r.row, true);
			return r.row == 3;
		});
		Assert.floatEquals(10, stayed, .2);
		for (row in [0, 1, 4, 5, 6]) Assert.isTrue(seen.exists(row), 'row $row never showed');
		until(r, () -> r.pose != Seated);
		Assert.equals(-1, r.chairTaken());
		Assert.floatEquals(3 + GuestRounds.REACH, r.x, .05);
		// Off to the other stop, with all eight steps, never sliding or jumping.
		var steps = new Map<Int, Bool>(), was = r.x, walked = until(r, () -> {
			if (r.pose == Walking) steps.set(r.row, true);
			Assert.isTrue(r.x - was < GuestRounds.SPEED * DT + .001);
			was = r.x;
			return r.pose == Standing && r.x == 7;
		});
		Assert.floatEquals((4 - GuestRounds.REACH) / GuestRounds.SPEED, walked, .3);
		Assert.equals(8, [for (k in steps.keys()) k].length);
		// He turns to face north, stands there, tidies his tunic and goes back to sit down again.
		until(r, () -> Math.abs(r.facing - Math.PI / 2) < .001, 2);
		seen = new Map();
		Assert.floatEquals(12, until(r, () -> {
			seen.set(r.row, true);
			return r.stop == 0;
		}), .2);
		for (row in [0, 1, 6, 7]) Assert.isTrue(seen.exists(row), 'row $row never showed');
		until(r, () -> r.pose == Seated && r.row == 0);
		Assert.floatEquals(1, Math.cos(r.facing), .001);
	}

	function testSalutesOnceForEachVisit() {
		var r = rounds();
		until(r, () -> r.pose == Walking && r.x > 5);
		// The player comes up behind him: he stops, turns round and salutes.
		var px = r.x - 2, py = r.y, x = r.x;
		until(r, () -> r.row == 4 && r.pose == Standing, 2, px, py);
		Assert.equals(x, r.x);
		Assert.isTrue(r.greeted);
		Assert.floatEquals(-1, Math.cos(r.facing), .01);
		until(r, () -> r.pose == Talking, 3, px, py);
		var words = new Map<Int, Bool>();
		until(r, () -> {
			if (r.pose != Talking) return true;
			Assert.equals(x, r.x);
			Assert.equals(-1, r.chairTaken());
			words.set(r.row, true);
			return false;
		}, 3, px, py);
		Assert.equals(6, [for (k in words.keys()) k].length);
		// Then he goes on, and doesn't salute again while they stay.
		until(r, () -> r.x == 7 && r.pose == Standing, 10, px, py);
		var again = false;
		for (_ in 0...90) {
			r.update(DT, px, py);
			if (r.row == 4) again = true;
		}
		Assert.isFalse(again);
		// They leave and come back.
		r.update(DT, FAR, FAR);
		Assert.isFalse(r.greeted);
		until(r, () -> r.row == 4 && r.pose == Standing, 2, 7, 3);
	}

	function testNodsWhenSeatedAndIgnoresOtherRooms() {
		var r = rounds();
		until(r, () -> r.pose == Seated && r.row == 0);
		for (_ in 0...30) {
			r.update(DT, 5, 5, false);
			Assert.isFalse(r.greeted);
		}
		r.update(DT, 5, 5);
		Assert.equals(7, r.row);
		Assert.equals(Seated, r.pose);
		Assert.equals(3., r.x);
	}

	function testWaitsForThePlayerInHisWay() {
		var r = rounds();
		until(r, () -> r.pose == Walking && r.x > 5);
		for (_ in 0...300) r.update(DT, 5.9, 5);
		Assert.isTrue(r.x < 5.4, 'he walked into the player, to ${r.x}');
		Assert.equals(Standing, r.pose);
		for (_ in 0...30) r.update(DT, FAR, FAR);
		Assert.isTrue(r.x > 5.6);
	}

	function testRowsFitTheSheets() {
		// Every row he ever shows is on the sheet, whatever the player does.
		var r = rounds(), t = 0.;
		while (t < 200) {
			var a = t * .37;
			r.update(DT, 5 + Math.cos(a) * 4, 5 + Math.sin(a * 1.7) * 4, Std.int(t / 11) % 3 > 0);
			Assert.isTrue(r.row >= 0 && r.row < (r.pose == Talking ? 6 : 8) && r.x >= 3 && r.x <= 7 && Math.abs(r.y - 5) < .001);
			t += DT;
		}
	}

	function testStopsAreKeptInMaps() {
		var m = MapData.blank("Rounds");
		var g = guest();
		m.guests.push(g);
		var again = MapData.copy(m).guests[0];
		Assert.same(g.stops, again.stops);
		Assert.isFalse(Reflect.hasField(again.stops[1], "sits"));
		// No warnings, until something is in the way.
		function warnings() return [for (p in MapData.check(m)) if (StringTools.startsWith(p.message, "Claude")) p.message];
		var clear = warnings();
		Assert.same([], clear);
		m.props.push({x0: 5, y0: 4, x1: 5.5, y1: 6, height: 1, topTex: "tableWood", sideTex: "tableWood"});
		Assert.equals("Claude walks into something on the way to stop 2.", warnings()[0]);
		m.props.pop();
		g.stops[1].x = 1.5; // behind the chair
		Assert.equals("Claude walks through a chair on the way to stop 2.", warnings()[0]);
		g.art = "masked_guest";
		Assert.isTrue(StringTools.contains(warnings()[0], "stays put"));
	}
}
