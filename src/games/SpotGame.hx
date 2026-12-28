// SPDX-License-Identifier: AGPL-3.0-or-later
package games;

/** What a finished round did: the chips that lay on each spot, and what each one paid to one (0 where it lost). **/
typedef SpotRound = {
	var stakes:Array<Int>;
	var odds:Array<Int>;

	/** Everything that lay on the layout, and everything that came back, stakes included. **/
	var staked:Int;
	var returned:Int;
}

/**
	A house game whose layout is a row of spots, each of which wins or loses
	on its own: Chuck-a-luck and the Big Six wheel. The player puts chips on
	as many spots as they like, then one draw settles them all.

	A chip leaves the purse when it goes down on a spot, and comes back when
	it's cleared or the player leaves. The outcome is drawn when the round
	starts (§7.7) and pays when it ends, so the purse never gives it away; a
	player who leaves in between is paid all the same.
**/
abstract class SpotGame {
	/** The most a spot takes, and the least the table plays for. **/
	public static inline var MAX_BET = 50;

	public static inline var MIN_BET = 1;

	/** What the player calls each spot. **/
	public final names:Array<String>;

	/** The chips on each spot. **/
	public final stakes:Array<Int>;

	/** The outcome is drawn, and the bets wait for it to be shown. **/
	public var playing(default, null) = false;

	final wallet:core.Wallet;
	var last:Array<Int>;

	function new(names:Array<String>, wallet:core.Wallet) {
		this.names = names;
		this.wallet = wallet;
		stakes = [for (_ in names) 0];
		last = stakes.copy();
	}

	/** Draws the outcome. **/
	abstract function draw():Void;

	/** What `spot` pays to one on the outcome drawn, 0 if it loses. **/
	abstract function pays(spot:Int):Int;

	/** The outcome, as the play log writes it. **/
	abstract function outcome():String;

	/** What lies on the layout altogether. **/
	public function total():Int return sum(stakes);

	/** Puts up to `amount` on a spot, as far as the purse and the table's maximum allow. Returns what went down. **/
	public function place(spot:Int, amount:Int):Int {
		if (playing || spot < 0 || spot >= stakes.length) return 0;
		var down = Std.int(Math.max(0, Math.min(amount, Math.min(wallet.sovereigns, MAX_BET - stakes[spot]))));
		wallet.sovereigns -= down;
		stakes[spot] += down;
		return down;
	}

	/** Takes every chip back into the purse. **/
	public function clear():Void {
		if (playing) return;
		wallet.sovereigns += total();
		for (i in 0...stakes.length) stakes[i] = 0;
	}

	/** What the last round's bets came to, if they can be put down again now; otherwise 0. **/
	public function repeatable():Int {
		var again = sum(last);
		return playing || total() > 0 || again > wallet.sovereigns ? 0 : again;
	}

	/** Puts the last round's bets down again. **/
	public function repeat():Bool {
		if (repeatable() == 0) return false;
		for (i => amount in last) place(i, amount);
		return true;
	}

	/** Closes the betting and draws the outcome. False with nothing on the layout. **/
	public function play():Bool {
		if (playing || total() < MIN_BET) return false;
		playing = true;
		last = stakes.copy();
		PlayLog.play(0, "bets " + [for (i => amount in stakes) if (amount > 0) '$amount on ${names[i]}'].join(", "));
		draw();
		return true;
	}

	/** Pays the round. **/
	public function settle():Null<SpotRound> {
		if (!playing) return null;
		playing = false;
		var odds = [for (i in 0...stakes.length) pays(i)], returned = 0;
		for (i => amount in stakes) if (odds[i] > 0) returned += amount * (odds[i] + 1);
		var round = {stakes: stakes.copy(), odds: odds, staked: total(), returned: returned};
		wallet.sovereigns += returned;
		for (i in 0...stakes.length) stakes[i] = 0;
		PlayLog.note(outcome() + (returned > 0 ? '; pays $returned' : "; no win"));
		return round;
	}

	/** The player gets up: a round under way is paid, chips still waiting come back. **/
	public function leave():Void {
		settle();
		clear();
	}

	static function sum(list:Array<Int>):Int {
		var all = 0;
		for (n in list) all += n;
		return all;
	}
}
