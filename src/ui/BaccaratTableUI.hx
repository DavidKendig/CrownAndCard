// SPDX-License-Identifier: AGPL-3.0-or-later
package ui;

import games.baccarat.BaccaratRegular;
import games.baccarat.DealingShoe;
import games.baccarat.PuntoBanco;
import games.baccarat.Scoreboard;
import games.baccarat.Tableau;
import ui.ButtonGlyph;
import ui.TableKit;

/** One thing the croupier does with a dealt coup. **/
private enum Step {
	/** Lays a card face down. **/
	Lay(side:Side);

	/** Turns up the next card of a hand, or leaves it to the player to squeeze. **/
	Turn(side:Side);

	Wait(seconds:Float);
}

/**
	Seated Baccarat (§6.4): punto banco beside the Baroness and Sir Reggie. The player steps through the three bets
	the way the table prints them, and the cards come out in the order they're dealt. With 25 or more on a hand they
	turn that hand's cards themselves, bending each one up a corner at a time (`SqueezeCard`).

	The coup is settled by the time its first card lies on the table (§7.7); this screen only plays it out.
**/
class BaccaratTableUI extends WagerScreen {
	public static final NAMES = ["You", "Baroness Ilse", "Sir Reggie"];

	/** The bet that earns the squeeze. **/
	static inline var SQUEEZE = 25;

	static inline var CARD_SECONDS = .3;

	/** How long a result stands before the next bets go down. **/
	static inline var RESULT_SECONDS = 1.4;

	/** How far one bend takes the fold, and how far it goes before the card is turned over. **/
	static inline var BEND = 16;

	static inline var BENDS = 6;

	/** Seconds until a card nobody bends goes on by itself, and between the bends then. **/
	static inline var IDLE = 6.;

	static inline var IDLE_STEP = 1.5;

	/** The lanes from the top down, as printed. **/
	static final LANES:Array<Side> = [Tie, Banker, Player];

	static inline var LANE_TOP = 184;
	static inline var LANE = 26;

	/** The focus, below the lanes: the row of buttons. **/
	static inline var BUTTONS = 3;

	static inline var CELL = 9;

	static final AMOUNTS = [0].concat(WagerScreen.STAKES);
	static final BLUE = 0x5C94E8;
	static final RED = 0xE0503C;
	static final GREEN = 0x5CB860;

	final game:PuntoBanco;
	final squeeze:SqueezeCard;
	final squeezeShade:h2d.Graphics;
	final squeezeTitle:h2d.Text;
	final squeezeNote:h2d.Text;
	final beads:Array<h2d.Tile>;
	final rings:Array<h2d.Tile>;
	final slash:h2d.Tile;

	/** Keys the buttons don't get while a lane has the focus. **/
	final noInput = new MenuInput();

	/** Index into AMOUNTS for each bet, by `Side`. **/
	final chosen = [0, 0, 0];

	var focus = 1;

	/** What's left to do with the coup on the table. **/
	var steps:Array<Step> = [];

	var timer = 0.0;

	/** Cards lying on the table and turned up, by `Side`. **/
	final laid = [0, 0];

	final turned = [0, 0];

	/** The squeeze: bends made, how far the corner has come, and seconds since the player touched the card. **/
	var bends = 0;

	var bend = 0.0;
	var idle = 0.0;

	/** The card is over and shows its face. **/
	var opened = false;

	/** The coup on the table has been paid, and its result can stand there. **/
	var settled = false;

	var result = "";
	var resultColor = TableKit.CREAM;
	var notice = "";

	public function new(parent:h2d.Object, faces:CardFaces, wallet:core.Wallet, outcome:rng.IRng, aiRng:rng.IRng) {
		super(parent, faces, "baccarat", wallet);
		game = new PuntoBanco(new DealingShoe(PuntoBanco.DECKS, outcome), wallet.sovereigns, [new Ilse(aiRng), new Reggie(aiRng)]);
		beads = [bead(BLUE, "P"), bead(RED, "B"), bead(GREEN, "T")];
		rings = [ring(BLUE), ring(RED)];
		slash = mark((x, y) -> Math.abs(x + y) < 1.3 && Math.abs(x - y) < 7 ? GREEN : -1);
		// Under the panel and the buttons, over everything on the table.
		squeezeShade = new h2d.Graphics();
		addChildAt(squeezeShade, getChildIndex(panel));
		squeeze = new SqueezeCard(squeezeShade);
		squeezeTitle = TableKit.text(squeezeShade, TableKit.GOLD);
		squeezeNote = TableKit.text(squeezeShade);
	}

	override public function status():String
		return 'baccarat ${game.phase} coup ${game.coup} purse ${game.purse} owing ${PuntoBanco.sovereigns(game.owed)}';

	override public function sit():Void {
		confirmLeave = false;
		notice = "";
		focus = 1;
		choices.selected = 0;
		game.seatPurse(wallet.sovereigns);
	}

	/** Bets on cards that are out are played to the end, and the commission is paid. **/
	override function leave():Void {
		steps = [];
		if (game.phase == Dealt) reveal();
		game.standUp();
		wallet.sovereigns = game.purse;
		super.leave();
	}

	override public function update(w:Int, dt:Float, input:MenuInput):Void {
		var cx = w / 2;
		begin(w);
		header(w, "Eight decks  ·  Bets 1 to 50  ·  Banker pays the house 5%", "Banker pays the house 5%", true);
		var turning = null;
		if (!leaveCheck(input, playing() || game.owed > 0, leaveWarning())) switch game.phase {
			case Waiting:
				timer += dt;
				if (!settled || timer >= RESULT_SECONDS * (game.shoeOver ? 2 : 1)) nextCoup();
				else hint(null, game.shoeOver ? "The shoe is done" : "The croupier pays");
			case Betting: betting(input);
			case Dealt: turning = dealing(dt, input);
		}
		if (visible) {
			drawHands(w);
			drawBoards(w);
			drawLanes(w);
			drawLines(w);
		}
		drawSqueeze(w, turning);
		wallet.sovereigns = game.purse;
		end(cx);
	}

	/** The player's bets are on a coup that's been dealt. **/
	inline function playing():Bool return game.phase == Dealt && game.wager() > 0;

	function leaveWarning():String {
		if (playing()) return "The cards are out, so your bets play to the end without you."
			+ (game.owed > 0 ? "\nYour commission is settled then." : "");
		return 'You owe ${PuntoBanco.sovereigns(game.owed)} in commission. It is settled for ${game.reserved} when you get up.';
	}

	// --- Betting --------------------------------------------------------------------

	function nextCoup():Void {
		game.next();
		if (game.burned == null) return;
		settled = false;
		var n = DealingShoe.burnCount(game.burned);
		notice = 'A fresh shoe. ${capital(CardGameScreen.cardName(game.burned))} comes up, so $n more ${n == 1 ? "is" : "are"} burned.';
	}

	function stakes():Array<Int> return [for (c in chosen) AMOUNTS[c]];

	function betting(input:MenuInput):Void {
		if (game.spendable < PuntoBanco.MIN_BET && game.owed > 0) game.collect();
		wallet.sovereigns = game.purse;
		if (broke(PuntoBanco.MIN_BET, input)) {
			game.seatPurse(wallet.sovereigns);
			return;
		}
		// A lighter purse takes the bets down, the long shot first.
		for (lane in LANES) while (chosen[lane] > 0 && !game.canBet(stakes())) chosen[lane]--;

		// The mouse moves the focus too.
		if (hovered >= 0 && hovered < 9 && pointed != hovered) focus = Std.int(hovered / 3);
		pointed = hovered;
		if (focus < BUTTONS && choices.selected > 0) focus = BUTTONS;
		if (input.up || input.down) {
			focus = (focus + (input.up ? BUTTONS : 1)) % (BUTTONS + 1);
			choices.selected = 0;
		}
		var click = takeClick();
		if (click >= 0 && click < 9) {
			focus = Std.int(click / 3);
			step(LANES[focus], click % 3 == 1 ? -1 : 1);
		}
		var wager = game.canBet(stakes()) ? Lambda.fold(stakes(), (a, b) -> a + b, 0) : 0;
		var deal = wager > 0 ? "Deal" : "Watch a hand", p = offer([deal, "Clear bets", "Leave table"], focus == BUTTONS ? input : noInput);
		if (focus < BUTTONS) {
			if (input.left) step(LANES[focus], -1);
			if (input.right) step(LANES[focus], 1);
			if (input.confirm) p = deal;
		}
		hint(Confirm, focus < BUTTONS || choices.selected == 0 ? deal : "Choose");
		var pad = InputMode.usingPad;
		hint(null, pad ? "D-pad up/down: which bet" : "Up/Down: which bet");
		if (focus < BUTTONS) hint(null, pad ? "Left/right: stake" : "Left/Right: stake");
		if (p == null) return;
		// The stakes may have changed since the button was drawn.
		if (p == "Clear bets") for (i in 0...3) chosen[i] = 0;
		else if (p == "Leave table") {
			if (game.owed > 0) confirmLeave = true else leave();
		} else if (game.canBet(stakes())) start();
	}

	var pointed = -1;

	/** One stake up or down, as far as the purse goes. **/
	function step(side:Side, by:Int):Void {
		var to = chosen[side] + by;
		if (to < 0 || to >= AMOUNTS.length) return;
		var was = chosen[side];
		chosen[side] = to;
		if (!game.canBet(stakes())) chosen[side] = was;
	}

	// --- The coup -------------------------------------------------------------------

	/** Deals the coup and writes down what the croupier does with it. **/
	function start():Void {
		game.deal(stakes());
		notice = "";
		settled = false;
		timer = 0;
		laid[0] = laid[1] = turned[0] = turned[1] = 0;
		steps = [Lay(Player), Lay(Banker), Lay(Player), Lay(Banker), Wait(.4)];
		// The croupier turns the other hand first when the player has one of them to squeeze.
		var first:Side = squeezes(Player) && !squeezes(Banker) ? Banker : Player;
		for (side in [first, first.other]) {
			steps.push(Turn(side));
			steps.push(Turn(side));
			steps.push(Wait(.3));
		}
		if (game.player.length > 2) steps = steps.concat([Lay(Player), Turn(Player), Wait(.4)]);
		if (game.banker.length > 2) steps = steps.concat([Lay(Banker), Turn(Banker), Wait(.4)]);
		newCard();
	}

	inline function squeezes(side:Side):Bool return game.bets[side] >= SQUEEZE;

	function hand(side:Side):Array<cards.Card> return side == Player ? game.player : game.banker;

	function newCard():Void {
		bends = 0;
		bend = idle = 0;
		opened = false;
	}

	/** Plays the next step; returns the hand whose card is being squeezed, if one is. **/
	function dealing(dt:Float, input:MenuInput):Null<Side> {
		if (steps.length == 0) {
			settle();
			return null;
		}
		switch steps[0] {
			case Turn(side) if (squeezes(side)):
				return squeezing(side, dt, input);
			default:
		}
		timer += dt;
		// Not before the first card: the second half of a double click on the deal would land here.
		if (offer(["Show the hands"], input) != null && laid[Player] > 0) reveal();
		else switch steps[0] {
			case Lay(side) if (timer >= CARD_SECONDS):
				laid[side]++;
				done();
			case Turn(side) if (timer >= CARD_SECONDS):
				turned[side]++;
				done();
			case Wait(seconds) if (timer >= seconds):
				done();
			default:
		}
		hint(Confirm, "Show the hands");
		return null;
	}

	function done():Void {
		steps.shift();
		timer = 0;
	}

	/** Turns up everything that's left. **/
	function reveal():Void {
		steps = [];
		for (side in [Player, Banker]) laid[side] = turned[side] = hand(side).length;
	}

	function squeezing(side:Side, dt:Float, input:MenuInput):Null<Side> {
		idle += dt;
		var target = bends * BEND, before = bend;
		bend = Math.min(target, bend + dt * 60);
		if (opened) {
			// A moment to look at it.
			timer += dt;
			if (timer >= .7) {
				turned[side]++;
				done();
				newCard();
			}
			offer([], input);
			return side;
		}
		// The card's own click area answers like the first button.
		hit(10, screenW / 2 - SqueezeCard.W / 2, SQUEEZE_TOP, SqueezeCard.W, SqueezeCard.H);
		var last = bends >= BENDS;
		var p = offer([last ? "Turn it over" : "Bend it further", last ? "Turn them all" : "Turn it over"].concat(last ? [] : ["Turn them all"]), input);
		if (takeClick() == 10) p = last ? "Turn it over" : "Bend it further";
		var alone = p == null && idle >= IDLE;
		if (p != null) idle = 0;
		else if (alone) {
			idle = IDLE - IDLE_STEP;
			p = last ? "Turn it over" : "Bend it further";
		}
		switch p {
			// A bend takes its time: pressing faster doesn't hurry it.
			case "Bend it further": if (before >= target) bends++;
			case "Turn it over":
				opened = true;
				timer = 0;
			case "Turn them all":
				newCard();
				reveal();
				return null;
			default:
		}
		hint(Confirm, last ? "Turn it over" : "Bend the corner");
		return side;
	}

	function settle():Void {
		game.settle();
		settled = true;
		timer = 0;
		var p = Tableau.total(game.player), b = Tableau.total(game.banker), most = Std.int(Math.max(p, b));
		var natural = Tableau.natural(most) && game.player.length + game.banker.length == 4;
		result = game.winner == Tie ? 'A tie at $p.' : '${game.winner.name} wins${natural ? " with a natural" : ""}, $most to ${Std.int(Math.min(p, b))}.';
		if (game.wager() > 0) {
			var fee = game.winner == Banker ? game.bets[Banker] : 0;
			result += game.net > 0 ? '  You win ${game.net}' + (fee > 0 ? ', less ${PuntoBanco.sovereigns(fee)}.' : ".") : game.net < 0 ? '  You lose ${-game.net}.' : "  You come out even.";
		}
		resultColor = game.wager() == 0 || game.net == 0 ? TableKit.CREAM : game.net > 0 ? TableKit.GOOD : TableKit.BAD;
		if (game.shoeOver) notice = "That was the last hand of the shoe." + (game.collected > 0 ? ' Your commission comes to ${game.collected}.' : "");
	}

	// --- Drawing --------------------------------------------------------------------

	static inline var HAND_TOP = 36;

	/** Half the width of a hand's two cards. **/
	static inline var HALF = 35;

	/** Where the printed places lie on a screen `w` wide: the felt stretches with it. **/
	inline function across(x:Float):Float return x * screenW / 640;

	function drawHands(w:Int):Void {
		if (game.phase != Dealt && !settled) return;
		for (side in [Player, Banker]) {
			var cards = hand(side), x = across(side == Player ? 173 : 467), out = side == Player ? -1 : 1;
			for (i in 0...laid[side]) {
				var t = i < turned[side] ? faces.face(cards[i]) : faces.back();
				if (i < 2) card(t, x - HALF + i * 30, HAND_TOP);
				// The third card lies across, on the outside.
				else card(t, x + out * (HALF + 4 + CardFaces.H / 2) + CardFaces.H / 2, HAND_TOP + 8).rotation = Math.PI / 2;
			}
			if (turned[side] == 0) continue;
			var total = Tableau.total(cards.slice(0, turned[side])), won = settled && game.winner == side;
			var px = x - out * (HALF + 14);
			TableKit.panel(bg, px - 10, HAND_TOP + 18, 20, 19, .9);
			label('$total', px + .5, HAND_TOP + 21, won ? TableKit.GOOD : TableKit.CREAM, 1);
		}
	}

	function drawBoards(w:Int):Void {
		var rows = Scoreboard.ROWS, left = Math.round(across(32)), top = 111, beadCols = w < 560 ? 8 : 14;
		var roadLeft = left + beadCols * CELL + 10, roadCols = Std.int((across(608) - roadLeft) / CELL);
		grid(left, top, beadCols, rows);
		grid(roadLeft, top, roadCols, rows);
		var results = game.board.results, skip = Std.int(Math.max(0, Math.ceil(results.length / rows) - beadCols)) * rows;
		for (i in skip...results.length)
			card(beads[results[i]], left + Std.int((i - skip) / rows) * CELL, top + (i - skip) % rows * CELL);
		skip = Std.int(Math.max(0, game.board.columns - roadCols));
		for (c in game.board.road) if (c.col >= skip) {
			var x = roadLeft + (c.col - skip) * CELL, y = top + c.row * CELL;
			if (c.side != Tie) card(rings[c.side], x, y);
			if (c.ties > 0) card(slash, x, y);
			if (c.ties > 1) label('${c.ties}', x + 5, y - 2, GREEN);
		}
	}

	function grid(x:Float, y:Float, cols:Int, rows:Int):Void {
		TableKit.panel(bg, x - 2, y - 2, cols * CELL + 3, rows * CELL + 3, .8);
		// Lines of one frame pixel, so they're all as thick.
		var thin = 1 / render.Resolution.density;
		bg.beginFill(0x35425F, .9);
		for (i in 1...cols) bg.drawRect(x + i * CELL - thin, y, thin, rows * CELL);
		for (i in 1...rows) bg.drawRect(x, y + i * CELL - thin, cols * CELL, thin);
		bg.endFill();
	}

	function drawLanes(w:Int):Void {
		var x0 = across(32), x1 = across(192), x2 = across(448), x3 = across(608);
		var betting = game.phase == Betting, sums = betting ? stakes() : game.bets;
		label("Baroness Ilse", (x0 + x1) / 2, LANE_TOP - 13, TableKit.CREAM, 1);
		label("You", (x1 + x2) / 2, LANE_TOP - 13, TableKit.GOLD, 1);
		label("Sir Reggie", (x2 + x3) / 2, LANE_TOP - 13, TableKit.CREAM, 1);
		for (i in 0...3) {
			var side = LANES[i], y = LANE_TOP + i * LANE, mid = y + LANE / 2;
			if (game.phase == Waiting && settled && game.winner == side) shade(x0, y, x3 - x0, GREEN, .25);
			if (betting && focus == i && title == "") shade(x1, y, x2 - x1, TableKit.GOLD, .16);
			for (n in 0...2) {
				var r = game.regulars[n], middle = n == 0 ? (x0 + x1) / 2 : (x2 + x3) / 2;
				chips(r.bets[side], middle - 14, mid);
				if (game.phase == Waiting && r.net != null && r.bets[side] > 0) {
					var got = PuntoBanco.outcome([for (s in Side.ALL) s == side ? r.bets[s] : 0], game.winner);
					if (got != 0) label(got > 0 ? '+$got' : '$got', middle + 24, mid - 6, got > 0 ? TableKit.GOOD : TableKit.BAD);
				}
			}
			var stepper = x2 - 88;
			if (betting && title == "") {
				hit(i * 3, x1, y, x2 - x1, LANE);
				hit(i * 3 + 1, stepper - 6, y, 22, LANE);
				hit(i * 3 + 2, x2 - 24, y, 22, LANE);
				var here = focus == i ? TableKit.GOLD : TableKit.DIM;
				label("<", stepper, mid - 6, here);
				label(">", x2 - 16, mid - 6, here);
			}
			if (sums[side] > 0) chips(sums[side], stepper + 28, mid) else if (betting) label("no bet", stepper + 42, mid - 6, TableKit.DIM, 1);
		}
	}

	function shade(x:Float, y:Float, w:Float, color:Int, alpha:Float):Void {
		bg.beginFill(color, alpha);
		bg.drawRect(Math.round(x) + 1, y + 1, Math.round(w) - 1, LANE - 1);
		bg.endFill();
	}

	function drawLines(w:Int):Void {
		var cx = w / 2, results = game.board.results, line = LANE_TOP + LANE * 3 + 4;
		if (settled) label(result, cx, 93, resultColor, 1);
		else if (game.phase == Betting) label("Place your bets.", cx, 93, TableKit.GOLD, 1);
		label(game.owed > 0 ? 'Commission owed ${PuntoBanco.sovereigns(game.owed)}' : "No commission owed", across(32), line, game.owed > 0 ? TableKit.GOLD : TableKit.DIM);
		function count(s:Side) return Lambda.count(results, r -> r == s);
		label((w < 560 ? "" : "This shoe:  ") + 'Player ${count(Player)}   Banker ${count(Banker)}   Tie ${count(Tie)}', across(608), line, TableKit.DIM, 2);
		if (title != "") return;
		// One of the two speaks up; the Baroness first, and Sir Reggie on every third hand.
		var talker = game.regulars[game.coup % 3 == 2 ? 1 : 0], text = notice;
		if (text == "" && game.phase == Betting && game.lastCoup) text = "The cut card is out. This is the last hand of the shoe.";
		if (text == "" && game.phase == Betting && talker.remark != "") text = '${talker.name}: "${talker.remark}"';
		if (text != "") label(text, cx, line + 15, TableKit.CREAM, 1);
	}

	static inline var SQUEEZE_TOP = 134;

	function drawSqueeze(w:Int, side:Null<Side>):Void {
		squeezeShade.clear();
		squeezeShade.visible = side != null;
		if (side == null) return;
		squeezeShade.beginFill(0x040A08, .72);
		squeezeShade.drawRect(0, 94, w, 240);
		squeezeShade.endFill();
		var i = turned[side], c = hand(side)[i], held = [for (k in 0...i) Tableau.value(hand(side)[k])];
		squeeze.setPosition(Math.round(w / 2 - SqueezeCard.W / 2), SQUEEZE_TOP);
		if (opened) squeeze.open(c) else squeeze.show(c, bend);
		squeezeTitle.text = 'Your ${["first", "second", "third"][i]} card for the ${side.name}';
		var rest = turned[side.other] > 0 ? 'The ${side.other.name} has ${Tableau.total(hand(side.other).slice(0, turned[side.other]))}.' : "";
		if (held.length > 0) rest += (rest == "" ? "" : "  ") + 'You have ${Tableau.total(hand(side).slice(0, i))} so far.';
		if (opened) rest = '${capital(CardGameScreen.cardName(c))}: ${Tableau.value(c) == 0 ? "nothing" : Std.string(Tableau.value(c))}.';
		squeezeNote.text = rest;
		squeezeTitle.setPosition(Math.round((w - squeezeTitle.textWidth) / 2), 100);
		squeezeNote.setPosition(Math.round((w - squeezeNote.textWidth) / 2), 114);
	}

	static function capital(s:String):String return s.charAt(0).toUpperCase() + s.substr(1);

	/** A scoreboard mark, drawn in the frame's own pixels: `paint` gives a color, or -1, for each place measured from the middle in grid units. **/
	static function mark(paint:(Float, Float) -> Int, letter = ""):h2d.Tile
		return render.Resolution.tile(CELL, CELL, (pw, ph) -> {
			var px = hxd.Pixels.alloc(pw, ph, hxd.PixelFormat.RGBA), k = render.Resolution.pixelScale(), rows = LETTERS.get(letter);
			// Cells touch: the last row and column belong to the grid's lines.
			for (y in 0...ph) for (x in 0...pw) {
				var c = paint((x + .5) * CELL / pw - (CELL - 1) / 2, (y + .5) * CELL / ph - (CELL - 1) / 2);
				if (c >= 0) px.setPixel(x, y, 0xFF000000 | c);
			}
			if (rows != null) {
				var left = Std.int((pw - k - 5 * k) / 2 + .5), top = Std.int((ph - k - 5 * k) / 2 + .5);
				for (r in 0...5) for (i in 0...5) if (rows[r].charAt(i) == "#")
					for (yy in 0...k) for (xx in 0...k) px.setPixel(left + i * k + xx, top + r * k + yy, 0xFF101524);
			}
			return px;
		});

	static final LETTERS = ["P" => [".###.", ".#.#.", ".###.", ".#...", ".#..."], "B" => [".##..", ".#.#.", ".###.", ".#.#.", ".##.."], "T" => [".###.", "..#..", "..#..", "..#..", "..#.."]];

	static function bead(color:Int, letter:String):h2d.Tile return mark((x, y) -> x * x + y * y < 17 ? color : -1, letter);

	static function ring(color:Int):h2d.Tile return mark((x, y) -> {
		var d = x * x + y * y;
		return d < 16.5 && d > 6 ? color : -1;
	});
}
