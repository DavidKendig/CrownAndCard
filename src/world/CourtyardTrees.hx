// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

/** A fixed planting and one cosmetic easter egg per launch, separate from game RNGs. */
class CourtyardTrees {
	public static inline var ROW_COUNT = 36;
	public static inline var TOTAL = ROW_COUNT * 2;
	public static final SPECIES = ["tall-cedar", "tall-cypress", "tall-birch", "tall-willow", "tall-oak", "tall-beech"];
	public static final SPECIALS = ["tall-cedar-alien", "tall-cedar-fbi", "tall-cedar-sniper", "tall-cedar-alex-jones", "tall-cedar-ghost"];
	static final launchTrees = choose(rng.ChaChaRng.fromEntropy());

	public static function textureName(index:Int):String return launchTrees[index].texture;
	public static function flipped(index:Int):Bool return launchTrees[index].flipped;

	/** Extra rows reuse the planting without duplicating the hidden character. */
	public static function ordinaryName(index:Int):String {
		var name = textureName(index);
		return SPECIALS.indexOf(name) < 0 ? name : "tall-cedar";
	}

	/** Shuffle each group so even short rows get a mix of silhouettes. */
	public static function choose(source:rng.IRng):Array<{texture:String, flipped:Bool}> {
		var slot = source.below(TOTAL), special = SPECIALS[source.below(SPECIALS.length)];
		var group = SPECIES.copy();
		return [for (i in 0...TOTAL) {
			var pos = i % group.length;
			if (pos == 0) source.shuffle(group);
			var texture = i == slot ? special : group[pos];
			var mirror = source.below(2) == 1;
			{texture: texture, flipped: texture != "tall-cedar-fbi" && mirror};
		}];
	}
}
