// SPDX-License-Identifier: AGPL-3.0-or-later
package games.videopoker;

import cards.Card;
import cards.Deck;
import games.PlayLog;
import games.poker.HandEval;

enum abstract Phase(String) to String {
	/** Waiting for coins. **/
	var Idle = "idle";

	/** Five cards are up: choose which to hold, then draw. **/
	var Holding = "holding";

	/** The hand is settled; `owed` waits in the machine until it's collected. **/
	var Over = "over";
}

/** What a finished hand is worth to the machine, from the bottom of the pay table up. **/
enum abstract Pay(Int) to Int {
	var Nothing = 0;
	var JacksOrBetter = 1;
	var TwoPair = 2;
	var ThreeOfAKind = 3;
	var Straight = 4;
	var Flush = 5;
	var FullHouse = 6;
	var FourOfAKind = 7;
	var StraightFlush = 8;
	var RoyalFlush = 9;

	public static final NAMES = [
		"Nothing", "Jacks or better", "Two pair", "Three of a kind", "Straight", "Flush", "Full house", "Four of a kind", "Straight flush", "Royal flush"
	];

	public var name(get, never):String;

	inline function get_name():String return NAMES[this];

	/** The category of a five-card hand. A pair below jacks is nothing. **/
	public static function of(hand:Array<Card>):Pay {
		var score = HandEval.score(hand);
		// The first of the ranks that decide it: the pair, or the high card of a straight.
		var top = score >> 16 & 15;
		return switch HandEval.category(score) {
			case HandEval.PAIR: top >= Card.JACK ? JacksOrBetter : Nothing;
			case HandEval.TWO_PAIR: TwoPair;
			case HandEval.TRIPS: ThreeOfAKind;
			case HandEval.STRAIGHT: Straight;
			case HandEval.FLUSH: Flush;
			case HandEval.FULL_HOUSE: FullHouse;
			case HandEval.QUADS: FourOfAKind;
			case HandEval.STRAIGHT_FLUSH: top == Card.ACE ? RoyalFlush : StraightFlush;
			default: Nothing;
		}
	}

	/** What it pays for `coins` coins, in coins. The bet is already in the machine, so jacks or better only gives it back. **/
	public function coins(coins:Int):Int return coins * (abstract == RoyalFlush && coins == VideoPoker.MAX_COINS ? VideoPoker.FULL_ROYAL : VideoPoker.PER_COIN[this]);
}

/**
	A 9/6 Jacks or Better machine (§6.4): one to five coins, five cards from
	a freshly shuffled deck, and one chance to swap any of them for the next
	cards of the same deck. The deck's order is fixed before the first card
	shows (§7.7), so what's held decides which places the next cards go to,
	never which cards they are.

	Coins leave the wallet with the deal. A win waits in the machine (`owed`)
	until `collect`, once the screen has counted it out.
**/
class VideoPoker {
	public static inline var MAX_COINS = 5;

	/** What a coin can be worth, in Sovereigns: five of the largest make the house's 50 a bet. **/
	public static final COIN_VALUES = [1, 2, 5, 10];

	/** The pay table, per coin, by `Pay`. **/
	public static final PER_COIN = [0, 1, 2, 3, 4, 6, 9, 25, 50, 250];

	/** The royal flush with all five coins in: 4000 for 5. **/
	public static inline var FULL_ROYAL = 800;

	/** The exact return with every hand held at its best, at five coins and at fewer (VideoPokerTest). **/
	public static inline var RETURN_AT_FIVE = .995439;

	public static inline var RETURN_BELOW_FIVE = .983735;

	public var phase(default, null):Phase = Idle;
	public var hand(default, null):Array<Card> = [];
	public var held(default, null):Array<Bool> = [for (_ in 0...5) false];

	/** The cards that were dealt, before the draw. **/
	public var dealt(default, null):Array<Card> = [];

	public var coins(default, null) = 0;
	public var coinValue(default, null) = 1;
	public var result(default, null):Pay = Nothing;

	/** What the last hand paid, in Sovereigns. **/
	public var win(default, null) = 0;

	/** The part of it the machine still has to pay out. **/
	public var owed(default, null) = 0;

	public var handsPlayed(default, null) = 0;

	public var bet(get, never):Int;

	inline function get_bet():Int return coins * coinValue;

	final wallet:core.Wallet;
	final rng:rng.IRng;
	var deck:Array<Card> = [];

	public function new(wallet:core.Wallet, rng:rng.IRng) {
		this.wallet = wallet;
		this.rng = rng;
	}

	public function canDeal(coins:Int, coinValue:Int):Bool
		return phase != Holding && coins >= 1 && coins <= MAX_COINS && COIN_VALUES.indexOf(coinValue) >= 0 && coins * coinValue <= wallet.sovereigns + owed;

	public function deal(coins:Int, coinValue:Int):Void {
		if (!canDeal(coins, coinValue)) throw 'Can\'t play $coins coins of $coinValue now ($phase, purse ${wallet.sovereigns})';
		collect();
		this.coins = coins;
		this.coinValue = coinValue;
		wallet.sovereigns -= bet;
		deck = Deck.standard();
		rng.shuffle(deck);
		dealt = deck.splice(0, 5);
		hand = dealt.copy();
		held = [for (_ in 0...5) false];
		result = Nothing;
		win = 0;
		handsPlayed++;
		phase = Holding;
		PlayLog.play(0, 'plays $coins ${coins == 1 ? "coin" : "coins"} of $coinValue: dealt ${PlayLog.cards(hand)}');
	}

	/** Holds card `i`, or lets it go again. **/
	public function toggle(i:Int):Void {
		if (phase != Holding) throw 'Nothing to hold now ($phase)';
		held[i] = !held[i];
	}

	/** Swaps every card that isn't held and pays the hand that makes. **/
	public function draw():Void {
		if (phase != Holding) throw 'Nothing to draw now ($phase)';
		for (i in 0...5) if (!held[i]) hand[i] = deck.shift();
		var kept = [for (i in 0...5) if (held[i]) hand[i]];
		result = Pay.of(hand);
		win = result.coins(coins) * coinValue;
		owed = win;
		phase = Over;
		PlayLog.play(0, (kept.length == 0 ? "holds nothing" : 'holds ${PlayLog.cards(kept)}') + ': ${PlayLog.cards(hand)}, ' + (win > 0 ? '${result.name.toLowerCase()} pays $win' : "no win"));
	}

	/** Takes the win into the purse. **/
	public function collect():Void {
		wallet.sovereigns += owed;
		owed = 0;
	}

	/** The player gets up: a hand still in play is held as it stands, and any win comes along. **/
	public function leave():Void {
		if (phase == Holding) {
			for (i in 0...5) held[i] = true;
			draw();
		}
		collect();
		phase = Idle;
	}
}
