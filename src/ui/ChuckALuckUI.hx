// SPDX-License-Identifier: AGPL-3.0-or-later
package ui;

import games.chuckaluck.ChuckALuck;
import ui.TableKit;

/**
	Seated Chuck-a-luck (§5.7, §6.4): the birdcage on its table, over the
	numbers 1 to 6. The dice are drawn when the cage is turned; it then
	tumbles them onto the faces drawn.
**/
class ChuckALuckUI extends SpotTableUI<ChuckALuck> {
	public static final NAMES = ["You"];

	final cage:DiceCage;

	/** The dice printed on the layout, for the list of rolls. **/
	final big:Array<h2d.Tile>;

	final small:Array<h2d.Tile>;

	/** The rolls lately, newest first. **/
	final recent:Array<Array<Int>> = [];

	public function new(parent:h2d.Object, faces:CardFaces, wallet:core.Wallet, outcome:rng.IRng, show:rng.IRng) {
		super(parent, faces, "chuck-a-luck", wallet, new ChuckALuck(outcome, wallet), show, "chuck-a-luck/spots.png", 63, 0);
		cage = new DiceCage(stage);
		cage.y = 33;
		cage.motion.rest(game.dice);
		big = [for (i in 0...6) die(i, 21)];
		small = [for (i in 0...6) die(i, 12)];
	}

	static function die(i:Int, size:Int):h2d.Tile
		return SpotTableUI.part("chuck-a-luck/spots.png", (i + .491) / 6, .083, .391 / 6, .372, size, size);

	override public function status():String
		return 'chuck-a-luck ${game.playing ? "rolling" : "betting"} table ${game.total()} purse ${wallet.sovereigns}';

	function playLabel():String return "Turn the cage";

	function playHint():String return "Roll";

	function launch():Void cage.motion.start(game.dice, show);

	function run(cx:Float, dt:Float):Void {
		cage.x = Math.round(cx - DiceCage.WIDTH / 2);
		cage.update(dt);
	}

	function running():Bool return cage.motion.active;

	function halt():Void cage.finish();

	function landed():Void {
		recent.unshift(game.dice);
		if (recent.length > 6) recent.pop();
	}

	function results(x:Float, y:Float):Void {
		if (recent.length > 0) label("LAST ROLLS", x, y, TableKit.DIM, 1);
		for (i => roll in recent) {
			// The newest in full size, the easiest place to read it.
			var size = i == 0 ? 21 : 12, top = i == 0 ? y + 16 : y + 28 + i * 16;
			for (k => die in roll) card((i == 0 ? big : small)[die - 1], x + (k - 1) * (size + 3) - size / 2, top);
		}
	}

	function about(spot:Int):String return 'Pays 1 to 1 if one die shows a ${spot + 1}, 2 to 1 for two, 3 to 1 for three.';

	function said():String return 'The dice show ${game.dice.join(", ")}.';
}
