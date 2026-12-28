// SPDX-License-Identifier: AGPL-3.0-or-later
package ui;

import games.poker.PokerTable.Variant;
import games.mahjong.MahjongGame.Variant as MahjongVariant;
import render.Palette;
import ui.ButtonGlyph;
import ui.TableKit;

/** A game the table can seat the player at. **/
private typedef Seat = {
	var view:h2d.Object;
	var sit:Void->Void;
	var update:(Int, Float, MenuInput) -> Void;
	var status:Void->String;
}

/**
	The Card Room table: stepping up to it and pressing F (or A) opens the
	game menu; choosing a game seats the player at it (GAME_DESIGN.md §4.3).
	While open, the world goes on behind a dimmed backdrop.
**/
class CardTableUI {
	public var open(get, never):Bool;

	/** One line for the launcher's error reports, or "" when not seated. **/
	public var status(get, never):String;

	public var onClose:Void->Void = () -> {};

	final root:h2d.Object;
	final shade:h2d.Graphics;
	final menu:h2d.Object;
	final menuPanel:h2d.Graphics;
	final menuTitle:h2d.Text;
	final menuDetail:h2d.Text;
	final menuChoices:ChoiceRow;
	final menuHints:HintBar;
	final gameLayer:h2d.Object;
	final input = new MenuInput();
	final palette:Palette;
	final faces:CardFaces;
	final wallet:core.Wallet;
	final master:rng.ChaChaRng;
	final seats = new Map<String, Seat>();
	var isOpen = false;
	var current:Null<Seat> = null;
	var skipInput = false;

	/** Seated at a table that plays one game: leaving it stands up instead of returning to the menu. **/
	var single = false;

	static final GAMES = [
		{name: "Blackjack", detail: "Six decks. Blackjack pays 3 to 2.\nDealer stands on all 17s. Bets 2 to 50."},
		{name: "Roulette", detail: "Single-zero wheel, La Partage on the\neven-money bets. Straight pays 35 to 1."},
		{name: "Craps", detail: "Pass, Don't Pass, Come, Field, Place\nand the props. Shake 'em and let fly."},
		{name: "Slots", detail: "One three-reel bandit. Its RTP is\nengraved on the brass plaque."},
		{name: "Texas Hold'em", detail: "No-limit, blinds 1 and 2, buy in for 100.\nWith the Deacon, the Colonel and Crake."},
		{name: "Five-card draw", detail: "No-limit, ante 1, draw up to three.\nWith Tuppence, Reggie and the Colonel."},
		{name: "Spades", detail: "You and Prof. Oyelaran against the\nVasquez twins. Nil and blind nil. To 500."},
		{name: "Go Fish", detail: "Ask for ranks, make books of four.\nMost books wins."},
		{name: "Slapjack", detail: "Turn cards to the middle; slap the jacks\nfirst to take the pile. Win every card."},
		{name: "War", detail: "You against Sir Reggie. Higher card\ntakes both; a tie means war."},
		{name: "Solitaire", detail: "Klondike, turning one card at a time.\nBuild every suit from ace to king."},
		{name: "Classic Mahjong", detail: "Hong Kong style with flowers and seasons.\nFaan scoring, one East round."},
		{name: "Riichi Mahjong", detail: "Japanese riichi: yaku, dora, han and fu.\nWRC rules, one East round, 25,000 start."},
		{name: "Euchre", detail: "You and the Colonel against the Vasquez\ntwins. Bowers are trump. First to 10."},
		{name: "Hearts", detail: "Four hands. Avoid hearts and the queen\nof spades, or shoot the moon."},
		{name: "Gin Rummy", detail: "Heads-up with the Colonel. Knock at 10\ndeadwood or less; gin scores a bonus."},
		{name: "Canasta", detail: "You against the Deacon. Meld three or more\nof a rank; seven of one rank is a canasta."},
		{name: "Bridge", detail: "You and the Colonel against the Vasquez\ntwins. Bid a contract, then make it."},
		{name: "Egyptian Rat Screw", detail: "Four players. Slap doubles, sandwiches\nand marriages to take the pile."},
		{name: "Durak", detail: "Heads-up with Sir Reggie. Attack and\ndefend; last one holding cards loses."},
		{name: "Baccarat", detail: "Punto banco, eight decks. Back the Player,\nthe Banker (less 5%) or the Tie at 8 to 1."},
		{name: "Chemin de Fer", detail: "The bank goes round the table. Hold it,\nor call banco against whoever does."},
		{name: "Three Card Poker", detail: "Ante and Play against the dealer, and\nPair Plus on your own three cards."},
		{name: "Video Poker", detail: "Jacks or Better on a 9/6 machine. Hold\nwhat you like and draw once."},
		{name: "Seven-card stud", detail: "Fixed limit, a bring-in and five streets.\nWith the Deacon, the Colonel and Crake."},
		{name: "Liar's Dice", detail: "Five dice under every cup. Bid higher or\ncall the liar. Last one with dice wins."},
		{name: "Chuck-a-luck", detail: "Three dice in a cage. A number pays 1, 2\nor 3 to 1 when one, two or three show it."},
		{name: "Big Six Wheel", detail: "One big wheel, 54 stops. Back a number and\nit pays that much; Crown and Spade pay 45."},
		{name: "Stand up", detail: "Step away from the table."},
	];

	public function new(parent:h2d.Object, palette:Palette, wallet:core.Wallet, master:rng.ChaChaRng) {
		this.palette = palette;
		this.wallet = wallet;
		this.master = master;
		faces = new CardFaces(palette);
		root = new h2d.Object(parent);
		shade = new h2d.Graphics(root);
		gameLayer = new h2d.Object(root);
		menu = new h2d.Object(root);
		menuPanel = new h2d.Graphics(menu);
		menuTitle = TableKit.text(menu, TableKit.GOLD);
		menuDetail = TableKit.text(menu, TableKit.CREAM);
		menuChoices = new ChoiceRow(menu, true);
		menuChoices.set([for (g in GAMES) g.name]);
		menuChoices.onChoose = pick;
		menuHints = new HintBar(menu);
		root.visible = false;
	}

	function get_open():Bool return isOpen;

	function get_status():String {
		if (!isOpen) return "";
		return current == null ? "card table menu" : current.status();
	}

	/** The game's name in the menu, or null if there's no such game. **/
	public static function has(game:Null<String>):Bool
		return game != null && Lambda.exists(GAMES, g -> g.name == game && g.name != "Stand up");

	/** Sits straight down at one game, as its own table does (§4.3). **/
	public function showGame(game:String):Void {
		show();
		for (i in 0...GAMES.length) if (GAMES[i].name == game) {
			single = true;
			pick(i);
		}
	}

	function leave():Void if (single) close() else show();

	/** Opens the game menu. The key press that opened it is ignored. **/
	public function show():Void {
		isOpen = true;
		single = false;
		current = null;
		root.visible = true;
		menu.visible = true;
		gameLayer.visible = false;
		skipInput = true;
	}

	/** Builds a game's screen the first time it's chosen; its shuffle and AI streams fork from the visit's key (§7.3). **/
	function seatFor(name:String):Null<Seat> {
		if (seats.exists(name)) return seats.get(name);
		function stream(kind:String) return master.fork('table/card-room/${name.toLowerCase()}/$kind');
		function screen(s:CardGameScreen):Seat {
			s.onLeave = leave;
			return {view: s, sit: s.sit, update: s.update, status: s.status};
		}
		var seat:Seat = switch name {
			case "Blackjack":
				var b = new BlackjackTableUI(gameLayer, palette, faces, wallet, stream("shuffle"));
				b.onLeave = leave;
				{view: b, sit: b.sit, update: b.update, status: () -> b.status};
			case "Roulette":
				var r = new RouletteTableUI(gameLayer, wallet, stream("outcome"), palette);
				r.onLeave = leave;
				{view: r, sit: r.sit, update: r.update, status: () -> r.status};
			case "Craps":
				var c = new CrapsTableUI(gameLayer, wallet, stream("outcome"));
				c.onLeave = leave;
				{view: c, sit: c.sit, update: c.update, status: () -> c.status};
			case "Slots":
				var s = new SlotsTableUI(gameLayer, wallet, stream("outcome"), palette);
				s.onLeave = leave;
				{view: s, sit: s.sit, update: s.update, status: () -> s.status};
			case "Spades":
				var s = new SpadesTableUI(gameLayer, faces, stream("shuffle"));
				s.onLeave = leave;
				{view: s, sit: s.sit, update: s.update, status: () -> s.status};
			case "Texas Hold'em": screen(new PokerTableUI(gameLayer, faces, Holdem, wallet, stream("shuffle"), stream("ai")));
			case "Five-card draw": screen(new PokerTableUI(gameLayer, faces, Draw, wallet, stream("shuffle"), stream("ai")));
			case "Baccarat": screen(new BaccaratTableUI(gameLayer, faces, wallet, stream("outcome"), stream("ai")));
			case "Chemin de Fer": screen(new CheminDeFerTableUI(gameLayer, faces, wallet, stream("outcome"), stream("ai")));
			case "Three Card Poker": screen(new ThreeCardPokerUI(gameLayer, faces, wallet, stream("outcome")));
			case "Video Poker": screen(new VideoPokerUI(gameLayer, faces, wallet, stream("outcome")));
			case "Seven-card stud": screen(new StudTableUI(gameLayer, faces, wallet, stream("outcome"), stream("ai")));
			case "Liar's Dice": screen(new LiarsDiceUI(gameLayer, faces, wallet, stream("outcome"), stream("ai")));
			case "Chuck-a-luck": screen(new ChuckALuckUI(gameLayer, faces, wallet, stream("outcome"), stream("ai")));
			case "Big Six Wheel": screen(new BigSixTableUI(gameLayer, faces, wallet, stream("outcome"), stream("ai")));
			case "Go Fish": screen(new GoFishUI(gameLayer, faces, stream("shuffle"), stream("ai")));
			case "Slapjack": screen(new SlapjackUI(gameLayer, faces, stream("shuffle"), stream("ai")));
			case "War": screen(new WarUI(gameLayer, faces, stream("shuffle")));
			case "Solitaire": screen(new SolitaireUI(gameLayer, faces, stream("shuffle")));
			case "Classic Mahjong": screen(new MahjongUI(gameLayer, faces, tileFaces(), MahjongVariant.Classic, stream("shuffle")));
			case "Riichi Mahjong": screen(new MahjongUI(gameLayer, faces, tileFaces(), MahjongVariant.Riichi, stream("shuffle")));
			case "Euchre":
				var e = new EuchreTableUI(gameLayer, faces, stream("shuffle"));
				e.onLeave = leave;
				{view: e, sit: e.sit, update: e.update, status: () -> e.status};
			case "Hearts":
				var h = new HeartsTableUI(gameLayer, faces, stream("shuffle"));
				h.onLeave = leave;
				{view: h, sit: h.sit, update: h.update, status: () -> h.status};
			case "Gin Rummy": screen(new GinRummyUI(gameLayer, faces, stream("shuffle")));
			case "Canasta":
				var c = new CanastaTableUI(gameLayer, faces, stream("shuffle"));
				c.onLeave = leave;
				{view: c, sit: c.sit, update: c.update, status: () -> c.status};
			case "Bridge":
				var b = new BridgeTableUI(gameLayer, faces, stream("shuffle"));
				b.onLeave = leave;
				{view: b, sit: b.sit, update: b.update, status: () -> b.status};
			case "Egyptian Rat Screw": screen(new EgyptianRatScrewUI(gameLayer, faces, stream("shuffle"), stream("ai")));
			case "Durak":
				var d = new DurakTableUI(gameLayer, faces, stream("shuffle"));
				d.onLeave = leave;
				{view: d, sit: d.sit, update: d.update, status: () -> d.status};
			default: null;
		}
		if (seat != null) seats.set(name, seat);
		return seat;
	}

	/** Who sits where at each game, for the play log. Seat 0 is always the player; poker names its own seats. **/
	static function seatNames(game:String):Array<String>
		return switch game {
			case "Spades": SpadesTableUI.NAMES;
			case "Hearts": HeartsTableUI.NAMES;
			case "Bridge": BridgeTableUI.NAMES;
			case "Euchre": EuchreTableUI.NAMES;
			case "Baccarat": BaccaratTableUI.NAMES;
			case "Chemin de Fer": CheminDeFerTableUI.NAMES;
			case "Three Card Poker": ThreeCardPokerUI.NAMES;
			case "Video Poker": VideoPokerUI.NAMES;
			case "Seven-card stud": StudTableUI.NAMES;
			case "Liar's Dice": LiarsDiceUI.NAMES;
			case "Chuck-a-luck": ChuckALuckUI.NAMES;
			case "Big Six Wheel": BigSixTableUI.NAMES;
			case "Go Fish": GoFishUI.NAMES;
			case "Slapjack": SlapjackUI.NAMES;
			case "Egyptian Rat Screw": EgyptianRatScrewUI.NAMES;
			case "Classic Mahjong": MahjongUI.namesFor(MahjongVariant.Classic);
			case "Riichi Mahjong": MahjongUI.namesFor(MahjongVariant.Riichi);
			case "Gin Rummy": ["You", "The Colonel"];
			case "Canasta": ["You", "The Deacon"];
			case "Durak", "War": ["You", "Sir Reggie"];
			default: ["You"]; // the casino tables and Solitaire
		}

	var tiles:Null<TileFaces>;

	function tileFaces():TileFaces {
		if (tiles == null) tiles = new TileFaces(palette);
		return tiles;
	}

	function pick(i:Int):Void {
		var seat = seatFor(GAMES[i].name);
		if (seat == null) {
			menuChoices.selected = 0; // next time, not "Stand up" again
			close();
			return;
		}
		for (s in seats) s.view.visible = s == seat;
		games.PlayLog.sitAt(GAMES[i].name, seatNames(GAMES[i].name));
		// Every sitting starts on the first choice, not on the one that ended the last: that was "Leave table".
		for (row in seat.view.findAll(o -> Std.downcast(o, ChoiceRow))) row.set([]);
		seat.sit();
		current = seat;
		menu.visible = false;
		gameLayer.visible = true;
		skipInput = true;
	}

	function close():Void {
		isOpen = false;
		current = null;
		root.visible = false;
		onClose();
	}

	public function update(w:Int, dt:Float, pad:hxd.Pad):Void {
		if (!isOpen) return;
		input.update(pad);
		if (skipInput) {
			input.clear();
			skipInput = false;
		}
		shade.clear();
		shade.beginFill(0x060812, current == null ? .55 : .8);
		shade.drawRect(0, 0, w, 360);
		shade.endFill();
		if (current != null) current.update(w, dt, input);
		else updateMenu(w);
	}

	function updateMenu(w:Int):Void {
		var cx = w / 2;
		menuChoices.handle(input);
		if (current != null || !isOpen) return;
		if (input.back) {
			close();
			return;
		}
		var pw = Math.min(360, w - 24), top = 22.0, ph = 316.0;
		menuPanel.clear();
		TableKit.panel(menuPanel, cx - pw / 2, top, pw, ph, .9);
		menuTitle.text = "THE CARD TABLE";
		menuTitle.x = Math.round(cx - menuTitle.textWidth / 2);
		menuTitle.y = top + 8;
		menuChoices.layout(cx, top + 26, 140);
		menuDetail.text = GAMES[menuChoices.selected].detail;
		menuDetail.maxWidth = pw - 24;
		menuDetail.textAlign = Center;
		menuDetail.x = Math.round(cx - menuDetail.maxWidth / 2);
		menuDetail.y = top + 26 + menuChoices.height + 8;
		menuHints.show([{glyph: Confirm, label: "Choose"}, {glyph: Back, label: "Stand up"}], cx, top + ph - 20);
	}
}
