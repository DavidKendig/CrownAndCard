// SPDX-License-Identifier: AGPL-3.0-or-later
package games.threecard;

import cards.Card;
import cards.Deck;
import games.PlayLog;

enum abstract Phase(String) to String {
	/** No hand yet: bets can go down. **/
	var Betting = "betting";

	/** The player has seen their cards: play or fold. **/
	var Deciding = "deciding";

	/** The hand is settled; `owed` lies on the table until it's collected. **/
	var Over = "over";
}

/**
	Three Card Poker against the dealer (§6.4), a fresh 52-card deck a hand.

	- **Ante:** after seeing their three cards the player folds and loses it,
	  or puts as much again on Play. The dealer plays with queen high or
	  better. If the dealer can't, the ante pays 1:1 and Play comes back;
	  otherwise the better hand takes both at 1:1 and a tie returns both.
	- **Ante bonus:** a straight or better pays its bonus whatever the dealer
	  holds, as long as the player didn't fold.
	- **Pair Plus:** a bet on the player's own cards, with the ante or without
	  it. It's settled on those cards even if the ante is folded.

	The deck is shuffled before the first card, so every card is fixed then
	(§7.7). Bets leave the wallet when they're made, and what the table owes
	goes back with `collect`, once the screen has shown the hand.
**/
class ThreeCardPoker {
	public static inline var MAX_BET = 50;

	/** What the bonus pays to 1 on the ante, by hand category. **/
	public static final ANTE_BONUS = [0, 0, 0, 1, 4, 5];

	/** What Pair Plus pays to 1, by hand category; 0 loses. **/
	public static final PAIR_PLUS = [0, 1, 4, 6, 30, 40];

	/** The house's exact share of the ante when the player plays Q-6-4 and better, and of Pair Plus (ThreeCardPokerTest). **/
	public static inline var ANTE_EDGE = .0337;

	public static inline var PAIR_PLUS_EDGE = .0232;

	public var phase(default, null):Phase = Betting;
	public var player(default, null):Array<Card> = [];
	public var dealer(default, null):Array<Card> = [];
	public var folded(default, null) = false;

	/** The bets on the table. **/
	public var ante(default, null) = 0;

	public var play(default, null) = 0;
	public var pairPlus(default, null) = 0;

	/** What each bet brought back, the bet itself included. **/
	public var anteBack(default, null) = 0;

	public var playBack(default, null) = 0;
	public var pairPlusBack(default, null) = 0;
	public var bonus(default, null) = 0;

	/** Chips the table still has to hand over. **/
	public var owed(default, null) = 0;

	public var handsPlayed(default, null) = 0;

	final wallet:core.Wallet;
	final rng:rng.IRng;

	public function new(wallet:core.Wallet, rng:rng.IRng) {
		this.wallet = wallet;
		this.rng = rng;
	}

	public var playerScore(get, never):Int;

	inline function get_playerScore():Int return ThreeCardHand.score(player);

	public var dealerScore(get, never):Int;

	inline function get_dealerScore():Int return ThreeCardHand.score(dealer);

	/** Everything staked on this hand. **/
	public var staked(get, never):Int;

	inline function get_staked():Int return ante + play + pairPlus;

	/** Everything the hand brought back. **/
	public var returned(get, never):Int;

	inline function get_returned():Int return anteBack + playBack + pairPlusBack + bonus;

	/** Whether these bets can go down now. An ante needs as much again in the purse, so nobody has to fold for want of chips. **/
	public function canDeal(ante:Int, pairPlus:Int):Bool {
		return phase != Deciding && ante >= 0 && pairPlus >= 0 && ante <= MAX_BET && pairPlus <= MAX_BET && ante + pairPlus > 0
			&& ante * 2 + pairPlus <= wallet.sovereigns + owed;
	}

	public function deal(ante:Int, pairPlus:Int):Void {
		if (!canDeal(ante, pairPlus)) throw 'Can\'t bet $ante and $pairPlus now ($phase, purse ${wallet.sovereigns})';
		collect();
		this.ante = ante;
		this.pairPlus = pairPlus;
		play = anteBack = playBack = pairPlusBack = bonus = 0;
		folded = false;
		wallet.sovereigns -= ante + pairPlus;
		var deck = Deck.standard();
		rng.shuffle(deck);
		// A card each in turn, the player first.
		player = [deck[0], deck[2], deck[4]];
		dealer = [deck[1], deck[3], deck[5]];
		handsPlayed++;
		var bets = [];
		if (ante > 0) bets.push('$ante on the ante');
		if (pairPlus > 0) bets.push('$pairPlus on Pair Plus');
		PlayLog.play(0, 'bets ${bets.join(" and ")}: dealt ${PlayLog.cards(player)} (${ThreeCardHand.describe(playerScore)})');
		phase = Deciding;
		// Pair Plus alone leaves nothing to decide.
		if (ante == 0) settle();
	}

	/** Matches the ante and takes on the dealer. **/
	public function playOn():Void {
		if (phase != Deciding) throw 'Nothing to play now ($phase)';
		wallet.sovereigns -= ante;
		play = ante;
		PlayLog.play(0, 'plays $play');
		settle();
	}

	/** Gives up the ante. **/
	public function fold():Void {
		if (phase != Deciding) throw 'Nothing to fold now ($phase)';
		folded = true;
		PlayLog.play(0, "folds");
		settle();
	}

	/** Takes what the table owes into the purse. **/
	public function collect():Void {
		wallet.sovereigns += owed;
		owed = 0;
	}

	/** The player gets up: a hand still in play is folded, and what's owed comes along. **/
	public function leave():Void {
		if (phase == Deciding) fold();
		collect();
		phase = Betting;
	}

	function settle():Void {
		var mine = playerScore, theirs = dealerScore, category = ThreeCardHand.category(mine);
		if (play > 0) {
			bonus = ante * ANTE_BONUS[category];
			if (!ThreeCardHand.qualifies(theirs)) {
				anteBack = ante * 2;
				playBack = play;
			} else if (mine >= theirs) {
				anteBack = mine > theirs ? ante * 2 : ante;
				playBack = mine > theirs ? play * 2 : play;
			}
		}
		if (PAIR_PLUS[category] > 0) pairPlusBack = pairPlus * (PAIR_PLUS[category] + 1);
		owed = returned;
		phase = Over;
		PlayLog.by("Dealer", 'shows ${PlayLog.cards(dealer)}: ${ThreeCardHand.describe(theirs)}' + (ThreeCardHand.qualifies(theirs) ? "" : ", which doesn't qualify"));
		PlayLog.play(0, owed > staked ? 'wins ${owed - staked}' : owed < staked ? 'loses ${staked - owed}' : "comes out even");
	}
}
