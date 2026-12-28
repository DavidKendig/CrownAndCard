// SPDX-License-Identifier: AGPL-3.0-or-later
package games.chuckaluck;

/**
	Chuck-a-luck (§6.4): three dice in a cage that turns over. The table takes
	bets on the numbers 1 to 6, and a number pays 1 to 1 for each die that
	shows it. Over the 216 rolls that leaves the house 17/216 (7.87%).
**/
class ChuckALuck extends SpotGame {
	public static inline var DICE = 3;

	/** The dice as they fell last, or as they lie when the player sits down. **/
	public var dice(default, null):Array<Int> = [6, 1, 4];

	final rng:rng.IRng;

	public function new(rng:rng.IRng, wallet:core.Wallet) {
		super([for (n in 1...7) '$n'], wallet);
		this.rng = rng;
	}

	/** What a bet on `number` pays to one: the count of dice showing it. **/
	public static function odds(number:Int, dice:Array<Int>):Int {
		var count = 0;
		for (d in dice) if (d == number) count++;
		return count;
	}

	function draw():Void dice = [for (_ in 0...DICE) rng.between(1, 6)];

	function pays(spot:Int):Int return odds(spot + 1, dice);

	function outcome():String return 'The dice: ${dice.join(", ")}';
}
