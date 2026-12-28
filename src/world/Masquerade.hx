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
	public static final TUXEDOS = [
		"spade", "lion", "devil", "owl", "falcon", "crown", "skull", "dragon", "diamond", "bat",
		"phoenix", "sunburst", "crescent", "leaf", "tiger", "starburst", "heart",
		"club", "jaguar", "wave", "wing", "serpent", "rose",
		"solar", "raven", "emerald", "bolt"
	];
	public static final GENTS = [for (mask in TUXEDOS) 'gent_$mask'];
	public static final GUESTS = [for (mask in MASKS) for (color in COLORS) 'lady_${mask}_$color'].concat(GENTS);
	public static final SHEETS = [for (id in GUESTS) for (pose in POSES) id + pose];

	public static inline function tuxedo(id:String):Bool return StringTools.startsWith(id, "gent_");
	public static inline function matches(id:String):Bool return StringTools.startsWith(id, "lady_") || tuxedo(id);

	/** A short necklace or bow-tie adjustment between longer seated holds. */
	public static function seatedRow(seconds:Float):Int return seconds % 9 < 1.3 ? 1 : 0;
}
