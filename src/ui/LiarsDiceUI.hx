// SPDX-License-Identifier: AGPL-3.0-or-later
package ui;

import games.PlayLog;
import games.liarsdice.LiarsDice;
import games.liarsdice.LiarsDiceAi;
import ui.ButtonGlyph;
import ui.TableKit;

private enum Stage {
	/** Between games: what to play for. **/
	Stakes;

	/** The cups are being shaken; the dice are already decided (§7.7). **/
	Shaking;

	Bidding;

	/** The cups come up one by one and the dice are counted. **/
	Counting;

	/** The player has lost their last die: watch, or be off. **/
	Out;
}

/** Where one seat's things lie on the table, in grid units. **/
private typedef Place = {
	/** The middle of the dice, and of the cup over them. **/
	x:Float,
	y:Float,

	/** Which way the cup is laid aside: -1 to the left of the dice, 1 to the right. **/
	side:Int,

	/** The name, with the dice left and the last bid under it. **/
	nameX:Float,
	nameY:Float,
	align:Int,
}

/**
	Seated Liar's Dice (§6.4): the player in front, Madame Zelenka on the left,
	Valentine Crake opposite and Tuppence Fitch on the right, at the round table
	that stands in the manor. The player's cup lies beside their dice; the
	others only come up when somebody is called a liar.
**/
class LiarsDiceUI extends WagerScreen {
	public static final NAMES = ["You", "Madame Zelenka", "Valentine Crake", "Tuppence Fitch"];

	/** From the cast (§8.1): Zelenka is careful with fate, Crake needles, and Tuppence is quick and cheeky. **/
	static final STYLES:Array<Null<DiceStyle>> = [null, LiarsDiceAi.CAUTIOUS, LiarsDiceAi.BLUFFER, LiarsDiceAi.RECKLESS];

	static inline var ANTE_SECONDS = 0.8;
	static inline var SHAKE_SECONDS = 0.9;
	static inline var LIFT_SECONDS = 0.4;
	static inline var THINK_SECONDS = 1.1;

	/** From the call to the first cup, from one counted die to the next, and from the count to the next round. **/
	static inline var CALL_SECONDS = 1.0;

	static inline var COUNT_SECONDS = 0.22;
	static inline var VERDICT_SECONDS = 2.8;

	/** Once the player is out, everything goes this much faster. **/
	static inline var WATCHING = 2.5;

	/** Dice in grid units: under a house cup, the player's own, and the faces to bid on. **/
	static inline var SMALL = 13;

	static inline var OWN = 26;
	static inline var FACE = 24;

	/** Click areas. **/
	static inline var FACES = 10;

	static inline var MORE = 20;
	static inline var FEWER = 21;
	static inline var STAKE = 30;
	static inline var TABLE = 40;
	static inline var LEAVE = 41;

	/** Each stake is a single chip: this big when it's picked, and in the pot. **/
	static inline var CHIP_SIZE = 28;

	static inline var POT_CHIP = 20;
	static var stakeTiles:Null<Array<h2d.Tile>>;
	static var potTiles:Null<Array<h2d.Tile>>;

	final outcome:rng.IRng;
	final aiRng:rng.IRng;
	var game:Null<LiarsDice> = null;
	var stage = Stakes;

	/** Seconds into the stage, or into the turn of whoever is bidding. **/
	var clock = 0.0;

	var stakeIndex = 1;

	/** The bid the player is putting together. **/
	var pick:Null<Bid> = null;

	/** The order the cups are counted in: when each comes up, and when each of its dice that count is counted. **/
	var count:Array<{seat:Int, up:Float, dice:Array<Int>, at:Array<Null<Float>>}> = [];

	/** When the count is complete. **/
	var counted = 0.0;

	public function new(parent:h2d.Object, faces:CardFaces, wallet:core.Wallet, outcome:rng.IRng, aiRng:rng.IRng) {
		super(parent, faces, "liars-dice", wallet);
		this.outcome = outcome;
		this.aiRng = aiRng;
		function sized(size:Int) return [for (v in LiarsDice.STAKES) art.FoyerArt.surfaceTile('chips/$v.png', render.Palette.standard(), size, size, 0, 1, true)];
		if (stakeTiles == null) {
			stakeTiles = sized(CHIP_SIZE);
			potTiles = sized(POT_CHIP);
		}
	}

	override public function status():String
		return 'liars-dice $stage' + (game == null ? "" : ' round ${game.round} ${game.phase} dice ${game.left.join("/")}') + ' purse ${wallet.sovereigns}';

	override public function sit():Void {
		game = null;
		stage = Stakes;
		confirmLeave = false;
	}

	/** What's left to lose by leaving: a stake in a pot that isn't decided. **/
	function inTheRunning():Bool return stage != Stakes && game.left[0] > 0 && !wonAlready();

	/** The cups are up, and the last other player is losing their last die. **/
	function wonAlready():Bool
		return game.phase == Revealed && game.playing == 2 && game.verdict.loser != 0 && game.left[game.verdict.loser] == 1;

	override function leave():Void {
		if (stage != Stakes) {
			if (game.phase == Revealed) takeDie();
			if (game.phase != GameOver && game.left[0] > 0) PlayLog.play(0, "leaves the table, and the stake stays in the pot");
		}
		stage = Stakes;
		super.leave();
	}

	override public function update(w:Int, dt:Float, input:MenuInput):Void {
		var cx = w / 2, click = takeClick();
		begin(w);
		header(w, "Ones are wild, and rank above sixes");
		choices.hover = true;
		// A game takes minutes, and the mouse has no Back button: the hint that says so can be clicked.
		if (click == LEAVE && !confirmLeave && stage != Stakes) {
			if (inTheRunning()) confirmLeave = true else {
				leave();
				return;
			}
		}
		if (!leaveCheck(input, inTheRunning(), 'You\'ll give up your stake of ${game == null ? 0 : game.stake} in the pot.')) {
			var watched = game != null && game.left[0] == 0, was = stage;
			clock += watched ? dt * WATCHING : dt;
			switch stage {
				case Stakes: stakes(cx, click, input);
				case Shaking: if (clock >= SHAKE_SECONDS + LIFT_SECONDS) to(Bidding);
				case Bidding:
					if (game.toAct == 0) myTurn(cx, click, input);
					else if (clock >= THINK_SECONDS) act(LiarsDiceAi.decide(game.view(game.toAct), aiRng, STYLES[game.toAct]));
				case Counting: counting(click, input);
				case Out: out(input);
			}
			// Not in the frame that "Watch" was chosen in: the same press would choose again.
			if (watched && was != Stakes && was != Out && stage != Stakes) watching(input);
			if (stage != was) {
				// The panel and the buttons belong to what's over.
				title = body = "";
				options = [];
			}
		}
		// Whatever was clicked and isn't on offer any more is forgotten.
		if (options.length == 0) picked = null;
		drawTable(w, cx);
		if (stage != Stakes && title == "") {
			var bar = hints.getBounds(this);
			hit(LEAVE, bar.xMax - 94, 337, 96, 18);
		}
		end(cx, 288);
		// "Bid six threes" is wider than "Bid two ones", and the button shouldn't move while the bid changes.
		if (!choices.hover) choices.layout(cx, 288, 116);
	}

	function to(next:Stage):Void {
		stage = next;
		clock = 0;
	}

	// --- Between games -------------------------------------------------------------------

	function stakes(cx:Float, click:Int, input:MenuInput):Void {
		if (broke(LiarsDice.STAKES[0], input)) return;
		stakeIndex = stepStake(stakeIndex, input, LiarsDice.STAKES);
		if (click >= STAKE && click < STAKE + LiarsDice.STAKES.length && LiarsDice.STAKES[click - STAKE] <= wallet.sovereigns) stakeIndex = click - STAKE;
		var stake = LiarsDice.STAKES[stakeIndex];
		if (game == null) {
			title = "WHAT WILL YOU PLAY FOR?";
			body = "Bid how many dice on the table show a face.\nThe next bid is higher: more dice, or as many\nof a higher face. Ones count for every face,\n"
				+ "but a bid on ones counts only the ones. Call a\nlie, and the liar loses a die. Call the truth, and\nyou do. The last one with dice takes the pot.";
		} else if (game.winner == 0) {
			title = "YOU TAKE THE POT";
			body = 'You\'re the last one with dice, and ${game.pot - game.stake} Sovereigns up.';
		} else if (game.winner > 0) {
			title = '${NAMES[game.winner].toUpperCase()} TAKES THE POT';
			body = 'Your ${game.stake} Sovereigns went with it.';
		} else {
			title = "ANOTHER GAME?";
			body = 'Your ${game.stake} Sovereigns stay in the last pot.';
		}
		switch offer(['Play for $stake', "Leave table"], input) {
			case "Leave table": leave();
			case null: stakeHint("stake");
			case _: start(stake);
		}
	}

	/** Everyone's stake goes in the middle, and the first dice are shaken. **/
	function start(stake:Int):Void {
		wallet.sovereigns -= stake;
		game = new LiarsDice(NAMES.length, stake, outcome);
		nextRound();
		clock = -ANTE_SECONDS;
	}

	function nextRound():Void {
		game.roll(outcome);
		pick = null;
		to(Shaking);
	}

	// --- Bidding -------------------------------------------------------------------------

	function act(bid:Null<Bid>):Void {
		clock = 0;
		pick = null;
		if (bid != null) {
			game.bid(game.toAct, bid);
			return;
		}
		game.call(game.toAct);
		plan();
		to(Counting);
	}

	/** The player's turn: up and down for how many, left and right for the face. **/
	function myTurn(cx:Float, click:Int, input:MenuInput):Void {
		var can = game.canRaise();
		if (can) {
			if (pick == null) pick = suggestion();
			if (input.up || click == MORE) pick = {count: pick.count + (pick.count < game.inPlay ? 1 : 0), face: pick.face};
			if (input.down || click == FEWER) pick = {count: Std.int(Math.max(least(pick.face), pick.count - 1)), face: pick.face};
			if (input.left) turnTo(-1);
			if (input.right) turnTo(1);
			if (click >= FACES && click < FACES + 6 && least(LiarsDice.FACES[click - FACES]) <= game.inPlay) choose(LiarsDice.FACES[click - FACES]);
		}
		var opts = can ? ['Bid ${LiarsDice.say(pick)}'] : [];
		if (game.last != null) opts.push("Liar!");
		// The arrows belong to the bid, so both buttons have a key of their own, and pointing at one doesn't light it up.
		choices.hover = false;
		options = opts;
		choices.set(opts);
		choices.selected = 0;
		var p = picked;
		picked = null;
		if (p == null || opts.indexOf(p) < 0) p = input.confirm ? opts[0] : input.alt && game.last != null ? "Liar!" : null;
		if (can) hint(null, InputMode.usingPad ? "D-pad: number and face" : "Arrows: number and face");
		if (can) hint(Confirm, "Bid");
		if (game.last != null) hint(can ? Alt : Confirm, "Liar!");
		if (p != null) act(p == "Liar!" ? null : pick);
	}

	function least(face:Int):Int return LiarsDice.fewest(face, game.last);

	function turnTo(step:Int):Void {
		var i = LiarsDice.FACES.indexOf(pick.face);
		do i = (i + step + 6) % 6 while (least(LiarsDice.FACES[i]) > game.inPlay);
		choose(LiarsDice.FACES[i]);
	}

	/** Changes the face. A bid that was as low as it goes stays so; a higher one keeps its number where it can. **/
	function choose(face:Int):Void {
		var lowest = pick.count == least(pick.face);
		pick = {count: lowest ? least(face) : Std.int(Math.max(least(face), pick.count)), face: face};
	}

	/** Where the picker starts: the lowest bid on the face the player holds most of. **/
	function suggestion():Bid {
		var best:Null<Bid> = null, most = -1;
		for (face in LiarsDice.FACES) if (least(face) <= game.inPlay && holding(face) > most) {
			most = holding(face);
			best = {count: game.last == null ? Std.int(Math.max(1, most)) : least(face), face: face};
		}
		return best;
	}

	function holding(face:Int):Int {
		var n = 0;
		for (d in game.view(0).dice) if (LiarsDice.counts(d, face)) n++;
		return n;
	}

	// --- The count -----------------------------------------------------------------------

	/** Sets when each cup comes up and each die is counted: round the table from the caller, the bidder's cup last. **/
	function plan():Void {
		var bidder = game.verdict.bidder, t = CALL_SECONDS;
		count = [];
		for (k in 1...game.seats + 1) {
			var seat = (bidder + k) % game.seats;
			if (game.left[seat] == 0) continue;
			var up = t, dice = sorted(game.shown(seat)), at:Array<Null<Float>> = [];
			// The player's own cup is off already.
			t += seat == 0 ? .1 : LIFT_SECONDS;
			for (d in dice) {
				var counts = LiarsDice.counts(d, game.verdict.bid.face);
				if (counts) t += COUNT_SECONDS;
				at.push(counts ? t : null);
			}
			t += COUNT_SECONDS;
			count.push({seat: seat, up: up, dice: dice, at: at});
		}
		counted = t + .2;
	}

	/** The count goes on by itself; F, A or a click hurries it. **/
	function counting(click:Int, input:MenuInput):Void {
		var done = clock >= counted, next = false;
		if (game.left[0] > 0) {
			next = input.confirm || click == TABLE;
			hit(TABLE, 0, 20, screenW, 260);
			hint(Confirm, done ? "Go on" : "Count at once");
		}
		if (done && (next || clock >= counted + VERDICT_SECONDS)) {
			takeDie();
			if (game.phase == GameOver) to(Stakes);
			else if (game.left[0] == 0 && game.verdict.loser == 0) to(Out);
			else nextRound();
		} else if (next) clock = counted;
	}

	/** The loser's die goes, and with the last one the pot. **/
	function takeDie():Void {
		game.takeDie();
		if (game.winner == 0) wallet.sovereigns += game.pot;
	}

	// --- Out of the game -----------------------------------------------------------------

	function out(input:MenuInput):Void {
		title = "YOU'RE OUT";
		body = 'That was your last die. The others play on for the pot of ${game.pot}.';
		switch offer(["Watch", "New game", "Leave table"], input) {
			case "Watch": nextRound();
			case "New game": to(Stakes);
			case "Leave table": leave();
			default:
		}
	}

	function watching(input:MenuInput):Void {
		switch offer(["New game", "Leave table"], input) {
			case "New game": to(Stakes);
			case "Leave table": leave();
			default:
		}
	}

	// --- The table -----------------------------------------------------------------------

	static function place(seat:Int, w:Int):Place {
		var cx = w / 2, out = w * .355;
		return switch seat {
			case 0: {x: cx, y: 199, side: -1, nameX: cx + 92, nameY: 176, align: 0};
			case 1: {x: cx - out, y: 156, side: 1, nameX: cx - out, nameY: 92, align: 1};
			case 2: {x: cx, y: 61, side: -1, nameX: cx + 32, nameY: 26, align: 0};
			default: {x: cx + out, y: 156, side: -1, nameX: cx + out, nameY: 92, align: 1};
		}
	}

	function drawTable(w:Int, cx:Float):Void {
		if (stage == Stakes) {
			if (wallet.sovereigns >= LiarsDice.STAKES[0]) drawStakes(cx);
		} else if (title == "") drawMiddle(cx); // a panel would lie over it
		// A panel takes the room of the player's own things, and on a 4:3 screen the one about the stakes that of the seats at the sides.
		for (seat in 0...NAMES.length) if (seat == 0 ? title == "" : seat == 2 || stage != Stakes || w >= 600) drawSeat(seat, place(seat, w));
	}

	static function smooth(t:Float):Float {
		t = Math.max(0, Math.min(1, t));
		return t * t * (3 - 2 * t);
	}

	/** The dice as they're laid out for reading: by face, ones last. **/
	static function sorted(dice:Array<Int>):Array<Int> {
		dice.sort((a, b) -> LiarsDice.FACES.indexOf(a) - LiarsDice.FACES.indexOf(b));
		return dice;
	}

	function drawSeat(seat:Int, p:Place):Void {
		var left = game == null ? LiarsDice.DICE : game.left[seat];
		var acting = stage == Bidding && game.toAct == seat;
		var losing = stage == Counting && clock >= counted && game.verdict.loser == seat;
		var gone = left == 0;
		label(NAMES[seat], p.nameX, p.nameY, gone ? TableKit.DIM : losing ? TableKit.BAD : acting ? TableKit.GOLD : TableKit.CREAM, p.align);
		label(gone ? "out" : left == 1 ? "1 die" : '$left dice', p.nameX, p.nameY + 12, losing ? TableKit.BAD : TableKit.DIM, p.align);
		if (stage == Bidding || stage == Counting) drawSaid(seat, p, acting);

		// How far this seat's cup is off its dice.
		var open = 0.0, dice:Array<Int> = [], at:Null<Array<Null<Float>>> = null;
		if (gone) open = 1;
		else if (stage == Shaking) {
			if (seat == 0) open = clock <= 0 ? 1 : (clock - SHAKE_SECONDS) / LIFT_SECONDS;
			if (open > 0 && clock > 0) dice = sorted(game.view(0).dice);
		} else if (stage == Bidding && seat == 0) {
			open = 1;
			dice = sorted(game.view(0).dice);
		} else if (stage == Counting) for (c in count) if (c.seat == seat) {
			open = seat == 0 ? 1 : (clock - c.up) / LIFT_SECONDS;
			dice = c.dice;
			at = c.at;
		}
		open = Math.max(0, Math.min(1, open));
		if (open > 0) drawDice(seat, p, dice, at, open, losing);
		drawCup(seat, p, open, gone, acting && seat > 0);
	}

	function drawDice(seat:Int, p:Place, dice:Array<Int>, at:Null<Array<Null<Float>>>, open:Float, losing:Bool):Void {
		// The die that's taken away is one the count leaves most easily missed: the last that didn't count, or the last.
		var taken = -1;
		if (losing) for (i in 0...dice.length) if (taken < 0 || at[i] == null || at[taken] != null) taken = i;
		var size = seat == 0 ? OWN : SMALL, gap = seat == 0 ? 6 : 2, spread = seat == 0 ? .2 + .8 * smooth(open) : .75 + .25 * open;
		for (i in 0...dice.length) {
			// The player's in a line, the others' in rows of three and two.
			var row = seat == 0 || i < 3 ? 0 : 1, rowLength = seat == 0 ? dice.length : row == 0 ? Std.int(Math.min(3, dice.length)) : dice.length - 3;
			var x = p.x + (i - row * 3 - (rowLength - 1) / 2) * (size + gap) * spread - size / 2;
			var y = seat == 0 ? p.y - 19 : p.y - 22 + (dice.length > 3 ? row * (size + 4) : 8);
			var lit = false, dim = false;
			if (stage == Counting) {
				lit = at[i] != null && clock >= at[i];
				dim = clock >= counted && !lit;
				if (lit) y -= 4 * Math.max(0, 1 - (clock - at[i]) / COUNT_SECONDS);
			} else if (seat == 0 && stage == Bidding && game.toAct == 0 && pick != null) lit = LiarsDice.counts(dice[i], pick.face);
			var alpha = 1.0;
			if (i == taken) {
				// It lies there long enough to see which it is, and goes.
				var t = smooth((clock - counted - .9) / .6);
				y += (seat == 2 ? -10 : 14) * t;
				alpha = 1 - t;
				lit = false;
			}
			bg.beginFill(0x04050C, .4 * alpha);
			bg.drawRect(Math.round(x) + 2, Math.round(y) + size * .5, size, size * .75);
			bg.endFill();
			if (lit) card(DiceCup.glow(size), x, y);
			card(DiceCup.die(dice[i], size), x, y, dim && i != taken).alpha = alpha;
			if (i == taken && alpha > 0) {
				bg.lineStyle(1, TableKit.BAD, alpha);
				bg.drawRect(Math.round(x) - 1.5, Math.round(y) - 1.5, size + 3, size * 1.16 + 3);
				bg.lineStyle();
			}
		}
	}

	/** A cup over its dice, being shaken, on its way off them, or on its side. **/
	function drawCup(seat:Int, p:Place, open:Float, gone:Bool, acting:Bool):Void {
		var x = p.x, y = p.y, turn = 0, left = p.side > 0, air = 0.0;
		var aside = p.side * (seat == 0 ? 118 : 46);
		if (stage == Shaking && open == 0 && clock > 0 && clock < SHAKE_SECONDS) {
			// Every cup is shaken at its own beat.
			var beat = clock * (26 + seat * 1.7) + seat, hold = smooth(clock * 6) * smooth((SHAKE_SECONDS - clock) * 6);
			x += Math.sin(beat) * 5 * hold;
			air = Math.abs(Math.cos(beat)) * 5 * hold;
			turn = Math.round(Math.abs(Math.sin(beat)) * 1.4 * hold);
			left = Math.sin(beat) > 0;
		} else if (open > 0) {
			turn = Math.round(open * (DiceCup.TURNS - 1));
			x += aside * smooth(open * 1.3 - .3);
			air = Math.sin(open * Math.PI) * 24;
		}
		bg.beginFill(0x04050C, .38);
		bg.drawEllipse(x + 3, y + 1, 21, 12);
		bg.endFill();
		// Whose turn it is, chalked round their cup.
		if (acting) {
			bg.lineStyle(1.5, TableKit.GOLD, .9);
			bg.drawEllipse(x, y - 1, 25, 15);
			bg.lineStyle();
		}
		card(DiceCup.cup(turn, left), x, y - air, gone);
	}

	/** What a seat last said, beside its name: its bid, "Liar!", or that it's thinking. **/
	function drawSaid(seat:Int, p:Place, acting:Bool):Void {
		var x = p.nameX, y = p.align == 0 ? p.nameY + 27 : p.y + 14;
		if (stage == Counting) {
			if (seat == game.verdict.caller) {
				label("Liar!", x, y, TableKit.BAD, p.align);
				return;
			}
			if (seat != game.verdict.bidder) return;
		} else if (acting && seat > 0) {
			label("...".substr(0, 1 + Std.int(clock * 3) % 3), p.align == 0 ? x : x - 5, y);
			return;
		}
		var bid:Null<Bid> = null;
		for (b in game.bids) if (b.seat == seat) bid = b.bid;
		if (bid == null) return;
		var standing = game.last.seat == seat;
		var n = label('${bid.count} ×', x, y, standing ? TableKit.GOLD : TableKit.DIM);
		if (p.align == 1) n.x = Math.round(x - (n.textWidth + 4 + SMALL) / 2);
		card(DiceCup.die(bid.face, SMALL), n.x + n.textWidth + 4, y, !standing);
	}

	/** The height of the middle of the brass rings. **/
	static inline var MIDDLE = 134;

	/** Inside the rings: the bid to beat, the dice on the table and the pot. **/
	function drawMiddle(cx:Float):Void {
		var side = Math.min(88, screenW * .135), last = game.last;
		// Everybody's chip slides in before the first shake.
		var paid = stage == Shaking && clock < 0 ? smooth(1 + clock / ANTE_SECONDS) : 1, chip = potTiles[LiarsDice.STAKES.indexOf(game.stake)];
		for (seat in 0...game.seats) {
			var p = place(seat, screenW), x = cx + side - 8 + seat % 2 * 13 + (seat >> 1) * 3, y = 112 + (seat >> 1) * 9;
			card(chip, p.x + (x - p.x) * paid - POT_CHIP / 2, p.y + (y - p.y) * paid - POT_CHIP / 2);
		}
		if (paid == 1) label('Pot ${game.pot}', cx + side, MIDDLE + 1, TableKit.GOLD, 1);
		if (stage == Counting) {
			var n = 0;
			for (c in count) for (at in c.at) if (at != null && clock >= at) n++;
			var done = clock >= counted;
			number('$n', cx - side, MIDDLE - 25, !done ? TableKit.CREAM : game.verdict.stands ? TableKit.GOOD : TableKit.BAD);
			label("Count", cx - side, MIDDLE + 1, TableKit.CREAM, 1);
		} else {
			number('${game.inPlay}', cx - side, MIDDLE - 25, TableKit.CREAM);
			label("Dice", cx - side, MIDDLE + 1, TableKit.CREAM, 1);
		}
		var who = last == null ? game.toAct : last.seat;
		if (last != null) {
			var wide = number('${last.bid.count}', cx - 21, MIDDLE - 25, TableKit.GOLD);
			label("×", cx - 21 + wide / 2 + 3, MIDDLE - 19, TableKit.GOLD);
			card(DiceCup.die(last.bid.face, OWN), cx + 6, MIDDLE - 28);
		}
		if (stage != Shaking) label(last == null ? '${NAMES[who]} ${who == 0 ? "start" : "starts"}' : '${NAMES[who]} ${who == 0 ? "bid" : "bids"}', cx, MIDDLE + 17, TableKit.CREAM, 1);
		if (stage == Counting) drawVerdict(cx);
		else if (stage == Bidding && game.toAct == 0) drawPicker(cx);
	}

	function drawVerdict(cx:Float):Void {
		var v = game.verdict;
		label('${NAMES[v.caller]} ${v.caller == 0 ? "call" : "calls"} ${v.bidder == 0 ? "you" : NAMES[v.bidder]} a liar.', cx, 222, TableKit.GOLD, 1);
		if (clock < counted) return;
		label(LiarsDice.tell(v), cx, 238, TableKit.CREAM, 1);
		var last = game.left[v.loser] == 1;
		label(v.loser == 0 ? (last ? "You lose your last die." : "You lose a die.") : '${NAMES[v.loser]} loses ${last ? "the last die, and is out" : "a die"}.', cx, 254,
			v.loser == 0 ? TableKit.BAD : game.left[0] > 0 ? TableKit.GOOD : TableKit.CREAM, 1);
	}

	/** One chip for each stake; the picked one is lit. **/
	function drawStakes(cx:Float):Void {
		label("Everyone puts in", cx, 234, TableKit.CREAM, 1);
		for (i in 0...LiarsDice.STAKES.length) {
			var x = cx + (i - 1.5) * 48, on = i == stakeIndex, can = LiarsDice.STAKES[i] <= wallet.sovereigns;
			if (on) {
				bg.beginFill(TableKit.GOLD, 1);
				bg.drawCircle(x, 267, CHIP_SIZE / 2 + 2);
				bg.endFill();
			}
			card(stakeTiles[i], x - CHIP_SIZE / 2, 267 - CHIP_SIZE / 2, !can);
			label('${LiarsDice.STAKES[i]}', x, 285, on ? TableKit.GOLD : TableKit.DIM, 1);
			if (can) hit(STAKE + i, x - 22, 248, 44, 52);
		}
	}

	/** The bid being put together: how many, and of which face. **/
	function drawPicker(cx:Float):Void {
		if (pick == null) {
			label("There is no higher bid.", cx, 244, TableKit.GOLD, 1);
			return;
		}
		var wild = pick.face != 1 && game.view(0).dice.indexOf(1) >= 0;
		label('You hold ${LiarsDice.say({count: holding(pick.face), face: pick.face})}${wild ? ", with the wild ones" : ""}.', cx, 222, TableKit.GOLD, 1);
		var x = cx - 134, y = 243;
		arrow(MORE, x, y - 2, true, pick.count < game.inPlay);
		arrow(FEWER, x, y + 15, false, pick.count > least(pick.face));
		number('${pick.count}', x + 44, y + 2, TableKit.GOLD);
		label("×", x + 64, y + 7, TableKit.GOLD);
		for (i in 0...6) {
			var face = LiarsDice.FACES[i], fx = x + 82 + i * (FACE + 8), on = least(face) <= game.inPlay;
			if (face == pick.face) card(DiceCup.glow(FACE), fx, y);
			card(DiceCup.die(face, FACE), fx, y, !on);
			if (on) hit(FACES + i, fx - 3, y - 4, FACE + 7, FACE + 12);
		}
	}

	function arrow(id:Int, x:Float, y:Float, up:Bool, on:Bool):Void {
		bg.beginFill(0x0C1020, .8);
		bg.lineStyle(1, on ? TableKit.BRASS : 0x5A5448, 1);
		bg.drawRect(Math.round(x) + .5, Math.round(y) + .5, 22, 15);
		bg.endFill();
		bg.lineStyle();
		bg.beginFill(on ? TableKit.GOLD : 0x5A5448, 1);
		var mx = Math.round(x) + 11.5, tip = y + (up ? 4 : 12), foot = y + (up ? 11 : 5);
		bg.moveTo(mx - 5, foot);
		bg.lineTo(mx + 5, foot);
		bg.lineTo(mx, tip);
		bg.endFill();
		if (on) hit(id, x, y, 23, 16);
	}

	/** Pooled pictures keep what the last frame did to them, and a die on its way off the table was fading. **/
	override function card(tile:h2d.Tile, x:Float, y:Float, dim = false):h2d.Bitmap {
		var b = super.card(tile, x, y, dim);
		b.alpha = 1;
		return b;
	}

	/** A big number with its middle at `x`; returns how wide it is. **/
	function number(n:String, x:Float, y:Float, color:Int):Float {
		var t = DiceCup.number(n, 24, color);
		card(t, x - t.width / 2, y);
		return t.width;
	}
}
