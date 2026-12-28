// SPDX-License-Identifier: AGPL-3.0-or-later
package ui;

import games.slots.Slots;
import ui.ButtonGlyph;
import ui.TableKit;

/**
	The Clockwork Gallery's one-armed bandit (§5.7, §6.4): pick a bet, pull
	the lever, and the three reels land on whatever `Slots.spin()` already
	chose (§7.7). The RTP is engraved on its own brass plaque, per the
	Honest Games pillar.
**/
class SlotsTableUI extends h2d.Object {
	static inline var PULL = "Pull the lever";
	static inline var MARKER = "Accept Pemberton's marker";
	static inline var WELCOME = "Drag the red grip down to pull the lever.";

	public var onLeave:Void->Void = () -> {};

	/** One line for the launcher's error reports. **/
	public var status(get, never):String;

	final game:Slots;
	final wallet:core.Wallet;
	final backdrop:TableSurface;
	final machine:SlotMachineArt;
	var resultMessage="";
	var shownPurse=0;
	final purseText:h2d.Text;
	final betText:h2d.Text;
	final messageText:h2d.Text;
	final plaqueText:h2d.Text;
	final choices:ChoiceRow;
	final hints:HintBar;

	var betIndex = 0;
	var lastResult:Null<SpinResult> = null;
	var message = WELCOME;
	var spinsPlayed = 0;

	/** The choices as drawn. **/
	var row:Array<String> = [];

	/** The purse can't cover the smallest bet: Pemberton's marker takes the lever's place (§10.3). **/
	var broke(get, never):Bool;

	function get_broke():Bool return game.purse < Slots.BETS[0];

	public function new(parent:h2d.Object, wallet:core.Wallet, rng:rng.IRng, palette:render.Palette) {
		super(parent);
		this.wallet = wallet;
		game = new Slots(rng, wallet.sovereigns);
		backdrop = new TableSurface("slots", this);
		machine = new SlotMachineArt(this,palette);
		machine.canPull=()->game.canBet(bet);
		machine.onPull=spin;
		purseText = TableKit.text(this, TableKit.GOLD);
		betText = TableKit.text(this, TableKit.GOLD);
		messageText = TableKit.text(this, TableKit.CREAM);
		plaqueText = TableKit.text(this, TableKit.DIM);
		choices = new ChoiceRow(this);
		choices.onChoose = choose;
		hints = new HintBar(this);
	}

	function get_status():String return 'slots purse ${game.purse} spins $spinsPlayed';

	public function sit():Void {
		game.seatPurse(wallet.sovereigns);
		clampBet();
		machine.reset();
		choices.selected = 0;
	}

	var bet(get, never):Int;

	inline function get_bet():Int return Slots.BETS[betIndex];

	function clampBet():Void {
		while (betIndex > 0 && Slots.BETS[betIndex] > game.purse) betIndex--;
	}

	public function update(w:Int, dt:Float, input:MenuInput):Void {
		var cx = w / 2;
		backdrop.fit(w);
		machine.x=cx-20;machine.y=38;
		if(machine.update(dt)) message=resultMessage;

		purseText.text = 'Purse ${machine.spinning?shownPurse:game.purse} Sov' + (wallet.marker > 0 ? '   Marker ${wallet.marker}' : '');
		purseText.x = 6;
		purseText.y = 3;

		plaqueText.text = 'RTP ${Math.round(Slots.RTP * 1000) / 10}%';
		plaqueText.setScale(.6);
		plaqueText.textColor=0x21160C;
		plaqueText.x=Math.round(machine.x-plaqueText.textWidth*.3);
		plaqueText.y=197;


		messageText.text = message;
		messageText.maxWidth = Math.min(w - 24, 460);
		messageText.textAlign = Center;
		messageText.x = Math.round(cx - messageText.maxWidth / 2);
		messageText.y = 20;

		var busy=machine.spinning || machine.lever.held || machine.lever.latched;
		if (!busy) clampBet(); // a loss can leave less in the purse than the last bet
		var affordable = game.canBet(bet), marker = broke && !busy;
		if (marker) messageText.text = 'Your purse is empty. Pemberton can advance a marker of ${core.Wallet.MARKER_ADVANCE} Sovereigns.';
		row = [marker ? MARKER : PULL, "Leave table"];
		var usable = [(affordable || marker) && !busy, !busy];
		choices.set(row, usable);
		if (!busy && (input.up || input.down)) {
			betIndex = Std.int(Math.max(0, Math.min(Slots.BETS.length - 1, betIndex + (input.up ? 1 : -1))));
			clampBet();
		}
		if(!busy) choices.handle(input);
		choices.layout(cx, 312);
		if (input.back && !busy) leave();

		betText.visible = !marker;
		betText.text = 'Bet  < $bet >  Sovereigns';
		betText.x = Math.round(cx - betText.textWidth / 2);
		betText.y = 291;

		var items:Array<{glyph:Null<GlyphAction>, label:String}> = [{glyph: Confirm, label: "Choose"}, {glyph: Back, label: "Leave table"}];
		if (!marker) items.insert(1, {glyph: null, label: InputMode.usingPad ? "D-pad up/down: bet" : "Up/Down: bet"});
		hints.visible = !busy;
		hints.show(items, cx, 340);
		wallet.sovereigns = game.purse;
	}

	function choose(i:Int):Void {
		switch row[i] {
			case MARKER:
				if (!broke) return; // clicked twice in one frame
				wallet.takeMarker();
				game.seatPurse(wallet.sovereigns);
				message = WELCOME;
			case PULL: machine.pull();
			default: leave();
		}
	}

	function spin():Void {
		if (machine.spinning || !game.canBet(bet)) return;
		shownPurse=game.purse-bet;
		lastResult = game.spin(bet);
		spinsPlayed++;
		var names = [for (s in lastResult.symbols) '$s'];
		resultMessage = names.join(" - ") + (lastResult.multiplier > 0 ? '   Pays ${lastResult.multiplier}x: +${lastResult.payout}!' : "   No win.");
		machine.startSpin(lastResult.symbols);
		message="Reels spinning...";
	}

	function leave():Void {machine.cancelDrag();onLeave();}

}
