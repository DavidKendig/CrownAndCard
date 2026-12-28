// SPDX-License-Identifier: AGPL-3.0-or-later
package games;

import games.chuckaluck.CageMotion;
import games.chuckaluck.ChuckALuck;
import utest.Assert;

/** Rolls the dice it's given, over and over. **/
private class FixedDice extends rng.Xoshiro128ss {
	final rolls:Array<Int>;
	var next = 0;

	public function new(rolls:Array<Int>) {
		super(1, 2, 3, 4);
		this.rolls = rolls;
	}

	override public function between(lo:Int, hi:Int):Int return rolls[next++ % rolls.length];
}

class ChuckALuckTest extends utest.Test {
	/** Bets `stakes` on 1 to 6, rolls `dice` and returns what comes back. **/
	function returned(stakes:Array<Int>, dice:Array<Int>):Int {
		var wallet = new core.Wallet(1000), game = new ChuckALuck(new FixedDice(dice), wallet);
		for (i => s in stakes) Assert.equals(s, game.place(i, s));
		Assert.isTrue(game.play());
		Assert.same(dice, game.dice);
		var round = game.settle();
		Assert.equals(1000 - round.staked + round.returned, wallet.sovereigns);
		return round.returned;
	}

	function testPaysOneToOneForEachDie() {
		Assert.equals(0, returned([0, 0, 10, 0, 0, 0], [1, 2, 4]));
		Assert.equals(20, returned([0, 0, 10, 0, 0, 0], [1, 3, 4]));
		Assert.equals(30, returned([0, 0, 10, 0, 0, 0], [3, 3, 4]));
		Assert.equals(40, returned([0, 0, 10, 0, 0, 0], [3, 3, 3]));
	}

	function testEveryNumberSettlesOnItsOwn() {
		// 5 on the 1 loses, 10 on the 2 wins twice over, 1 on the 6 wins once.
		Assert.equals(30 + 2, returned([5, 10, 0, 0, 0, 1], [2, 6, 2]));
		// Bets on all six come out even on three different numbers, and lose on a pair or a triple.
		Assert.equals(6, returned([1, 1, 1, 1, 1, 1], [1, 2, 3]));
		Assert.equals(5, returned([1, 1, 1, 1, 1, 1], [1, 1, 3]));
		Assert.equals(4, returned([1, 1, 1, 1, 1, 1], [1, 1, 1]));
	}

	/** The house keeps 17 of every 216 staked on a number (7.87%): all 216 rolls, every number. **/
	function testHouseEdge() {
		for (number in 1...7) {
			var net = 0, matches = [0, 0, 0, 0];
			for (a in 1...7) for (b in 1...7) for (c in 1...7) {
				var pays = ChuckALuck.odds(number, [a, b, c]);
				matches[pays]++;
				net += pays > 0 ? pays : -1;
			}
			Assert.same([125, 75, 15, 1], matches);
			Assert.equals(-17, net);
		}
		Assert.floatEquals(.0787, 17 / 216, .0001);
	}

	/** The dice come off the outcome stream alone, and evenly. **/
	function testRolls() {
		var a = new ChuckALuck(new rng.Xoshiro128ss(5, 6, 7, 8), new core.Wallet(100000)), b = new ChuckALuck(new rng.Xoshiro128ss(5, 6, 7, 8), new core.Wallet(100000));
		var faces = [0, 0, 0, 0, 0, 0], rolls = 4000;
		for (_ in 0...rolls) {
			for (game in [a, b]) {
				game.place(0, 1);
				game.play();
				game.settle();
			}
			Assert.same(a.dice, b.dice);
			for (d in a.dice) faces[d - 1]++;
		}
		// Chi-square with 5 degrees of freedom: over 20.5 one time in a thousand.
		var expected = rolls * 3 / 6, chi = 0.;
		for (f in faces) chi += (f - expected) * (f - expected) / expected;
		Assert.isTrue(chi < 20.5, 'chi-square $chi for $faces');
	}

	// --- The betting both this table and the Big Six wheel use (games.SpotGame) ---------------

	function testLimits() {
		var wallet = new core.Wallet(120), game = new ChuckALuck(new FixedDice([1, 2, 3]), wallet);
		Assert.isFalse(game.play(), "played without a bet");
		Assert.equals(0, game.place(-1, 5));
		Assert.equals(0, game.place(6, 5));
		Assert.equals(0, game.place(0, -5));
		Assert.equals(25, game.place(0, 25));
		Assert.equals(25, game.place(0, 50), "a spot takes 50 at most");
		Assert.equals(0, game.place(0, 1));
		Assert.equals(50, game.place(1, 50));
		Assert.equals(20, game.place(2, 25), "no more than the purse holds");
		Assert.equals(0, wallet.sovereigns);
		Assert.equals(120, game.total());
		game.clear();
		Assert.equals(120, wallet.sovereigns);
		Assert.equals(0, game.total());
	}

	function testBetsAreClosedDuringTheRoll() {
		var wallet = new core.Wallet(100), game = new ChuckALuck(new FixedDice([1, 1, 2]), wallet);
		game.place(0, 10);
		Assert.isTrue(game.play());
		// The purse doesn't give the roll away.
		Assert.equals(90, wallet.sovereigns);
		Assert.equals(0, game.place(0, 10));
		Assert.isFalse(game.play());
		Assert.isFalse(game.repeat());
		game.clear();
		Assert.equals(10, game.total());
		Assert.equals(30, game.settle().returned);
		Assert.equals(120, wallet.sovereigns);
		Assert.isNull(game.settle());
		Assert.equals(120, wallet.sovereigns);
	}

	function testSameBetsAgain() {
		var wallet = new core.Wallet(40), game = new ChuckALuck(new FixedDice([1, 1, 2]), wallet);
		Assert.equals(0, game.repeatable());
		Assert.isFalse(game.repeat());
		game.place(4, 10);
		game.place(5, 5);
		game.play();
		game.settle();
		Assert.equals(15, game.repeatable());
		Assert.isTrue(game.repeat());
		Assert.same([0, 0, 0, 0, 10, 5], game.stakes);
		Assert.equals(10, wallet.sovereigns);
		Assert.equals(0, game.repeatable(), "they're down already");
		game.play();
		game.settle();
		Assert.equals(0, game.repeatable(), "the purse can't cover them");
		Assert.isFalse(game.repeat());
		Assert.equals(10, wallet.sovereigns);
	}

	function testLeaving() {
		var wallet = new core.Wallet(100), game = new ChuckALuck(new FixedDice([1, 1, 2]), wallet);
		game.place(0, 10);
		game.place(5, 10);
		game.leave();
		Assert.equals(100, wallet.sovereigns);
		// Mid-roll the bets stand, and pay.
		game.place(0, 10);
		game.place(5, 10);
		game.play();
		game.leave();
		Assert.equals(110, wallet.sovereigns);
		Assert.isFalse(game.playing);
		game.leave();
		Assert.equals(110, wallet.sovereigns);
	}

	/** Thousands of random presses: what's in the purse and on the table only changes by what a round won or lost. **/
	function testMoneyIsConserved() {
		var wallet = new core.Wallet(500), outcome = new rng.Xoshiro128ss(9, 9, 9, 9), hand = new rng.Xoshiro128ss(1, 1, 2, 3);
		var game = new ChuckALuck(outcome, wallet), worth = 500, rounds = 0;
		for (_ in 0...20000) {
			if (wallet.sovereigns + game.total() == 0) {
				wallet.takeMarker();
				worth += core.Wallet.MARKER_ADVANCE;
			}
			switch hand.below(12) {
				case 0: game.play();
				case 1 | 2:
					var round = game.settle();
					if (round != null) {
						rounds++;
						worth += round.returned - round.staked;
						for (s in round.stakes) if (s < 0 || s > SpotGame.MAX_BET) Assert.fail('a stake of $s');
					}
				case 3: game.repeat();
				case 4: if (hand.chance(.2)) game.clear();
				default: game.place(hand.below(6), hand.pickWeighted([1, 5, 10, 25, 50], [5, 4, 3, 2, 1]));
			}
			if (wallet.sovereigns < 0 || wallet.sovereigns + game.total() != worth) Assert.fail('${wallet.sovereigns} in the purse and ${game.total()} on the table, not $worth');
		}
		Assert.isTrue(rounds > 500);
	}

	function testPlayLog() {
		var lines = [];
		PlayLog.sitAt("Chuck-a-luck", ["You"]);
		PlayLog.sink = (table, text) -> lines.push(text);
		var game = new ChuckALuck(new FixedDice([3, 3, 5]), new core.Wallet(100));
		game.place(2, 5);
		game.place(5, 10);
		game.play();
		Assert.same(["You: bets 5 on 3, 10 on 6"], lines); // nothing of the dice yet
		game.settle();
		game.place(5, 10);
		game.play();
		game.settle();
		PlayLog.sink = null;
		Assert.same(["You: bets 5 on 3, 10 on 6", "The dice: 3, 3, 5; pays 15", "You: bets 10 on 6", "The dice: 3, 3, 5; no win"], lines);
	}

	// --- The cage ------------------------------------------------------------------------------

	/** Throws one after another, each from where the last left the dice: they end flat on the cage's floor, apart, showing what was drawn. **/
	function testDiceSettleOnTheFacesDrawn() {
		var motion = new CageMotion(), vary = new rng.Xoshiro128ss(3, 1, 4, 1), throws = [];
		#if js
		// Every roll there is.
		for (a in 1...7) for (b in 1...7) for (c in 1...7) throws.push([a, b, c]);
		#else
		throws = [[1, 2, 3], [6, 6, 6], [4, 5, 1]];
		#end
		motion.rest([2, 5, 3]);
		Assert.same([2, 5, 3], [for (d in motion.dice) CageMotion.top(d)]);
		for (values in throws) {
			motion.start(values, vary);
			var frames = 0;
			while (motion.active && frames < 1000) {
				motion.update(1 / 60);
				frames++;
				for (d in motion.dice) if (Math.sqrt(d.x * d.x + d.y * d.y + d.z * d.z) > 78) Assert.fail('a die got out of the cage at $d');
			}
			Assert.isTrue(frames > 120 && frames < 420, '$frames frames');
			Assert.same(values, [for (d in motion.dice) CageMotion.top(d)]);
			Assert.equals(0., motion.turn);
			for (i => d in motion.dice) {
				Assert.floatEquals(CageMotion.DIE / 2 - CageMotion.HALF, d.z, .01);
				Assert.isTrue(Math.sqrt(d.x * d.x + d.y * d.y) < CageMotion.END - CageMotion.DIE / 2);
				for (o in motion.dice.slice(i + 1)) Assert.isTrue(Math.sqrt((d.x - o.x) * (d.x - o.x) + (d.y - o.y) * (d.y - o.y)) > CageMotion.DIE * 1.2);
			}
		}
	}

	/** Nothing jumps from one sixtieth of a second to the next, not even as a throw starts or ends. **/
	function testDiceNeverJump() {
		var motion = new CageMotion(), vary = new rng.Xoshiro128ss(2, 7, 1, 8);
		motion.rest([1, 2, 3]);
		for (values in [[6, 5, 4], [1, 1, 1]]) {
			var before = motion.dice.copy();
			motion.start(values, vary);
			while (true) {
				for (i => d in motion.dice) {
					var b = before[i], moved = Math.sqrt(Math.pow(d.x - b.x, 2) + Math.pow(d.y - b.y, 2) + Math.pow(d.z - b.z, 2));
					var alike = Math.abs(d.q[0] * b.q[0] + d.q[1] * b.q[1] + d.q[2] * b.q[2] + d.q[3] * b.q[3]);
					if (moved > 14 || alike < .8) Assert.fail('die $i moved $moved and turned ${2 * Math.acos(Math.min(1, alike))} at ${motion.elapsed}');
				}
				if (!motion.active) break;
				before = motion.dice.copy();
				motion.update(1 / 60);
			}
			Assert.same(values, [for (d in motion.dice) CageMotion.top(d)]);
		}
	}

	function testCuttingAThrowShort() {
		var motion = new CageMotion();
		motion.start([5, 3, 2], new rng.Xoshiro128ss(1, 2, 3, 4));
		motion.update(.4);
		Assert.isTrue(motion.active && motion.turn > 0);
		motion.finish();
		Assert.isFalse(motion.active);
		Assert.same([5, 3, 2], [for (d in motion.dice) CageMotion.top(d)]);
		Assert.equals(0., motion.turn);
	}
}
