// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import rng.IRng;
import world.MapData.GuestDef;

/** Cast the unnamed roles once, without moving the seats or changing the routes. */
class ManorGuests {
	// The men's and women's atlases use the same group order and row ranges.
	static final GROUPS = [
		{first: 0, end: 10, percent: 60},   // White
		{first: 10, end: 17, percent: 20},  // Asian
		{first: 17, end: 23, percent: 15},  // Hispanic
		{first: 23, end: 27, percent: 5}    // Black
	];

	public static function assign(guests:Array<GuestDef>, source:IRng):Void {
		var roles = [for (g in guests) if (g.randomGuest == true) g];
		if (roles.length == 0) return;
		source.shuffle(roles);

		// Split around 50/50, with neither side outside 40–60% of the crowd.
		var men = 0;
		for (_ in roles) if (source.chance(.5)) men++;
		var minimum = Math.ceil(roles.length * .4);
		men = Std.int(Math.max(minimum, Math.min(roles.length - minimum, men)));

		// Carry fractional guests between groups. A random starting offset
		// rounds each quota up or down, always allocating exactly N guests.
		var carry = source.below(100), pos = 0;
		for (group in GROUPS) {
			var quota = roles.length * group.percent + carry;
			carry = quota % 100;
			var tuxedos:Array<Int> = [], gowns:Array<Int> = [];
			var colors = [for (_ in group.first...group.end) new Array<String>()];
			for (_ in 0...Std.int(quota / 100)) {
				var man = source.below(roles.length - pos) < men;
				if (man) men--;
				var g = roles[pos++];
				// Use every mask in this group before repeating one. Give each
				// repeated gown a fresh color until all seven have been worn.
				var pool = man ? tuxedos : gowns;
				if (pool.length == 0) {
					for (i in group.first...group.end) pool.push(i);
					source.shuffle(pool);
				}
				var index = pool.pop();
				var pose = StringTools.endsWith(g.art, "_seated") ? "_seated" : g.walkTo != null ? "_walk" : "";
				if (man) {
					g.art = Masquerade.GENTS[index] + pose;
				} else {
					var choices = colors[index - group.first];
					if (choices.length == 0) {
						for (color in Masquerade.COLORS) choices.push(color);
						source.shuffle(choices);
					}
					g.art = 'lady_${Masquerade.MASKS[index]}_${choices.pop()}$pose';
				}
			}
		}
	}
}
