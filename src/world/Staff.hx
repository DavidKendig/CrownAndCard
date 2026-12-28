// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

/** Each row of staff_heads is one employee, in this order. */
class Staff {
	public static final MEN = [for (i in 1...9) 'staff_m$i'];
	public static final WOMEN = [for (i in 1...9) 'staff_f$i'];
	public static final ALL = MEN.concat(WOMEN);
	public static final SHEETS = [for (id in ALL) for (pose in Masquerade.POSES) id + pose];

	public static inline function matches(id:String):Bool return StringTools.startsWith(id, "staff_");
}
