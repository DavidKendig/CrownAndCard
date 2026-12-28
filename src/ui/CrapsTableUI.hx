// SPDX-License-Identifier: AGPL-3.0-or-later
package ui;

import games.craps.Craps;
import ui.ButtonGlyph;
import ui.TableKit;

private enum Mode {
	Menu;
	PickSide;
	PickNumber;
	PickAmount;
}

/**
	Seated craps view (§5.7, §6.4): Pass/Don't Pass with 3-4-5x odds,
	Come/Don't Come, Field, Place, Hardways and the one-roll props, all
	placed through a short menu tree since there's no mouse-driven layout
	board yet. The dice are shown resolved, not tumbling (§7.7: the RNG
	decides the roll first; only the choreography is future work).
**/
class CrapsTableUI extends h2d.Object {
	static final BETS = [1, 5, 10, 25, 50, 100, 250];
	static inline var WELCOME = "Place your bets, then roll the dice.";

	public var onLeave:Void->Void = () -> {};

	/** One line for the launcher's error reports. **/
	public var status(get, never):String;

	final game:Craps;
	final wallet:core.Wallet;
	final tableArt:TableSurface;
	final boxes:h2d.Graphics;
	final dice:h2d.Graphics;
	final purseText:h2d.Text;
	final pointText:h2d.Text;
	final messageText:h2d.Text;
	final betsText:h2d.Text;
	final choices:ChoiceRow;
	final amountChoices:ChoiceRow;
	final hints:HintBar;

	var mode:Mode = Menu;

	/** What the row on the screen was drawn for. A click comes between frames, when `mode` may already have moved on. **/
	var shownMode:Mode = Menu;

	var category = "";
	var pendingSide = "";
	var pendingNumber = 0;
	var betIndex = 2;
	var menuOptions:Array<String> = [];
	var sideOptions:Array<String> = [];
	var numberOptions:Array<String> = [];
	var lastRoll:Null<RollResult> = null;
	var message = WELCOME;
	var rollsPlayed = 0;

	public function new(parent:h2d.Object, wallet:core.Wallet, rng:rng.IRng) {
		super(parent);
		this.wallet = wallet;
		game = new Craps(rng, wallet.sovereigns);
		tableArt = new TableSurface("craps", this);
		boxes = new h2d.Graphics(this);
		dice = new h2d.Graphics(this);
		purseText = TableKit.text(this, TableKit.GOLD);
		pointText = TableKit.text(this, TableKit.CREAM);
		messageText = TableKit.text(this, TableKit.GOLD);
		betsText = TableKit.text(this, TableKit.CREAM);
		choices = new ChoiceRow(this, true);
		choices.onChoose = choose;
		amountChoices = new ChoiceRow(this);
		amountChoices.onChoose = i -> if (mode == PickAmount) {
			if (i == 0) placePendingBet(BETS[betIndex]) else mode = Menu;
		};
		hints = new HintBar(this);
	}

	function get_status():String {
		var where = game.point == null ? "come-out" : 'point ${game.point}';
		return 'craps $where purse ${game.purse} rolls $rollsPlayed';
	}

	public function sit():Void {
		game.seatPurse(wallet.sovereigns);
		mode = Menu;
		message = WELCOME;
		lastRoll = null;
	}

	public function update(w:Int, dt:Float, input:MenuInput):Void {
		var cx = w / 2;
		drawFelt(w);
		drawDice(cx);

		purseText.text = 'Purse ${game.purse} Sov' + (wallet.marker > 0 ? '   Marker ${wallet.marker}' : '');
		purseText.x = 6;
		purseText.y = 3;
		pointText.text = game.point == null ? "Come-out roll" : 'Point is ${game.point}';
		pointText.x = Math.round(cx - pointText.textWidth / 2);
		pointText.y = 3;

		messageText.text = broke() ? 'Your purse is empty. Pemberton can advance a marker of ${core.Wallet.MARKER_ADVANCE} Sovereigns.'
			: mode == PickAmount ? amountLine() : mode == PickSide && category == "Leave" ? contractLine() : message;
		messageText.maxWidth = Math.min(w - 40, 580);
		messageText.textAlign = Center;
		// A seven with every bet up takes four lines on a 4:3 screen, which only fit over the menu closed up.
		messageText.lineSpacing = 0;
		if (messageText.textHeight > 54) messageText.lineSpacing = -4;
		messageText.x = Math.round(cx - messageText.maxWidth / 2);
		messageText.y = 60;

		betsText.text = betsSummary();
		betsText.maxWidth = Math.min(w - 40, 580);
		betsText.textAlign = Center;
		betsText.x = Math.round(cx - betsText.maxWidth / 2);
		// Below the menu's longest list: above it, a long roll and a full table of bets ran into each other and the menu.
		betsText.lineSpacing = -4;
		betsText.y = Math.min(304, 338 - Math.ceil(betsText.textHeight));

		shownMode = mode;
		switch mode {
			case Menu: updateMenu(cx, input);
			case PickSide: updatePickSide(cx, input);
			case PickNumber: updatePickNumber(cx, input);
			case PickAmount: updatePickAmount(cx, input);
		}
		wallet.sovereigns = game.purse;
	}

	// --- Menu levels -----------------------------------------------------

	function updateMenu(cx:Float, input:MenuInput):Void {
		choices.visible = true;
		amountChoices.visible = false;
		menuOptions = menuItems();
		choices.set(menuOptions);
		choices.layout(cx, 116, 170);
		choices.handle(input);
		hints.show([{glyph: Confirm, label: "Choose"}, {glyph: Back, label: "Leave table"}], cx, 340);
		if (input.back && mode == Menu) askToLeave();
	}

	function updatePickSide(cx:Float, input:MenuInput):Void {
		choices.visible = true;
		amountChoices.visible = false;
		choices.set(sideOptions);
		choices.layout(cx, 116, 170);
		choices.handle(input);
		hints.show([{glyph: Confirm, label: "Choose"}, {glyph: Back, label: "Cancel"}], cx, 340);
		if (input.back) mode = Menu;
	}

	function updatePickNumber(cx:Float, input:MenuInput):Void {
		choices.visible = true;
		amountChoices.visible = false;
		choices.set(numberOptions);
		choices.layout(cx, 116, 90);
		choices.handle(input);
		hints.show([{glyph: Confirm, label: "Choose"}, {glyph: Back, label: "Cancel"}], cx, 340);
		if (input.back) mode = Menu;
	}

	function updatePickAmount(cx:Float, input:MenuInput):Void {
		choices.visible = false;
		amountChoices.visible = true;
		if (input.up) betIndex = Std.int(Math.min(BETS.length - 1, betIndex + 1));
		if (input.down) betIndex = Std.int(Math.max(0, betIndex - 1));
		while (betIndex > 0 && BETS[betIndex] > game.purse) betIndex--;
		amountChoices.set(["Place bet", "Cancel"]);
		amountChoices.layout(cx, 130);
		amountChoices.handle(input);
		hints.show([{glyph: null, label: InputMode.usingPad ? "D-pad up/down: bet" : "Up/Down: bet"}, {glyph: Confirm, label: "Place bet"},
			{glyph: Back, label: "Cancel"}], cx, 340);
		if (input.back) mode = Menu;
	}

	/** Nothing left to bet and nothing on the table that could still win: Pemberton's marker keeps the player in (§10.3). **/
	function broke():Bool return game.purse < Craps.MIN_BET && !anyWagerOnTable();

	function menuItems():Array<String> {
		if (broke()) return ["Accept Pemberton's marker", "Leave table"];
		var items = [];
		if (game.point == null) items.push("Line bet");
		if (oddsSides().length > 0) items.push("Odds");
		if (game.point != null) items.push("Come / Don't Come");
		items.push("Field");
		items.push("Place a number");
		items.push("Hardway");
		items.push("Proposition");
		items.push("Roll the dice");
		items.push("Leave table");
		return items;
	}

	/** The bets that still have room for odds behind them. **/
	function oddsSides():Array<String> {
		var out = [];
		if (game.point != null) {
			if (game.passLine > 0 && game.passOdds < game.passLine * Craps.maxOddsMultiple(game.point)) out.push("Pass Line");
			if (game.dontPass > 0 && game.dontPassOdds < game.dontPass * Craps.MAX_LAY_MULTIPLE) out.push("Don't Pass");
		}
		for (side in ["Come", "Don't Come"]) if (oddsNumbers(side).length > 0) out.push(side);
		return out;
	}

	/** The numbers of the Come or Don't Come bets that still have room for odds. **/
	function oddsNumbers(side:String):Array<Int> {
		var numbers = side == "Come" ? [for (b in game.come) if (b.odds < b.amount * Craps.maxOddsMultiple(b.point)) b.point]
			: [for (b in game.dontCome) if (b.odds < b.amount * Craps.MAX_LAY_MULTIPLE) b.point];
		numbers.sort((a, b) -> a - b);
		return numbers;
	}

	function choose(i:Int):Void {
		if (mode != shownMode) return;
		switch mode {
			case Menu: chooseMenu(menuOptions[i]);
			case PickSide: chooseSide(sideOptions[i]);
			case PickNumber: chooseNumber(numberOptions[i]);
			case PickAmount:
		}
	}

	function chooseMenu(label:String):Void {
		// A second click in one frame can land on a line that's already gone.
		if (menuItems().indexOf(label) < 0) return;
		switch label {
			case "Accept Pemberton's marker":
				wallet.takeMarker();
				game.credit(core.Wallet.MARKER_ADVANCE);
				message = WELCOME;
			case "Line bet":
				category = "Line";
				sideOptions = ["Pass Line", "Don't Pass", "Cancel"];
				mode = PickSide;
			case "Odds":
				category = "Odds";
				sideOptions = oddsSides().concat(["Cancel"]);
				mode = PickSide;
			case "Come / Don't Come":
				category = "ComeType";
				sideOptions = ["Come", "Don't Come", "Cancel"];
				mode = PickSide;
			case "Field":
				category = "Field";
				mode = PickAmount;
			case "Place a number":
				category = "Place";
				numberOptions = ["4", "5", "6", "8", "9", "10", "Cancel"];
				mode = PickNumber;
			case "Hardway":
				category = "Hardway";
				numberOptions = ["4", "6", "8", "10", "Cancel"];
				mode = PickNumber;
			case "Proposition":
				category = "Prop";
				sideOptions = ["Any Seven", "Any Craps", "Yo", "Hi-Lo", "Cancel"];
				mode = PickSide;
			case "Roll the dice":
				doRoll();
			case "Leave table":
				askToLeave();
			default:
		}
	}

	function chooseSide(label:String):Void {
		if (label == "Cancel" || label == "Stay") {
			mode = Menu;
			return;
		}
		if (category == "Leave") {
			mode = Menu;
			leaveWithRefund();
			return;
		}
		pendingSide = label;
		if (category == "Odds" && (label == "Come" || label == "Don't Come")) {
			numberOptions = [for (n in oddsNumbers(label)) Std.string(n)].concat(["Cancel"]);
			mode = PickNumber;
			return;
		}
		mode = PickAmount;
	}

	function chooseNumber(label:String):Void {
		if (label == "Cancel") {
			mode = Menu;
			return;
		}
		pendingNumber = Std.parseInt(label);
		mode = PickAmount;
	}

	function placePendingBet(amount:Int):Void {
		try {
			switch category {
				case "Line":
					if (pendingSide == "Pass Line") game.betPassLine(amount) else game.betDontPass(amount);
				case "Odds":
					switch pendingSide {
						case "Pass Line": game.betPassOdds(amount);
						case "Don't Pass": game.betDontPassOdds(amount);
						case "Come": game.betComeOdds(pendingNumber, amount);
						case "Don't Come": game.betDontComeOdds(pendingNumber, amount);
						default:
					}
				case "ComeType":
					if (pendingSide == "Come") game.betCome(amount) else game.betDontCome(amount);
				case "Field":
					game.betField(amount);
				case "Place":
					game.betPlace(pendingNumber, amount);
				case "Hardway":
					game.betHardway(pendingNumber, amount);
				case "Prop":
					switch pendingSide {
						case "Any Seven": game.betAnySeven(amount);
						case "Any Craps": game.betAnyCraps(amount);
						case "Yo": game.betYo(amount);
						case "Hi-Lo": game.betHiLo(amount);
						default:
					}
				default:
			}
			message = "Bet placed.";
		} catch (e:Dynamic) {
			message = Std.string(e);
		}
		mode = Menu;
	}

	function amountLine():String {
		var context = switch category {
			case "Line": ' on $pendingSide';
			case "Odds": pendingSide == "Pass Line" ? " odds on the Pass line" : pendingSide == "Don't Pass" ? " odds on Don't Pass" : ' odds on $pendingSide $pendingNumber';
			case "ComeType": ' on $pendingSide';
			case "Field": " on the Field";
			case "Place": ' on Place $pendingNumber';
			case "Hardway": ' on Hard $pendingNumber';
			case "Prop": ' on $pendingSide';
			default: "";
		}
		return 'Bet  < ${BETS[betIndex]} >  Sovereigns$context';
	}

	function doRoll():Void {
		if (!anyWagerOnTable()) {
			message = "Place a bet before you roll.";
			return;
		}
		lastRoll = game.roll();
		rollsPlayed++;
		message = lastRoll.events.length > 0 ? lastRoll.events.join(" ") : "Nothing resolves on that roll.";
	}

	function anyWagerOnTable():Bool {
		if (game.passLine > 0 || game.dontPass > 0 || game.field > 0 || game.comePending > 0 || game.dontComePending > 0 || game.anySeven > 0
			|| game.anyCraps > 0 || game.yo > 0 || game.hiLo > 0 || game.come.length > 0 || game.dontCome.length > 0)
			return true;
		for (n in game.place.keys()) if (game.place.get(n) > 0) return true;
		for (n in game.hardway.keys()) if (game.hardway.get(n) > 0) return true;
		return false;
	}

	/** Bets that can't be taken back are lost by walking away, so that takes a second yes. **/
	function askToLeave():Void {
		if (game.contracts == 0) {
			leaveWithRefund();
			return;
		}
		category = "Leave";
		sideOptions = ["Stay", "Leave"];
		mode = PickSide;
	}

	function contractLine():String {
		var what = game.point == null || game.passLine == 0 ? "Come bets stay until they're settled." : game.come.length == 0
			? "the Pass line stays until it's settled." : "the Pass line and Come bets stay until they're settled.";
		return 'Leave and you give up ${game.contracts}: $what';
	}

	function leaveWithRefund():Void {
		game.leaveTable();
		wallet.sovereigns = game.purse;
		onLeave();
	}

	function betsSummary():String {
		var parts = [];
		if (game.passLine > 0) parts.push('Pass ${game.passLine}' + (game.passOdds > 0 ? '+${game.passOdds} odds' : ""));
		if (game.dontPass > 0) parts.push('Don\'t Pass ${game.dontPass}' + (game.dontPassOdds > 0 ? '+${game.dontPassOdds} odds' : ""));
		// Each family once with its numbers after it, or a full table of bets runs down over the menu.
		function family(name:String, bets:Array<String>) if (bets.length > 0) parts.push('$name ${bets.join(" ")}');
		// Before there's a point these sleep: neither won nor lost, so the list says it.
		var off = game.point == null ? " (off)" : "";
		if (game.comePending > 0) parts.push('Come ${game.comePending}');
		if (game.dontComePending > 0) parts.push('Don\'t Come ${game.dontComePending}');
		family("Come on", [for (b in game.come) '${b.point}:${b.amount}' + (b.odds > 0 ? '+${b.odds}$off' : "")]);
		family("Don't Come on", [for (b in game.dontCome) '${b.point}:${b.amount}' + (b.odds > 0 ? '+${b.odds}' : "")]);
		if (game.field > 0) parts.push('Field ${game.field}');
		family('Place$off', [for (n in [4, 5, 6, 8, 9, 10]) if (game.place.get(n) > 0) '$n:${game.place.get(n)}']);
		family('Hard$off', [for (n in [4, 6, 8, 10]) if (game.hardway.get(n) > 0) '$n:${game.hardway.get(n)}']);
		if (game.anySeven > 0) parts.push('Any 7:${game.anySeven}');
		if (game.anyCraps > 0) parts.push('Any Craps:${game.anyCraps}');
		if (game.yo > 0) parts.push('Yo:${game.yo}');
		if (game.hiLo > 0) parts.push('Hi-Lo:${game.hiLo}');
		return parts.length == 0 ? "No bets on the table." : parts.join("   ");
	}

	// --- Drawing -----------------------------------------------------------

	function drawFelt(w:Int):Void {
		tableArt.fit(w);
		boxes.clear();
		boxes.lineStyle(2, TableKit.BRASS, .6);
		// Just inside the gold border, which stretches with the table.
		var inset = Math.round(w * 26 / 640);
		boxes.drawRect(inset, 112, w - 2 * inset, 100);
		boxes.lineStyle();
	}

	function drawDice(cx:Float):Void {
		dice.clear();
		if (lastRoll == null) return;
		// Beside the menu (170 wide), which would cover them in the middle.
		var size = 28.0, gap = 10.0, right = cx - 85 - 28;
		Dice.draw(dice, right - 2 * size - gap, 148, size, lastRoll.die1);
		Dice.draw(dice, right - size, 148, size, lastRoll.die2);
	}

}
