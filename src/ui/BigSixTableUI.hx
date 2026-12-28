// SPDX-License-Identifier: AGPL-3.0-or-later
package ui;

import games.bigsix.BigSix;
import games.bigsix.BigSixMotion;
import ui.TableKit;

/**
	Seated Big Six (§5.7, §6.4): the ballroom's wheel behind its betting
	counter. The stop is drawn when the wheel is turned; the wheel then runs
	down to it.
**/
class BigSixTableUI extends SpotTableUI<BigSix> {
	public static final NAMES = ["You"];

	static inline var MIDDLE = 164;

	/** Where the counter's edge crosses the wheel on the felt. **/
	static inline var COUNTER = 200;

	final wheel:BigSixWheel;
	final small:Array<h2d.Tile>;

	/** The spots it stopped on lately, newest first. **/
	final recent:Array<Int> = [];

	public function new(parent:h2d.Object, faces:CardFaces, wallet:core.Wallet, outcome:rng.IRng, show:rng.IRng) {
		super(parent, faces, "big-six", wallet, new BigSix(outcome, wallet), show, "big-six/spots.png", 48, 18);
		wheel = new BigSixWheel(COUNTER - MIDDLE, stage);
		wheel.y = MIDDLE;
		// The figure on each panel, without the cloth under it.
		small = [for (i in 0...BigSix.SPOTS.length) SpotTableUI.part("big-six/spots.png", (i + .08) / 7, .06, .84 / 7, .6, 24, 24)];
	}

	override public function status():String
		return 'big-six ${game.playing ? "turning" : "betting"} table ${game.total()} purse ${wallet.sovereigns}';

	function playLabel():String return "Spin the wheel";

	function playHint():String return "Spin";

	function launch():Void
		wheel.motion.start(game.stop, BigSixMotion.FIRST_REST + show.nextFloat() * (BigSixMotion.LAST_REST - BigSixMotion.FIRST_REST));

	function run(cx:Float, dt:Float):Void {
		wheel.x = Math.round(cx);
		wheel.glow = round == null ? 0 : pulse();
		wheel.update(dt);
	}

	function running():Bool return wheel.motion.active;

	function halt():Void wheel.motion.finish();

	function landed():Void {
		recent.unshift(BigSix.WHEEL[game.stop]);
		if (recent.length > 5) recent.pop();
	}

	function results(x:Float, y:Float):Void {
		if (recent.length > 0) label("LAST SPINS", x, y, TableKit.DIM, 1);
		for (i => spot in recent) {
			card(small[spot], x - 12, y + 16 + i * 28);
			if (i == 0) {
				marks.lineStyle(1, 0xFFF0A0, 1);
				marks.drawRect(x - 13, y + 15, 26, 26);
				marks.lineStyle();
			}
		}
	}

	function about(spot:Int):String {
		var stops = BigSix.stops(spot), name = BigSix.SPOTS[spot];
		return '${name.charAt(0).toUpperCase() + name.substr(1)} pays ${BigSix.ODDS[spot]} to 1. ${stops == 1 ? "One stop" : '$stops stops'} of the wheel\'s ${BigSix.WHEEL.length}.';
	}

	function said():String return 'It stops on ${BigSix.SPOTS[BigSix.WHEEL[game.stop]]}.';

	override function odds(spot:Int):String return BigSix.ODDS[spot] == 45 ? "45 to 1" : "";
}
