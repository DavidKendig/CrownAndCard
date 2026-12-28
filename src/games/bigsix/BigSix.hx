// SPDX-License-Identifier: AGPL-3.0-or-later
package games.bigsix;

/**
	The Big Six wheel (§6.4): 54 stops, all as likely, in the order painted on
	the ballroom's wheel. The numbers pay themselves to one. The Crown and the
	Spade have one stop each and pay 45 to 1, the better of the two usual
	rules (the other is 40). That leaves the house between 11.1% (the 1) and
	22.2% (the 5 and the 20).
**/
class BigSix extends SpotGame {
	/** The layout's spots, in the counter's order. **/
	public static final SPOTS = ["1", "2", "5", "10", "20", "the Crown", "the Spade"];

	/** What each of them pays to one. **/
	public static final ODDS = [1, 2, 5, 10, 20, 45, 45];

	public static inline var CROWN = 5;
	public static inline var SPADE = 6;

	/** The spot at each stop, clockwise from the Crown at the top of the painting (res/big-six/wheel.png). **/
	public static final WHEEL:Array<Int> = {
		var painted = "C 1 2 1 5 1 2 1 10 1 2 5 1 2 1 20 2 1 2 1 10 1 2 1 5 1 2 S 1 2 1 5 1 10 1 2 1 5 2 1 20 1 2 5 1 2 1 10 1 2 1 5 1 2";
		[for (s in painted.split(" ")) s == "C" ? CROWN : s == "S" ? SPADE : SPOTS.indexOf(s)];
	};

	/** The stop the wheel came to rest on last; the Crown until it's turned. **/
	public var stop(default, null) = 0;

	final rng:rng.IRng;

	public function new(rng:rng.IRng, wallet:core.Wallet) {
		super(SPOTS, wallet);
		this.rng = rng;
	}

	/** How many of the wheel's stops belong to a spot. **/
	public static function stops(spot:Int):Int {
		var count = 0;
		for (s in WHEEL) if (s == spot) count++;
		return count;
	}

	function draw():Void stop = rng.below(WHEEL.length);

	function pays(spot:Int):Int return WHEEL[stop] == spot ? ODDS[spot] : 0;

	function outcome():String return 'The wheel stops on ${SPOTS[WHEEL[stop]]}';
}
