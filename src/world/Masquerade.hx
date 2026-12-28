// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

/** Map art IDs. The mask order follows the rows in the numbered cast sheets. */
class Masquerade {
	public static final MASKS = [
		"butterfly", "sun", "swan", "harlequin", "rose", "fox", "star", "pearl", "ruby", "plume",
		"camellia", "peacock", "jade", "midnight", "crane", "lotus", "sunray",
		"marigold", "seashell", "cardinal", "orchid", "lightning", "dragonfly",
		"amber", "kingfisher", "laurel", "flame"
	];
	public static final COLORS = ["red", "orange", "yellow", "green", "blue", "indigo", "violet"];
	public static final POSES = ["", "_walk", "_seated"];
	public static final GUESTS = [for (mask in MASKS) for (color in COLORS) 'lady_${mask}_$color'];
	public static final SHEETS = [for (id in GUESTS) for (pose in POSES) id + pose];

	public static inline function matches(id:String):Bool return StringTools.startsWith(id, "lady_");

	/** Most of the time she's sitting still, occasionally checking her necklace. */
	public static function seatedRow(seconds:Float):Int return seconds % 9 < 1.3 ? 1 : 0;
}
