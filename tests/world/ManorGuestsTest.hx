// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import utest.Assert;
import world.MapData.GuestDef;

class ManorGuestsTest extends utest.Test {
	static function manor():Array<GuestDef> {
		return MapData.parse(#if sys sys.io.File.getContent("res/maps/manor.json") #else haxe.Resource.getString("manor") #end).guests;
	}

	function testOnlyUnnamedGuestsChange() {
		var before = manor(), after = manor();
		ManorGuests.assign(after, new rng.Xoshiro128ss(22, 11, 8, 4));
		for (i => g in after) {
			var original = before[i];
			var eligible = Masquerade.matches(original.art) && original.name != "Colonel";
			Assert.equals(eligible, g.randomGuest == true, g.name);
			if (eligible) {
				Assert.isTrue(Masquerade.SHEETS.indexOf(g.art) >= 0);
				Assert.equals(g.walkTo != null, StringTools.endsWith(g.art, "_walk"));
				Assert.equals(StringTools.endsWith(original.art, "_seated"), StringTools.endsWith(g.art, "_seated"));
				if (g.stops != null) Assert.isTrue(MapData.ROUNDS.indexOf(g.art) >= 0);
				g.art = original.art;
			}
			Assert.same(original, g);
		}
	}

	function testUniformedStaff() {
		var staff = [for (g in manor()) if (Staff.matches(g.art)) g];
		for (id in Staff.ALL) Assert.isTrue(Lambda.exists(staff, g -> g.art == id), id);
		for (g in staff) {
			Assert.isFalse(g.randomGuest == true);
			Assert.isTrue(Staff.SHEETS.indexOf(g.art) >= 0);
		}
		for (group in [Staff.MEN, Staff.WOMEN])
			Assert.isTrue(Lambda.exists(staff, g -> group.indexOf(g.art) >= 0 && g.stops != null
				&& Lambda.exists(g.stops, stop -> stop.sits == true)));
	}

	function testEveryVisitMeetsTheTargets() {
		var guests = manor(), roles = [for (g in guests) if (g.randomGuest == true) g];
		var n = roles.length;
		Assert.equals(84, n);
		var seen = [for (_ in roles) new Map<String, Bool>()];
		var source = new rng.Xoshiro128ss(908, 75, 24, 197);
		for (visit in 0...500) {
			ManorGuests.assign(guests, source);
			var counts = [0, 0, 0, 0], men = 0;
			for (i => g in roles) {
				var man = Masquerade.tuxedo(g.art);
				if (man) men++;
				var mask = g.art.split("_")[1];
				var row = (man ? Masquerade.TUXEDOS : Masquerade.MASKS).indexOf(mask);
				if (row < 0) throw 'Unknown mask on visit $visit: ${g.art}';
				counts[row < 10 ? 0 : row < 17 ? 1 : row < 23 ? 2 : 3]++;
				seen[i].set(g.art, true);
			}
			Assert.isTrue(100 * men >= 40 * n && 100 * men <= 60 * n, 'Visit $visit: $men men');
			for (i => target in [60, 20, 15, 5])
				Assert.isTrue(Math.abs(100 * counts[i] - target * n) <= 2 * n, 'Visit $visit: $counts');
		}
		for (i => appearances in seen) {
			var ids = [for (art in appearances.keys()) art];
			Assert.isTrue(Lambda.exists(ids, Masquerade.tuxedo) && Lambda.exists(ids, id -> !Masquerade.tuxedo(id)), roles[i].name);
		}
	}
}
