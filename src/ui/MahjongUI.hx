// SPDX-License-Identifier: AGPL-3.0-or-later
package ui;

import games.mahjong.MahjongAi;
import games.mahjong.MahjongGame;
import games.mahjong.TileLayout;
import games.mahjong.Tiles;
import render.Resolution;
import ui.ButtonGlyph;
import ui.MahjongLayout;
import ui.MahjongResult;
import ui.TableKit;

/**
	Seated Mahjong (§6.4): Classic (Hong Kong-style, with flowers) or Riichi.
	You sit at the bottom; play runs to your right. Discards collect in each
	player's pond in front of them, melds lie in that player's right-hand
	corner (MahjongLayout). Points only: no Sovereigns change hands.
**/
class MahjongUI extends CardGameScreen {
	static inline var AI_SECONDS = 0.7;
	static inline var DRAW_SECONDS = 0.1;

	/** How long a discard lies there before play goes on. Always the same: a longer wait would tell that somebody could have called it. **/
	static inline var CLAIM_SECONDS = 0.3;

	/** How long the winning tile lies on the table before the result covers it. **/
	static inline var REVEAL_SECONDS = 1.2;

	static final WIND_NAMES = ["East", "South", "West", "North"];

	/** Makes the choice row ignore keys and the pad while you're choosing a tile. **/
	static final noInput = new MenuInput();

	final variant:Variant;
	final tiles:TileFaces;

	/** Every face-up tile drawn this frame, topmost last, for the name shown under the mouse. **/
	final spots:Array<TileSpot> = [];

	/** The gold line around the latest discard. **/
	final marks:h2d.Graphics;

	final result:MahjongResult;
	final tipBox:h2d.Graphics;
	final tipText:h2d.Text;
	final shuffle:rng.IRng;
	final names:Array<String>;
	var layout:MahjongLayout;
	var game:MahjongGame;
	var timer = 0.0;
	var note = "";
	var cursor = 0;
	var onRow = false;

	/** The actions on offer and whether you're choosing among them, to notice when that changes. **/
	var rowFocus = "";

	/** You've just drawn: the cursor starts on the win when there is one, so it's never discarded by accident. **/
	var drew = false;

	var riichiMode = false;
	var claimKey = "";

	/** The hand being played and each seat's wind in it; the game moves on to the next as soon as a hand ends. **/
	var round = "";

	var winds:Array<String> = [];

	/** The hand is over and its result is up; then, after the last hand, the final scores. **/
	var showResult = false;

	var showScores = false;

	/** Whether you're furiten, worked out again only when `furitenKey` changes. **/
	var furiten = false;

	var furitenKey = "";

	/** Who sits at each variant's table, the player first. **/
	public static function namesFor(variant:Variant):Array<String>
		return variant == Riichi
			? ["You", "Prof. Oyelaran", "Valentine Crake", "Rafe Vasquez"]
			: ["You", "Baroness von Adler", "Deacon Crane", "Madame Zelenka"];

	public function new(parent:h2d.Object, faces:CardFaces, tiles:TileFaces, variant:Variant, shuffle:rng.IRng) {
		super(parent, faces, "mahjong");
		marks = new h2d.Graphics();
		addChildAt(marks, getChildIndex(cardLayer) + 1);
		result = new MahjongResult(tiles);
		addChildAt(result, getChildIndex(choices));
		// Over everything else on the table, the result included.
		tipBox = new h2d.Graphics(this);
		tipText = TableKit.text(this, TableKit.GOLD);
		this.variant = variant;
		this.tiles = tiles;
		this.shuffle = shuffle;
		names = namesFor(variant);
		newGame();
	}

	function newGame():Void {
		game = new MahjongGame(variant, names, shuffle);
		game.holdClaims = true;
		showScores = false;
		note = "";
	}

	function startHand():Void {
		game.startHand();
		showResult = false;
		riichiMode = false;
		timer = 0;
		round = game.roundLabel();
		winds = [for (s in 0...4) WIND_NAMES[game.seatWind(s)]];
		note = '$round. ${seatName(game.dealer)} ${game.dealer == 0 ? "deal" : "deals"}.';
	}

	override public function status():String {
		return '${(variant : String)} mahjong ${game.roundLabel()} ${game.phase} scores ${[for (p in game.players) p.score].join("/")}';
	}

	override public function sit():Void {
		confirmLeave = false;
		newGame();
	}

	inline function you():MjPlayer return game.players[0];

	function seatName(seat:Int):String return names[seat];

	/** A word for a call as this table says it. **/
	inline function say(riichi:String, classic:String):String return variant == Riichi ? riichi : classic;

	override public function update(w:Int, dt:Float, input:MenuInput):Void {
		var cx = w / 2;
		begin(w);
		marks.clear();
		spots.resize(0);
		result.visible = false;
		layout = new MahjongLayout(w);
		if (game.phase == Waiting) startHand();
		drawTable(w, cx);
		var rowY = 275.0;
		if (leaveCheck(input, game.phase != GameOver, "This game of Mahjong will be abandoned.")) {
			// The question used the choice row: what was asked before starts afresh.
			claimKey = rowFocus = "";
		} else switch game.phase {
			case Waiting:
			case Draw:
				timer += dt;
				if (timer >= DRAW_SECONDS) {
					timer = 0;
					game.draw();
					if (game.phase == Act && game.turn == 0) {
						cursor = you().hand.length - 1;
						drew = true;
						note = 'You draw the ${Tiles.name(you().drawn)}.' + (game.canTsumo(0) ? " It completes your hand." : "");
					}
				}
			case Act:
				if (game.turn == 0) myTurn(input);
				else {
					timer += dt;
					if (timer >= AI_SECONDS) {
						timer = 0;
						aiTurn(game.turn);
					}
				}
			case Claims:
				timer += dt;
				var looked = timer >= CLAIM_SECONDS;
				if (looked) for (s in game.undecided()) if (s != 0) game.decide(s, MahjongAi.claim(game.view(s)));
				if (game.undecided().indexOf(0) >= 0) myClaim(input);
				else if (looked) closeClaims();
			case HandOver, GameOver:
				rowY = handOver(input, dt, w);
		}
		if (note != "" && title == "" && !result.visible) label(note, cx, 261, TableKit.GOLD, 1);
		showTileName(w);
		end(cx, rowY);
	}

	// --- Your turn ---

	/** Your tiles as shown: the concealed hand, then the drawn tile set apart at the end. **/
	function handOrder():Array<Int> {
		var p = you();
		var out = p.hand.copy();
		if (p.drawn >= 0) {
			out.remove(p.drawn);
			out.push(p.drawn);
		}
		return out;
	}

	function myTurn(input:MenuInput):Void {
		var p = you();
		var order = handOrder();
		var win = say("Tsumo", "Mahjong"), riichi = riichiMode ? "Cancel riichi" : "Riichi", kong = say("Kan", "Kong");
		var kongs = game.kongOptions(0);
		var opts = game.canTsumo(0) ? [win] : [];
		for (k in kongs) opts.push('$kong ${Tiles.name(k)}');
		if (game.canRiichi(0)) opts.push(riichi);
		if (drew) {
			onRow = game.canTsumo(0);
			takeClick(); // One from before the draw was meant for another tile.
		}
		if (opts.length == 0 || input.down) onRow = false;
		else if (input.up) onRow = true;
		// Only what the button would press is lit: the actions, or the raised tile.
		var focus = opts.join("|") + onRow;
		if (drew || focus != rowFocus) {
			choices.set(opts);
			choices.selected = onRow ? 0 : -1;
		}
		rowFocus = focus;
		drew = false;
		var picked = offer(opts, onRow ? input : noInput);
		if (picked != null) {
			timer = 0;
			if (picked == win) game.tsumo(0);
			else if (picked == riichi) {
				riichiMode = !riichiMode;
				onRow = false;
				note = riichiMode ? "Riichi: choose a discard that keeps your hand ready." : "";
			} else for (k in kongs) if (picked == '$kong ${Tiles.name(k)}') {
				riichiMode = false;
				note = 'You declare a ${kong.toLowerCase()} of ${Tiles.name(k)}.';
				game.kong(0, k);
			}
			return;
		}
		if (cursor >= order.length) cursor = order.length - 1;
		if (!onRow) {
			if (input.left) cursor = (cursor + order.length - 1) % order.length;
			if (input.right) cursor = (cursor + 1) % order.length;
		}
		var click = takeClick();
		var pick = click >= 0 && click < order.length ? order[click] : (!onRow && input.confirm ? order[cursor] : -1);
		if (pick >= 0) {
			if (legalNow().indexOf(pick) >= 0) {
				note = riichiMode ? 'Riichi! You discard the ${Tiles.name(pick)}.' : "";
				game.discard(0, pick, riichiMode);
				riichiMode = false;
				timer = 0;
				return;
			}
			note = if (p.riichi) "In riichi you discard the tile you draw.";
				else if (riichiMode) "That discard wouldn't leave your hand ready.";
				else if (pick == p.melds[p.melds.length - 1].called) "You can't discard the tile you just called.";
				else "You can't swap the tile you called for the other end of its run.";
		}
		hint(Confirm, onRow ? "Choose" : "Discard");
		if (onRow) hint(null, InputMode.usingPad ? "D-pad down: tiles" : "Down: tiles");
		else if (opts.length > 0) hint(null, InputMode.usingPad ? "D-pad up: actions" : "Up: actions");
		else hint(null, InputMode.usingPad ? "D-pad: choose" : "Left/Right: choose");
		if (note == "") note = p.riichi ? "Riichi: your drawn tile goes unless it wins." : "Your turn: discard a tile.";
	}

	/** The discards open to you on your turn. **/
	function legalNow():Array<Int> return riichiMode ? game.riichiDiscards(0) : game.legalDiscards(0);

	function aiTurn(seat:Int):Void {
		switch MahjongAi.turn(game.view(seat)) {
			case Win:
				game.tsumo(seat);
			case DeclareKong(k):
				note = '${seatName(seat)} declares a ${say("kan", "kong")} of ${Tiles.name(k)}.';
				game.kong(seat, k);
			case Discard(tile, riichi):
				note = '${seatName(seat)} ${riichi ? "declares riichi with" : "discards"} the ${Tiles.name(tile)}.';
				game.discard(seat, tile, riichi);
		}
	}

	// --- Claims ---

	function claimLabel(c:Claim):String {
		return switch c {
			case Ron: say("Ron", "Mahjong");
			case Pon: say("Pon", "Pung");
			case Kan: say("Kan", "Kong");
			case Chi(low): say("Chi", "Chow") + ' ${Tiles.rank(low)}-${Tiles.rank(low) + 1}-${Tiles.rank(low) + 2}';
		}
	}

	function myClaim(input:MenuInput):Void {
		var options = game.pending[0];
		if (options == null) return;
		var labels = ["Pass"].concat([for (o in options) claimLabel(o)]);
		var d = game.lastDiscard;
		note = d.kong
			? '${seatName(d.seat)} adds the ${Tiles.name(d.tile)} to a ${say("kan", "kong")}. Win on it?'
			: '${seatName(d.seat)} discards the ${Tiles.name(d.tile)}. Claim it?';
		// A new prompt starts on the win when there is one, so it's never passed by accident.
		var key = '${game.handNumber}/${d.seat}/${game.players[d.seat].discards.length}/${d.kong}';
		if (key != claimKey) {
			claimKey = key;
			choices.set(labels);
			choices.selected = options.indexOf(Ron) >= 0 ? labels.indexOf(claimLabel(Ron)) : 0;
		}
		var picked = offer(labels, input);
		hint(Confirm, "Choose");
		if (picked == null) return;
		note = "";
		var claim:Null<Claim> = null;
		for (o in options) if (claimLabel(o) == picked) claim = o;
		game.decide(0, claim);
	}

	/** Everyone has decided: play goes on, with the tile or without it. **/
	function closeClaims():Void {
		var d = game.lastDiscard;
		var before = [for (p in game.players) p.melds.length];
		game.closeClaims();
		timer = 0;
		if (game.phase == HandOver || game.phase == GameOver) return;
		// Narrate what actually happened (a pung outranks a chow).
		for (s in 0...4) if (game.players[s].melds.length > before[s]) {
			var word = switch game.players[s].melds[before[s]].type {
				case Chow: say("chi", "chow");
				case Pung: say("pon", "pung");
				default: say("kan", "kong");
			}
			note = '${seatName(s)} ${s == 0 ? "call" : "calls"} $word on the ${Tiles.name(d.tile)}.';
		}
		if (game.phase == Act && game.turn == 0) {
			cursor = you().hand.length - 1;
			onRow = false;
		}
	}

	// --- End of a hand ---

	/** Leaves the last tile in sight for a moment, then shows the result and, after the last hand, the final scores. Returns where the choices go. **/
	function handOver(input:MenuInput, dt:Float, w:Int):Float {
		if (!showResult) {
			note = '${game.result.title}.';
			timer += dt;
			// The button that skips the wait doesn't also press a choice on the result.
			if (timer >= REVEAL_SECONDS || input.confirm) {
				showResult = true;
				choices.selected = 0;
			}
			hint(Confirm, "Continue");
			return 0;
		}
		note = "";
		var over = game.phase == GameOver;
		var next = !over ? "Next hand" : showScores ? "New game" : "Final scores";
		var picked = offer(over && !showScores ? [next] : [next, "Leave table"], input);
		var rowY = 0.0;
		if (over && showScores) {
			var order = game.standings();
			title = order[0] == 0 ? "YOU TOP THE TABLE" : '${seatName(order[0]).toUpperCase()} TOPS THE TABLE';
			body = whyOver() + "\n\n" + [for (i in 0...4) '${i + 1}. ${seatName(order[i])}  ${game.players[order[i]].score}'].join("\n");
		} else {
			rowY = result.show(game, names, w);
			for (i in 0...usedTexts) if (result.covers(texts[i])) texts[i].visible = false;
		}
		switch picked {
			case "Next hand":
				startHand();
			case "Final scores":
				showScores = true;
			case "New game":
				newGame();
			case "Leave table":
				if (over) leave() else confirmLeave = true;
			default:
		}
		return rowY;
	}

	function whyOver():String {
		for (i in 0...4) if (variant == Riichi && game.players[i].score < 0) return '${seatName(i)} ${i == 0 ? "are" : "is"} below zero, which ends the game.';
		return game.handNumber >= MahjongGame.MAX_HANDS ? 'The game ends after ${MahjongGame.MAX_HANDS} hands.' : "The East round is over.";
	}

	// --- Drawing ---

	function drawTable(w:Int, cx:Float):Void {
		// The dora with the round and the wall under them, right of the pond across.
		var size = layout.size, x = layout.pondX(1), y = layout.pondY(2), wall = 'Wall ${game.tilesLeft}';
		if (variant == Classic) label(round + dot() + wall, x, y + 20);
		else {
			label("Dora", x, y + size.height / 2 - 6);
			for (i in 0...game.indicators.length) {
				var up = i < game.doraShown;
				lay({kind: game.indicators[i], faceUp: up, x: layout.doraX(i), y: y, w: size.width, h: size.height, turn: 0}, size, false, up);
			}
			y += size.height + 2;
			label(round, x, y);
			label(wall + (game.riichiSticks > 0 ? '${dot()}Sticks ${game.riichiSticks}' : ""), x, y + 11);
		}
		var d = game.lastDiscard;
		for (s in 0...4) {
			var p = game.players[s];
			var laid = TileLayout.pond(p);
			var latest = d != null && !d.kong && d.seat == s;
			// A Classic winner takes the tile, but only once everyone has seen it.
			if (latest && p.claimed[p.discards.length - 1]) {
				if (showResult) latest = false;
				else laid.push({kind: d.tile, faceUp: true, sideways: false, stacked: false});
			}
			var pond = layout.pond(s, laid);
			for (t in pond) lay(t, size);
			if (latest) {
				var t = pond[pond.length - 1];
				TileFaces.outline(marks, Resolution.snap(t.x), Resolution.snap(t.y), t.w, t.h);
			}
			if (s != 0) for (t in layout.melds(s, variant, p.melds)) lay(t, size);
			seatPlate(s, cx);
		}
		if (you().hand.length > 0) hand();
	}

	/** Your tiles, the one under the cursor raised, and your melds beside them. **/
	function hand():Void {
		var p = you(), order = handOrder(), drawn = p.drawn >= 0;
		var place = layout.hand(order.length, drawn, variant, p.melds);
		var myTurn = game.phase == Act && game.turn == 0;
		var legal = myTurn ? legalNow() : [];
		for (i in 0...order.length) {
			var y = MahjongLayout.HAND_Y - (myTurn && !onRow && i == cursor ? MahjongLayout.LIFT : 0);
			lay({kind: order[i], faceUp: true, x: place.x[i], y: y, w: Hand.width, h: Hand.height, turn: 0}, Hand, myTurn && legal.indexOf(order[i]) < 0);
			if (myTurn) hit(i, place.x[i], MahjongLayout.HAND_Y - MahjongLayout.LIFT, Hand.width, Hand.height + MahjongLayout.LIFT);
		}
		for (t in layout.melds(0, variant, p.melds, place.corner)) lay(t, layout.size);
	}

	/** Between two parts of a line. **/
	function dot():String return layout.compact ? " · " : "  ·  ";

	/** Draws a tile on whole frame pixels and remembers its name for the mouse. **/
	function lay(t:PlacedTile, size:TileSize, dim = false, dora = false):Void {
		var x = Resolution.snap(t.x), y = Resolution.snap(t.y);
		card(t.faceUp ? tiles.face(t.kind, size, t.turn) : tiles.back(size, t.turn), x, y, dim).setPosition(x, y);
		if (t.faceUp) spots.push({x: x, y: y, w: t.w, h: t.h, kind: t.kind, dora: dora});
	}

	/** Who sits where: the name, wind and score beside their pond, with their flowers in Classic. **/
	function seatPlate(s:Int, cx:Float):Void {
		var p = game.players[s], x = layout.pondX(s), y = layout.pondY(s);
		var active = (game.phase == Act || game.phase == Draw) && game.turn == s;
		var color = active ? TableKit.GOLD : TableKit.CREAM;
		var name = seatName(s) + (s == 0 && isFuriten() ? dot() + "FURITEN" : "");
		var score = winds[s] + dot() + p.score + (p.riichi ? dot() + "RIICHI" : "");
		var flowerY = y - 45;
		switch s {
			case 0:
				// Beside the pond's last row, under the end of the left player's.
				x -= 6;
				y += 4 * layout.size.height - 12;
				if (variant == Riichi) {
					label(name, x, y - 11, color, 2);
					label(score, x, y, color, 2);
				} else label(name + dot() + score, x, y, color, 2);
				flowerY = y - 20;
			case 1:
				label(name, x, y - 27, color);
				label(score, x, y - 16, color);
			case 2:
				// On the rail, so it gets a dark strip.
				var t = label(name + dot() + score, cx, 12, color, 1);
				bg.beginFill(TableKit.PANEL, .6);
				bg.drawRect(t.x - 6, t.y - 1, Math.round(t.textWidth) + 12, 13);
				bg.endFill();
				x = layout.pondX(1);
				flowerY = y;
			case 3:
				x += layout.pondWidth();
				label(name, x, y - 27, color, 2);
				label(score, x, y - 16, color, 2);
		}
		// Side by side as long as there's room, overlapping after that.
		var step = Math.min(Flower.width + 1.5, 67.5 / Math.max(1, p.flowers.length - 1));
		var rightward = s == 1 || s == 2;
		for (i in 0...p.flowers.length) {
			var fx = rightward ? x + i * step : x - Flower.width - (p.flowers.length - 1 - i) * step;
			lay({kind: p.flowers[i], faceUp: true, x: fx, y: flowerY, w: Flower.width, h: Flower.height, turn: 0}, Flower);
		}
	}

	/** Whether you wait on a tile you can't win on, since the table then never offers it. **/
	function isFuriten():Bool {
		if (variant != Riichi) return false;
		var p = you();
		// Between your turns only: with fourteen tiles the wait isn't settled.
		if (game.phase == Act && game.turn == 0) return furiten && p.riichi;
		var key = '${game.handNumber}/${p.discards.length}/${p.melds.length}/${p.furitenTemp}/${p.furitenRiichi}/${p.hand.length}';
		if (key != furitenKey) {
			furitenKey = key;
			furiten = p.waits().length > 0 && game.furiten(0);
		}
		return furiten;
	}

	/**
		The English name of the tile under the mouse, in a small label above it
		(below it at the top edge): "5 dots", "East wind", "Red dragon". A dora
		indicator also says which tile it makes dora.
	**/
	function showTileName(w:Int):Void {
		tipBox.clear();
		tipText.visible = false;
		var scene = getScene();
		if (scene == null || title != "") return;
		var shown = result.visible ? result.spots : spots;
		var mouse = globalToLocal(new h2d.col.Point(scene.mouseX, scene.mouseY));
		var i = shown.length;
		while (--i >= 0) {
			var t = shown[i];
			if (mouse.x < t.x || mouse.y < t.y || mouse.x >= t.x + t.w || mouse.y >= t.y + t.h) continue;
			tipText.text = Tiles.name(t.kind) + (t.dora ? "  ·  makes " + Tiles.name(Tiles.doraFrom(t.kind)) + " dora" : "");
			var tw = tipText.textWidth + 8, th = tipText.textHeight + 4;
			var x = Math.round(Math.max(2, Math.min(w - 2 - tw, t.x + t.w / 2 - tw / 2)));
			var y = Math.round(t.y - th - 2 >= 2 ? t.y - th - 2 : t.y + t.h + 2);
			TableKit.panel(tipBox, x, y, tw, th, .92);
			tipText.x = x + 4;
			tipText.y = y + 2;
			tipText.visible = true;
			return;
		}
	}
}
