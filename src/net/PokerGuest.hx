// SPDX-License-Identifier: AGPL-3.0-or-later
package net;

import games.poker.PokerTable;
import net.NetLink;
import net.NetPoker.*;

/**
	A guest at a multiplayer Hold'em table (§13.13). Shows the host's views,
	sends this player's moves, adds a seed to every shuffle, and replays each
	finished hand from the revealed seeds to check the host dealt it fairly:
	its own cards, the board, the payouts and every house player's move.
**/
class PokerGuest {
	/** The latest view from the host, or null before the first one. **/
	public var view(default, null):Dynamic = null;

	/** The last hand's check: "" (none yet), "ok", or why it failed. **/
	public var audit(default, null) = "";
	public var auditHand(default, null) = 0;

	/** Whether this player was dealt into the hand being checked. **/
	public function wasDealt(hand:Int):Bool return latestHand == hand && dealt != null;

	/** Set when the session ends. **/
	public var closed(default, null):Null<String> = null;

	public var onChange:Void->Void = () -> {};

	final link:NetLink;
	var latestHand = 0;
	var commitment:Null<String>;
	var mySeed:Null<String>;
	var dealt:Null<Array<String>>;

	public function new(link:NetLink) {
		this.link = link;
		link.onEvent = onEvent;
	}

	function onEvent(e:NetEvent):Void {
		switch e {
			case Message(from, body):
				if (from == Net.HOST && closed == null && isMessage(body)) handle(body);
			case Closed(reason):
				closed = reason;
				onChange();
			case Roster(_, _):
				// Ask for a seat once connected (and again after a reconnect; the host ignores repeats).
				if (!greeted) {
					greeted = true;
					link.send(Net.HOST, {t: "hello"});
				}
		}
	}

	var greeted = false;

	/** The launcher delivers hands in order. Only the current one can still be checked. **/
	function beginHand(hand:Int):Bool {
		if (hand < latestHand) return false;
		if (hand > latestHand) {
			latestHand = hand;
			commitment = mySeed = null;
			dealt = null;
		}
		return true;
	}

	/** Gets up from the table (the launcher stays in the session). **/
	public function leave():Void link.send(Net.HOST, {t: "leave"});

	function handle(body:Dynamic):Void {
		switch (body.t : String) {
			case "view":
				if (!validView(body)) {
					closed = "The host sent an invalid table. Please rejoin.";
					onChange();
					return;
				}
				var hand:Int = body.hand;
				if (!beginHand(hand)) return;
				view = body;
				var mine:Array<String> = body.seats[body.you].cards;
				if (mine.length > 0 && dealt == null) dealt = mine.copy();
				onChange();
			case "commit":
				if (!(body.hand is Int) || body.hand < 1) return;
				var hand:Int = body.hand;
				if (!Fairness.validSeed(body.commit) || !beginHand(hand) || commitment != null) return;
				commitment = body.commit;
				mySeed = Fairness.newSeed();
				link.send(Net.HOST, {t: "seed", hand: hand, seed: mySeed});
			case "reveal":
				if (!(body.hand is Int) || view == null || body.hand != latestHand || body.hand != view.hand || view.stage != "over" || body.hand == auditHand) return;
				check(body);
				onChange();
			case "bye":
				closed = "The host left the table.";
				onChange();
			case "full":
				closed = "The table is full (six players).";
				onChange();
			default:
		}
	}

	/** Replays the revealed hand and compares it with what this player was shown. **/
	function check(reveal:Dynamic):Void {
		var hand:Int = reveal.hand;
		auditHand = hand;
		var reason = try verify(reveal) catch (e:Dynamic) Std.string(e);
		audit = reason == null ? "ok" : reason;
		link.send(Net.HOST, {t: "audit", hand: hand, ok: reason == null, reason: reason == null ? "" : reason});
	}

	function verify(reveal:Dynamic):Null<String> {
		var seat:Int = view.you;
		if (commitment == null) return "The host never committed to a seed for this hand.";
		if (!(reveal.seeds is Array) || reveal.seeds.length != SEATS || reveal.seeds[seat] != mySeed)
			return "My seed was left out of the shuffle.";
		var t = replay(reveal, commitment);
		if (dealt == null || codes(t.seats[seat].cards).join(" ") != dealt.join(" ")) return "The cards I was dealt aren't the ones the seeds deal.";
		var board:Array<String> = view.board;
		if (codes(t.board).join(" ") != board.join(" ")) return "The board isn't the one the seeds deal.";
		var shown:Array<Dynamic> = view.seats;
		var kinds:Array<String> = reveal.setup.kinds;
		// Seats dealt into the hand (not anyone who sat down during it).
		for (i in 0...t.seats.length) if (kinds[i] != "open" && !t.seats[i].sittingOut && Std.int(shown[i].stack) != t.seats[i].stack)
			return '${t.seats[i].name}\'s chips don\'t match the replay.';
		return null;
	}

	public function act(action:Action):Void {
		if (view == null) return;
		var body = encodeAction(view.you, action);
		body.t = "act";
		body.hand = view.hand;
		link.send(Net.HOST, body);
	}

	public function rebuy():Void link.send(Net.HOST, {t: "rebuy"});
}
