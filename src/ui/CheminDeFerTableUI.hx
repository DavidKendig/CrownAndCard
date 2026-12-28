// SPDX-License-Identifier: AGPL-3.0-or-later
package ui;

import games.baccarat.CheminAi;
import games.baccarat.CheminDeFer;
import games.baccarat.DealingShoe;
import games.baccarat.Tableau;
import ui.ButtonGlyph;
import ui.TableKit;

/**
	Seated Chemin de Fer (§6.4) with the Colonel, the Baroness, Valentine Crake and Madame Zelenka. The bank goes
	round to the right: from the player at the bottom up the right side, and down the left. The bank's hand lies
	under BANQUE and the punters' under PONTE, face down until the end but for the player's own cards and a third
	one; the bar in the middle shows how much of the bank is covered, and by whom.
**/
class CheminDeFerTableUI extends WagerScreen {
	public static final NAMES = ["You", "Colonel Blythe", "Baroness Ilse", "Valentine Crake", "Madame Zelenka"];

	static final STYLES = [CheminAi.BOOK, CheminAi.COLONEL, CheminAi.ILSE, CheminAi.CRAKE, CheminAi.ZELENKA];
	static final PURSES = [0, 300, 600, 300, 200];

	/** Each seat's color on the covered bar. **/
	static final COLORS = [0xF4DBA5, 0xC0584C, 0x8C74C8, 0x5CA078, 0x5C94D0];

	/** The croupier stands at the top, so the first bank is Crake's, at his right. **/
	static inline var FIRST = 3;

	static inline var CARD_SECONDS = .3;

	/** A house player's word or card, the croupier's pauses, and how long a result stands. **/
	static inline var SAY_SECONDS = .8;

	static inline var PAUSE_SECONDS = 1.;
	static inline var RESULT_SECONDS = 3.;

	/** How long the player has to say what the rules make them say. **/
	static inline var FORCED_SECONDS = 4.;

	/** New buttons don't answer at once: the second half of a double click would land on them. **/
	static inline var GUARD_SECONDS = .25;

	/** Click areas: the cloth itself, to hurry the others along, and the two ends of the stepper. **/
	static inline var CLOTH = 1;

	static inline var LESS = 2;
	static inline var MORE = 3;

	final table:CheminDeFer;
	final aiRng:rng.IRng;
	var seated = false;
	var timer = 0.0;

	/** The player doesn't want to watch the others think: on until they're asked something. **/
	var hurried = false;

	/** Cards laid out so far, by `Side`, and whether they've all been turned up. **/
	final laid = [0, 0];

	var open = false;

	/** Whose hands lie on the table. The bank moves on before they're cleared away. **/
	var banker = -1;

	var punter = -1;

	/** The result is standing on the table. **/
	var over = false;

	var note = "";
	var line = "";
	var lineColor = TableKit.CREAM;

	/** The stake last chosen, and the bank. **/
	var stakeWanted = 5;

	var bankWanted = 10;

	/** What's being asked, so a new question starts on its first answer. **/
	var question = "";

	public function new(parent:h2d.Object, faces:CardFaces, wallet:core.Wallet, outcome:rng.IRng, aiRng:rng.IRng) {
		super(parent, faces, "chemin-de-fer", wallet);
		this.aiRng = aiRng;
		table = new CheminDeFer(new DealingShoe(CheminDeFer.DECKS, outcome), [for (i in 0...NAMES.length) new CheminSeat(NAMES[i], PURSES[i])], FIRST);
	}

	var me(get, never):CheminSeat;

	inline function get_me():CheminSeat return table.seats[0];

	override public function status():String
		return 'chemin-de-fer coup ${table.coup} ${table.phase} seat ${table.toAct} bank ${table.bank} purse ${me.purse} staked ${me.stake}';

	override public function sit():Void {
		confirmLeave = false;
		seated = true;
		hurried = false;
		timer = 0;
		question = "";
		table.seatPurse(0, wallet.sovereigns);
	}

	/** A coup with the player's chips on it is played out by the book; then the bank and every stake come home. **/
	override function leave():Void {
		while (table.dealt && table.atRisk(0) > 0) if (table.phase == Showdown) table.settle() else CheminAi.act(table, STYLES, aiRng);
		wallet.sovereigns = table.standUp(0);
		seated = false;
		if (!table.dealt) clearTable();
		super.leave();
	}

	function clearTable():Void {
		laid[0] = laid[1] = 0;
		open = over = false;
		banker = punter = -1;
		note = line = "";
	}

	override public function update(w:Int, dt:Float, input:MenuInput):Void {
		begin(w);
		header(w, "Six decks  ·  Banks of 5 to 50  ·  House keeps 5% of a bank's wins", "Banks of 5 to 50", true);
		if (!leaveCheck(input, table.atRisk(0) > 0, leaveWarning())) play(dt, input);
		if (!seated) return;
		drawHands(w);
		drawBank(w);
		drawSeats(w);
		wallet.sovereigns = me.purse;
		end(w / 2);
	}

	function leaveWarning():String
		return table.dealt ? "The hand is played out by the book, and your winnings\nor your bank come back to your purse." : "Your chips on the table come back to your purse.";

	// --- Play -----------------------------------------------------------------------

	function play(dt:Float, input:MenuInput):Void {
		timer += hurried ? dt * 6 : dt;
		if (over) {
			hurried = false;
			var p = answer(["Go on", "Leave table"], input);
			if (p == null && timer < RESULT_SECONDS) return;
			clearTable();
			timer = 0;
			if (p == "Leave table") {
				if (table.atRisk(0) > 0) confirmLeave = true else leave();
			}
			return;
		}
		wallet.sovereigns = me.purse;
		if (!table.dealt && table.atRisk(0) == 0 && broke(1, input)) {
			table.seatPurse(0, wallet.sovereigns);
			return;
		}
		if (laying()) return watch(input);
		switch table.phase {
			case Ready:
				if (timer >= PAUSE_SECONDS) deal();
				watch(input);
			case Showdown:
				if (!open && timer >= PAUSE_SECONDS) {
					open = true;
					timer = 0;
				} else if (open && timer >= PAUSE_SECONDS) settle();
				watch(input);
			case _ if (table.toAct == 0):
				hurried = false;
				ask(input);
			default:
				if (note == "") note = waiting();
				if (timer >= SAY_SECONDS) houseActs();
				watch(input);
		}
	}

	/** Lays the next card out, if one is still to come. **/
	function laying():Bool {
		for (side in [Player, Banker]) if (laid[side] < hand(side).length && !(side == Player && laid[Player] > laid[Banker])) {
			// The first cards go one to each side; a third one waits for its owner's word.
			if (timer >= CARD_SECONDS) {
				laid[side]++;
				timer = 0;
			}
			return true;
		}
		return false;
	}

	function hand(side:Side):Array<cards.Card> return punter < 0 ? [] : side == Player ? table.punterCards : table.bankerCards;

	/** The others are busy. Space, or a click on the cloth above the buttons' place, hurries them. **/
	function watch(input:MenuInput):Void {
		offer([], input);
		hit(CLOTH, 0, 16, screenW, 262);
		if (input.alt || takeClick() == CLOTH) hurried = true;
		hint(Alt, "Hurry");
	}

	function deal():Void {
		banker = table.banker;
		punter = table.punter;
		table.deal();
		note = '${NAMES[punter]} ${punter == 0 ? "play" : "plays"} for the punters.';
		if (table.burned != null) {
			line = 'A fresh shoe: ${CardGameScreen.cardName(table.burned)} is burned, and ${DealingShoe.burnCount(table.burned)} more.';
			lineColor = TableKit.CREAM;
		}
		timer = 0;
	}

	function waiting():String {
		var name = NAMES[table.toAct];
		return switch table.phase {
			case Offering: 'The bank is offered to $name' + (table.least > CheminDeFer.MIN_BANK ? ', for ${table.least} or more.' : ".");
			case Keeping: '$name may keep the bank or pass it.';
			case PunterTurn: '$name looks at the punters\' cards.';
			case BankerTurn: '$name plays for the bank.';
			default: table.suivi ? '$name may call banco again.' : '$name is asked.';
		}
	}

	/** A house player says their word, and the table repeats it. **/
	function houseActs():Void {
		var i = table.toAct, name = NAMES[i], phase = table.phase, before = table.punterCards.length + table.bankerCards.length;
		CheminAi.act(table, STYLES, aiRng);
		note = switch phase {
			case Offering: table.banker == i ? '$name takes the bank for ${table.bank}.' : '$name declines the bank.';
			case Keeping: table.banker == i ? '$name keeps the bank at ${table.bank}.' : '$name passes the bank.';
			case PunterTurn, BankerTurn: table.punterCards.length + table.bankerCards.length > before ? '$name draws a card.' : '$name stands.';
			default: "";
		}
		closing();
		timer = 0;
	}

	/** Once the last call is in, the croupier says what stands. **/
	function closing():Void {
		if (table.phase != Ready) return;
		var name = NAMES[table.punter];
		note = table.seats[table.punter].stake == table.bank ? '$name against ${table.banker == 0 ? "you" : NAMES[table.banker]}, for ${table.bank}.' : 'No more bets. ${table.bank} is covered.';
	}

	function settle():Void {
		var mine = me.stake, bank = table.bank;
		table.settle();
		var r = table.result, p = table.punterTotal, b = table.bankerTotal, most = Std.int(Math.max(p, b)), score = '$most to ${Std.int(Math.min(p, b))}';
		note = r.winner == Tie ? 'A tie at $p. The stakes go back.' : (r.winner == Banker ? "The bank wins" : "The punters win") + ', $score.';
		line = "";
		lineColor = TableKit.GOOD;
		if (r.winner == Banker) {
			if (banker == 0) line = 'You win ${r.won}' + (r.fee > 0 ? ', and the house keeps ${r.fee}.' : ".");
			else if (mine > 0) {
				line = 'You lose $mine.';
				lineColor = TableKit.BAD;
			}
		} else if (r.winner == Player) {
			if (banker == 0) {
				line = 'Your bank pays $bank.';
				lineColor = TableKit.BAD;
			} else if (mine > 0) line = 'You win $mine.';
		}
		over = true;
		timer = 0;
	}

	// --- The player's turn ----------------------------------------------------------

	/** `offer`, for buttons that came up when `timer` was last zero. **/
	function answer(opts:Array<String>, input:MenuInput):Null<String> {
		var p = offer(opts, input);
		return timer < GUARD_SECONDS ? null : p;
	}

	function ask(input:MenuInput):Void {
		var key = '${table.coup}/${table.phase}/${table.suivi}/${table.bank}/${table.offeredTwice}/${table.least}';
		var asked = key != question;
		if (asked) {
			question = key;
			timer = 0;
			choices.set([]);
		}
		line = "";
		switch table.phase {
			case Offering: askBank(input);
			case Keeping: askKeep(input);
			case Calling: askCall(input, asked);
			default: askCard(input, asked);
		}
	}

	/** The player stepped the amount this frame, so it's the one they want next time too. **/
	var stepped = false;

	/** Steps `from` through `amounts` with up and down, or clicks on the stepper. **/
	function choose(amounts:Array<Int>, from:Int, input:MenuInput):Int {
		var i = 0, click = takeClick(), more = input.up || click == MORE, less = input.down || click == LESS;
		while (i + 1 < amounts.length && amounts[i + 1] <= from) i++;
		if (more && i + 1 < amounts.length) i++;
		if (less && i > 0) i--;
		stepped = more || less;
		return amounts[i];
	}

	/** Banks from `least` up that `chips` can pay for. **/
	static function banks(least:Int, chips:Int):Array<Int>
		return [least].concat([for (s in WagerScreen.STAKES) if (s > least && s <= chips) s]);

	function askBank(input:MenuInput):Void {
		note = table.least > CheminDeFer.MIN_BANK ? 'The bank is yours if you match its ${table.least}.' : "The bank is offered to you.";
		var stake = choose(banks(table.least, me.purse), bankWanted, input), p = answer(['Take the bank for $stake', "No, thank you"], input);
		stepper("bank", stake);
		if (stepped) bankWanted = stake;
		if (p == null) return;
		if (p == "No, thank you") {
			table.declineBank();
			note = "You decline the bank.";
		} else {
			table.takeBank(stake);
			note = 'You take the bank for $stake.';
		}
		answered();
	}

	function askKeep(input:MenuInput):Void {
		note = table.canKeep ? "Your bank stands. Play it again, or pass it on?" : 'There is too little left for a bank of ${table.least}.';
		var stake = table.canKeep ? choose(banks(table.least, table.bank + me.purse), keepWanted, input) : 0;
		var pass = 'Pass it and take ${table.bank}', p = answer(table.canKeep ? ['Keep the bank at $stake', pass] : [pass], input);
		if (table.canKeep) stepper("bank", stake);
		keepWanted = stake;
		if (p == null) return;
		if (p == pass) {
			note = 'You pass the bank and take ${table.bank}.';
			table.passBank();
		} else {
			table.keepBank(stake);
			note = 'You keep the bank at $stake.';
		}
		keepWanted = 0;
		answered();
	}

	var keepWanted = 0;

	function askCall(input:MenuInput, asked:Bool):Void {
		var bank = table.bank, name = NAMES[table.banker];
		note = table.suivi ? '$name\'s bank beat you. Banco again?' : '$name\'s bank is $bank' + (table.open < bank ? ", and " + (table.open > 0 ? '${table.open} is open.' : "it is covered.") : ".");
		var amounts = table.stakes(WagerScreen.STAKES), opts = [], banco = (table.suivi ? "Banco suivi " : "Banco ") + bank, stake = 0, pass = table.suivi && amounts.length == 0 ? "Let it go" : "Pass";
		if (amounts.length > 0) {
			stake = choose(amounts, stakeWanted, input);
			if (stepped) stakeWanted = stake;
			opts.push('Stake $stake');
		}
		if (table.canCall(Banco)) opts.push(banco);
		opts.push(pass);
		// A new question starts on the small stake, or on passing: never on a banco.
		if (asked) {
			choices.set(opts);
			choices.selected = amounts.length > 0 ? 0 : opts.length - 1;
		}
		var p = answer(opts, input);
		if (amounts.length > 1) stepper("stake", stake) else hint(Confirm, "Choose");
		if (p == null) return;
		table.call(p == pass ? Pass : p == banco ? Banco : Stake(stake));
		note = "";
		closing();
		answered();
	}

	/** The hand is the player's. Where the rules leave no choice there's one button, and it presses itself after a while. **/
	function askCard(input:MenuInput, asked:Bool):Void {
		var bank = table.phase == BankerTurn, total = bank ? table.bankerTotal : table.punterTotal;
		var third = table.punterCards.length > 2 ? 'They drew ${CardGameScreen.cardName(table.punterCards[2])}. ' : bank ? "They stand. " : "";
		note = '${third}You have $total' + (!table.free ? table.mustDraw ? ": the rules say draw." : ": the rules say stand." : bank || total == 5 ? ": draw or stand, as you like." : ", and nobody else has bet: draw or stand, as you like.");
		var opts = table.free ? ["Draw a card", "Stand"] : [table.mustDraw ? "Draw a card" : "Stand"];
		// Someone playing alone may draw on 6 or 7 too, but starts on what the table says.
		if (asked) {
			choices.set(opts);
			choices.selected = table.free && !table.mustDraw ? 1 : 0;
		}
		var p = answer(opts, input);
		if (p == null && !table.free && timer >= FORCED_SECONDS) p = table.mustDraw ? "Draw a card" : "Stand";
		if (p == null) return;
		table.draw(p == "Draw a card");
		note = p == "Stand" ? "You stand." : "You draw a card.";
		answered();
	}

	function stepper(what:String, amount:Int):Void {
		hint(Confirm, "Choose");
		stakeHint(what);
		var t = label('<  $what $amount  >', screenW / 2, 284, TableKit.GOLD, 1), half = t.textWidth / 2;
		hit(LESS, t.x - 8, 282, half + 8, 17);
		hit(MORE, t.x + half, 282, half + 8, 17);
	}

	function answered():Void timer = 0;

	// --- Drawing --------------------------------------------------------------------

	static inline var HAND_TOP = 66;

	/** Half the width of a hand's two cards. **/
	static inline var HALF = 35;

	/** Where the printed places lie: the felt stretches with the screen. **/
	inline function across(x:Float):Float return x * screenW / 640;

	function drawHands(w:Int):Void {
		if (punter < 0) return;
		for (side in [Player, Banker]) {
			var cards = hand(side), owner = side == Player ? punter : banker, x = across(side == Player ? 410 : 230), out = side == Player ? 1 : -1;
			for (i in 0...laid[side]) {
				var t = open || owner == 0 || i == 2 ? faces.face(cards[i]) : faces.back();
				if (i < 2) card(t, x - HALF + i * 30, HAND_TOP);
				// The third card lies across, on the outside.
				else card(t, x + out * (HALF + 4 + CardFaces.H / 2) + CardFaces.H / 2, HAND_TOP + 8).rotation = Math.PI / 2;
			}
			// Clear of the seats at the sides of a narrow screen.
			var name = label(NAMES[owner], x, HAND_TOP + CardFaces.H + 1, TableKit.CREAM, 1), edge = SEAT_W + 18;
			name.x = Math.round(Math.max(edge, Math.min(w - edge - name.textWidth, name.x)));
			if (laid[side] < 2 || !open && owner != 0) continue;
			var px = x - out * (HALF + 14), won = over && table.result != null && table.result.winner == side;
			TableKit.panel(bg, px - 10, HAND_TOP + 18, 20, 19, .9);
			label('${Tableau.total(cards.slice(0, laid[side]))}', px + .5, HAND_TOP + 21, won ? TableKit.GOOD : TableKit.CREAM, 1);
		}
	}

	function drawBank(w:Int):Void {
		var cx = w / 2, y = 141;
		if (table.banker >= 0 && table.bank > 0 && !over) {
			var bank = table.bank, wide = 180;
			label('${table.banker == 0 ? "Your bank" : 'The bank'}: $bank', cx, y, TableKit.GOLD, 1);
			TableKit.panel(bg, cx - wide / 2 - 1, y + 15, wide + 2, 9);
			var x = cx - wide / 2;
			for (i => s in table.seats) if (s.stake > 0) {
				var part = wide * s.stake / bank;
				bg.beginFill(COLORS[i]);
				bg.drawRect(x + .5, y + 16.5, part - 1, 7);
				bg.endFill();
				x += part;
			}
			var covered = table.covered;
			label(covered == 0 ? "nothing covered yet" : covered == bank ? "all covered" : '$covered covered, ${table.open} open', cx, y + 27, TableKit.DIM, 1);
		}
		if (title != "") return;
		label(note, cx, 185, TableKit.GOLD, 1);
		if (line != "") label(line, cx, 201, lineColor, 1);
	}

	static inline var SEAT_W = 120;
	static inline var SEAT_H = 52;

	/** The seats run counterclockwise, as the bank does: the player at the bottom, two up the right side, two down the left. **/
	function drawSeats(w:Int):Void {
		for (i in 0...NAMES.length) {
			var x = i == 0 ? w / 2 - SEAT_W / 2 : i < 3 ? w - 14 - SEAT_W : 14., y = i == 0 ? 222 : i == 1 || i == 4 ? 118 : 21;
			if (i == 0 && title != "") continue;
			var s = table.seats[i], turn = !over && table.toAct == i && !laying(), bank = (over ? banker : table.banker) == i, plays = (over ? punter : table.punter) == i;
			TableKit.panel(bg, x, y, SEAT_W, SEAT_H, bank ? .95 : .7);
			if (turn || bank) {
				bg.lineStyle(1, turn ? TableKit.GOLD : TableKit.BRASS);
				bg.drawRect(x + 2.5, y + 2.5, SEAT_W - 4, SEAT_H - 4);
				bg.lineStyle();
			}
			label(NAMES[i], x + 6, y + 3, turn ? TableKit.GOLD : TableKit.CREAM);
			label('${s.purse}', x + 6, y + 20, TableKit.DIM);
			chips(s.stake > 0 ? s.stake : table.banker == i ? table.bank : 0, x + SEAT_W - 38, y + 28);
			label(s.said, x + 6, y + 36, TableKit.CREAM);
			if (!bank && !plays) continue;
			// A tab on the panel says who holds the bank and who plays against it, on the side away from the cards.
			var wide = bank ? 38 : 45, tx = i == 0 ? x + SEAT_W : i < 3 ? x + SEAT_W - wide - 6 : x + 6, ty = i == 0 ? y + 5 : y + SEAT_H;
			bg.beginFill(bank ? 0x7A2026 : 0x2A4A8C);
			bg.lineStyle(1, TableKit.BRASS);
			bg.drawRect(tx + .5, ty + .5, wide, 14);
			bg.endFill();
			bg.lineStyle();
			label(bank ? "BANK" : "PLAYS", tx + wide / 2 + 1, ty, TableKit.CREAM, 1);
		}
	}
}
