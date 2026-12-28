// SPDX-License-Identifier: AGPL-3.0-or-later
package ui;

import games.threecard.ThreeCardHand;
import games.threecard.ThreeCardPoker;
import ui.ButtonGlyph;
import ui.TableKit;

/**
	Seated Three Card Poker (§6.4): the player alone against the dealer. The
	cards come out one at a time, a card each in turn; once the player has
	played or folded the dealer turns theirs over, and the chips move last.
**/
class ThreeCardPokerUI extends WagerScreen {
	public static final NAMES = ["You"];

	/** Nothing on a spot, or as WagerScreen's stakes. **/
	static final BETS = [0].concat(WagerScreen.STAKES);

	static inline var STEP_SECONDS = 0.3;

	// The deal and what follows it, in steps: six cards, a breath, the dealer's three turned over, a breath, the chips.
	static inline var DEALT = 6;
	static inline var TURNING = 8;
	static inline var SETTLED = 12;

	/** When Pemberton steps up to a player who has just lost the last of the purse. **/
	static inline var BROKE = 17;

	/** One spot's picture (chips/three-card-spots.png), in grid units. **/
	static inline var SPOT_W = 80;

	static inline var SPOT_H = 48;
	static inline var SPOTS_Y = 109;
	static inline var DEALER_Y = 28;
	static inline var PLAYER_Y = 174;

	/** The pay tables' width, and the hands on them by category. **/
	static inline var TABLE_W = 108;

	static final HANDS = ["", "Pair", "Flush", "Straight", "Three of a kind", "Straight flush"];

	// The bets the player sets, and the click areas for them: each has its spot, a minus and a plus.
	static inline var PAIR_PLUS = 0;
	static inline var ANTE = 1;
	static inline var PLAY = 2;
	static inline var LESS = 10;
	static inline var MORE = 20;

	static var spotTiles:Null<Array<h2d.Tile>>;

	final game:ThreeCardPoker;

	/** Places in `BETS` for Pair Plus and the ante. **/
	final bets = [0, 3];

	/** The bet that up and down change. **/
	var chosen = ANTE;

	/** How far the hand has been shown, in steps. **/
	var shown = 0.0;

	/** Why a bet couldn't be changed. **/
	var note = "";

	/** The last hand has been cleared away, so the spots show the bets for the next one. **/
	var cleared = true;

	public function new(parent:h2d.Object, faces:CardFaces, wallet:core.Wallet, outcome:rng.IRng) {
		super(parent, faces, "three-card-poker", wallet);
		game = new ThreeCardPoker(wallet, outcome);
		if (spotTiles == null)
			spotTiles = [for (i in 0...3) render.Resolution.tile(SPOT_W, SPOT_H, (w, h) -> {
				var sheet = hxd.Res.load("chips/three-card-spots.png").toImage().getPixels(), third = Std.int(sheet.width / 3);
				art.FoyerArt.resized(sheet.sub(i * third, 0, third, sheet.height), render.Palette.standard(), w, h);
			})];
	}

	override public function status():String return 'three-card-poker ${game.phase} purse ${wallet.sovereigns} hands ${game.handsPlayed}';

	override public function sit():Void {
		cleared = true;
		note = "";
		confirmLeave = false;
		choices.selected = 0;
	}

	override function leave():Void {
		game.leave();
		super.leave();
	}

	inline function bet(spot:Int):Int return BETS[bets[spot]];

	/** Brings the bets down to what the purse can cover, the larger one first, but never both to nothing. **/
	function clampBets():Void {
		while (bet(ANTE) * 2 + bet(PAIR_PLUS) > wallet.sovereigns) bets[bet(PAIR_PLUS) >= bet(ANTE) ? PAIR_PLUS : ANTE]--;
		if (bets[ANTE] + bets[PAIR_PLUS] == 0) bets[PAIR_PLUS] = 1;
	}

	/** Moves a bet a step up or down, as far as the purse and the table's limits let it. **/
	function change(spot:Int, by:Int):Void {
		chosen = spot;
		cleared = true;
		note = "";
		var before = bets[spot];
		bets[spot] = Std.int(Math.max(0, Math.min(BETS.length - 1, before + by)));
		if (game.canDeal(bet(ANTE), bet(PAIR_PLUS))) return;
		note = by < 0 ? "One bet has to stay down." : "Your purse has to cover the bets, and Play as well.";
		bets[spot] = before;
	}

	override public function update(w:Int, dt:Float, input:MenuInput):Void {
		var cx = w / 2;
		begin(w);
		header(w, "Bets 1-50 Sov");
		var last = game.phase == Over ? BROKE : DEALT;
		if (shown < last) shown = Math.min(last, shown + dt / STEP_SECONDS);
		if (game.phase == Over && shown >= SETTLED) game.collect();
		var between = game.phase == Betting || (game.phase == Over && shown >= SETTLED);
		if (between && wallet.sovereigns > 0) clampBets();
		drawTable(cx);
		if (!leaveCheck(input, game.phase == Deciding, "You'll fold and lose the ante."
			+ (game.pairPlus > 0 ? "\nPair Plus is still settled on your cards." : ""))) {
			if (between) {
				if (wallet.sovereigns > 0) betting(cx, input);
				else if (cleared || shown >= BROKE) broke(1, input);
			} else if (game.phase == Deciding && shown >= DEALT) deciding(cx, input);
			else takeClick();
		}
		end(cx);
	}

	function betting(cx:Float, input:MenuInput):Void {
		if (input.alt) chosen = chosen == ANTE ? PAIR_PLUS : ANTE;
		if (input.up) change(chosen, 1);
		if (input.down) change(chosen, -1);
		for (spot in [PAIR_PLUS, ANTE]) {
			hit(spot, spotX(cx, spot), SPOTS_Y, SPOT_W, SPOT_H);
			stepper(spot, cx + (spot == ANTE ? 72 : -72));
		}
		var c = takeClick();
		if (c >= MORE) change(c - MORE, 1);
		else if (c >= LESS) change(c - LESS, -1);
		else if (c >= 0) change(c, 1);
		switch offer(["Deal", "Leave table"], input) {
			case "Deal":
				if (game.canDeal(bet(ANTE), bet(PAIR_PLUS))) {
					game.deal(bet(ANTE), bet(PAIR_PLUS));
					shown = 0;
					cleared = false;
				}
			case "Leave table": leave();
			default:
		}
		hint(Confirm, "Choose");
		stakeHint(chosen == ANTE ? "ante" : "Pair Plus");
		hint(Alt, "Other bet");
	}

	/** "Ante  - 5 +", with the bet that up and down change in gold. **/
	function stepper(spot:Int, x:Float):Void {
		var y = 280, color = spot == chosen ? TableKit.GOLD : TableKit.DIM;
		label(spot == ANTE ? "Ante" : "Pair Plus", x - 10, y, color, 2);
		for (more in [false, true]) {
			var id = (more ? MORE : LESS) + spot, bx = more ? x + 46 : x;
			bg.lineStyle(1, hovered == id ? TableKit.GOLD : 0x6E5A34);
			bg.beginFill(hovered == id ? 0x3A2A10 : 0x0C1020, .9);
			bg.drawRect(Math.round(bx) + .5, y + .5, 15, 14);
			bg.endFill();
			bg.lineStyle();
			label(more ? "+" : "-", bx + 8, y, TableKit.CREAM, 1);
			hit(id, bx - 2, y - 2, 20, 19);
		}
		label('${bet(spot)}', x + 31, y, color, 1);
	}

	function deciding(cx:Float, input:MenuInput):Void {
		takeClick();
		label("Play with Q-6-4 or better, and fold the rest.", cx, 281, TableKit.DIM, 1);
		switch offer(['Play ${game.ante}', "Fold"], input) {
			case null:
			case "Fold": game.fold();
			default: game.playOn();
		}
	}

	static function spotX(cx:Float, spot:Int):Float return cx - SPOT_W * 1.5 + spot * SPOT_W;

	function drawTable(cx:Float):Void {
		var out = cleared ? 0 : shown, over = !cleared && game.phase == Over;
		// The cards: the player's face up as they come, the dealer's turned over at the end.
		for (i in 0...3) {
			var x = cx - 66 + i * 46;
			if (out > i * 2) card(faces.face(game.player[i]), x, PLAYER_Y) else box(x, PLAYER_Y);
			if (out > i * 2 + 1) card(over && out > TURNING + i ? faces.face(game.dealer[i]) : faces.back(), x, DEALER_Y) else box(x, DEALER_Y);
		}
		if (out >= DEALT) label(ThreeCardHand.describe(game.playerScore), cx, PLAYER_Y + 58, TableKit.CREAM, 1);
		label("Dealer", cx + 78, DEALER_Y + 8, TableKit.DIM);
		if (over && out >= TURNING + 3) {
			var hand = ThreeCardHand.describe(game.dealerScore), line = label(hand, cx + 78, DEALER_Y + 21);
			// On a narrow screen the longest names would run into the corner's ornament, so they take two lines.
			var cut = hand.lastIndexOf(" ", 16);
			if (line.x + line.textWidth > screenW - TableSurface.inset(screenW) - 40) line.text = hand.substr(0, cut) + "\n" + hand.substr(cut + 1);
			if (!ThreeCardHand.qualifies(game.dealerScore)) label("Doesn't qualify", cx + 78, DEALER_Y + 34, TableKit.DIM);
		}
		var paid = over && shown >= SETTLED;
		spot(cx, PAIR_PLUS, cleared ? bet(PAIR_PLUS) : game.pairPlus, game.pairPlusBack, paid);
		spot(cx, ANTE, cleared ? bet(ANTE) : game.ante, game.anteBack, paid, game.bonus);
		spot(cx, PLAY, cleared ? 0 : game.play, game.playBack, paid);
		label(paid ? resultText() : cleared ? note : "", cx, 260, TableKit.GOLD, 1);
		var side = Math.max(TableSurface.inset(screenW) + 8, cx - 260), mine = paid || (!cleared && out >= DEALT) ? ThreeCardHand.category(game.playerScore) : -1;
		payTable("Pair Plus", ThreeCardPoker.PAIR_PLUS, ThreeCardPoker.PAIR_PLUS_EDGE, side, game.pairPlus > 0 ? mine : -1);
		payTable("Ante bonus", ThreeCardPoker.ANTE_BONUS, ThreeCardPoker.ANTE_EDGE, screenW - side - TABLE_W, game.ante > 0 && !game.folded ? mine : -1);
	}

	/** Where a card goes. **/
	function box(x:Float, y:Float):Void {
		bg.lineStyle(1, 0x8A6A34, .8);
		bg.drawRect(Math.round(x) - .5, y - .5, CardFaces.W + 1, CardFaces.H + 1);
		bg.lineStyle();
	}

	/**
		One bet: its chips while the hand runs, and what became of them once it's paid. The ante's `bonus` comes
		whatever became of the ante, so a lost or returned ante still says so.
	**/
	function spot(cx:Float, which:Int, amount:Int, back:Int, paid:Bool, bonus = 0):Void {
		var x = spotX(cx, which), mid = x + SPOT_W / 2;
		card(spotTiles[which], x, SPOTS_Y);
		if (amount == 0) return;
		// With the ante gone, its bonus is only named under the spot: chips there would look like the ante.
		var lying = !paid ? amount : back > 0 ? back + bonus : 0;
		// The stack and the sum beside it, centered together.
		chips(lying, mid - 2 - 3 * '$lying'.length, SPOTS_Y + 32);
		if (!paid) return;
		var net = back - amount;
		label(net > 0 ? 'Won ${net + bonus}' : net < 0 ? 'Lost ${-net}' : bonus > 0 ? 'Push, bonus $bonus' : "Push", mid, back > 0 ? SPOTS_Y + 48 : SPOTS_Y + 25, net > 0 ? TableKit.GOOD : net == 0 ? TableKit.CREAM : TableKit.BAD, 1);
		if (net < 0 && bonus > 0) label('Bonus $bonus', mid, SPOTS_Y + 48, TableKit.GOOD, 1);
	}

	/** A bet's odds on its placard, best hand first, with the hand the player holds lit. **/
	function payTable(name:String, odds:Array<Int>, edge:Float, x:Float, held:Int):Void {
		var y = 164.0;
		label('$name (to 1)', x + TABLE_W / 2, y, TableKit.GOLD, 1);
		var category = odds.length - 1;
		while (category > 0) {
			if (odds[category] > 0) {
				y += 13;
				if (category == held) {
					bg.beginFill(0xB07A28, .8);
					bg.drawRect(Math.round(x) - 4, y + 1, TABLE_W + 8, 13);
					bg.endFill();
				}
				label(HANDS[category], x, y);
				label('${odds[category]}', x + TABLE_W, y, TableKit.CREAM, 2);
			}
			category--;
		}
		if (odds == ThreeCardPoker.ANTE_BONUS) {
			label("Dealer needs", x + TABLE_W / 2, y + 16, TableKit.DIM, 1);
			label("queen high", x + TABLE_W / 2, y + 28, TableKit.DIM, 1);
			y += 26;
		}
		label('House edge ${Math.round(edge * 1000) / 10}%', x + TABLE_W / 2, y + 16, TableKit.DIM, 1);
	}

	function resultText():String {
		var net = game.returned - game.staked;
		var head = game.folded ? "You fold." : "";
		if (game.play > 0) {
			var mine = game.playerScore, theirs = game.dealerScore;
			head = !ThreeCardHand.qualifies(theirs) ? "The dealer can't play: the ante pays." : mine > theirs ? "You beat the dealer." : mine < theirs ? "The dealer wins." : "A tie: your bets come back.";
			if (game.bonus > 0) head += ' Bonus ${game.bonus}.';
		}
		return StringTools.ltrim('$head ' + (net > 0 ? 'You win $net.' : net < 0 ? 'You lose ${-net}.' : "All square."));
	}
}
