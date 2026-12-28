// SPDX-License-Identifier: AGPL-3.0-or-later
package games.canasta;

import games.PlayLog;
import cards.Card;
import cards.Deck;

typedef Meld = {rank:Int, cards:Array<Card>};

enum abstract Phase(String) to String {
	var Draw = "draw";
	var Turn = "turn";
	var HandOver = "hand over";
	var GameOver = "game over";
}

/**
	Two-player Canasta, simplified: this engine has no joker (the card model
	only has the standard 52), so two decks (104 cards) and the deuces alone
	are wild. Dropped from full Canasta for the same reason of scope: the
	red-three bonus/penalty, the black-three block on the last discard, and
	freezing the pile. What's kept is the game's core identity: melds of 3+
	one rank, wild cards limited to no more than the natural cards in the
	meld, a 7+ card meld is a canasta, and going out needs at least one.

	Each turn: draw from the stock, or take the whole discard pile, melding
	its top card at once on the meld of its rank or with two natural cards
	from the hand; then meld freely; then discard to end the turn. A side has
	one meld of a rank, so more of that rank joins it. Until it has a canasta
	a side can't meld down below two cards, one to discard and one to hold;
	a deuce can only be discarded from a hand of nothing but deuces. So there
	is always a card that may be thrown (bicyclecards.com, pagat.com).

	A hand ends when a player empties their hand with a canasta down, by
	melding or by the discard (100 bonus), or when somebody has to draw from
	an empty stock (no bonus). Either way it's scored. First to 5000 wins.
**/
class Canasta {
	public static inline var HAND_SIZE = 11;
	public static inline var WINNING_SCORE = 5000;
	public static inline var WILD_RANK = 2;

	public var phase(default, null):Phase = Draw;
	public final hands:Array<Array<Card>> = [[], []];
	public final stock:Array<Card> = [];
	public final discardPile:Array<Card> = [];
	public var melds(default, null):Array<Array<Meld>> = [[], []];
	public var turn(default, null) = 0;
	public var dealer(default, null) = 0;
	public final scores:Array<Int> = [0, 0];
	public var goneOut(default, null) = -1;
	public var winner(default, null) = -1;

	public function new() {}

	public function dealFrom(rng:rng.IRng):Void {
		var deck = Deck.standard().concat(Deck.standard());
		rng.shuffle(deck);
		startDeal(deck);
	}

	/** Test hook: deals from a known stock order. **/
	public function startDeal(order:Array<Card>):Void {
		hands[0].resize(0);
		hands[1].resize(0);
		stock.resize(0);
		discardPile.resize(0);
		melds = [[], []];
		var cards = order.copy();
		dealer = 1 - dealer;
		var nonDealer = 1 - dealer;
		for (_ in 0...HAND_SIZE) {
			hands[dealer].push(cards.shift());
			hands[nonDealer].push(cards.shift());
		}
		discardPile.push(cards.shift());
		for (c in cards) stock.push(c);
		turn = nonDealer;
		goneOut = -1;
		phase = Draw;
	}

	public static inline function isWild(c:Card):Bool return c.rank == WILD_RANK;

	public static function pointValue(c:Card):Int {
		if (isWild(c) || c.rank == Card.ACE) return 20;
		if (c.rank >= 8) return 10;
		return 5;
	}

	public function drawFromStock():Void {
		if (phase != Draw) throw "Not drawing now";
		if (stock.length == 0) {
			PlayLog.note("The stock ran out.");
			endHand(-1);
			return;
		}
		hands[turn].push(stock.shift());
		PlayLog.play(turn, "draws from the stock");
		phase = Turn;
	}

	/** Whether the discard pile's top card could be taken right now: only if it can be laid down, with two cards left over where they're needed. **/
	public function canTakeDiscard():Bool {
		if (phase != Draw || discardPile.length == 0) return false;
		var top = discardPile[discardPile.length - 1];
		if (isWild(top)) return false;
		var at = meldOfRank(turn, top.rank), fromHand = 0;
		if (at < 0) {
			var naturalInHand = 0;
			for (c in hands[turn]) if (c.rank == top.rank) naturalInHand++;
			if (naturalInHand < 2) return false;
			fromHand = 2;
		}
		var left = hands[turn].length + discardPile.length - fromHand - 1;
		return left >= 2 || hasCanasta(turn) || (at >= 0 && melds[turn][at].cards.length >= 6);
	}

	/** Takes the pile. Its top card is melded with it, which is what makes the pile the player's: it can't just be collected. **/
	public function takeDiscard():Void {
		if (!canTakeDiscard()) throw "Cannot take the discard pile now";
		var top = discardPile[discardPile.length - 1], at = meldOfRank(turn, top.rank);
		var laid = [top];
		if (at < 0) for (c in hands[turn]) if (c.rank == top.rank && laid.length < 3) laid.push(c);
		PlayLog.play(turn, 'takes the discard pile (${discardPile.length} cards, ${top.toString()} on top)');
		for (c in discardPile) hands[turn].push(c);
		discardPile.resize(0);
		phase = Turn;
		if (at < 0) meld(laid) else layOn(at, laid);
	}

	/** The rank a group of cards would meld as, or null if it's not a legal meld. **/
	static function meldOf(cards:Array<Card>):Null<Int> {
		var natural = [for (c in cards) if (!isWild(c)) c];
		var wild = cards.length - natural.length;
		if (cards.length < 3 || natural.length == 0 || wild > natural.length) return null;
		var rank = natural[0].rank;
		for (c in natural) if (c.rank != rank) return null;
		return rank;
	}

	/** Where this side's meld of a rank lies in `melds`, or -1. **/
	public function meldOfRank(seat:Int, rank:Int):Int {
		for (i in 0...melds[seat].length) if (melds[seat][i].rank == rank) return i;
		return -1;
	}

	/** Why the player whose turn it is can't lay these cards down (on `onto`, or as a new meld), or null if they can. **/
	function meldTrouble(cards:Array<Card>, onto:Null<Meld>):Null<String> {
		if (phase != Turn) return "Cannot meld now";
		var all = onto == null ? cards : onto.cards.concat(cards);
		var rank = meldOf(all);
		if (cards.length == 0 || rank == null || (onto != null && rank != onto.rank)) return onto == null ? "Not a legal meld" : "Cannot add those cards to that meld";
		// With two decks the same card can be asked for twice, so each one is taken out as it's found.
		var left = hands[turn].copy();
		for (c in cards) if (!left.remove(c)) return 'Does not hold ${c.code}';
		if (left.length < 2 && all.length < 7 && !hasCanasta(turn)) return "Without a canasta, keep two cards";
		return null;
	}

	/** Whether the player whose turn it is may meld these cards now. **/
	public function canMeld(cards:Array<Card>):Bool {
		var rank = meldOf(cards), at = rank == null ? -1 : meldOfRank(turn, rank);
		return meldTrouble(cards, at < 0 ? null : melds[turn][at]) == null;
	}

	/** Whether the player whose turn it is may add these cards to one of their melds now. **/
	public function canLayOn(meldIndex:Int, cards:Array<Card>):Bool
		return meldIndex >= 0 && meldIndex < melds[turn].length && meldTrouble(cards, melds[turn][meldIndex]) == null;

	/** As many of a rank's natural cards as the player whose turn it is may lay down now, as a new meld or on the one that's down; none if that's not allowed. **/
	public function layable(rank:Int):Array<Card> {
		var cards = [for (c in hands[turn]) if (c.rank == rank) c], at = meldOfRank(turn, rank);
		// Without a canasta, two cards have to stay behind.
		while (cards.length > 0 && !(at < 0 ? canMeld(cards) : canLayOn(at, cards))) cards.pop();
		return cards;
	}

	/** Lays down a new meld; cards of a rank that's already down join it. Melding the last card goes out. **/
	public function meld(cards:Array<Card>):Void {
		var rank = meldOf(cards), at = rank == null ? -1 : meldOfRank(turn, rank);
		if (at >= 0) {
			layOn(at, cards);
			return;
		}
		var trouble = meldTrouble(cards, null);
		if (trouble != null) throw trouble;
		for (c in cards) hands[turn].remove(c);
		melds[turn].push({rank: rank, cards: cards.copy()});
		PlayLog.play(turn, "melds " + PlayLog.cards(cards) + (hands[turn].length == 0 ? " and goes out" : ""));
		if (hands[turn].length == 0) endHand(turn);
	}

	/** Adds cards from the hand onto one of this player's existing melds. Laying on the last card goes out. **/
	public function layOn(meldIndex:Int, cards:Array<Card>):Void {
		if (meldIndex < 0 || meldIndex >= melds[turn].length) throw "No such meld";
		var m = melds[turn][meldIndex], trouble = meldTrouble(cards, m);
		if (trouble != null) throw trouble;
		for (c in cards) hands[turn].remove(c);
		for (c in cards) m.cards.push(c);
		PlayLog.play(turn, 'lays ${PlayLog.cards(cards)} on a meld (now ${m.cards.length} cards)' + (hands[turn].length == 0 ? " and goes out" : ""));
		if (hands[turn].length == 0) endHand(turn);
	}

	public function hasCanasta(seat:Int):Bool {
		for (m in melds[seat]) if (m.cards.length >= 7) return true;
		return false;
	}

	/** The cards the player whose turn it is may throw: any but the deuces, unless there's nothing else. **/
	public function discards():Array<Card> {
		if (phase != Turn) return [];
		var natural = [for (c in hands[turn]) if (!isWild(c)) c];
		return natural.length > 0 ? natural : hands[turn].copy();
	}

	public function discard(card:Card):Void {
		if (phase != Turn) throw "Cannot discard now";
		if (isWild(card) && discards().indexOf(card) < 0) throw "Wild cards cannot be discarded";
		if (hands[turn].indexOf(card) < 0) throw 'Does not hold ${card.code}';
		if (hands[turn].length == 1 && !hasCanasta(turn)) throw "Cannot go out without a canasta";
		hands[turn].remove(card);
		discardPile.push(card);
		PlayLog.play(turn, "discards " + card.toString() + (hands[turn].length == 0 ? " and goes out" : ""));
		if (hands[turn].length == 0) {
			endHand(turn);
			return;
		}
		turn = 1 - turn;
		phase = Draw;
	}

	/** Scores the hand. `outSeat` went out, or is -1 if nobody did. **/
	function endHand(outSeat:Int):Void {
		goneOut = outSeat;
		for (seat in 0...2) {
			var total = 0;
			for (m in melds[seat]) {
				for (c in m.cards) total += pointValue(c);
				if (m.cards.length >= 7) total += allNatural(m) ? 500 : 300;
			}
			for (c in hands[seat]) total -= pointValue(c);
			if (seat == outSeat) total += 100;
			scores[seat] += total;
		}
		if (scores[0] >= WINNING_SCORE || scores[1] >= WINNING_SCORE) {
			winner = scores[0] == scores[1] ? -1 : (scores[0] > scores[1] ? 0 : 1);
			phase = winner >= 0 ? GameOver : HandOver;
		} else phase = HandOver;
	}

	static function allNatural(m:Meld):Bool {
		for (c in m.cards) if (isWild(c)) return false;
		return true;
	}
}
