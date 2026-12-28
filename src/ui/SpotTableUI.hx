// SPDX-License-Identifier: AGPL-3.0-or-later
package ui;

import games.SpotGame;
import ui.ButtonGlyph;
import ui.TableKit;

/**
	What the seated Chuck-a-luck table and Big Six wheel share (§6.4): a row
	of spots along the front of the table to put chips on, the chips to the
	right, the last results to the left, and between them the one big thing
	that turns and decides. A game's own screen draws and moves that.

	Left and right move over the spots and on to the buttons under them, up
	and down pick a chip, and the second button plays. The mouse points at
	any of it.
**/
abstract class SpotTableUI<T:SpotGame> extends WagerScreen {
	static final CHIPS = [1, 5, 10, 25, 50];
	static inline var SPOT_Y = 206;
	static inline var SPOT_H = 66;
	static inline var NOTE_Y = 275;
	static inline var BUTTON_Y = 311;

	/** The ids of the chips' click areas follow the spots'. **/
	static inline var TRAY = 100;

	/** Seconds before a round can be cut short, so a second press of the same button doesn't do it. **/
	static inline var SKIP_AFTER = 1.0;

	/** What has just come up doesn't answer at once: the second half of a double press would land on it. **/
	static inline var GUARD_SECONDS = .25;

	/** How long an empty purse waits for the player to see what emptied it. **/
	static inline var LOOK = 2.0;

	static final NO_INPUT = new MenuInput();

	final game:T;

	/** For the choreography only, never for an outcome (§7.7). **/
	final show:rng.IRng;

	/** Holds the game's moving part, over the table and under the chips. **/
	final stage:h2d.Object;

	/** Frames and shades over the spots and chips, under the text. **/
	final marks:h2d.Graphics;

	final banner:h2d.Text;
	final spotTiles:Array<h2d.Tile>;
	final trayTiles:Array<h2d.Tile>;
	final spotW:Int;
	final gap:Int;

	/** The spot the keys are on, or past the last spot, a button. **/
	var cursor = 0;

	var chip = 1;
	var note = "";
	var round:Null<SpotRound> = null;

	/** Seconds since the round began, or since it was settled. **/
	var since = 0.;

	/** What the mouse was on in the last frame, and which button was lit: the cursor follows when either changes. **/
	var pointed = -1;

	var buttonShown = -1;

	/** The buttons of the last frame. **/
	var row:Array<String> = [];

	/** Seconds until new buttons answer the mouse, and until the spot the cursor was put back on answers the keys. **/
	var buttonGuard = 0.;

	var spotGuard = 0.;

	/** `spots` is a picture of all the spots side by side, `spotW` grid units each; they stand up to `gap` apart. **/
	function new(parent:h2d.Object, faces:CardFaces, tabletop:String, wallet:core.Wallet, game:T, show:rng.IRng, spots:String, spotW:Int, gap:Int) {
		super(parent, faces, tabletop, wallet);
		this.game = game;
		this.show = show;
		this.spotW = spotW;
		this.gap = gap;
		stage = new h2d.Object();
		addChildAt(stage, getChildIndex(bg));
		marks = new h2d.Graphics();
		addChildAt(marks, getChildIndex(hitLayer));
		banner = TableKit.text(textLayer, TableKit.GOLD);
		banner.setScale(2);
		var n = game.names.length;
		spotTiles = [for (i in 0...n) part(spots, i / n, 0, 1 / n, 1, spotW, SPOT_H)];
		trayTiles = [for (v in CHIPS) art.FoyerArt.surfaceTile('chips/$v.png', render.Palette.standard(), 24, 24, 0, 1, true)];
	}

	/** A part of a picture (in shares of it) as a tile `w` x `h` grid units, averaged to the frame's pixels. **/
	static function part(path:String, x:Float, y:Float, across:Float, down:Float, w:Int, h:Int):h2d.Tile
		return render.Resolution.tile(w, h, (pw, ph) -> {
			var source = art.FoyerArt.source(path), sw = source.width, sh = source.height;
			art.FoyerArt.resized(source.sub(Math.round(x * sw), Math.round(y * sh), Math.round(across * sw), Math.round(down * sh)), render.Palette.standard(), pw, ph);
		});

	// --- What a game's screen adds -----------------------------------------------------

	/** The button that starts a round, and its short name for the hint bar. **/
	abstract function playLabel():String;

	abstract function playHint():String;

	/** Sets the moving part off toward the outcome drawn. **/
	abstract function launch():Void;

	/** Moves it on by `dt` seconds and draws it. **/
	abstract function run(cx:Float, dt:Float):Void;

	abstract function running():Bool;

	/** Brings it to rest on the outcome at once. **/
	abstract function halt():Void;

	/** The outcome has shown itself: remember it for the list of results. **/
	abstract function landed():Void;

	/** The last results, newest first, around `x` from `y` down. **/
	abstract function results(x:Float, y:Float):Void;

	/** What the spot under the cursor pays. **/
	abstract function about(spot:Int):String;

	/** The outcome in a few words, to go before "You win 5." **/
	abstract function said():String;

	/** Printed on an empty spot whose picture doesn't say what it pays. **/
	function odds(spot:Int):String return "";

	// --- Playing -------------------------------------------------------------------------

	override public function sit():Void {
		confirmLeave = false;
		round = null;
		note = "";
		cursor = 0;
		row = [];
		choices.selected = buttonShown = -1;
	}

	override function leave():Void {
		halt();
		game.leave();
		super.leave();
	}

	override public function update(w:Int, dt:Float, input:MenuInput):Void {
		begin(w);
		marks.clear();
		banner.visible = false;
		var cx = w / 2, click = takeClick();
		// The question about leaving holds everything up.
		if (!confirmLeave) since += dt;
		buttonGuard -= dt;
		spotGuard -= dt;
		run(cx, confirmLeave ? 0 : dt);
		if (game.playing && !running()) settle();
		header(w, 'Bets ${SpotGame.MIN_BET}-${SpotGame.MAX_BET} Sov');
		if (game.total() > 0) label('On the table ${game.total()}', w - 100, 3, TableKit.CREAM, 2);

		var broken = !game.playing && game.total() == 0 && (round == null || since > LOOK);
		var asking = leaveCheck(input, game.playing, "Your bets stand: whatever they win goes to your purse.") || (broken && broke(SpotGame.MIN_BET, input));
		if (!asking) if (game.playing) skip(input) else choose(input, click);
		drawSpots(cx, !asking);
		// Clear of the wheel or the cage at any width.
		var side = Math.min(cx - 56, 214);
		label("CHIPS", cx + side, 42, TableKit.DIM, 1);
		drawTray(cx + side, 58, !asking);
		results(cx - side, 42);
		if (title == "") drawNote(cx);
		buttonShown = choices.selected;
		end(cx, BUTTON_Y);
	}

	function settle():Void {
		round = game.settle();
		landed();
		since = 0;
		var net = round.returned - round.staked;
		note = said() + (net > 0 ? "" : round.returned == 0 ? ' You lose ${round.staked}.' : net == 0 ? " You come out even." : ' You get back ${round.returned} of ${round.staked}.');
	}

	/** A round is running: after a moment it can be cut short. **/
	function skip(input:MenuInput):Void {
		if (since < SKIP_AFTER) return;
		if (offer(["Skip"], input) != null || input.alt) halt();
		choices.selected = 0;
		hint(Confirm, "Skip");
	}

	function buttons():Array<String> {
		if (game.total() > 0) return [playLabel(), "Clear bets", "Leave table"];
		return game.repeatable() > 0 ? ['Same bets again (${game.repeatable()})', "Leave table"] : ["Leave table"];
	}

	function choose(input:MenuInput, click:Int):Void {
		var opts = buttons(), n = game.names.length, all = n + opts.length;
		if (opts.join("|") != row.join("|")) {
			buttonGuard = GUARD_SECONDS;
			// The cursor stays on its button, or goes from the first to the first. With neither it's back on the
			// spots: "Leave table" mustn't slide under it.
			if (cursor >= n) {
				var same = opts.indexOf(row[cursor - n]);
				cursor = same >= 0 ? n + same : cursor == n && opts.length > 1 ? n : 0;
				if (cursor < n) spotGuard = GUARD_SECONDS;
			}
			row = opts;
		}
		// Whatever the mouse has moved onto.
		if (hovered != pointed) {
			pointed = hovered;
			if (hovered >= 0 && hovered < n) cursor = hovered;
		}
		// A click that came too soon doesn't take the cursor to the button either.
		if (buttonGuard <= 0 && choices.selected != buttonShown && choices.selected >= 0 && choices.selected < opts.length) cursor = n + choices.selected;
		if (input.left) cursor = (cursor + all - 1) % all;
		if (input.right) cursor = (cursor + 1) % all;
		if (input.left || input.right) {
			round = null;
			note = "";
		}
		if (click >= TRAY) chip = click - TRAY;
		chip = Std.int(Math.max(0, Math.min(CHIPS.length - 1, chip + (input.up ? 1 : 0) - (input.down ? 1 : 0))));
		while (chip > 0 && CHIPS[chip] > wallet.sovereigns) chip--;

		var picked = offer(opts, NO_INPUT), first = opts[0] == "Leave table" ? null : opts[0];
		if (buttonGuard > 0) picked = null;
		if (click >= 0 && click < n) put(cursor = click);
		else if (picked == null && input.alt) picked = first;
		else if (picked == null && input.confirm && spotGuard <= 0) if (cursor < n) put(cursor) else picked = opts[cursor - n];
		if (picked == "Leave table") {
			leave();
			return;
		}
		if (picked != null) {
			round = null;
			note = "";
			if (picked == "Clear bets") game.clear();
			else if (picked != playLabel()) game.repeat();
			else if (game.play()) {
				since = 0;
				launch();
			}
		}
		choices.selected = cursor < n ? -1 : cursor - n;
		hint(Confirm, cursor < n ? 'Bet ${CHIPS[chip]}' : "Choose");
		hint(null, InputMode.usingPad ? "D-pad: spot and chip" : "Arrows: spot and chip");
		if (first != null) hint(Alt, first == playLabel() ? playHint() : "Same bets");
	}

	/** Puts the chip chosen on a spot. **/
	function put(spot:Int):Void {
		round = null;
		var down = game.place(spot, CHIPS[chip]);
		note = down == CHIPS[chip] ? "" : wallet.sovereigns == 0 ? "That's all there is in your purse." : '${SpotGame.MAX_BET} Sovereigns is the most on one spot.';
	}

	// --- Drawing ---------------------------------------------------------------------------

	/** How brightly what won is framed. **/
	function pulse():Float return .75 + .25 * Math.cos(since * 7);

	function drawSpots(cx:Float, live:Bool):Void {
		var n = game.names.length, between = Math.min(gap, (screenW - 32 - n * spotW) / (n - 1)), left = cx - (n * spotW + (n - 1) * between) / 2;
		var pulse = pulse();
		for (i in 0...n) {
			var x = Math.round(left + i * (spotW + between)), won = round != null && round.odds[i] > 0;
			card(spotTiles[i], x, SPOT_Y);
			if (live && !game.playing) hit(i, x, SPOT_Y, spotW, SPOT_H);
			if (round != null && !won) shade(x, SPOT_Y, spotW, SPOT_H, .4);
			var stake = round != null ? round.stakes[i] : game.stakes[i];
			// The house takes the losing chips in after a moment.
			if (round != null && !won && since > .9) stake = 0;
			var win = won ? stake * round.odds[i] : 0;
			var says = win > 0 ? '+$win' : stake > 0 ? '$stake' : round == null ? odds(i) : "";
			if (says != "") {
				var t = label(says, stake > 0 ? x + 20 + (spotW - 22) / 2 : x + spotW / 2, SPOT_Y + 49, won ? TableKit.GOOD : stake > 0 ? TableKit.GOLD : TableKit.CREAM, 1);
				t.x = Math.min(t.x, x + spotW - 4 - t.textWidth);
				shade(t.x - 2, SPOT_Y + 50, t.textWidth + 4, 12, .86);
				// Beside the sum, or over it if that needs the whole width.
				chips(stake + win, x + 12, SPOT_Y + (t.x < x + 18 ? 42 : 55), false);
			}
			// Straight after a round only the winners are framed.
			if (won) frame(x, 2, 2, pulse) else if (live && !game.playing && i == cursor && (round == null || since > LOOK)) frame(x, 1, round == null ? 2 : 1, 1);
		}
	}

	function shade(x:Float, y:Float, w:Float, h:Float, dark:Float):Void {
		marks.beginFill(0x05060C, dark);
		marks.drawRect(Math.round(x), y, Math.round(w), h);
		marks.endFill();
	}

	/** A bright line just outside a spot. **/
	function frame(x:Float, out:Float, thick:Float, alpha:Float):Void {
		marks.lineStyle(thick, 0xFFF0A0, alpha);
		marks.drawRect(x - out, SPOT_Y - out, spotW + 2 * out, SPOT_H + 2 * out);
		marks.lineStyle();
	}

	/** The chips, the most at the top, as up and down go. **/
	function drawTray(x:Float, y:Float, live:Bool):Void {
		for (i in 0...CHIPS.length) {
			var at = y + (CHIPS.length - 1 - i) * 28, can = CHIPS[i] <= wallet.sovereigns && !game.playing;
			card(trayTiles[i], x - 12, at, !can);
			if (can && live) hit(TRAY + i, x - 13, at - 1, 26, 26);
			if (can && i == chip) {
				marks.lineStyle(2, 0xFFF0A0, 1);
				marks.drawCircle(x, at + 12, 14, 32);
				marks.lineStyle();
			}
		}
	}

	/** What just happened, or what the spot under the cursor pays; a win in big letters. **/
	function drawNote(cx:Float):Void {
		var net = round == null ? 0 : round.returned - round.staked;
		var says = note != "" ? note : game.playing || cursor >= game.names.length ? "" : about(cursor);
		if (net <= 0) {
			if (says != "") label(says, cx, NOTE_Y + 9, round != null ? TableKit.CREAM : TableKit.GOLD, 1);
			return;
		}
		banner.visible = true;
		banner.text = 'YOU WIN $net';
		var said = label(note, 0, NOTE_Y + 11, TableKit.CREAM), wide = banner.textWidth * 2 + 12 + said.textWidth, left = Math.round(cx - wide / 2);
		said.x = left;
		banner.setPosition(left + said.textWidth + 12, NOTE_Y - 1);
	}
}
