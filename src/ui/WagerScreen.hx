// SPDX-License-Identifier: AGPL-3.0-or-later
package ui;

import games.roulette.BettingTray;
import ui.ButtonGlyph;
import ui.TableKit;

/**
	A seated game played for Sovereigns out of the player's purse: what the
	casino's tables share on top of CardGameScreen. The purse line, stakes
	stepped with up and down, chips lying on the felt, and Pemberton's marker
	when the purse runs dry (§10.3), so nobody is ever stuck.
**/
class WagerScreen extends CardGameScreen {
	/** The stakes the player steps through. **/
	static final STAKES = [1, 2, 5, 10, 25, 50];

	/** How wide a chip lies on the felt, in grid units. **/
	static inline var CHIP = 14;

	static var chipTiles:Null<Array<h2d.Tile>>;

	final wallet:core.Wallet;

	public function new(parent:h2d.Object, faces:CardFaces, tabletop:String, wallet:core.Wallet) {
		super(parent, faces, tabletop);
		this.wallet = wallet;
		if (chipTiles == null)
			chipTiles = [for (v in BettingTray.DENOMINATIONS) art.FoyerArt.surfaceTile('chips/$v.png', render.Palette.standard(), CHIP, CHIP, 0, 1, true)];
	}

	/**
		The purse at the top left and the house rules at the top right, as at every table: the `brief` ones where the
		others don't fit beside the purse. On a felt with a `thin` rail the line lies on the cloth, so it keeps clear of
		the gold scrollwork in the corners.
	**/
	function header(w:Int, rules = "", ?brief:String, thin = false):Void {
		var edge = thin ? Math.round(w * 40 / 640) : 6;
		var purse = label('Purse ${wallet.sovereigns} Sov' + (wallet.marker > 0 ? '   Marker ${wallet.marker}' : ""), edge, 3, TableKit.GOLD);
		if (rules == "") return;
		var line = label(rules, w - edge, 3, TableKit.DIM, 2);
		if (brief == null || line.x >= purse.x + purse.textWidth + 12) return;
		line.text = brief;
		line.x = Math.round(w - edge - line.textWidth);
	}

	/**
		When the purse can't cover the table's smallest bet: offers the marker or the way out, and returns true
		so the screen leaves the rest of its input for the next frame. Only ask between hands.
	**/
	function broke(least:Int, input:MenuInput):Bool {
		if (wallet.sovereigns >= least) return false;
		title = wallet.sovereigns == 0 ? "YOUR PURSE IS EMPTY" : "YOUR PURSE IS TOO LIGHT FOR THIS TABLE";
		body = 'Pemberton can advance a marker of ${core.Wallet.MARKER_ADVANCE} Sovereigns.';
		switch offer(["Accept Pemberton's marker", "Leave table"], input) {
			case "Accept Pemberton's marker": wallet.takeMarker();
			case "Leave table": leave();
			default:
		}
		return true;
	}

	/** Steps an index into `stakes` with up and down, never past what the purse can cover `times` over. **/
	function stepStake(index:Int, input:MenuInput, ?stakes:Array<Int>, times = 1):Int {
		if (stakes == null) stakes = STAKES;
		if (input.up) index++;
		if (input.down) index--;
		index = Std.int(Math.max(0, Math.min(stakes.length - 1, index)));
		while (index > 0 && stakes[index] * times > wallet.sovereigns) index--;
		return index;
	}

	function stakeHint(what = "bet"):Void hint(null, (InputMode.usingPad ? "D-pad up/down: " : "Up/Down: ") + what);

	/** A small stack of chips worth `amount` (the largest three show), its middle at (x, y), with the sum beside it. **/
	function chips(amount:Int, x:Float, y:Float, sum = true):Void {
		if (amount <= 0) return;
		var left = amount, stack = 0, i = chipTiles.length - 1;
		while (i >= 0 && stack < 3) {
			if (left >= BettingTray.DENOMINATIONS[i]) {
				card(chipTiles[i], x - CHIP / 2, y - CHIP / 2 - stack * 2);
				left -= BettingTray.DENOMINATIONS[i];
				stack++;
			} else i--;
		}
		if (sum) label('$amount', x + CHIP / 2 + 3, y - 6, TableKit.GOLD);
	}
}
