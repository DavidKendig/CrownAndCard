// SPDX-License-Identifier: AGPL-3.0-or-later
package games.baccarat;

import games.baccarat.Tableau;

/**
	Someone who plays punto banco beside the player (§6.4, §8.1). They see what the table sees, the results so far,
	and bet with their own chips: nothing they do touches the cards.
**/
class BaccaratRegular {
	public final name:String;

	/** Their chips on each bet, by `Side`. **/
	public final bets = [0, 0, 0];

	/** What they say as they bet, or "". **/
	public var remark(default, null) = "";

	/** What the coup brought them, or null until it's settled. **/
	public var net(default, null):Null<Int> = null;

	final rng:rng.IRng;

	function new(name:String, rng:rng.IRng) {
		this.name = name;
		this.rng = rng;
	}

	/** Bets on the next coup. `results` are the shoe's so far. **/
	public function bet(results:Array<Side>):Void {
		for (i in 0...3) bets[i] = 0;
		remark = "";
		net = null;
		choose([for (r in results) if (r != Tie) r]);
	}

	function choose(wins:Array<Side>):Void {}

	/** The coup is over. Tells what it paid. **/
	public function settle(winner:Side):Int {
		net = PuntoBanco.outcome(bets, winner);
		return net;
	}

	public function wager():Int return bets[0] + bets[1] + bets[2];

	function say(lines:Array<String>):Void remark = lines[rng.below(lines.length)];
}

/** Baroness Ilse von Adler: bets with every streak and against every zigzag, and doubles after a loss until the table's limit stops her. **/
class Ilse extends BaccaratRegular {
	static inline var STAKE = 10;

	var stake = STAKE;

	public function new(rng:rng.IRng) super("Baroness Ilse", rng);

	override function choose(wins:Array<Side>):Void {
		var n = wins.length, last = n > 0 ? wins[n - 1] : Tie, run = 0, zigzag = n > 0 ? 1 : 0;
		while (run < n && wins[n - 1 - run] == last) run++;
		while (zigzag < n && wins[n - zigzag] != wins[n - 1 - zigzag]) zigzag++;
		var side = last;
		if (zigzag >= 4) {
			side = last.other;
			say(["It zigzags. So shall I.", 'After the ${last.name}, the ${side.name}. Always.']);
		} else if (run >= 6 && rng.chance(.35)) {
			side = last.other;
			say(['${count(run)} is quite enough.', "Even a dragon must sleep."]);
		} else if (run >= 3) say(['${count(run)} ${last.name}s running. One rides a dragon.', 'The ${last.name} again. Obviously.']);
		else if (run == 2) say(["Twice is a pattern.", 'I feel a streak on the ${last.name}.']);
		else {
			side = rng.chance(.5) ? Banker : Player;
			if (rng.chance(.4)) say(["No pattern yet. How tedious.", "Surprise me."]);
		}
		if (stake > STAKE && rng.chance(.7)) say(['I double. The cards will apologize.', "Double. It cannot lose forever."]);
		bets[side] = stake;
	}

	override public function settle(winner:Side):Int {
		var n = super.settle(winner);
		if (n < 0) stake = Std.int(Math.min(PuntoBanco.MAX_BET, stake * 2)) else if (n > 0) stake = STAKE;
		return n;
	}

	static function count(n:Int):String return n < 10 ? ["Three", "Four", "Five", "Six", "Seven", "Eight", "Nine"][n - 3] : '$n';
}

/** Sir Reggie: small stakes on whatever comes to mind, the tie above all, and now and then on both sides at once. **/
class Reggie extends BaccaratRegular {
	public function new(rng:rng.IRng) super("Sir Reggie", rng);

	override function choose(wins:Array<Side>):Void {
		switch rng.below(10) {
			case 0, 1, 2, 3:
				bets[Tie] = rng.chance(.3) ? 10 : 5;
				say(["Eight to one! Can't argue with that.", "It's due, you know. The tie.", "The tie, old sport!"]);
			case 4, 5:
				bets[Player] = 5;
				say(["Player. That's me, what?", "Go on, Player!"]);
			case 6, 7:
				bets[Banker] = 5;
				say(["Never met a poor banker.", "The bank for me."]);
			case 8:
				bets[Player] = bets[Banker] = 5;
				say(["Both sides. Can't lose, eh?"]);
			default:
				say(["Sitting this one out. My glass is empty."]);
		}
	}
}
