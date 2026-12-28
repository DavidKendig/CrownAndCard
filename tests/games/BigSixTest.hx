// SPDX-License-Identifier: AGPL-3.0-or-later
package games;

import games.bigsix.BigSix;
import games.bigsix.BigSixMotion;
import utest.Assert;

/** Always stops at the same place. **/
private class FixedStop extends rng.Xoshiro128ss {
	final stop:Int;

	public function new(stop:Int) {
		super(1, 2, 3, 4);
		this.stop = stop;
	}

	override public function below(bound:Int):Int return stop;
}

class BigSixTest extends utest.Test {
	function testTheWheelAsPainted() {
		Assert.equals(54, BigSix.WHEEL.length);
		Assert.same([24, 15, 7, 4, 2, 1, 1], [for (spot in 0...7) BigSix.stops(spot)]);
		// The Crown and the Spade face each other, and no two neighbors are the same.
		Assert.equals(BigSix.CROWN, BigSix.WHEEL[0]);
		Assert.equals(BigSix.SPADE, BigSix.WHEEL[27]);
		for (i in 0...54) Assert.notEquals(BigSix.WHEEL[i], BigSix.WHEEL[(i + 1) % 54]);
	}

	#if sys
	/**
		The wheel the player sees turn, and the one in the ballroom, have the same stop in every place as the rules do: read off
		the cloth of each stop in the pictures.
	**/
	function testThePicturesAgreeWithTheRules() {
		var cloth = [[230, 224, 210], [11, 16, 39], [72, 12, 17], [7, 32, 18], [47, 20, 64], [140, 101, 23], [21, 14, 10]];
		for (path in ["res/big-six/wheel.png", "res/manor/table-big-six.png"]) {
			var picture = new Picture(path), wrong = [];
			for (stop in 0...54) {
				// Across the stop between its number and the rim; the middle value leaves out whatever gold or lettering is in the way.
				var seen = [for (off in [-.28, -.14, 0, .14, .28]) {
					var a = (stop + off) * BigSixMotion.STEP;
					picture.at(.5 + Math.sin(a) * .39, .5 - Math.cos(a) * .39);
				}];
				var color = [for (i in 0...3) {
					var all = [for (c in seen) c[i]];
					all.sort(Reflect.compare);
					all[2];
				}];
				var off = [for (c in cloth) Math.pow(color[0] - c[0], 2) + Math.pow(color[1] - c[1], 2) + Math.pow(color[2] - c[2], 2)], best = 0;
				for (spot in 0...7) if (off[spot] < off[best]) best = spot;
				if (best != BigSix.WHEEL[stop]) wrong.push('stop $stop looks like ${BigSix.SPOTS[best]}, not ${BigSix.SPOTS[BigSix.WHEEL[stop]]} ($color)');
			}
			Assert.same([], wrong, '$path: $wrong');
		}
	}
	#end

	function testEachStopPaysItsSpot() {
		for (stop in 0...54) {
			var wallet = new core.Wallet(1000), game = new BigSix(new FixedStop(stop), wallet);
			for (spot in 0...7) game.place(spot, spot + 1);
			Assert.isTrue(game.play());
			Assert.equals(1000 - 28, wallet.sovereigns);
			var round = game.settle(), won = BigSix.WHEEL[stop];
			for (spot in 0...7) Assert.equals(spot == won ? BigSix.ODDS[spot] : 0, round.odds[spot]);
			Assert.equals((won + 1) * (BigSix.ODDS[won] + 1), round.returned);
			Assert.equals(1000 - 28 + round.returned, wallet.sovereigns);
		}
		Assert.same([1, 2, 5, 10, 20, 45, 45], BigSix.ODDS);
	}

	/** What the house keeps on each spot, in 54ths of the stake, over all 54 stops (§7.9: about 11% to 24%). **/
	function testHouseEdge() {
		var kept = [for (spot in 0...7) {
			var net = 0;
			for (stop in BigSix.WHEEL) net += stop == spot ? BigSix.ODDS[spot] : -1;
			-net;
		}];
		Assert.same([6, 9, 12, 10, 12, 8, 8], kept);
		for (k in kept) Assert.isTrue(k / 54 > .11 && k / 54 < .24);
	}

	function testEveryStopIsAsLikely() {
		var game = new BigSix(new rng.Xoshiro128ss(4, 3, 2, 1), new core.Wallet(1000000)), seen = [for (_ in 0...54) 0], spins = 10800;
		for (_ in 0...spins) {
			game.place(0, 1);
			game.play();
			game.settle();
			seen[game.stop]++;
		}
		// Chi-square with 53 degrees of freedom: over 90.6 one time in a thousand.
		var chi = 0.;
		for (s in seen) chi += (s - 200) * (s - 200) / 200;
		Assert.isTrue(chi < 90.6, 'chi-square $chi');
	}

	function testMoneyIsConserved() {
		var wallet = new core.Wallet(300), hand = new rng.Xoshiro128ss(8, 6, 7, 5), game = new BigSix(new rng.Xoshiro128ss(3, 0, 9, 1), wallet), worth = 300, rounds = 0;
		for (_ in 0...15000) {
			if (wallet.sovereigns + game.total() == 0) {
				wallet.takeMarker();
				worth += core.Wallet.MARKER_ADVANCE;
			}
			for (_ in 0...hand.below(4)) game.place(hand.below(7), hand.between(1, 50));
			if (hand.chance(.1)) game.repeat();
			if (hand.chance(.05)) game.clear();
			var played = game.play(), purse = wallet.sovereigns, round = null;
			// One in twenty gets up while the wheel is turning.
			if (hand.chance(.05)) {
				var due = 0;
				if (played) for (spot => s in game.stakes) if (BigSix.WHEEL[game.stop] == spot) due = s * (BigSix.ODDS[spot] + 1);
				worth += played ? due - game.total() : 0;
				game.leave();
				Assert.equals(worth, wallet.sovereigns);
			} else if ((round = game.settle()) != null) {
				worth += round.returned - round.staked;
				rounds++;
			}
			if (wallet.sovereigns + game.total() != worth || wallet.sovereigns < 0) Assert.fail('${wallet.sovereigns} + ${game.total()} is not $worth (was $purse)');
		}
		Assert.isTrue(rounds > 5000);
	}

	function testPlayLog() {
		var lines = [];
		PlayLog.sitAt("Big Six Wheel", ["You"]);
		PlayLog.sink = (table, text) -> lines.push(text);
		for (stop in [0, 27]) {
			var game = new BigSix(new FixedStop(stop), new core.Wallet(100));
			game.place(4, 10);
			game.place(BigSix.CROWN, 1);
			game.play();
			game.settle();
		}
		PlayLog.sink = null;
		Assert.same(["You: bets 10 on 20, 1 on the Crown", "The wheel stops on the Crown; pays 46", "You: bets 10 on 20, 1 on the Crown", "The wheel stops on the Spade; no win"], lines);
	}

	// --- The turning wheel -------------------------------------------------------------------------

	/** Wherever it starts, whatever the frame rate, the wheel comes to rest with the stop drawn under the pointer, clear of the pins. **/
	function testComesToRestOnTheStopDrawn() {
		var m = new BigSixMotion();
		Assert.equals(0, m.under());
		for (stop in 0...54) for (dt in [1 / 30, 1 / 144, .137, 20.]) for (place in [BigSixMotion.FIRST_REST, .5, BigSixMotion.LAST_REST]) {
			if (dt < .01 && place != .5) continue;
			m.start(stop, place);
			Assert.isTrue(m.active);
			while (m.active) m.update(dt);
			Assert.equals(stop, m.under());
			Assert.floatEquals(place, m.through(), .000001);
			Assert.floatEquals(BigSixMotion.DURATION, m.elapsed);
			// The painting's stop `stop` stands `stop` steps clockwise of the Crown; turned with the wheel it's at the top.
			var off = (m.turn + stop * BigSixMotion.STEP) / (Math.PI * 2);
			Assert.floatEquals((place - .5) / 54, off - Math.round(off), .000001);
			var at = m.turn;
			m.update(3);
			Assert.equals(at, m.turn);
			Assert.floatEquals(0, m.bend, .001);
		}
	}

	/** It only ever turns forward, three times round or more, faster at first and slower to the end, with no jump. **/
	function testRunsDown() {
		var m = new BigSixMotion();
		for (stop in [0, 13, 53]) {
			var gone = 0., last = 0., top = 0.;
			m.start(stop, .3);
			var slowing = false;
			while (m.active) {
				m.update(1 / 60);
				Assert.isTrue(m.travel >= 0);
				if (m.travel < last - 1e-9) slowing = true;
				else if (slowing && m.travel > last + 1e-9) Assert.fail("the wheel speeds up again");
				// No faster than one stop a frame, or it would seem to stand still or run backward.
				if (m.travel > BigSixMotion.STEP * 1.35) Assert.fail('${m.travel / BigSixMotion.STEP} stops in a frame');
				last = m.travel;
				gone += last;
				top = Math.max(top, last);
			}
			Assert.isTrue(top > BigSixMotion.STEP * .6 && last < BigSixMotion.STEP * .01);
			gone /= Math.PI * 2;
			Assert.isTrue(gone >= 3 && gone < 4, '$gone turns');
		}
	}

	/** Every pin bends the pointer the way the wheel turns, and it springs back. **/
	function testPinsFlickThePointer() {
		var m = new BigSixMotion(), flicks = 0, back = 0, bent = false;
		m.start(20, .5);
		while (m.active) {
			m.update(1 / 240);
			Assert.isTrue(m.bend <= 1 && m.bend > -1);
			// In the last two seconds they can be told apart.
			if (m.elapsed < 5) continue;
			if (m.bend > .8 && !bent) flicks++;
			if (m.bend < -.2) back++;
			bent = m.bend > .8 || bent && m.bend > .2;
		}
		Assert.isTrue(flicks >= 4 && flicks <= 14, '$flicks flicks');
		Assert.isTrue(back > 5);
	}

	function testCuttingASpinShort() {
		var m = new BigSixMotion();
		m.start(33, .6);
		m.update(1.2);
		m.finish();
		Assert.isFalse(m.active);
		Assert.equals(33, m.under());
		Assert.equals(0., m.bend);
		Assert.equals(0., m.travel);
	}
}

#if sys
/** Just enough of a PNG reader for the wheel's pictures: 8 bits a channel, not interlaced. **/
private class Picture {
	final wide:Int;
	final high:Int;
	final channels:Int;
	final rows:haxe.io.Bytes;

	public function new(path:String) {
		var file = new haxe.io.BytesInput(sys.io.File.getBytes(path), 8), packed = new haxe.io.BytesBuffer(), w = 0, h = 0, kind = 0;
		file.bigEndian = true;
		while (true) {
			var size = file.readInt32(), name = file.readString(4);
			if (name == "IEND") break;
			var data = file.read(size);
			file.readInt32();
			if (name == "IDAT") packed.add(data);
			if (name != "IHDR") continue;
			w = data.get(2) << 8 | data.get(3);
			h = data.get(6) << 8 | data.get(7);
			kind = data.get(9);
			if (data.get(8) != 8 || kind != 2 && kind != 6 || data.get(12) != 0) throw 'can\'t read $path';
		}
		wide = w;
		high = h;
		channels = kind == 2 ? 3 : 4;
		rows = haxe.zip.Uncompress.run(packed.getBytes());
		var line = wide * channels;
		for (y in 0...high) {
			var at = y * (line + 1), filter = rows.get(at);
			for (x in 0...line) {
				var i = at + 1 + x, left = x < channels ? 0 : rows.get(i - channels), up = y == 0 ? 0 : rows.get(i - line - 1);
				var corner = x < channels || y == 0 ? 0 : rows.get(i - line - 1 - channels);
				rows.set(i, rows.get(i) + switch filter {
					case 0: 0;
					case 1: left;
					case 2: up;
					case 3: (left + up) >> 1;
					default:
						var p = left + up - corner, a = p < left ? left - p : p - left, b = p < up ? up - p : p - up, c = p < corner ? corner - p : p - corner;
						a <= b && a <= c ? left : b <= c ? up : corner;
				});
			}
		}
	}

	/** The color at a place, in shares of the picture. **/
	public function at(x:Float, y:Float):Array<Int> {
		var i = Std.int(y * high) * (wide * channels + 1) + 1 + Std.int(x * wide) * channels;
		return [rows.get(i), rows.get(i + 1), rows.get(i + 2)];
	}
}
#end
