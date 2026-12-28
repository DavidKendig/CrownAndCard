// SPDX-License-Identifier: AGPL-3.0-or-later
package ui;

import games.videopoker.HoldAdvice;
import games.videopoker.VideoPoker;
import render.Resolution;
import ui.ButtonGlyph;
import ui.TableKit;

/**
	The Jacks or Better machine (§6.4), the manor's painted one brought up
	close (slots/poker-cabinet.png). One hand is two presses, Deal and Draw,
	with the cards to hold picked in between. The pay table is in Sovereigns
	for the coins chosen, so a lit line reads as what the hand pays.
**/
class VideoPokerUI extends WagerScreen {
	public static final NAMES = ["You"];

	static inline var DEAL_SECONDS = 0.15;
	static inline var DRAW_SECONDS = 0.25;

	/** How long a win takes to count up on its meter, at most. **/
	static inline var COUNT_SECONDS = 1.5;

	// The machine's front, in grid units from its top left corner, as tools/manor/compose_seated.py paints it.
	static inline var CABINET_W = 424;
	static inline var CABINET_H = 273;
	static inline var TOP = 17;
	static inline var CARD_STEP = 68;
	static inline var CARDS_X = 48;
	static inline var CARDS_Y = 155;
	static inline var LAMP_Y = 247;
	static inline var LAMP = 24;
	static inline var METER_X = 30;
	static inline var METER_Y = 256;
	static inline var METER_W = 88;
	static inline var METER_STEP = 92;
	static inline var ROWS_Y = 32;
	static inline var ROW = 11;
	static inline var COLUMNS_X = 147;
	static inline var COLUMN = 47;

	// Click areas: 0 to 4 are the cards, then the pay table's columns, the coin meter and the hint button.
	static inline var COLUMNS = 10;
	static inline var COIN = 20;
	static inline var HINT = 21;

	final game:VideoPoker;
	final cards:MachineCards;
	final cabinet:h2d.Bitmap;
	final lamp:h2d.Tile;

	/** The coins and the place of their value in `VideoPoker.COIN_VALUES`, for the next hand. **/
	var coins = VideoPoker.MAX_COINS;

	var value = 0;

	/** The card that left and right move between. **/
	var cursor = 0;

	/** Seconds since the deal, or since the draw. **/
	var clock = 0.0;

	/** What the hand was worth before the draw. **/
	var dealtPay:Pay = Nothing;

	/** The last hand has been cleared away: the cards lie face down. **/
	var cleared = true;

	var hinting = false;
	var advice:Null<{hold:Int, value:Float}> = null;

	public function new(parent:h2d.Object, faces:CardFaces, wallet:core.Wallet, outcome:rng.IRng) {
		super(parent, faces, "video-poker", wallet);
		game = new VideoPoker(wallet, outcome);
		var palette = render.Palette.standard();
		cards = new MachineCards(palette);
		function picture(name:String, w:Int, h:Int)
			return Resolution.tile(w, h, (pw, ph) -> art.FoyerArt.resized(hxd.Res.load('slots/$name.png').toImage().getPixels(), palette, pw, ph));
		cabinet = new h2d.Bitmap(picture("poker-cabinet", CABINET_W, CABINET_H));
		// Between the wall and what's drawn on the machine.
		addChildAt(cabinet, getChildIndex(bg));
		lamp = picture("hold-lamp", LAMP, LAMP);
	}

	override public function status():String return 'video-poker ${game.phase} purse ${wallet.sovereigns} hands ${game.handsPlayed}';

	override public function sit():Void {
		cleared = true;
		confirmLeave = false;
		choices.selected = 0;
	}

	override function leave():Void {
		game.leave();
		super.leave();
	}

	var coinValue(get, never):Int;

	inline function get_coinValue():Int return VideoPoker.COIN_VALUES[value];

	/** Every card of the hand is up. **/
	function allUp():Bool return clock >= (game.phase == Over ? drawEnd() : DEAL_SECONDS * 5);

	/** When the last drawn card is up, on the draw's clock. **/
	function drawEnd():Float return DRAW_SECONDS * (1 + drawn(5));

	/** How many cards were drawn to the places before `i`. **/
	function drawn(i:Int):Int {
		var n = 0;
		for (k in 0...i) if (!game.held[k]) n++;
		return n;
	}

	/** Fewer coins, then smaller ones, until the purse can cover them. **/
	function clampBet():Void
		while (coins * coinValue > wallet.sovereigns + game.owed && coins + value > 1) if (coins > 1) coins-- else value--;

	/** Sets the bet for the next hand and clears the last one away. **/
	function change(newCoins:Int, newValue:Int):Void {
		coins = Std.int(Math.max(1, Math.min(VideoPoker.MAX_COINS, newCoins)));
		value = newValue;
		game.collect();
		cleared = true;
		clampBet();
	}

	override public function update(w:Int, dt:Float, input:MenuInput):Void {
		var cx = w / 2, left = Math.round(cx - CABINET_W / 2);
		begin(w);
		cabinet.setPosition(left, TOP);
		header(w, 'Best play returns ${coins == VideoPoker.MAX_COINS ? percent(VideoPoker.RETURN_AT_FIVE) : percent(VideoPoker.RETURN_BELOW_FIVE)}%');
		clock += dt;
		var between = game.phase == Idle || (game.phase == Over && allUp());
		if (between && counted() == game.win) game.collect();
		if (between && wallet.sovereigns + game.owed > 0) clampBet();
		drawMachine(left);
		if (!leaveCheck(input, game.phase == Holding, "The machine settles on the five cards it shows.")) {
			if (between) {
				// Losing the last coin leaves a moment to see the hand that did it.
				if (wallet.sovereigns + game.owed > 0) betting(cx, left, input);
				else if (cleared || clock > drawEnd() + 1.5) broke(1, input);
				else label("No win this time.", cx, 291, TableKit.GOLD, 1);
			} else if (game.phase == Holding && allUp()) holding(cx, left, input);
			else takeClick();
		}
		end(cx, 307);
	}

	static function percent(v:Float):Float return Math.round(v * 10000) / 100;

	/** What the win meter shows: it counts up once the last card is over. **/
	function counted():Int {
		if (cleared || game.phase != Over) return 0;
		var since = clock - drawEnd();
		if (since <= 0) return 0;
		return Std.int(Math.min(game.win, Math.ceil(since * Math.max(20, game.win / COUNT_SECONDS))));
	}

	function betting(cx:Float, left:Float, input:MenuInput):Void {
		if (input.up) change(coins + 1, value);
		if (input.down) change(coins - 1, value);
		for (i in 0...5) {
			if (digit(i)) change(i + 1, value);
			hit(COLUMNS + i, left + COLUMNS_X + i * COLUMN, TOP + ROWS_Y, COLUMN, ROW * 10);
		}
		hit(COIN, left + METER_X, TOP + METER_Y, METER_W, 13);
		var c = takeClick();
		if (c >= COLUMNS && c < COLUMNS + 5) change(c - COLUMNS + 1, value);
		if (c == COIN || input.alt) change(coins, (value + 1) % VideoPoker.COIN_VALUES.length);
		label(cleared ? (coins < VideoPoker.MAX_COINS ? 'All five coins raise the royal flush to ${Pay.RoyalFlush.coins(VideoPoker.MAX_COINS) * coinValue}.' : "Set the coins on the pay table, their worth on the Coin meter.")
			: game.win > 0 ? '${game.result.name} pays ${game.win}.' : "No win this time.", cx, 291, TableKit.GOLD, 1);
		switch offer(["Deal", "Leave table"], input) {
			case "Deal":
				if (game.canDeal(coins, coinValue)) {
					game.deal(coins, coinValue);
					dealtPay = Pay.of(game.hand);
					advice = null;
					cleared = false;
					clock = 0;
					cursor = 0;
				}
			case "Leave table": leave();
			default:
		}
		hint(Confirm, "Choose");
		stakeHint("coins");
		hint(Alt, "Coin value");
	}

	function holding(cx:Float, left:Float, input:MenuInput):Void {
		if (input.left) cursor = (cursor + 4) % 5;
		if (input.right) cursor = (cursor + 1) % 5;
		if (input.up || input.alt) game.toggle(cursor);
		for (i in 0...5) {
			if (digit(i)) toggle(i);
			hit(i, cardX(left, i) - 4, TOP + CARDS_Y, MachineCards.W + 8, LAMP_Y - CARDS_Y + 8);
		}
		var bx = cx + 74;
		button(HINT, hinting ? "Hint: on" : "Hint: off", bx, 307, 68);
		var c = takeClick();
		if (c >= 0 && c < 5) toggle(c);
		if (c == HINT || input.down) hinting = !hinting;
		label(hinting ? adviceText() : dealtPay != Nothing ? '${dealtPay.name} already. Hold what you like, then draw.' : "Hold what you like, then draw.", cx, 291, TableKit.GOLD, 1);
		if (offer(["Draw"], input) != null) {
			game.draw();
			clock = 0;
		}
		hint(Confirm, "Draw");
		hint(Alt, "Hold");
		if (!InputMode.usingPad) hint(null, "1-5: hold");
		hint(null, InputMode.usingPad ? "D-pad down: hint" : "Down: hint");
	}

	function toggle(i:Int):Void {
		cursor = i;
		game.toggle(i);
	}

	function adviceText():String {
		if (advice == null) advice = HoldAdvice.best(game.hand, game.coins);
		var worth = 'worth ${Math.round(advice.value * game.coinValue * 10) / 10} on average.';
		return advice.hold == 0 ? 'Best: draw five new cards, $worth' : advice.hold == 31 ? 'Best: hold all five, $worth' : 'Best: hold the green ones, $worth';
	}

	static function digit(i:Int):Bool return hxd.Key.isPressed(hxd.Key.NUMBER_1 + i) || hxd.Key.isPressed(hxd.Key.NUMPAD_1 + i);

	/** A small button that isn't one of the row's choices. **/
	function button(id:Int, text:String, x:Float, y:Float, w:Float):Void {
		var over = hovered == id;
		bg.lineStyle(1, over ? TableKit.GOLD : 0x6E5A34);
		bg.beginFill(over ? 0x3A2A10 : 0x0C1020, .9);
		bg.drawRect(Math.round(x) + .5, y + .5, w, 17);
		bg.endFill();
		bg.lineStyle();
		label(text, x + w / 2, y + 1, over ? TableKit.GOLD : TableKit.CREAM, 1);
		hit(id, x, y, w, 17);
	}

	static inline function cardX(left:Float, i:Int):Float return left + CARDS_X + i * CARD_STEP;

	function drawMachine(left:Float):Void {
		var over = game.phase == Over && !cleared, up = !cleared && allUp(), holds = game.phase == Holding;
		payTable(left, !up ? Nothing : over ? game.result : dealtPay);
		for (i in 0...5) {
			var x = cardX(left, i), y = TOP + CARDS_Y;
			var shows = !cleared && (over ? game.held[i] || clock >= DRAW_SECONDS * (1 + drawn(i + 1)) : clock >= DEAL_SECONDS * (i + 1));
			if (holds && up && i == cursor) {
				bg.lineStyle(1, TableKit.GOLD);
				bg.drawRect(Math.round(x) - 1.5, y - 1.5, MachineCards.W + 3, MachineCards.H + 3);
				bg.lineStyle();
			}
			card(shows ? cards.face(game.hand[i]) : cards.back(), x, y);
			var held = !cleared && game.held[i], best = holds && up && hinting && advice != null && advice.hold & 1 << i != 0;
			if (held) card(lamp, x + 13 - LAMP / 2, TOP + LAMP_Y - LAMP / 2);
			label(held ? "HELD" : "HOLD", x + 27, TOP + LAMP_Y - 6, best ? TableKit.GOOD : held ? TableKit.GOLD : TableKit.DIM);
		}
		meter(left, 0, "Coin", coinValue, hovered == COIN);
		meter(left, 1, "Bet", coins * coinValue, false);
		meter(left, 2, "Win", counted(), counted() > 0);
		meter(left, 3, "Credit", wallet.sovereigns, false);
	}

	function meter(left:Float, i:Int, name:String, amount:Int, lit:Bool):Void {
		var x = left + METER_X + i * METER_STEP, y = TOP + METER_Y;
		label(name, x + 5, y, lit ? TableKit.GOLD : TableKit.DIM);
		label('$amount', x + METER_W - 5, y, lit ? TableKit.GOLD : TableKit.CREAM, 2);
	}

	/** Every hand and what it pays for one to five coins; the column played is lit, and the line of the hand that's up. **/
	function payTable(left:Float, hand:Pay):Void {
		var y = TOP + ROWS_Y;
		bg.beginFill(0x5A1420, .85);
		bg.drawRect(left + COLUMNS_X + (coins - 1) * COLUMN, y + 4, COLUMN, ROW * 10 - 2);
		bg.endFill();
		label("Bet", left + 40, y, TableKit.DIM);
		for (i in 1...6) label('${i * coinValue}', left + COLUMNS_X + i * COLUMN - 8, y, i == coins ? TableKit.GOLD : TableKit.DIM, 2);
		for (row in 1...10) {
			var pay:Pay = cast 10 - row, lit = pay == hand, ry = y + row * ROW;
			if (lit) {
				bg.beginFill(0xB07A28, .8);
				bg.drawRect(left + 36, ry + 2, COLUMNS_X + 5 * COLUMN - 36, ROW);
				bg.endFill();
			}
			label(pay.name, left + 40, ry, lit ? TableKit.CREAM : TableKit.GOLD);
			for (i in 1...6) label('${pay.coins(i) * coinValue}', left + COLUMNS_X + i * COLUMN - 8, ry, i == coins || lit ? TableKit.CREAM : TableKit.DIM, 2);
		}
	}
}
