// SPDX-License-Identifier: AGPL-3.0-or-later
package net;

import cards.Card;
import games.poker.PokerAi;
import games.poker.PokerTable;

/**
	The multiplayer Hold'em protocol (§13.13), shared by the host and guests.

	Host → guest:  `view` (the table as that guest may see it), `commit` (the
	host's seed hash before a hand), `reveal` (the seeds and the action log
	after it). Guest → host: `seed`, `act`, `rebuy`, `audit`.
**/
class NetPoker {
	public static inline var SEATS = 6;
	public static inline var STACK = 1000;
	public static inline var SMALL_BLIND = 5;
	public static inline var BIG_BLIND = 10;

	/** Only protocol objects may reach the host and guest handlers. **/
	public static function isMessage(d:Dynamic):Bool {
		return Reflect.isObject(d) && !(d is String) && !(d is Array) && (d.t is String);
	}

	static inline function chips(n:Dynamic):Bool return (n is Int) && n >= 0;

	static function validCards(cards:Dynamic, board:Bool, hidden:Bool):Bool {
		if (!(cards is Array)) return false;
		var list:Array<Dynamic> = cards;
		if (list.length == 0) return true;
		if (board ? list.length < 3 || list.length > 5 : list.length != 2) return false;
		if (hidden && list[0] == "" && list[1] == "") return true;
		for (code in list) if (!(code is String) || code.length != 2 || !~/^[2-9TJQKA][cdhs]$/.match(code)) return false;
		return true;
	}

	/** The renderer indexes six seats and parses cards every frame. Check once, before publishing a guest view. **/
	public static function validView(v:Dynamic):Bool {
		if (!(v.you is Int) || v.you < 1 || v.you >= SEATS || !(v.seats is Array) || v.seats.length != SEATS
			|| !chips(v.hand) || !(v.stage is String) || ["lobby", "seeding", "playing", "over"].indexOf(v.stage) < 0
			|| !(v.toAct is Int) || v.toAct < -1 || v.toAct >= SEATS || !chips(v.pot) || !chips(v.currentBet)
			|| !chips(v.street) || !(v.note is String) || v.note.length > 2048 || !validCards(v.board, true, false)) return false;
		var seats:Array<Dynamic> = v.seats;
		for (i => s in seats) {
			if (s == null || !(s.kind is String) || ["open", "human", "house"].indexOf(s.kind) < 0 || !(s.name is String) || s.name.length > 24
				|| !chips(s.stack) || !chips(s.bet) || !chips(s.total) || !(s.folded is Bool) || !(s.out is Bool) || !(s.allIn is Bool)
				|| !validCards(s.cards, false, i != v.you)) return false;
		}
		if (seats[v.you].kind != "human") return false;
		var legal:Dynamic = v.legal;
		if (legal != null && (v.stage != "playing" || v.toAct != v.you || !(legal.canCheck is Bool) || !(legal.canRaise is Bool)
			|| !chips(legal.toCall) || !chips(legal.minRaiseTo) || !chips(legal.maxRaiseTo))) return false;
		if (!(v.results is Array) || v.results.length > SEATS * SEATS) return false;
		for (r in (v.results : Array<Dynamic>))
			if (r == null || !(r.seat is Int) || r.seat < -1 || r.seat >= SEATS || !(r.name is String) || r.name.length > 24
				|| !(r.hand is String) || r.hand.length > 128 || !chips(r.amount)) return false;
		return true;
	}

	public static function encodeAction(seat:Int, a:Action):Dynamic {
		return switch a {
			case Fold: {seat: seat, a: "fold"};
			case Check: {seat: seat, a: "check"};
			case Call: {seat: seat, a: "call"};
			case RaiseTo(n): {seat: seat, a: "raise", n: n};
		}
	}

	/** Null for anything that isn't a well-formed action. **/
	public static function decodeAction(d:Dynamic):Null<Action> {
		if (d == null || !(d.a is String)) return null;
		return switch (d.a : String) {
			case "fold": Fold;
			case "check": Check;
			case "call": Call;
			case "raise": (d.n is Int) ? RaiseTo(d.n) : null;
			default: null;
		}
	}

	public static function sameAction(a:Action, b:Action):Bool {
		return switch [a, b] {
			case [Fold, Fold], [Check, Check], [Call, Call]: true;
			case [RaiseTo(x), RaiseTo(y)]: x == y;
			default: false;
		}
	}

	public static function codes(cards:Array<Card>):Array<String> return [for (c in cards) c.code];

	/**
		Replays a revealed hand (§13.13 fair dealing): checks the host's seed
		against its commitment, reshuffles from the shared seed, reapplies every
		action (house players' moves must be exactly what the house AI would
		play) and returns the table as it should have ended. Throws a readable
		reason if anything doesn't hold.
	**/
	public static function replay(reveal:Dynamic, commitment:String):PokerTable
		// A check of a hand already played: it mustn't show up in the play log a second time.
		return games.PlayLog.quietly(() -> replayHand(reveal, commitment));

	static function replayHand(reveal:Dynamic, commitment:String):PokerTable {
		var hostSeed:String = reveal.hostSeed;
		if (!Fairness.validSeed(hostSeed) || Fairness.commit(hostSeed) != commitment)
			throw "The host's seed doesn't match the commitment it made before the deal.";
		var setup:Dynamic = reveal.setup;
		if (setup == null || !(setup.button is Int) || setup.button < -1 || setup.button >= SEATS || !(reveal.actions is Array))
			throw "The host's record of the hand is incomplete.";
		for (list in [setup.names, setup.kinds, setup.stacks, setup.styles, reveal.seeds])
			if (!(list is Array) || list.length != SEATS) throw "The host's record of the hand is incomplete.";
		var names:Array<String> = setup.names, kinds:Array<String> = setup.kinds, stacks:Array<Int> = setup.stacks;
		var styles:Array<Dynamic> = setup.styles, seeds:Array<String> = reveal.seeds;
		for (i in 0...SEATS) {
			if (!(setup.names[i] is String) || !(setup.kinds[i] is String) || ["human", "house", "open"].indexOf(kinds[i]) < 0
				|| !chips(setup.stacks[i]) || (seeds[i] != "" && !Fairness.validSeed(seeds[i])))
				throw "Invalid seat in the hand record.";
			if (kinds[i] == "house" && (styles[i] == null || !(styles[i].looseness is Float) || !(styles[i].aggression is Float)))
				throw "Invalid house player in the hand record.";
		}
		var seed = Fairness.handSeed(hostSeed, seeds);
		var t = new PokerTable(Holdem, names, stacks, SMALL_BLIND, BIG_BLIND, 0);
		t.setButton(setup.button);
		t.startHand(Fairness.shuffleRng(seed));
		var house = Fairness.houseRng(seed);
		var actions:Array<Dynamic> = reveal.actions;
		for (d in actions) {
			if (d == null || !(d.seat is Int) || d.seat < 0 || d.seat >= SEATS) throw "Invalid action seat.";
			var seat:Int = d.seat;
			if (d.a == "forfeit") {
				if (t.phase != Betting || !t.seats[seat].live || kinds[seat] != "human") throw "Invalid forfeit.";
				t.forfeit(seat);
				continue;
			}
			var action = decodeAction(d);
			if (action == null || t.phase != Betting || t.toAct != seat) throw 'Seat ${seat + 1} acted out of turn.';
			if (kinds[seat] == "house") {
				var expected = PokerAi.decide(t, seat, house, styles[seat]);
				if (!sameAction(expected, action)) throw '${names[seat]} (a house player) didn\'t play the house AI\'s move.';
			}
			try t.act(seat, action) catch (e:Dynamic) throw '${names[seat]} made an illegal move: $e';
		}
		if (t.phase != HandOver) throw "The recorded actions don't finish the hand.";
		return t;
	}
}
