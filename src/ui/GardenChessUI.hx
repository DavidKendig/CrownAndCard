// SPDX-License-Identifier: AGPL-3.0-or-later
package ui;

import games.PlayLog;
import games.chess.ChessGame;
import games.chess.ChessPlayer;
import games.chess.Move;
import games.chess.Position;
import ui.ButtonGlyph.InputMode;
import ui.ButtonGlyph.MenuInput;
import ui.TableKit;
import world.GardenChess;
import world.GardenChessArt;
import world.PlayerController;

/** Where the camera is and what it shows: its place, where it looks (radians), its opening (degrees), and how far the picture is shifted. **/
private typedef View = {x:Float, y:Float, z:Float, yaw:Float, tilt:Float, fov:Float, shiftX:Float, shiftY:Float};

/** A board with whoever plays on it. The player has one side, and the other is the opponent's. **/
private typedef Match = {board:GardenChess, art:GardenChessArt, side:Int, foe:ChessPlayer, name:String};

private enum Page {
	/** Not playing. **/
	Away;

	/** What to play, before the first move or after the last. **/
	Setup;

	Playing;

	/** What a pawn becomes, for the move from one square to another. **/
	Promoting(from:Int, to:Int);

	/** The other things a player can do. **/
	Asides;

	ConfirmResign;
	Result;
}

/**
	Playing at a garden chess board (§6.4). A panel asks which game to play.
	Then the view rises over the board from the player's side, and the men are
	moved by pointing at the squares, or with a cursor. The board, the men and
	the marks are all in the world (GardenChess and GardenChessArt); this only
	draws the score sheet beside them.

	The game stays on its board when the player leaves.
**/
class GardenChessUI {
	/** Seconds for the view to rise or come down. **/
	static inline var RISE = 1.1;

	/** Seconds the opponent takes over a move at the least, and the player gets to look at the last one. **/
	static inline var LEAST = .8;

	static inline var LOOK_AT_IT = 1.2;

	static final MEN = ["", "Pawn", "Knight", "Bishop", "Rook", "Queen", "King"];

	/** Width of the score sheet, and where its columns begin: each has room for the longest move there is, seven characters like "bxc8=Q+". **/
	static inline var SHEET = 136;

	static inline var WHITE_MOVES = 29;
	static inline var BLACK_MOVES = 83;

	/** The player's moves between two draw offers. **/
	static inline var OFFER_AGAIN = 6;

	/** The game has the controls. **/
	public var open(get, never):Bool;

	inline function get_open():Bool return page != Away || raised > 0;

	/** Which way the camera looks, in radians. **/
	public var yaw(default, null) = 0.;

	/** One line for the launcher's error reports, or "" when not playing. **/
	public var status(get, never):String;

	final root:h2d.Object;
	final ground:h2d.Interactive;
	final icons:h2d.Object;
	final sheet:h2d.Graphics;
	final lines:h2d.Object;
	final panel:h2d.Graphics;
	final title:h2d.Text;
	final body:h2d.Text;
	final rows:ChoiceRow;
	final row:ChoiceRow;
	final asides:ChoiceRow;
	final hints:HintBar;
	final note:h2d.Text;
	final noteBack:h2d.Bitmap;
	final input = new MenuInput();
	final camera:h3d.Camera;
	final player:PlayerController;
	final matches:Array<Match>;
	final bitmaps:Array<h2d.Bitmap> = [];
	final texts:Array<h2d.Text> = [];
	var usedBitmaps = 0;
	var usedTexts = 0;
	var page = Away;
	var match:Null<Match> = null;
	var skipInput = false;

	/** 0 at the player's own eyes, 1 over the board, and the views between which it moves. **/
	var raised = 0.;

	/** Where the middle of the board is seen, in units of the layout grid. **/
	var middleOfBoard = 0.;

	var fromView:Null<View> = null;
	var shown:Null<View> = null;
	var ownFov = 60.;

	/** The square with the cursor, the man picked up, or -1. The mouse only shows the cursor while it's on the board. **/
	var cursor = -1;

	var picked = -1;
	var pointing = false;

	/** Clicks on squares since the last frame. A `drop` ends a drag. **/
	final taps:Array<{square:Int, drop:Bool}> = [];

	var pressedOn = -1;

	/** What the opponent has decided on, and how long it has been thinking. **/
	var reply = Move.NONE;

	var waited = 0.;

	/** A draw has been offered, and the opponent is considering it, or has made up its mind (`verdict`) but not said so yet. **/
	var offered = false;

	var verdict:Null<Bool> = null;

	/** The move number from which the player may offer a draw again. **/
	var offerFrom = 0;

	var strength = 1;
	var noteLeft = 0.;

	/** `boards` come with their art and the name of whoever plays there. **/
	public function new(parent:h2d.Object, camera:h3d.Camera, player:PlayerController, boards:Array<{board:GardenChess, art:GardenChessArt, name:String}>,
			master:rng.ChaChaRng) {
		this.camera = camera;
		this.player = player;
		// The player takes over Black in the unfinished game.
		matches = [for (i => b in boards) {
			board: b.board, art: b.art, side: 1, name: b.name,
			foe: new ChessPlayer(ChessPlayer.STRENGTHS[strength], master.fork('table/garden-chess/$i/ai'))
		}];
		root = new h2d.Object(parent);
		ground = new h2d.Interactive(640, 360, root);
		ground.onMove = e -> {
			pointing = true;
			cursor = squareUnder(e);
		};
		ground.onOut = _ -> if (pointing) cursor = -1;
		ground.onPush = e -> taps.push({square: pressedOn = squareUnder(e), drop: false});
		ground.onRelease = e -> {
			var at = squareUnder(e);
			if (at >= 0 && at != pressedOn) taps.push({square: at, drop: true});
		};
		sheet = new h2d.Graphics(root);
		icons = new h2d.Object(root);
		lines = new h2d.Object(root);
		asides = new ChoiceRow(root, true);
		asides.set(["Draw or resign", "Step away"]);
		asides.selected = -1;
		asides.hover = false;
		asides.onChoose = i -> if (page == Playing) if (i == 0) turnTo(board().game.over ? Result : Asides) else leave();
		noteBack = TableKit.strip(root);
		note = TableKit.text(root, TableKit.GOLD);
		panel = new h2d.Graphics(root);
		title = TableKit.text(root, TableKit.GOLD);
		body = TableKit.text(root);
		rows = new ChoiceRow(root, true);
		rows.onChoose = chooseRow;
		row = new ChoiceRow(root);
		row.onChoose = chooseInRow;
		hints = new HintBar(root);
		root.visible = false;
	}

	function get_status():String {
		if (page == Away) return "";
		var g = board().game;
		return 'garden chess, ${match.foe.strength.name}, ${match.side == 0 ? "White" : "Black"}, ${g.over ? g.describe() : g.count()} ${g.position.fen()}';
	}

	inline function board():GardenChess return match.board;

	inline function myTurn():Bool return !board().game.over && board().game.side == match.side;

	/** Steps up to a board: asks which game to play. The key press that did it is ignored. **/
	public function show(at:GardenChess):Void {
		match = Lambda.find(matches, m -> m.board == at);
		if (match == null) return;
		if (!player.ghost) {
			// Off the squares and the rows beside them: the men are about to move.
			var clear = at.stepBack(player.x, player.y, player.feetZ);
			player.place(clear.x, clear.y, player.feetZ);
		}
		ownFov = camera.fovY;
		strength = ChessPlayer.STRENGTHS.indexOf(match.foe.strength);
		root.visible = true;
		skipInput = true;
		turnTo(Setup);
	}

	/** Goes to another page, with nothing left over from the last one. **/
	function turnTo(next:Page):Void {
		page = next;
		taps.resize(0);
		switch next {
			case Setup: rows.selected = 0;
			case Promoting(_, _): row.set(["Queen", "Rook", "Bishop", "Knight"]);
			case Asides: row.set(["Play on", "Offer a draw", "Resign"]);
			case ConfirmResign: row.set(["Play on", "Resign"]);
			case Result: row.set(["New game", "Look at the board", "Step away"]);
			default: return;
		}
		if (next != Setup) row.selected = 0;
	}

	// --- Which game ---

	/** What the setup panel offers: carrying on only while there's a game to carry on with. **/
	function setupRows():Array<String> {
		var g = board().game, all = ["New game as White", "New game as Black", 'Opponent: < ${ChessPlayer.STRENGTHS[strength].name} >', raised > 0 ? "Back to the board" : "Step away"];
		return g.over ? all : ['Carry on as ${match.side == 0 ? "White" : "Black"}'].concat(all);
	}

	function chooseRow(i:Int):Void {
		if (page != Setup) return;
		switch i + (board().game.over ? 1 : 0) {
			case 0: start(match.side, false);
			case 1: start(0, true);
			case 2: start(1, true);
			case 3: strength = (strength + 1) % ChessPlayer.STRENGTHS.length;
			default: if (raised > 0) turnTo(Playing) else leave();
		}
	}

	function start(side:Int, fresh:Bool):Void {
		var turned = side != match.side;
		match.side = side;
		match.foe.strength = ChessPlayer.STRENGTHS[strength];
		match.foe.forget();
		reply = Move.NONE;
		offered = false;
		PlayLog.sitAt("Garden chess", ["You", match.name]);
		if (fresh) {
			board().begin();
			offerFrom = 0;
		}
		var g = board().game;
		g.names = side == 0 ? ["You", match.name] : [match.name, "You"];
		PlayLog.note('${fresh ? "New game" : "Carries on at " + g.count()}: ${g.names[0]} (White) against ${g.names[1]} (Black), ${match.foe.strength.name.toLowerCase()} opponent');
		picked = -1;
		cursor = pointing ? -1 : home();
		noteLeft = 0;
		// From wherever the camera is now.
		if (raised > 0 && turned) {
			fromView = shown;
			raised = .001;
		}
		turnTo(Playing);
	}

	/** Where the cursor starts: in front of the player's king's pawn. **/
	inline function home():Int return Position.square(4, match.side == 0 ? 3 : 4);

	/** Lets go of the board. The game waits on it. **/
	function leave():Void {
		match.foe.forget();
		reply = Move.NONE;
		offered = false;
		picked = cursor = -1;
		page = Away;
		fromView = null;
		match.art.mark([]);
		root.visible = false;
		if (raised > 0 && !board().game.over) PlayLog.note('Leaves the game at ${board().game.count()}');
	}

	// --- Playing ---

	public function update(w:Int, dt:Float, pad:hxd.Pad):Void {
		if (page == Away) return;
		input.update(pad);
		if (skipInput) {
			input.clear();
			skipInput = false;
		}
		noteLeft -= dt;
		switch page {
			case Setup: updateSetup();
			case Playing: if (raised >= 1) updatePlay(dt) else if (input.back) leave();
			case Promoting(_, _), Asides, ConfirmResign, Result:
				if (input.back) turnTo(Playing) else row.handle(input);
			case Away:
		}
		if (page == Away) return;
		if (raised < 1) taps.resize(0);
		markBoard();
		layout(w);
	}

	function updateSetup():Void {
		var i = rows.selected;
		rows.set(setupRows());
		rows.selected = i < 0 ? 0 : i;
		if (input.left || input.right) {
			var n = ChessPlayer.STRENGTHS.length;
			strength = (strength + (input.left ? n - 1 : 1)) % n;
		}
		if (input.back) {
			if (raised > 0) turnTo(Playing) else leave();
		} else rows.handle(input);
	}

	function updatePlay(dt:Float):Void {
		var g = board().game, b = board();
		moveCursor();
		if (input.back) {
			if (picked >= 0) picked = -1 else return leave();
		}
		if (input.alt) return turnTo(g.over ? Result : Asides);
		if (g.over && input.confirm) return turnTo(Result);
		// A move is only made once the last one has been carried out.
		if (!b.settled()) {
			waited = 0;
			taps.resize(0);
			return;
		}
		waited += dt;
		if (g.over) {
			if (waited - dt < LOOK_AT_IT && waited >= LOOK_AT_IT) turnTo(Result);
			taps.resize(0);
		} else if (offered) {
			taps.resize(0);
			if (verdict == null) verdict = think(() -> match.foe.answer(200));
			if (verdict == null || waited < LEAST) return;
			var yes = verdict;
			offered = false;
			PlayLog.by(match.name, yes ? "accepts the draw" : "declines the draw");
			if (yes) g.agreeDraw() else say("Your opponent would rather play on.");
			waited = 0;
		} else if (g.side != match.side) {
			taps.resize(0);
			if (reply == Move.NONE) {
				if (!match.foe.thinking) match.foe.begin(g);
				var m = think(() -> {
					var found = match.foe.think(200);
					found == Move.NONE ? null : found;
				});
				if (m != null) reply = m;
			}
			if (reply == Move.NONE || waited < LEAST) return;
			var m = reply;
			reply = Move.NONE;
			b.play(m);
		} else {
			if (input.confirm && cursor >= 0) taps.push({square: cursor, drop: false});
			for (t in taps.splice(0, taps.length)) if (page == Playing && myTurn()) tap(t.square, t.drop);
		}
	}

	/**
		Has the opponent think for a few milliseconds, in small pieces, so the picture keeps moving. If a slow PC hasn't
		come to an end after some seconds it gets more of each frame. That never changes the move.
	**/
	function think<T>(some:() -> Null<T>):Null<T> {
		var until = haxe.Timer.stamp() + (waited < 2 ? .004 : waited < 4 ? .008 : .014);
		do {
			var out = some();
			if (out != null) return out;
		} while (haxe.Timer.stamp() < until);
		return null;
	}

	/** The keys and the controller move a cursor over the board, as seen from the player's side. **/
	function moveCursor():Void {
		var right = (input.right ? 1 : 0) - (input.left ? 1 : 0), up = (input.up ? 1 : 0) - (input.down ? 1 : 0);
		if (right == 0 && up == 0) return;
		pointing = false;
		if (cursor < 0) {
			cursor = picked >= 0 ? picked : home();
			return;
		}
		var d = match.side == 0 ? 1 : -1, f = Position.file(cursor) + right * d, r = Position.rank(cursor) + up * d;
		if (f >= 0 && f < 8 && r >= 0 && r < 8) cursor = Position.square(f, r);
	}

	/** The player chose a square: picks a man up, moves the one picked up, or puts him back. **/
	function tap(square:Int, drop:Bool):Void {
		var g = board().game;
		if (picked >= 0) {
			var there = [for (m in g.legal) if (m.from == picked && m.to == square) m];
			if (there.length > 1) return turnTo(Promoting(picked, square));
			if (there.length == 1) return play(there[0]);
		}
		if (drop) return;
		var man = square < 0 ? 0 : g.position.board[square];
		if (square == picked || man == 0 || Position.sideOf(man) != match.side) {
			picked = -1;
			return;
		}
		picked = Lambda.exists(g.legal, m -> m.from == square) ? square : -1;
		if (picked < 0) say(g.position.inCheck() ? "That doesn't get your king out of check." : "That man has nowhere to go.");
	}

	function play(m:Move):Void {
		picked = -1;
		noteLeft = 0;
		waited = 0;
		board().play(m);
	}

	function chooseInRow(i:Int):Void {
		var g = board().game;
		switch page {
			case Promoting(from, to):
				var type = [Position.QUEEN, Position.ROOK, Position.BISHOP, Position.KNIGHT][i];
				var m = Lambda.find(g.legal, m -> m.from == from && m.to == to && m.promotion == type);
				turnTo(Playing);
				if (m != null && myTurn()) play(m);
			case Asides:
				turnTo(Playing);
				if (i == 1) offerDraw() else if (i == 2) turnTo(ConfirmResign);
			case ConfirmResign:
				turnTo(Playing);
				if (i == 0 || g.over) return;
				picked = -1;
				match.foe.forget();
				reply = Move.NONE;
				offered = false;
				g.resign(match.side);
				turnTo(Result);
			case Result:
				if (i == 0) turnTo(Setup) else if (i == 1) turnTo(Playing) else leave();
			default:
		}
	}

	function offerDraw():Void {
		var g = board().game;
		if (offered || g.over) return;
		if (!myTurn()) return say("Offer a draw when it's your move.");
		if (g.position.number < offerFrom) return say("Your opponent has just declined a draw. Play on a little.");
		offerFrom = g.position.number + OFFER_AGAIN;
		offered = true;
		verdict = null;
		waited = 0;
		picked = -1;
		PlayLog.play(0, "offers a draw");
		match.foe.consider(g);
	}

	function say(text:String):Void {
		note.text = text;
		noteLeft = 3;
	}

	function markBoard():Void {
		var g = board().game, all:Array<{square:Int, mark:Mark}> = [], p = g.position;
		if (raised > 0) {
			if (g.moves.length > 0) {
				var last = g.moves[g.moves.length - 1];
				all.push({square: last.from, mark: LastMove});
				all.push({square: last.to, mark: LastMove});
			}
			if (p.inCheck()) all.push({square: p.king(g.side), mark: Check});
			if (picked >= 0) {
				all.push({square: picked, mark: Picked});
				for (m in g.legal) if (m.from == picked && (m.promotion == 0 || m.promotion == Position.QUEEN))
					all.push({square: m.to, mark: p.board[m.to] != 0 || m.kind == Move.EN_PASSANT ? Takes : Free});
			}
			if (page == Playing && raised >= 1 && cursor >= 0 && myTurn() && !offered) all.push({square: cursor, mark: Cursor});
		}
		match.art.mark(all);
	}

	// --- The view ---

	/** Moves the camera from the player's eyes to over the board and back. Call after the player's own view has been set. **/
	public function look(w:Int, dt:Float):Void {
		var up = page != Away && page != Setup || page == Setup && raised > 0;
		yaw = player.yaw;
		if (!up && raised <= 0) return;
		var own = {x: camera.pos.x, y: camera.pos.y, z: camera.pos.z, yaw: player.yaw, tilt: 0., fov: ownFov, shiftX: 0., shiftY: camera.viewY};
		var flat = Math.sqrt((camera.target.x - own.x) * (camera.target.x - own.x) + (camera.target.y - own.y) * (camera.target.y - own.y));
		own.tilt = Math.atan2(camera.target.z - own.z, flat);
		raised = up ? Math.min(1, raised + dt / RISE) : Math.max(0, raised - dt / RISE);
		if (raised >= 1) fromView = null;
		match.art.clear = raised > .5;
		var from = fromView == null ? own : fromView, over = overBoard(w), k = raised * raised * (3 - 2 * raised);
		inline function mix(a:Float, b:Float) return a + (b - a) * k;
		var turn = over.yaw - from.yaw;
		turn -= Math.PI * 2 * Math.round(turn / (Math.PI * 2));
		shown = {
			x: mix(from.x, over.x), y: mix(from.y, over.y), z: mix(from.z, over.z), yaw: from.yaw + turn * k, tilt: mix(from.tilt, over.tilt),
			fov: mix(from.fov, over.fov), shiftX: mix(from.shiftX, over.shiftX), shiftY: mix(from.shiftY, over.shiftY)
		};
		yaw = shown.yaw;
		var c = Math.cos(shown.tilt);
		camera.pos.set(shown.x, shown.y, shown.z);
		camera.target.set(shown.x + Math.cos(yaw) * c, shown.y + Math.sin(yaw) * c, shown.z + Math.sin(shown.tilt));
		camera.fovY = shown.fov;
		camera.viewX = shown.shiftX;
		camera.viewY = shown.shiftY;
	}

	/** The view while playing: the whole board, as large as it goes beside the score sheet, whatever the shape of the frame. **/
	function overBoard(w:Int):View {
		var b = board(), at = b.viewpoint(match.side), front = match.side == 0 ? 1 : -1, yaw = front * Math.PI / 2;
		// Never quite straight down, where there'd be no telling which way is up.
		var tilt = Math.max(-1.52, Math.atan2(b.floor - at.z, Math.max(.01, (b.y - at.y) * front))), c = Math.cos(tilt), s = Math.sin(tilt);
		var left = Math.POSITIVE_INFINITY, right = Math.NEGATIVE_INFINITY, low = Math.POSITIVE_INFINITY, high = Math.NEGATIVE_INFINITY;
		/** Where a point is seen: how far to the right and up for each meter away. **/
		function see(along:Float, across:Float, z:Float) {
			var ahead = b.y * front + along - at.y * front, down = z - at.z, away = ahead * c + down * s;
			var px = across / away, py = (down * c - ahead * s) / away;
			left = Math.min(left, px);
			right = Math.max(right, px);
			low = Math.min(low, py);
			high = Math.max(high, py);
		}
		var edge = GardenChess.HALF + .1;
		for (across in [-edge, edge]) {
			see(-edge, across, b.floor);
			see(edge, across, b.floor);
			see(edge - .5, across * .9, b.floor + .95);
		}
		// Grid units for each of those: as many as fit between the top of the frame and the hints, and beside the sheet.
		var top = 8., bottom = 334., room = w - SHEET - 22., scale = Math.min((bottom - top) / (high - low), room / (right - left));
		var half = right * scale, middle = Math.max(8 + half, Math.min(w / 2, w - SHEET - 14 - half * 1.34));
		middleOfBoard = middle;
		return {
			x: at.x, y: at.y, z: at.z, yaw: yaw, tilt: tilt, fov: 2 * Math.atan(180 / scale) * 180 / Math.PI,
			shiftX: 1 - middle / (w / 2), shiftY: (low + high) / 2 * scale / 180 - (1 - (top + bottom) / 360)
		};
	}

	/** The square the mouse is over, by the picture on screen. **/
	function squareUnder(e:hxd.Event):Int return match == null ? -1 : squareAt(e.relX / ground.width * 2 - 1, 1 - e.relY / 360 * 2);

	/** The square seen at a place in the frame, each way from -1 to 1. **/
	function squareAt(px:Float, py:Float):Int {
		var near = camera.unproject(px, py, 0), far = camera.unproject(px, py, 1);
		return board().squareSeen(near.x, near.y, near.z, far.x - near.x, far.y - near.y, far.z - near.z);
	}

	// --- The score sheet and the panels ---

	function text(value:String, x:Float, y:Float, color = TableKit.CREAM, align = 0):h2d.Text {
		var t = usedTexts < texts.length ? texts[usedTexts] : {
			var nt = TableKit.text(lines);
			texts.push(nt);
			nt;
		}
		usedTexts++;
		t.visible = true;
		t.text = value;
		t.textColor = color;
		t.setPosition(Math.round(align == 1 ? x - t.textWidth / 2 : align == 2 ? x - t.textWidth : x), Math.round(y));
		return t;
	}

	function icon(man:Int, x:Float, y:Float):Void {
		var b = usedBitmaps < bitmaps.length ? bitmaps[usedBitmaps] : {
			var nb = new h2d.Bitmap(null, icons);
			bitmaps.push(nb);
			nb;
		}
		usedBitmaps++;
		b.visible = true;
		b.tile = ChessmanIcons.tile(man);
		b.setPosition(Math.round(x), Math.round(y));
	}

	function layout(w:Int):Void {
		ground.width = w;
		usedBitmaps = usedTexts = 0;
		sheet.clear();
		var settingUp = page == Setup, dialog = page != Playing;
		asides.visible = !settingUp || raised > 0;
		if (asides.visible) drawSheet(w);
		for (i in usedBitmaps...bitmaps.length) bitmaps[i].visible = false;
		for (i in usedTexts...texts.length) texts[i].visible = false;

		panel.clear();
		rows.visible = settingUp;
		row.visible = dialog && !settingUp;
		title.visible = body.visible = dialog;
		// Over the board, not the sheet.
		var cx = raised > 0 ? Math.max(170, middleOfBoard) : w / 2;
		if (settingUp) {
			title.text = "GARDEN CHESS";
			body.text = describeGame();
			drawPanel(cx, 260, rows.height - 4);
			rows.layout(cx, body.y + body.textHeight + 10, 170);
		} else if (dialog) {
			var g = board().game;
			switch page {
				case Promoting(_, _):
					title.text = "YOUR PAWN HAS CROSSED THE BOARD";
					body.text = "What does it become?";
				case Asides:
					title.text = "DRAW OR RESIGN";
					body.text = "The game waits here if you only step away.";
				case ConfirmResign:
					title.text = "RESIGN THE GAME?";
					body.text = "Your opponent wins.";
				default:
					var won = g.winner();
					title.text = won < 0 ? "A DRAW" : won == match.side ? "YOU WIN" : "YOU LOSE";
					var n = (g.moves.length + 1) >> 1;
					body.text = '${g.reason()} after $n ${n == 1 ? "move" : "moves"}.\n${g.result()}';
			}
			drawPanel(cx, 310, 20);
			row.layout(cx, body.y + body.textHeight + 10);
		}

		hints.show(hintsFor(), w / 2, 341);
		note.visible = noteLeft > 0 && page == Playing;
		note.setPosition(Math.round(cx - note.textWidth / 2), 318);
		TableKit.fitStrip(noteBack, note, cx);
	}

	/** The panel, sized for its text and `below` more grid units, a little above the middle. **/
	function drawPanel(cx:Float, least:Float, below:Float):Void {
		body.textAlign = Center;
		body.maxWidth = null;
		var pw = Math.max(least, Math.max(title.textWidth, body.textWidth) + 32), ph = 46 + body.textHeight + below, top = Math.round(160 - ph / 2);
		TableKit.panel(panel, cx - pw / 2, top, pw, ph, .93);
		title.setPosition(Math.round(cx - title.textWidth / 2), top + 8);
		body.maxWidth = pw - 24;
		body.setPosition(Math.round(cx - body.maxWidth / 2), top + 25);
	}

	/** What the setup panel says about the game on the board. **/
	function describeGame():String {
		var g = board().game;
		if (g.over) return 'The last game:\n${g.reason()}, ${g.result()}.\nThe board is free.';
		var me = match.side == 0 ? "White" : "Black";
		if (g.moves.length == 0) return 'A new game is set up. You\'re $me.';
		var last = g.written[g.written.length - 1], mine = g.side == match.side;
		return 'A game stands on the board.\nYou\'re $me, at move ${g.position.number}. ${mine ? "Your opponent" : "You"} played $last.';
	}

	function hintsFor():Array<{glyph:Null<ButtonGlyph.GlyphAction>, label:String}> {
		var pad = InputMode.usingPad, move = pad ? "D-pad: move" : "Arrows: move";
		return switch page {
			case Setup: [{glyph: Confirm, label: "Choose"}, {glyph: null, label: pad ? "D-pad left/right: opponent" : "Left/right: opponent"}, {glyph: Back, label: raised > 0 ? "Back" : "Step away"}];
			case Playing if (board().game.over): [{glyph: Confirm, label: "Result"}, {glyph: Back, label: "Step away"}];
			case Playing if (picked >= 0): [{glyph: null, label: move}, {glyph: Confirm, label: "Put down"}, {glyph: Back, label: "Put back"}];
			case Playing: [{glyph: null, label: move}, {glyph: Confirm, label: "Pick up"}, {glyph: Alt, label: "Draw or resign"}, {glyph: Back, label: "Step away"}];
			default: [{glyph: Confirm, label: "Choose"}, {glyph: Back, label: "Back"}];
		}
	}

	function drawSheet(w:Int):Void {
		var g = board().game, x = w - SHEET - 6., y = 8., me = match.side, them = 1 - me;
		TableKit.panel(sheet, x, y, SHEET, 326, .84);
		function rule(at:Float) {
			sheet.beginFill(TableKit.BRASS, .5);
			sheet.drawRect(x + 6, Math.round(at), SHEET - 11, 1);
			sheet.endFill();
		}
		/** Who plays which side, over (or under) the men they've taken. **/
		function side(of:Int, name:String, under:String, top:Float) {
			icon(Position.KING | of << 3, x + 5, top);
			text(name, x + 20, top, TableKit.GOLD);
			text(under, x + 20, top + 13, TableKit.DIM);
			var taken = g.taken[1 - of].copy();
			taken.sort((a, b) -> b - a);
			// Fifteen at the most, in rows that hold eight.
			for (i in 0...taken.length) icon(taken[i], x + 6 + (i & 7) * 14, top + 28 + (i >> 3) * 13);
		}
		side(them, match.name, '${match.foe.strength.name}, ${them == 0 ? "White" : "Black"}', y + 6);
		rule(y + 62);
		var rowsShown = 8, pairs = [], from = 0;
		while (from < g.written.length) {
			// A game that didn't start with White's move has a gap there.
			var white = from == 0 && g.firstSide == 1 ? "..." : g.written[from++], black = from < g.written.length ? g.written[from++] : "";
			pairs.push([white, black]);
		}
		for (i in 0...rowsShown) {
			var n = Std.int(Math.max(0, pairs.length - rowsShown)) + i, at = y + 66 + i * 14;
			if (n >= pairs.length) break;
			var last = n == pairs.length - 1;
			text((n + g.firstNumber) + ".", x + 24, at, TableKit.DIM, 2);
			text(pairs[n][0], x + WHITE_MOVES, at, last && pairs[n][1] == "" ? TableKit.GOLD : TableKit.CREAM);
			text(pairs[n][1], x + BLACK_MOVES, at, last ? TableKit.GOLD : TableKit.CREAM);
		}
		rule(y + 182);
		side(me, "You", me == 0 ? "White" : "Black", y + 187);
		rule(y + 243);
		var state = g.over ? g.result() : offered ? "Considering a draw" : g.side == me ? g.position.inCheck() ? "You're in check" : "Your move" : g.position.inCheck() ? "Check. Thinking..." : "Thinking...";
		text(state, x + SHEET / 2, y + 247, g.side == me && g.position.inCheck() && !g.over ? TableKit.BAD : TableKit.CREAM, 1);
		// From above, a queen and a king look much alike.
		var man = cursor < 0 || page != Playing ? 0 : g.position.board[cursor];
		if (cursor >= 0 && page == Playing) text(man == 0 ? Position.name(cursor) : '${MEN[Position.typeOf(man)]} on ${Position.name(cursor)}', x + SHEET / 2, y + 260, TableKit.DIM, 1);
		asides.set([g.over ? "Result" : "Draw or resign", "Step away"]);
		asides.selected = -1;
		asides.layout(x + SHEET / 2, y + 279, 100);
	}

	#if devtools
	/** For checks from outside (crownDebug.chess): what's going on, and where on the 640-wide layout grid a square is seen. **/
	public function report():Dynamic {
		if (match == null) return {page: Std.string(page)};
		var g = board().game;
		return {page: Std.string(page), raised: raised, side: match.side, strength: match.foe.strength.name, fen: g.position.fen(), moves: g.written.join(" "), result: g.result(), reason: g.reason(),
			settled: board().settled(), cursor: cursor < 0 ? "" : Position.name(cursor), picked: picked < 0 ? "" : Position.name(picked), waited: waited, offered: offered};
	}

	/** The moves the player could make now, as pairs of squares. **/
	public function legal():Array<Array<String>>
		return page != Playing || raised < 1 || !myTurn() || !board().settled() ? [] : [for (m in board().game.legal) [Position.name(m.from), Position.name(m.to)]];

	/** The opponent the setup panel shows. **/
	public function pending():String return ChessPlayer.STRENGTHS[strength].name;

	public function whereIs(square:String, w:Int):{x:Float, y:Float} {
		var at = board().placeOf(Position.named(square)), p = camera.project(at.x, at.y, board().floor, w, 360, false);
		return {x: p.x, y: p.y};
	}

	public function whatIsAt(x:Float, y:Float, w:Int):String {
		var s = squareAt(x / w * 2 - 1, 1 - y / 360 * 2);
		return s < 0 ? "" : Position.name(s);
	}

	/** Sets a position up on the board, or plays a move given in algebraic notation. **/
	public function set(fen:String):Void {
		board().begin(fen);
		board().game.names = match.side == 0 ? ["You", match.name] : [match.name, "You"];
	}
	public function move(san:String):Bool {
		var m = games.chess.Notation.read(board().game.position, san);
		if (m == Move.NONE) return false;
		board().play(m);
		return true;
	}
	#end
}
