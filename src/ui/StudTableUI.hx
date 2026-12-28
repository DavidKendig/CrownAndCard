// SPDX-License-Identifier: AGPL-3.0-or-later
package ui;

import cards.Card;
import games.poker.HandEval;
import games.poker.PokerAi.PokerStyle;
import games.poker.PokerTable;
import games.poker.StudAi;
import games.poker.StudTable;
import ui.ButtonGlyph;
import ui.TableKit;

/** Something the player can do on their turn: the button and what it does. **/
private typedef Move = {label:String, action:Action};

/**
	Seated seven-card stud (§6.4): fixed limit, four-handed, against the
	Hold'em table's players. The player buys in from their purse and cashes
	out when they leave.

	The table settles a round the moment it's over (§7.7); this screen then
	deals the cards out, turns the hands over one by one and only at the end
	moves the pot, so nothing on it tells the result early.
**/
class StudTableUI extends WagerScreen {
	public static final NAMES = ["You", "Deacon Crane", "Colonel Blythe", "Valentine Crake"];

	public static inline var BUY_IN = 100;

	/** The least a seat may sit down with, as at the other poker tables. **/
	static inline var LEAST = 10;

	/** With less than this the player may buy more chips between hands: a hand played to the end costs 33 without a raise. **/
	static inline var LOW = 40;

	/** Seconds between house players' turns, cards, and hands shown. **/
	static inline var TURN = .8;

	static inline var FIRST_CARDS = .12;
	static inline var CARD = .3;
	static inline var SHOW = .9;

	/** How long a card is in the air. **/
	static inline var FLIGHT = .18;

	/** How much faster the rest of a hand goes once the player has folded and skips it. **/
	static inline var RUSH = 6;

	static final STREETS = ["Third", "Fourth", "Fifth", "Sixth", "Seventh"];

	/** The Deacon is patient, the Colonel bold and Crake needling, as at the Hold'em table (§8.1). **/
	static final STYLES:Array<PokerStyle> = [null, {looseness: .3, aggression: .35}, {looseness: .7, aggression: .7}, {looseness: .5, aggression: .8}];

	final outcome:rng.IRng;
	final aiRng:rng.IRng;
	final table = new StudTable(NAMES, [0, BUY_IN, BUY_IN, BUY_IN]);
	final gold = h2d.Tile.fromColor(TableKit.GOLD, CardFaces.W + 2, CardFaces.H + 2);
	var seated = false;
	var wait = 0.0;
	var rush = false;

	/** How many of the table's dealt cards have left the deck on screen, and how long the last one has flown. **/
	var shown = 0;

	var flown = 0.0;

	/** How many hands have been turned over at the showdown, and the five cards that count in each seat's. **/
	var opened = 0;

	var best:Array<Array<Card>> = [];

	/** The pot has been paid out on screen. **/
	var settled = false;

	/** Each seat's chips in front of it and what it did last, until the next street is dealt. **/
	var bets = [0, 0, 0, 0];

	var said = ["", "", "", ""];
	var note = "";

	/** Which decision the choices were last laid out for, or "" to lay them out again. **/
	var decision = "";

	public function new(parent:h2d.Object, faces:CardFaces, wallet:core.Wallet, outcome:rng.IRng, aiRng:rng.IRng) {
		super(parent, faces, "stud", wallet);
		this.outcome = outcome;
		this.aiRng = aiRng;
	}

	override public function status():String
		return 'stud hand ${table.handNumber} ${table.phase} street ${table.street} stack ${table.seats[0].stack} purse ${wallet.sovereigns}';

	override public function sit():Void {
		seated = false;
		confirmLeave = false;
		note = "";
		if (wallet.sovereigns >= LEAST) buy();
	}

	/** Moves chips from the purse to the table, up to a full buy-in, and deals. **/
	function buy():Void {
		var me = table.seats[0], amount = Std.int(Math.min(BUY_IN - me.stack, wallet.sovereigns));
		wallet.sovereigns -= amount;
		table.setStack(0, me.stack + amount);
		seated = true;
		deal();
	}

	function deal():Void {
		note = "";
		for (i in 1...NAMES.length) if (table.seats[i].stack < LEAST) {
			table.setStack(i, BUY_IN);
			note = '${NAMES[i]} buys back in.';
		}
		table.startHand(outcome);
		shown = opened = 0;
		settled = rush = false;
		wait = .4;
		clearBets();
	}

	function clearBets():Void {
		for (i in 0...bets.length) {
			bets[i] = 0;
			said[i] = "";
		}
	}

	override function leave():Void {
		if (seated) {
			table.forfeit(0);
			// The others finish the hand at once.
			while (table.phase == Betting) table.act(table.toAct, StudAi.decide(table.view(table.toAct), aiRng, STYLES[table.toAct]));
			wallet.sovereigns += table.seats[0].stack;
			table.setStack(0, 0);
			seated = false;
		}
		super.leave();
	}

	override public function update(w:Int, dt:Float, input:MenuInput):Void {
		var cx = w / 2, me = table.seats[0];
		begin(w);
		header(w, 'Ante ${StudTable.ANTE}  ·  Bring-in ${StudTable.BRING_IN}  ·  Bets ${StudTable.SMALL_BET} and ${StudTable.BIG_BET}');
		if (seated && !confirmLeave) advance(dt);
		drawTable(w);
		var warning = table.phase == Betting ? 'You\'ll fold this hand and cash out ${me.stack} Sovereign${me.stack == 1 ? "" : "s"}.' : "You'll miss the end of this hand. What it wins you goes to your purse.";
		if (leaveCheck(input, seated && !settled && me.live, warning)) decision = "";
		else {
			if (!seated) sitDown(input);
			else if (settled) handOver(input);
			else if (myTurn()) myMove(cx, input);
			else if (me.folded && !rush) {
				if (offer(["Skip ahead"], input) != null) rush = true;
			} else picked = null; // a click on a button that has just gone isn't the next turn's
		}
		end(cx, 303);
	}

	/** Without enough for the smallest buy-in: the marker, or the way out. **/
	function sitDown(input:MenuInput):Void {
		if (broke(LEAST, input)) return;
		title = "BUY IN";
		body = 'Take a seat for ${Std.int(Math.min(BUY_IN, wallet.sovereigns))} Sovereigns?';
		switch offer(["Buy in", "Leave table"], input) {
			case "Buy in": buy();
			case "Leave table": leave();
			default:
		}
	}

	inline function dealing():Bool return shown < table.dealt.length;

	inline function myTurn():Bool return !dealing() && table.phase == Betting && table.toAct == 0;

	/** Moves the hand on by itself: the next card, the next house player, the next hand shown. **/
	function advance(dt:Float):Void {
		if (rush) dt *= RUSH;
		flown += dt;
		wait -= dt;
		if (wait > 0 || settled || myTurn()) return;
		if (dealing()) {
			// The chips go to the middle before the next street comes.
			if (shown >= 3 * inHand()) clearBets();
			shown++;
			flown = 0;
			wait = shown < 3 * inHand() ? FIRST_CARDS : CARD;
			if (!dealing()) startStreet();
		} else if (table.phase == Betting) {
			var seat = table.toAct;
			act(seat, StudAi.decide(table.view(seat), aiRng, STYLES[seat]));
		} else if (opened < table.shows.length) {
			clearBets();
			var seat = table.shows[opened++];
			best[seat] = HandEval.best(table.seats[seat].cards);
			note = '${NAMES[seat]} ${seat == 0 ? "show" : "shows"} ${article(lower(HandEval.describe(table.scores[seat])))}.';
			wait = SHOW;
		} else {
			settled = true;
			clearBets();
		}
	}

	/** How many hands were dealt. **/
	function inHand():Int return Lambda.count(table.seats, s -> !s.sittingOut);

	/** Says who opens and why, once a street's cards lie on the table. **/
	function startStreet():Void {
		wait = TURN;
		if (table.phase != Betting) {
			note = "No more betting.";
			return;
		}
		var i = table.toAct, you = i == 0;
		if (table.street > 3) {
			var hand = lower(HandEval.describe(HandEval.value(table.up(i))));
			note = i == table.highest() ? '${NAMES[i]} ${you ? "act" : "acts"} first with ${article(hand)} showing.' : '${NAMES[i]} ${you ? "act" : "acts"} first.';
		} else if (i == table.bringIn) note = '${NAMES[i]} ${you ? "have" : "has"} the low card, ${CardGameScreen.cardName(table.seats[i].cards[2])}.';
		else note = '${NAMES[i]} ${you ? "open" : "opens"}: the low card is all in.';
	}

	static function lower(hand:String):String return hand.charAt(0).toLowerCase() + hand.substr(1);

	/** "a pair of 9s", "an ace-high flush"; hands like "three 4s" and "ace high" take none. **/
	static function article(hand:String):String {
		var needs = StringTools.startsWith(hand, "pair") || hand.indexOf("-high") > 0 || hand == "royal flush";
		return !needs ? hand : (StringTools.startsWith(hand, "ace") || StringTools.startsWith(hand, "8") ? "an " : "a ") + hand;
	}

	/** Makes a seat's play and keeps what the table says and shows about it. **/
	function act(seat:Int, action:Action):Void {
		var s = table.seats[seat], l = table.legal(seat), before = table.currentBet, street = table.street, all = s.bet + s.stack;
		switch action {
			case Call: bets[seat] = s.bet + l.toCall;
			case RaiseTo(n): bets[seat] = n;
			default:
		}
		var allIn = bets[seat] == all && !action.match(Fold | Check);
		var plays = switch action {
			case Fold: ["fold", ""];
			case Check: ["check", ""];
			case Call: l.canFold ? ["call", '${l.toCall}'] : ["bring", 'it in for ${l.toCall}'];
			case RaiseTo(n): [street == 3 && before == StudTable.BRING_IN ? "complete" : before == 0 ? "bet" : "raise", before == 0 ? '$n' : 'to $n'];
		}
		var verb = seat == 0 ? plays[0] : plays[0] + "s", what = plays[1] == "" ? "" : " " + plays[1];
		note = '${NAMES[seat]} $verb$what' + (allIn ? ", all in." : ".");
		said[seat] = allIn ? "all in" : plays[0] == "bring" ? "brings in" : plays[0] + "s";
		table.act(seat, action);
		wait = TURN;
	}

	/** What the player may do now, the way the buttons say it. **/
	function moves():Array<Move> {
		var me = table.seats[0], l = table.legal(0), all = me.bet + me.stack, out:Array<Move> = [];
		if (l.canFold && !l.canCheck) out.push({label: "Fold", action: Fold});
		if (l.canCheck) out.push({label: "Check", action: Check});
		else out.push({label: (l.canFold ? "Call " : "Bring in ") + l.toCall + (l.toCall == me.stack ? " (all in)" : ""), action: Call});
		for (to in l.raises) {
			var how = table.street == 3 && table.currentBet == StudTable.BRING_IN ? "Complete to" : table.currentBet == 0 ? "Bet" : "Raise to";
			out.push({label: '$how $to' + (to == all ? " (all in)" : ""), action: RaiseTo(to)});
		}
		return out;
	}

	function myMove(cx:Float, input:MenuInput):Void {
		var all = moves(), labels = [for (m in all) m.label];
		var key = '${table.handNumber}/${table.street}/${table.currentBet}';
		if (key != decision) {
			// Start on the quiet choice, never on Fold.
			decision = key;
			choices.set(labels);
			choices.selected = labels[0] == "Fold" ? 1 : 0;
		}
		var l = table.legal(0), tip = "";
		if (!l.canFold) tip = "The low card opens: bring it in for the least, or complete the bet.";
		else if (table.street == 4 && l.raises.length > 1) tip = "An open pair lets anyone bet or raise the big bet.";
		if (tip != "") label(tip, cx, 179, TableKit.DIM, 1);
		var p = labels.indexOf(offer(labels, input));
		if (p >= 0) act(0, all[p].action);
	}

	/** The hand's result stays in view while the player goes on, buys chips or takes a marker for them. **/
	function handOver(input:MenuInput):Void {
		var stack = table.seats[0].stack, more = Std.int(Math.min(BUY_IN - stack, wallet.sovereigns));
		var marker = 'Accept Pemberton\'s marker of ${core.Wallet.MARKER_ADVANCE}';
		var opts = [];
		if (stack > 0) {
			opts.push("Next hand");
			if (stack < LOW && more > 0) opts.push('Buy $more more');
		} else opts.push(more < LEAST ? marker : 'Buy in for $more');
		opts.push("Leave table");
		var p = offer(opts, input);
		if (p == "Next hand") deal();
		else if (p == "Leave table") leave();
		else if (p == marker) wallet.takeMarker();
		else if (p != null) buy();
	}

	// --- Drawing ---------------------------------------------------------------------

	/** Cards of `seat` that lie on the table by now. **/
	function onTable(seat:Int):Int {
		var n = 0;
		for (k in 0...shown) if (table.dealt[k] == seat) n++;
		return n;
	}

	/** Whether `seat` has turned its hand over at the showdown. **/
	function isOpen(seat:Int):Bool {
		var turn = table.shows.indexOf(seat);
		return turn >= 0 && turn < opened;
	}

	/** Whether the pot on screen has gone to `seat`, all of it or a part. **/
	function hasWon(seat:Int):Bool return seated && settled && Lambda.exists(table.results, r -> r.seat == seat);

	/** A seat's chips as they stand on screen: winnings come at the end, unless the player left before it. **/
	function stack(seat:Int):Int {
		var n = table.seats[seat].stack;
		if (seated && !settled) for (r in table.results) if (r.seat == seat) n -= r.amount;
		return n;
	}

	function drawTable(w:Int):Void {
		var m = TableSurface.inset(w), cx = w / 2, gap = 6, col = Std.int((w - 2 * m - 2 * gap) / 3);
		for (i in 1...NAMES.length) drawOpponent(i, m + (i - 1) * (col + gap), 21, col);
		drawMine(cx);
		if (seated) drawMiddle(cx);
	}

	/** A dark place for a seat on the cloth, in gold when it's its turn or it takes a pot. **/
	function place(seat:Int, x:Float, y:Float, w:Float, h:Float):Int {
		var s = table.seats[seat], bright = hasWon(seat) || (seated && !dealing() && table.phase == Betting && table.toAct == seat);
		bg.beginFill(0x0A0408, .45);
		bg.lineStyle(1, bright ? TableKit.GOLD : 0x6E5A34, bright ? 1 : .5);
		bg.drawRect(Math.round(x) + .5, Math.round(y) + .5, w - 1, h - 1);
		bg.endFill();
		bg.lineStyle();
		return bright ? TableKit.GOLD : seated && (s.folded || s.sittingOut) ? TableKit.DIM : TableKit.CREAM;
	}

	/** Name and chips on a seat's top line. "(D)" deals: the cards go round from the seat after it. **/
	function nameLine(seat:Int, x:Float, y:Float, w:Float, color:Int):Void {
		label((seated && table.dealer == seat ? "(D) " : "") + NAMES[seat], x, y, color);
		label('${stack(seat)}', x + w, y, color, 2);
	}

	function drawOpponent(seat:Int, x:Float, y:Float, w:Int):Void {
		var s = table.seats[seat], color = place(seat, x, y, w, 98);
		nameLine(seat, x + 5, y + 2, w - 10, color);
		if (!seated) return;
		var step = Math.min(CardFaces.W + 2, Std.int((w - 10 - CardFaces.W) / 6)), left = x + (w - 6 * step - CardFaces.W) / 2;
		drawHand(seat, left, y + 17, step, 5);
		var line = y + 82;
		if (isOpen(seat)) handName(seat, x + w / 2, line, w - 8, color);
		else {
			chips(bets[seat], x + 13, line + 6);
			label(s.sittingOut ? "sitting out" : s.folded ? "folded" : said[seat] == "" && s.allIn ? "all in" : said[seat], x + w - 5, line, color, 2);
		}
	}

	/** A shown hand by name, or just its kind where the column is too narrow for the ranks. **/
	function handName(seat:Int, x:Float, y:Float, room:Float, color:Int):Void {
		var score = table.scores[seat], t = label(HandEval.describe(score), x, y, color, 1);
		if (t.textWidth <= room) return;
		t.text = HandEval.NAMES[HandEval.category(score)];
		t.x = Math.round(x - t.textWidth / 2);
	}

	/** The seven places of the player's hand, the down cards marked. **/
	function drawMine(cx:Float):Void {
		var step = CardFaces.W + 4, w = 7 * step + 6, x = cx - w / 2, y = 199, left = x + 5;
		var color = place(0, x, y, w, 97), n = seated ? onTable(0) : 0, me = table.seats[0];
		if (!seated) {
			label(NAMES[0], x + 5, y + 2, color);
			return;
		}
		nameLine(0, x + 5, y + 2, 66, color);
		chips(bets[0], x + 95, y + 8);
		var hand = me.folded ? "folded" : n < 3 ? "" : HandEval.describe(HandEval.value(me.cards.slice(0, n)));
		label(hand, x + w - 5, y + 2, me.folded || settled ? color : TableKit.GOLD, 2);
		bg.lineStyle(1, 0x6E5A34, .6);
		for (k in n...7) bg.drawRect(Math.round(left + k * step) + .5, y + (StudTable.isUp(k) ? 17 : 21) + .5, CardFaces.W - 1, CardFaces.H - 1);
		bg.lineStyle();
		drawHand(0, left, y + 21, step, -4);
		if (me.folded || isOpen(0)) return;
		// Only the player sees these.
		if (n > 1) label("hidden", left + step - 2, y + 80, TableKit.DIM, 1);
		if (n > 6) label("hidden", left + 6 * step + CardFaces.W / 2, y + 80, TableKit.DIM, 1);
	}

	/** One hand, `step` apart. Up cards lie `out` lower, toward the middle of the table. A hand that folds leaves what it showed, and the player remembers their own. **/
	function drawHand(seat:Int, x:Float, y:Float, step:Float, out:Int):Void {
		var s = table.seats[seat], n = onTable(seat), open = isOpen(seat), won = hasWon(seat);
		for (k in 0...n) {
			var c = s.cards[k], up = StudTable.isUp(k), cardX = x + k * step, cardY = y + (up ? out : 0);
			if (s.folded && !up && seat != 0) continue;
			// The last card is still on its way from the middle.
			var part = shown > 0 && table.dealt[shown - 1] == seat && k == n - 1 ? flown / FLIGHT : 1;
			if (part < 1) {
				var fromX = screenW / 2 - CardFaces.W / 2, fromY = 130;
				card(faces.back(), fromX + (cardX - fromX) * part, fromY + (cardY - fromY) * part);
				continue;
			}
			var used = open && best[seat].indexOf(c) >= 0;
			if (used && won) card(gold, cardX - 1, cardY - 1);
			if (up || open) card(faces.face(c), cardX, cardY, s.folded || (open && !used));
			else {
				card(faces.back(), cardX, cardY, s.folded);
				if (seat == 0) card(peek(c), cardX, cardY, s.folded);
			}
		}
	}

	/** The upper part of a down card's face, as its owner sees it: the rest of the card keeps its back. **/
	function peek(c:Card):h2d.Tile {
		var texture = faces.face(c).getTexture(), part = 37 / CardFaces.H;
		var t = h2d.Tile.fromTexture(texture).sub(0, 0, texture.width, Math.round(texture.height * part));
		t.scaleToSize(CardFaces.W, 37);
		return t;
	}

	/** Between the hands: the pot and what's going on, then who won it and with what. **/
	function drawMiddle(cx:Float):Void {
		if (settled) {
			var lines = resultLines();
			for (i in 0...lines.length) label(lines[i], cx, 148 + i * 15, i == 0 || table.results.length > 1 && table.pots.length > 1 ? TableKit.GOLD : TableKit.CREAM, 1);
			return;
		}
		var street = 3;
		for (i in 0...NAMES.length) street = Std.int(Math.max(street, onTable(i)));
		var t = label((opened > 0 ? "Showdown" : '${STREETS[street - 3]} street') + '   ·   Pot ${table.pot}', cx, 148, TableKit.CREAM, 1);
		chips(table.pot, cx - t.textWidth / 2 - 14, 155, false);
		label(note, cx, 163, TableKit.GOLD, 1);
	}

	function resultLines():Array<String> {
		if (!table.showdown) {
			var r = table.results[0];
			return ['${NAMES[r.seat]} ${r.seat == 0 ? "win" : "wins"} ${r.amount}.', "Everyone else folded."];
		}
		function names(p:StudPot):String return [for (w in p.winners) NAMES[w.seat]].join(" and ");
		function hand(p:StudPot):String return article(lower(HandEval.describe(table.scores[p.winners[0].seat])));
		if (table.results.length == 1) {
			var r = table.results[0];
			return ['${NAMES[r.seat]} ${r.seat == 0 ? "win" : "wins"} ${r.amount}', 'with ${hand(table.pots[0])}.'];
		}
		if (table.pots.length == 1) return ['${names(table.pots[0])} split the pot of ${table.pot}', 'with ${hand(table.pots[0])}.'];
		return [for (i => p in table.pots) '${i == 0 ? "Main pot" : "Side pot"} ${p.amount}: ${names(p)}, with ${hand(p)}'];
	}
}
