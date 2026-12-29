// SPDX-License-Identifier: AGPL-3.0-or-later
package ui;

import cards.Card;
import games.canasta.Canasta;
import games.canasta.CanastaAi;
import ui.ButtonGlyph;
import ui.TableKit;

private enum Mode {
	Menu;
	PickMeldRank;
	PickLayOn;
	PickWild;
	PickDiscard;
}

/**
	Seated Canasta view (§5.7): you against the Deacon. Melding and laying on
	always uses as many natural (non-wild) cards of that rank as the rules
	let you put down at once, and deuces go onto a meld one at a time;
	building a meld from just 2 naturals plus a wild, or holding one back,
	needs the fuller control a future mouse-driven layout would give.
**/
class CanastaTableUI extends h2d.Object {
	static inline var AI_SECONDS = 0.8;

	public var onLeave:Void->Void = () -> {};

	public var status(get, never):String;

	var game:Canasta;
	final rng:rng.IRng;
	final faces:CardFaces;
	final tableArt:TableSurface;
	final cardLayer:h2d.Object;
	final message:h2d.Text;
	final info:h2d.Text;
	final panel:h2d.Graphics;
	final panelTitle:h2d.Text;
	final panelBody:h2d.Text;
	final choices:ChoiceRow;
	final hints:HintBar;
	var mode:Mode = Menu;
	var menuOptions:Array<String> = [];
	var pendingRank = 0;
	var pendingMeldIndex = 0;
	var timer = 0.0;
	var note = "";
	var confirmLeave = false;
	var started = false;
	var choiceContext = "";

	public function new(parent:h2d.Object, faces:CardFaces, rng:rng.IRng) {
		super(parent);
		this.faces = faces;
		this.rng = rng;
		tableArt = new TableSurface("canasta", this);
		cardLayer = new h2d.Object(this);
		message = TableKit.text(this, TableKit.GOLD);
		info = TableKit.text(this, TableKit.DIM);
		panel = new h2d.Graphics(this);
		panelTitle = TableKit.text(this, TableKit.GOLD);
		panelBody = TableKit.text(this, TableKit.CREAM);
		choices = new ChoiceRow(this, true);
		choices.onChoose = choose;
		hints = new HintBar(this);
		newGame();
	}

	function newGame():Void {
		game = new Canasta();
		deal();
	}

	/** Deals the next hand of this game. **/
	function deal():Void {
		game.dealFrom(rng);
		mode = Menu;
		timer = 0;
		note = "";
		started = true;
	}

	function get_status():String return 'canasta ${game.phase} score ${game.scores.join("/")}';

	public function sit():Void {
		confirmLeave = false;
		newGame(); // leaving gave up whatever was on the table
	}

	public function update(w:Int, dt:Float, input:MenuInput):Void {
		var cx = w / 2;
		drawTable(w, cx);
		var over = game.phase == GameOver;
		if (confirmLeave) {
			choiceContext = "leave";
			choices.set(["Stay", "Leave"]); // first, so the panel lays out these choices and not the last ones
			drawPanel(cx, "LEAVE THE TABLE?", "This game of Canasta will be abandoned.", true);
			choices.handle(input);
			hints.show([{glyph: Confirm, label: "Choose"}, {glyph: Back, label: "Stay"}], cx, 340);
			if (input.back) confirmLeave = false;
			return;
		}
		if (game.phase == HandOver || over) {
			choiceContext = "over";
			var out = game.goneOut;
			var title = out < 0 ? "THE STOCK RAN OUT" : out == 0 ? "YOU GO OUT" : "THE DEACON GOES OUT";
			var body = 'You ${game.scores[0]}   ·   Deacon ${game.scores[1]}';
			choices.set([over ? "New game" : "Next hand", "Leave table"]);
			drawPanel(cx, over ? (game.winner == 0 ? "YOU WIN THE GAME" : "THE DEACON WINS THE GAME") : title, body, true);
			choices.handle(input);
			hints.show([{glyph: Confirm, label: "Choose"}, {glyph: Back, label: "Leave table"}], cx, 340);
			if (input.back) leave();
			return;
		}

		// Back out of a list only closes the list.
		if (input.back && (mode == Menu || game.turn == 1)) confirmLeave = true;
		if (game.turn == 1) {
			choiceContext = ""; // your own choices are gone until it's your turn again
			drawPanel(cx, "", "", false);
			hints.show([{glyph: Back, label: "Leave table"}], cx, 340);
			aiTurn(dt);
		} else humanTurn(cx, input);
	}

	function aiTurn(dt:Float):Void {
		timer += dt;
		if (timer < AI_SECONDS || game.phase != Draw) return;
		timer = 0;
		note = "The Deacon plays.";
		CanastaAi.takeTurn(game, 1);
	}

	function humanTurn(cx:Float, input:MenuInput):Void {
		switch mode {
			case Menu: updateMenu(cx, input);
			case PickMeldRank: updatePickRank(cx, input, true);
			case PickLayOn: updatePickLayOn(cx, input);
			case PickWild: updatePickWild(cx, input);
			case PickDiscard: updatePickDiscard(cx, input);
		}
	}

	function updateMenu(cx:Float, input:MenuInput):Void {
		var opts = [];
		if (game.phase == Draw) {
			opts.push("Draw from the stock");
			if (game.canTakeDiscard()) opts.push("Take the discard pile");
		} else {
			if (meldableRanks().length > 0) opts.push("Meld a rank");
			if (layOnMelds().length > 0) opts.push("Lay on a meld");
			if (wildMelds().length > 0) opts.push("Add a deuce to a meld");
			opts.push("Discard");
			if (note == "" && heldBack()) note = "Keep two cards until you have a canasta.";
		}
		choiceContext = "menu";
		menuOptions = opts;
		choices.set(opts);
		drawPanel(cx, "", "", true);
		choices.handle(input);
		hints.show([{glyph: Confirm, label: "Choose"}, {glyph: Back, label: "Leave table"}], cx, 340);
	}

	/** The ranks that can go down as a new meld; more of a rank that's down is laid on it. **/
	function meldableRanks():Array<Int>
		return [for (r in Canasta.WILD_RANK + 1...Card.ACE + 1) if (game.meldOfRank(0, r) < 0 && game.layable(r).length > 0) r];

	function naturalsOfRank(rank:Int):Array<Card> return [for (c in game.hands[0]) if (!Canasta.isWild(c) && c.rank == rank) c];

	/** Your melds that the naturals in your hand can be laid on. **/
	function layOnMelds():Array<Int> return [for (i in 0...game.melds[0].length) if (game.layable(game.melds[0][i].rank).length > 0) i];

	/** Whether something in your hand would meld if it didn't leave you without a card to discard and one to hold. **/
	function heldBack():Bool {
		for (r in Canasta.WILD_RANK + 1...Card.ACE + 1) {
			var held = naturalsOfRank(r).length;
			if (held >= (game.meldOfRank(0, r) < 0 ? 3 : 1) && game.layable(r).length == 0) return true;
		}
		return false;
	}

	/** Your melds that have room for a deuce, if you hold one. **/
	function wildMelds():Array<Int> {
		var wild = firstWild();
		return wild == null ? [] : [for (i in 0...game.melds[0].length) if (game.canLayOn(i, [wild])) i];
	}

	function firstWild():Null<Card> {
		for (c in game.hands[0]) if (Canasta.isWild(c)) return c;
		return null;
	}

	function updatePickRank(cx:Float, input:MenuInput, forNewMeld:Bool):Void {
		var ranks = meldableRanks();
		choiceContext = "rank";
		menuOptions = [for (r in ranks) rankName(r)];
		menuOptions.push("Cancel");
		choices.set(menuOptions);
		drawPanel(cx, "MELD WHICH RANK?", "", true);
		choices.handle(input);
		hints.show([{glyph: Confirm, label: "Choose"}, {glyph: Back, label: "Cancel"}], cx, 340);
		if (input.back) mode = Menu;
	}

	function updatePickLayOn(cx:Float, input:MenuInput):Void {
		choiceContext = "layon";
		menuOptions = [for (i in layOnMelds()) rankName(game.melds[0][i].rank)];
		menuOptions.push("Cancel");
		choices.set(menuOptions);
		drawPanel(cx, "LAY ON WHICH MELD?", "", true);
		choices.handle(input);
		hints.show([{glyph: Confirm, label: "Choose"}, {glyph: Back, label: "Cancel"}], cx, 340);
		if (input.back) mode = Menu;
	}

	function updatePickWild(cx:Float, input:MenuInput):Void {
		choiceContext = "wild";
		menuOptions = [for (i in wildMelds()) rankName(game.melds[0][i].rank)];
		menuOptions.push("Cancel");
		choices.set(menuOptions);
		drawPanel(cx, "ADD A DEUCE TO WHICH?", "", true);
		choices.handle(input);
		hints.show([{glyph: Confirm, label: "Choose"}, {glyph: Back, label: "Cancel"}], cx, 340);
		if (input.back) mode = Menu;
	}

	function updatePickDiscard(cx:Float, input:MenuInput):Void {
		choiceContext = "discard";
		menuOptions = [for (c in game.discards()) cardName(c)];
		menuOptions.push("Cancel");
		choices.set(menuOptions);
		drawPanel(cx, "DISCARD WHICH CARD?", game.hands[0].length == 1 ? "Going out!" : "", true);
		choices.handle(input);
		hints.show([{glyph: Confirm, label: "Choose"}, {glyph: Back, label: "Cancel"}], cx, 340);
		if (input.back) mode = Menu;
	}

	function choose(i:Int):Void {
		var context = choiceContext;
		choiceContext = ""; // a second click before the next frame has nothing left to choose
		switch context {
			case "leave": if (i == 0) confirmLeave = false else leave();
			case "over": if (i == 1) leave() else if (game.phase == GameOver) newGame() else deal();
			case "menu": chooseMenu(menuOptions[i]);
			case "rank":
				if (menuOptions[i] == "Cancel") mode = Menu;
				else {
					var rank = meldableRanks()[i];
					try {
						game.meld(game.layable(rank));
						note = 'You meld ${rankName(rank)}s' + (naturalsOfRank(rank).length > 0 ? ", but have to keep two cards." : ".");
					} catch (e:Dynamic) note = Std.string(e);
					mode = Menu;
				}
			case "layon":
				if (menuOptions[i] == "Cancel") mode = Menu;
				else {
					var meldIndex = layOnMelds()[i];
					var rank = game.melds[0][meldIndex].rank;
					try {
						game.layOn(meldIndex, game.layable(rank));
						note = 'You add to the ${rankName(rank)}s' + (naturalsOfRank(rank).length > 0 ? ", but have to keep two cards." : ".");
					} catch (e:Dynamic) note = Std.string(e);
					mode = Menu;
				}
			case "wild":
				if (menuOptions[i] != "Cancel") {
					var meldIndex = wildMelds()[i];
					var rank = game.melds[0][meldIndex].rank;
					game.layOn(meldIndex, [firstWild()]);
					note = 'You add a deuce to the ${rankName(rank)}s.';
				}
				mode = Menu;
			case "discard":
				if (menuOptions[i] == "Cancel") mode = Menu;
				else {
					try {
						game.discard(game.discards()[i]);
						note = "";
					} catch (e:Dynamic) note = Std.string(e);
					mode = Menu;
				}
			default:
		}
	}

	function chooseMenu(label:String):Void {
		switch label {
			case "Draw from the stock":
				game.drawFromStock();
				note = "";
			case "Take the discard pile":
				var top = game.discardPile[game.discardPile.length - 1];
				game.takeDiscard();
				note = 'You meld the ${rankName(top.rank)} and take the pile.';
			case "Meld a rank": mode = PickMeldRank;
			case "Lay on a meld": mode = PickLayOn;
			case "Add a deuce to a meld": mode = PickWild;
			case "Discard": mode = PickDiscard;
			default:
		}
	}

	static function rankName(r:Int):String {
		return switch r {
			case Card.JACK: "jack";
			case Card.QUEEN: "queen";
			case Card.KING: "king";
			case Card.ACE: "ace";
			case n: Std.string(n);
		}
	}

	static function cardName(c:Card):String {
		var suit = switch c.suit {
			case Clubs: "clubs";
			case Diamonds: "diamonds";
			case Hearts: "hearts";
			case Spades: "spades";
		}
		return '${rankName(c.rank)} of $suit';
	}

	function leave():Void onLeave();

	function drawTable(w:Int, cx:Float):Void {
		tableArt.fit(w);
		cardLayer.removeChildren();

		if (game.stock.length > 0) bitmap(faces.back(), cx - 60, 22);
		info.text = 'Stock ${game.stock.length}';
		info.x = Math.round(cx - 60 + CardFaces.W / 2 - info.textWidth / 2);
		info.y = 22 + CardFaces.H + 1;
		if (game.discardPile.length > 0) bitmap(faces.face(game.discardPile[game.discardPile.length - 1]), cx + 16, 22);
		label('Your hand: ${game.hands[0].length}   ·   Deacon: ${game.hands[1].length}', cx, 4, TableKit.CREAM, 1);

		// The melds stand in a column on either side, clear of the piles and the choices in the middle.
		var side = TableSurface.inset(w) + 14;
		drawMelds("The Deacon", game.melds[1], side, TableKit.CREAM, 0);
		drawMelds("You", game.melds[0], w - side, TableKit.GOLD, 2);

		message.text = note;
		message.x = Math.round(cx - message.textWidth / 2);
		message.y = 97;
	}

	function drawMelds(who:String, melds:Array<Meld>, x:Float, color:Int, align:Int):Void {
		if (melds.length == 0) return;
		label(who, x, 40, color, align);
		for (i => m in melds) label('${rankName(m.rank)} x${m.cards.length}' + (m.cards.length >= 7 ? " CANASTA" : ""), x, 56 + i * 14, color, align);
	}

	function drawPanel(cx:Float, title:String, body:String, hasChoices:Bool):Void {
		panel.clear();
		panelTitle.visible = panelBody.visible = title != "";
		message.visible = title == "";
		choices.visible = hasChoices;
		// High enough for the longest list the row shows (ten cards) to end above the hints.
		var top = 113.0;
		if (title != "") {
			panelTitle.text = title;
			panelBody.text = body;
			panelBody.textAlign = Center;
			// Empty centered text has no proper width (NaN, not 0), and a panel made from that never comes back.
			panelBody.maxWidth = null;
			var pw = Math.min(cx * 2 - 24, Math.max(186, Math.max(panelTitle.textWidth, body == "" ? 0 : panelBody.textWidth) + 32));
			panelBody.maxWidth = pw - 24;
			var ph = 26 + (body == "" ? 0 : panelBody.textHeight + 2);
			top = 96;
			TableKit.panel(panel, cx - pw / 2, top, pw, ph, .92);
			panelTitle.x = Math.round(cx - panelTitle.textWidth / 2);
			panelTitle.y = top + 6;
			panelBody.x = Math.round(cx - panelBody.maxWidth / 2);
			panelBody.y = top + 22;
			top += ph;
		}
		if (hasChoices) choices.layout(cx, top + 5, 170);
	}

	function label(text:String, x:Float, y:Float, color:Int, align:Int):Void {
		var t = TableKit.text(cardLayer, color);
		t.text = text;
		t.x = Math.round(align == 1 ? x - t.textWidth / 2 : align == 2 ? x - t.textWidth : x);
		t.y = Math.round(y);
	}

	function bitmap(tile:h2d.Tile, x:Float, y:Float):h2d.Bitmap {
		var b = new h2d.Bitmap(tile, cardLayer);
		b.x = Math.round(x);
		b.y = Math.round(y);
		return b;
	}
}
