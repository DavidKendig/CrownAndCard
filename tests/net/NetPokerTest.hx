// SPDX-License-Identifier: AGPL-3.0-or-later
package net;

import games.poker.PokerTable;
import net.NetLink;
import net.PokerHost.Stage;
import utest.Assert;

class NetPokerTest extends utest.Test {
	static inline var SEED_A = "00112233445566778899aabbccddeeff00112233445566778899aabbccddeeff";
	static inline var SEED_B = "ffeeddccbbaa99887766554433221100ffeeddccbbaa99887766554433221100";

	function testCommitmentsAndHandSeeds() {
		var c = Fairness.commit(SEED_A);
		Assert.equals(64, c.length);
		Assert.notEquals(SEED_A, c);
		Assert.equals(c, Fairness.commit(SEED_A));
		Assert.isTrue(Fairness.validSeed(Fairness.newSeed()));
		Assert.isFalse(Fairness.validSeed("abc"));
		Assert.isFalse(Fairness.validSeed(SEED_A.toUpperCase()));
		Assert.isFalse(Fairness.validSeed(42));
		// Every guest's seed changes the deck; junk adds nothing.
		var base = Fairness.handSeed(SEED_A, []).toHex();
		Assert.notEquals(base, Fairness.handSeed(SEED_A, [SEED_B]).toHex());
		Assert.equals(base, Fairness.handSeed(SEED_A, ["", "not a seed"]).toHex());
		Assert.notEquals(Fairness.handSeed(SEED_A, [SEED_B, ""]).toHex(), Fairness.handSeed(SEED_B, [SEED_A, ""]).toHex());
	}

	/** A host, two guests and a house player: `hands` full hands, everyone calling or checking. **/
	function play(hands:Int, ?beforeEachStep:Int->Void):{hub:LoopbackHub, host:PokerHost, guests:Array<PokerGuest>, audits:Array<String>} {
		var hub = new LoopbackHub();
		var host = new PokerHost(hub.join("Ada"), "Ada");
		var guests = [for (name in ["Bea", "Cy"]) new PokerGuest(hub.join(name))];
		hub.flush();
		host.addHouse();
		hub.flush();
		var audits = [];
		for (h in 0...hands) {
			host.deal();
			var step = 0;
			while (host.stage != Stage.HandOver && step < 5000) {
				if (beforeEachStep != null) beforeEachStep(step);
				step++;
				hub.flush();
				host.update(1.0);
				if (host.stage == Stage.Playing && host.table.toAct == 0)
					host.act(host.table.legal(0).canCheck ? Check : Call);
				for (g in guests) if (g.view != null && g.view.legal != null && g.view.stage == "playing")
					g.act(g.view.legal.canCheck ? Check : Call);
				hub.flush();
			}
			Assert.equals(Stage.HandOver, host.stage);
			hub.flush();
			for (g in guests) if (g.closed == null) audits.push(g.audit);
		}
		return {hub: hub, host: host, guests: guests, audits: audits};
	}

	function testGuestsVerifyEveryHand() {
		var r = play(4);
		Assert.equals(8, r.audits.length);
		for (a in r.audits) Assert.equals("ok", a);
		// Both guests' checks reached the host.
		Assert.equals("ok", r.host.checks.get(1));
		Assert.equals("ok", r.host.checks.get(2));
		// Chips are conserved.
		var total = 0;
		for (s in r.host.seats) total += s.stack;
		Assert.equals(4 * NetPoker.STACK, total);
	}

	function testGuestsNeverSeeHiddenCards() {
		var hub = new LoopbackHub();
		var host = new PokerHost(hub.join("Ada"), "Ada");
		var bea = new PokerGuest(hub.join("Bea"));
		hub.flush();
		host.addHouse();
		host.deal();
		hub.flush();
		Assert.equals(Stage.Playing, host.stage);
		var seats:Array<Dynamic> = bea.view.seats;
		var mine:Array<String> = seats[bea.view.you].cards;
		Assert.equals(2, mine.length);
		for (c in mine) Assert.notEquals("", c);
		for (i in 0...seats.length) if (i != bea.view.you) {
			var cards:Array<String> = seats[i].cards;
			for (c in cards) Assert.equals("", c);
		}
		// Five seats' worth of cards are hidden, and none of them appear anywhere in the message.
		var json = haxe.Json.stringify(bea.view);
		for (i in 0...host.table.seats.length) if (i != bea.view.you)
			for (c in host.table.seats[i].cards) Assert.isFalse(json.indexOf('"${c.code}"') >= 0);
	}

	function testGuestsActOnlyForTheirOwnSeatInTurn() {
		var hub = new LoopbackHub();
		var host = new PokerHost(hub.join("Ada"), "Ada");
		var bea = new PokerGuest(hub.join("Bea"));
		var cyLink = hub.join("Cy");
		var cy = new PokerGuest(cyLink);
		hub.flush();
		host.deal();
		hub.flush();
		var toAct = host.table.toAct;
		// Cy tries to move for whoever is up (and for the host's seat), out of turn.
		cyLink.send(Net.HOST, {t: "act", hand: host.hand, seat: toAct, a: "fold"});
		cyLink.send(Net.HOST, {t: "act", hand: host.hand, seat: 0, a: "fold"});
		hub.flush();
		if (toAct != 2) {
			Assert.equals(toAct, host.table.toAct);
			for (s in host.table.seats) Assert.isFalse(s.folded);
		}
		Assert.pass();
	}

	function testTamperingIsCaught() {
		// Record one real hand's reveal.
		var hub = new LoopbackHub();
		var host = new PokerHost(hub.join("Ada"), "Ada");
		var spyLink = hub.join("Bea");
		var reveal:Dynamic = null, commit = "";
		var bea = new PokerGuest(spyLink);
		var handler = spyLink.onEvent;
		spyLink.onEvent = e -> {
			switch e {
				case Message(_, body) if (body.t == "reveal"): reveal = body;
				case Message(_, body) if (body.t == "commit"): commit = body.commit;
				default:
			}
			handler(e);
		};
		hub.flush();
		host.addHouse();
		host.deal();
		var guard = 0;
		while (host.stage != Stage.HandOver && guard++ < 2000) {
			hub.flush();
			host.update(1.0);
			if (host.stage == Stage.Playing && host.table.toAct == 0) host.act(host.table.legal(0).canCheck ? Check : Call);
			if (bea.view != null && bea.view.legal != null && bea.view.stage == "playing") bea.act(bea.view.legal.canCheck ? Check : Call);
		}
		hub.flush();
		Assert.equals("ok", bea.audit);
		Assert.notNull(reveal);
		var copy = () -> haxe.Json.parse(haxe.Json.stringify(reveal));
		// The honest record replays.
		Assert.isTrue(NetPoker.replay(copy(), commit).phase == games.poker.PokerTable.Phase.HandOver);
		var incomplete:Dynamic = copy();
		incomplete.setup.stacks.pop();
		Assert.raises(() -> NetPoker.replay(incomplete, commit));
		var wrongSeat:Dynamic = copy();
		wrongSeat.actions.unshift({a:"forfeit", seat:NetPoker.SEATS});
		Assert.raises(() -> NetPoker.replay(wrongSeat, commit));
		// A different host seed than the one committed to.
		var r1:Dynamic = copy();
		r1.hostSeed = SEED_A;
		Assert.raises(() -> NetPoker.replay(r1, commit));
		// A swapped guest seed changes the deck, so the dealt cards stop matching.
		var r2:Dynamic = copy();
		var seeds:Array<String> = r2.seeds;
		seeds[1] = SEED_B;
		var dealt = NetPoker.codes(NetPoker.replay(copy(), commit).seats[1].cards).join(" ");
		// (The house player's moves usually stop matching too, which is also caught.)
		var caught = try NetPoker.codes(NetPoker.replay(r2, commit).seats[1].cards).join(" ") != dealt catch (_:Dynamic) true;
		Assert.isTrue(caught);
		// A house player's move that the house AI wouldn't have made.
		var r3:Dynamic = copy();
		var kinds:Array<String> = r3.setup.kinds;
		var actions:Array<Dynamic> = r3.actions;
		for (a in actions) if (kinds[a.seat] == "house" && a.a != "forfeit") {
			a.a = a.a == "fold" ? "call" : "fold";
			break;
		}
		Assert.raises(() -> NetPoker.replay(r3, commit));
	}

	function testBadViewsNeverReachTheTable() {
		function reject(change:Dynamic->Void) {
			var t = seated(["Bea"]), guest = t.guests[0], link = t.links[0];
			var before:Dynamic = guest.view, v:Dynamic = haxe.Json.parse(haxe.Json.stringify(before));
			change(v);
			link.onEvent(Message(Net.HOST, v));
			Assert.notNull(guest.closed);
			Assert.isTrue(guest.view == before);
		}
		reject(v -> v.seats = null);
		reject(v -> v.seats[2] = null);
		reject(v -> v.you = NetPoker.SEATS);
		reject(v -> v.board = ["As", "bad", "Td"]);
		reject(v -> v.seats[1].cards = ["As", ""]);
		reject(v -> v.seats[1].cards = ["As"]);
		reject(v -> v.results = [null]);
		reject(v -> v.legal = {});
	}

	function testMalformedMessagesAndUnsolicitedAuditsAreIgnored() {
		var t = seated(["Bea"]), host = t.host, guest = t.guests[0];
		for (body in ([null, 1, [], {t:43}, {t:"commit", commit:SEED_A}, {t:"reveal"}] : Array<Dynamic>)) {
			t.links[0].onEvent(Message(Net.HOST, body));
			t.links[0].send(Net.HOST, body);
		}
		t.links[0].send(Net.HOST, {t:"audit", hand:0, ok:false, reason:"bad"});
		t.hub.flush();
		Assert.isNull(guest.closed);
		Assert.equals(0, Lambda.count(host.checks));
		host.deal();
		playOn(t.hub, host, t.guests);
		Assert.equals("ok", guest.audit);
		t.links[0].send(Net.HOST, {t:"audit", hand:host.hand, ok:false, reason:"duplicate"});
		t.hub.flush();
		Assert.equals("ok", host.checks.get(1));
	}

	#if sys
	function testOnlyLocalLauncherUrls() {
		for (bad in ["https://localhost:80/api", "http://localhost.example/api", "http://127.0.0.1:123abc/api",
			"http://localhost:65536/", "http://localhost:0/", "http://localhost:80/a\r\nb", "http://127.0.0.1:123@other/api"])
			Assert.isNull(core.LocalHttp.parse(bad));
		Assert.same({host:"127.0.0.1",port:1234,path:"/s/token/api"},core.LocalHttp.parse("http://localhost:1234/s/token/api"));
	}
	#end

	function testGettingUpAndComingBack() {
		var hub = new LoopbackHub();
		var host = new PokerHost(hub.join("Ada"), "Ada");
		var beaLink = hub.join("Bea");
		var bea = new PokerGuest(beaLink);
		hub.flush();
		Assert.equals(1, [for (s in host.seats) if (s.kind == Human && s.peer == beaLink.id) s].length);
		bea.leave();
		hub.flush();
		Assert.equals(-1, [for (s in host.seats) s.peer].indexOf(beaLink.id));
		// Reopening the game (a new PokerGuest on the same connection) seats her again.
		var again = new PokerGuest(beaLink);
		hub.leave(hub.join("Cy")); // any roster change reaches the new guest
		hub.flush();
		Assert.notNull(again.view);
		// The host closing the table tells everyone.
		host.close();
		hub.flush();
		Assert.equals("The host left the table.", again.closed);
	}

	function testLeavingMidHandForfeits() {
		// Cy walks away during the first betting round.
		var hub = new LoopbackHub();
		var host = new PokerHost(hub.join("Ada"), "Ada");
		var bea = new PokerGuest(hub.join("Bea"));
		var cyLink = hub.join("Cy");
		var cy = new PokerGuest(cyLink);
		hub.flush();
		host.deal();
		hub.flush();
		hub.leave(cyLink);
		hub.flush();
		var guard = 0;
		while (host.stage != Stage.HandOver && guard++ < 2000) {
			host.update(1.0);
			if (host.stage == Stage.Playing && host.table.toAct == 0) host.act(host.table.legal(0).canCheck ? Check : Call);
			if (bea.view != null && bea.view.legal != null && bea.view.stage == "playing") bea.act(bea.view.legal.canCheck ? Check : Call);
			hub.flush();
		}
		Assert.equals(Stage.HandOver, host.stage);
		Assert.isTrue(host.table.seats[2].folded);
		Assert.equals("ok", bea.audit);
		// Cy's seat opens for the next hand.
		host.deal();
		Assert.equals("open", (host.seats[2].kind : String));
	}

	/** A host with a guest for each of `names`, all of them seated. **/
	static function seated(names:Array<String>):{hub:LoopbackHub, host:PokerHost, links:Array<LoopbackLink>, guests:Array<PokerGuest>} {
		var hub = new LoopbackHub(), host = new PokerHost(hub.join("Ada"), "Ada"), links = [for (n in names) hub.join(n)];
		var guests = [for (l in links) new PokerGuest(l)];
		hub.flush();
		return {hub: hub, host: host, links: links, guests: guests};
	}

	/** Everyone checks or calls until `done`, or to the end of the hand. `folds` folds instead. **/
	static function playOn(hub:LoopbackHub, host:PokerHost, guests:Array<PokerGuest>, ?done:Void->Bool, ?folds:PokerGuest):Void {
		var guard = 0;
		hub.flush();
		while (host.stage != Stage.HandOver && !(done != null && done()) && guard++ < 2000) {
			host.update(1.0);
			if (host.stage == Stage.Playing && host.table.toAct == 0) host.act(host.table.legal(0).canCheck ? Check : Call);
			for (g in guests) if (g.view != null && g.view.legal != null && g.view.stage == "playing")
				g.act(g == folds ? Fold : g.view.legal.canCheck ? Check : Call);
			hub.flush();
		}
	}

	static function seatOf(host:PokerHost, link:LoopbackLink):Int return [for (s in host.seats) s.peer].indexOf(link.id);

	function testGettingUpAfterFolding() {
		var t = seated(["Bea", "Cy"]), host = t.host, cy = t.guests[1];
		host.deal();
		playOn(t.hub, host, t.guests, () -> host.table.seats[2].folded, cy);
		Assert.equals(Stage.Playing, host.stage);
		cy.leave();
		t.hub.flush();
		// Dot comes in. Cy's chair, chips and cards are part of the hand until it's over.
		var dot = new PokerGuest(t.hub.join("Dot"));
		t.hub.flush();
		Assert.equals(3, dot.view.you);
		Assert.equals("Cy", host.seats[2].name);
		playOn(t.hub, host, [t.guests[0], dot]);
		Assert.equals("ok", t.guests[0].audit);
		Assert.equals("open", (host.seats[2].kind : String));
		// She takes no part in a check of a hand she wasn't in, and keeps what she sat down with.
		Assert.equals("", dot.audit);
		Assert.isFalse(dot.wasDealt(host.hand));
		Assert.isTrue(t.guests[0].wasDealt(host.hand));
		Assert.same(["ok"], [for (c in host.checks) c]);
		Assert.equals(1, host.viewFor(0).asked);
		Assert.equals(NetPoker.STACK, host.seats[3].stack);
	}

	function testAGuestWithoutChipsSitsOut() {
		var t = seated(["Bea", "Cy"]), host = t.host;
		host.seats[2].stack = 0;
		host.deal();
		playOn(t.hub, host, t.guests);
		Assert.equals("ok", t.guests[0].audit);
		Assert.equals("", t.guests[1].audit);
		Assert.isFalse(host.checks.exists(2));
		t.guests[1].rebuy();
		t.hub.flush();
		Assert.equals(NetPoker.STACK, t.guests[1].view.seats[2].stack);
	}

	/** Out of chips, out of the door and back in during a hand: the new stack isn't part of it. **/
	function testComingBackDuringAHandKeepsTheNewStack() {
		var t = seated(["Bea", "Cy"]), host = t.host;
		host.seats[2].stack = 0;
		host.deal();
		t.hub.flush();
		t.guests[1].leave();
		t.hub.flush();
		t.links[1].send(Net.HOST, {t: "hello"});
		playOn(t.hub, host, [t.guests[0]]);
		Assert.equals(2, seatOf(host, t.links[1]));
		Assert.equals(NetPoker.STACK, host.seats[2].stack);
	}

	function testBuyingBackInShowsAtOnce() {
		var t = seated(["Bea"]), host = t.host;
		host.seats[1].stack = NetPoker.BIG_BLIND;
		var guard = 0;
		// All in every hand, until she loses one.
		while (host.seats[1].stack > 0 && guard++ < 200) {
			host.seats[1].stack = NetPoker.BIG_BLIND;
			host.deal();
			playOn(t.hub, host, t.guests);
			Assert.equals("ok", t.guests[0].audit);
		}
		Assert.equals(0, t.guests[0].view.seats[1].stack);
		t.guests[0].rebuy();
		t.hub.flush();
		Assert.equals(NetPoker.STACK, t.guests[0].view.seats[1].stack);
	}

	function testSittingDownWhileTheSeedsComeIn() {
		var t = seated(["Bea", "Cy"]), host = t.host;
		host.deal();
		Assert.equals(Stage.Seeding, host.stage);
		// Dot is there before the others have sent theirs, so she's asked for one as well.
		var link = t.hub.join("Dot"), dot = new PokerGuest(link);
		@:privateAccess host.names.set(link.id, "Dot");
		@:privateAccess host.seatPeer(link.id);
		playOn(t.hub, host, t.guests.concat([dot]));
		for (g in t.guests.concat([dot])) Assert.equals("ok", g.audit);
		Assert.isFalse(host.table.seats[3].sittingOut);
	}

	function testEveryoneLeavesWhileTheSeedsComeIn() {
		var t = seated(["Bea"]), host = t.host;
		host.deal();
		Assert.equals(Stage.Seeding, host.stage);
		@:privateAccess host.syncPeers([{id: Net.HOST, name: "Ada"}]);
		// Nobody is left to deal to: back to waiting for players.
		Assert.equals(Stage.Lobby, host.stage);
		Assert.isFalse(host.canDeal());
		host.addHouse();
		host.deal();
		Assert.equals(Stage.Playing, host.stage);
	}

	/** Whoever sits down in a chair isn't shown the cards of the last one there, their chips, or their winnings as their own. **/
	function testAChairIsNotThePlayerWhoSatInIt() {
		var t = seated(["Bea", "Cy"]), host = t.host;
		host.deal();
		playOn(t.hub, host, t.guests, null, t.guests[0]); // so that Bea can't win
		t.guests[1].leave();
		t.guests[0].leave();
		t.hub.flush();
		var dot = new PokerGuest(t.hub.join("Dot"));
		t.hub.flush();
		var you:Int = dot.view.you, seat:Dynamic = dot.view.seats[you], results:Array<Dynamic> = dot.view.results;
		Assert.equals(1, you);
		Assert.equals(0, seat.cards.length);
		Assert.equals(NetPoker.STACK, seat.stack);
		for (r in results) {
			Assert.isTrue(r.seat != you);
			Assert.isTrue(r.name == "Ada" || r.name == "Cy");
			Assert.equals(r.name == "Ada" ? 0 : -1, r.seat);
		}
	}

	/** A table full of house players has room for a guest, but not in the middle of a hand. **/
	function testWaitingForAHousePlayersChair() {
		var t = seated(["Bea"]), host = t.host;
		while (host.openCount() > 0) host.addHouse();
		host.deal();
		t.hub.flush();
		Assert.equals(Stage.Playing, host.stage);
		var links = [for (n in ["Dot", "Eve"]) t.hub.join(n)], guests = [for (l in links) new PokerGuest(l)];
		t.hub.flush();
		for (g in guests) {
			Assert.isNull(g.view);
			Assert.isNull(g.closed);
		}
		// Eve doesn't wait for it.
		guests[1].leave();
		playOn(t.hub, host, t.guests);
		Assert.equals("ok", t.guests[0].audit);
		Assert.notNull(guests[0].view);
		Assert.equals(3, host.houseCount());
		Assert.equals(-1, seatOf(host, links[1]));
	}

	function testSeatsAndLobby() {
		var hub = new LoopbackHub();
		var host = new PokerHost(hub.join("Ada"), "Ada");
		Assert.isFalse(host.canDeal());
		host.addHouse();
		Assert.isTrue(host.canDeal());
		host.removeHouse();
		Assert.equals(0, host.houseCount());
		var links = [for (i in 0...7) hub.join('P$i')];
		hub.flush();
		// Connected isn't seated: a guest sits down when its game says hello.
		Assert.equals(5, host.openCount());
		var full = [];
		for (l in links) {
			l.onEvent = e -> switch e {
				case Message(_, body) if (body.t == "full"): full.push(l.id);
				default:
			};
			l.send(Net.HOST, {t: "hello"});
		}
		hub.flush();
		Assert.same([links[5].id, links[6].id], full);
		// Six seats: the host and five guests; the seventh waits outside.
		Assert.equals(0, host.openCount());
		Assert.equals(-1, [for (s in host.seats) s.peer].indexOf(links[5].id));
	}
}

