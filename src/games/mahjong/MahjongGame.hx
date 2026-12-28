// SPDX-License-Identifier: AGPL-3.0-or-later
package games.mahjong;

import games.PlayLog;

enum abstract Variant(String) to String {
	/** Hong Kong-style Classic: 144 tiles with flowers, faan scoring. **/
	var Classic = "Classic";

	/** Japanese Riichi: 136 tiles, riichi, dora, yaku and han/fu scoring (World Riichi Championship rules). **/
	var Riichi = "Riichi";
}

enum abstract Phase(String) to String {
	var Waiting = "waiting";
	var Draw = "draw";
	var Act = "act";
	var Claims = "claims";
	var HandOver = "hand over";
	var GameOver = "game over";
}

enum abstract MeldType(String) to String {
	var Chow = "chow";
	var Pung = "pung";
	var Kong = "kong";
	var ClosedKong = "closed kong";
}

/**
	A declared set, `kind` its lowest tile. `from` is the seat whose discard was
	called (-1 for a closed kong), `called` that tile (the table turns it sideways
	toward that seat, TileLayout), and `added` marks a kong made by adding the
	fourth tile to a called pung.
**/
typedef Meld = {type:MeldType, kind:Int, from:Int, called:Int, added:Bool};

enum Claim {
	/** Win on the discard (Ron in Riichi, "Mahjong" in Classic). **/
	Ron;

	Pon;
	Kan;

	/** A chow of `low`, low + 1, low + 2 using the discard. **/
	Chi(low:Int);
}

typedef HandResult = {
	/** -1 for an exhaustive draw. **/
	var winner:Int;

	/** The discarder (or whose kong was robbed), or -1 for a self-drawn win. **/
	var from:Int;

	/** The winning tile, kept apart from the hand (WRC 8.10); -1 for a drawn hand. **/
	var tile:Int;

	/** Won on the tile another player was adding to a kong. **/
	var robbed:Bool;

	var title:String;

	/** Scoring lines: yaku and han, faan items, fu, dora. **/
	var lines:Array<String>;

	/** "3 han 40 fu: 5,200" or "5 faan: 24". **/
	var value:String;

	/** What the winner of a Riichi hand gets on top: "Plus honba 600 and riichi sticks 1000", or empty. **/
	var bonus:String;

	/** Score change per seat. **/
	var deltas:Array<Int>;

	/** Whose hands are turned face up: the winner's, or at a Riichi draw every ready one. The others stay face down. **/
	var shown:Array<Bool>;

	/** The ura-dora indicators turned over: one under each face-up dora indicator when a riichi hand wins, else none. **/
	var ura:Array<Int>;
}

class MjPlayer {
	public final name:String;
	public var score:Int = 0;

	/** Concealed tiles, sorted, including a just-drawn tile. **/
	public final hand:Array<Int> = [];

	/** The tile drawn this turn, or -1. **/
	public var drawn = -1;

	/** In the order they were made. **/
	public final melds:Array<Meld> = [];

	/** Every tile this player discarded, in order (furiten counts the claimed ones too). **/
	public final discards:Array<Int> = [];

	/** Which discards other players took: those tiles lie in the claimer's meld, no longer in this pond. **/
	public final claimed:Array<Bool> = [];

	/** Which discards were laid sideways: the riichi tile, and its successors as long as it was claimed. **/
	public final sideways:Array<Bool> = [];

	public final flowers:Array<Int> = [];
	public var riichi = false;
	public var doubleRiichi = false;

	public var ippatsu = false;

	/** Let a tile go that completed the hand; over at this player's next draw or call. **/
	public var furitenTemp = false;

	/** The same after declaring riichi: furiten for the rest of the hand. **/
	public var furitenRiichi = false;

	/** Still on the first go-around with no calls made (tenhou, chiihou, double riichi). **/
	public var firstTurn = true;

	/** Yakuman another player completed by feeding the last visible set: that seat answers for the payment (WRC 9.1.1). **/
	public final liabilities:Array<{yakuman:String, seat:Int}> = [];

	public function new(name:String) {
		this.name = name;
	}

	public var closed(get, never):Bool;

	function get_closed():Bool {
		for (m in melds) if (m.type != ClosedKong) return false;
		return true;
	}

	public function count(kind:Int):Int {
		var n = 0;
		for (t in hand) if (t == kind) n++;
		return n;
	}

	public function removeTiles(kind:Int, n:Int):Void {
		for (_ in 0...n) hand.remove(kind);
	}

	/** Counts per kind of the tiles in this player's melds. **/
	public function melded():Array<Int> {
		var c = [for (_ in 0...Tiles.KINDS) 0];
		for (m in melds) switch m.type {
			case Chow: for (k in m.kind...m.kind + 3) c[k]++;
			case Pung: c[m.kind] += 3;
			case Kong, ClosedKong: c[m.kind] += 4;
		}
		return c;
	}

	public function kongs():Int {
		var n = 0;
		for (m in melds) if (m.type == Kong || m.type == ClosedKong) n++;
		return n;
	}

	/** Tiles that would complete this hand as it's held now (13 tiles, or 13 - 3 a meld). **/
	public function waits():Array<Int> return Analysis.waits(Tiles.counts(hand), melds.length, melded());
}

/**
	A four-player Mahjong table (§6.4) for both rule sets. Seats run in play
	order: 0 is the player, 1 to their right, 2 across, 3 to their left, so a
	chow can only be taken from the previous seat. Pure state and rules; the
	table screen drives it and the AI decides for the other seats, from what
	each can see (`view`).

	Riichi follows the World Riichi Championship rules of 2025 (section numbers
	in the comments): one winner a discard, no abortive draws, four kongs a hand
	at most. Riichi needs 1,000 points and four tiles in the wall, as most tables
	have it (and the WRC until 2022).

	One East round: every seat deals at least once, and the dealer keeps the
	deal after winning (Classic also after a drawn hand; Riichi when the dealer
	is ready). A Riichi game also ends when anyone goes below zero.
**/
class MahjongGame {
	public static inline var MAX_HANDS = 16;
	public static inline var RIICHI_STAKE = 1000;

	/** A fifth kong is never allowed in Riichi, whoever made the four (WRC 8.7). **/
	static inline var MAX_KONGS = 4;

	public final variant:Variant;
	public final players:Array<MjPlayer>;
	public var phase(default, null):Phase = Waiting;
	public var dealer(default, null) = 0;

	/** The prevailing wind: the game plays the East round. **/
	public final roundWind = 0;

	public var handNumber(default, null) = 0;
	public var honba(default, null) = 0;
	public var riichiSticks(default, null) = 0;
	public var turn(default, null) = 0;
	public var wall(default, null):Array<Int> = [];

	/** Riichi: four kong replacement tiles, dora indicators and ura-dora (the dead wall). **/
	public var rinshan(default, null):Array<Int> = [];

	public var indicators(default, null):Array<Int> = [];
	public var ura(default, null):Array<Int> = [];

	/** How many dora indicators are face up: one, and one more for every kong. **/
	public var doraShown(default, null) = 1;

	/** The tile the others may claim: the last discard, or (`kong`) one being added to a kong, which can only be robbed. **/
	public var lastDiscard(default, null):Null<{seat:Int, tile:Int, kong:Bool}> = null;
	public var result(default, null):Null<HandResult> = null;

	/** The next draw is a kong replacement (for the rinshan / kong-replacement win). **/
	public var afterKong(default, null) = false;

	/** A tile drawn this turn was a replacement for a kong (still true while the player acts). **/
	public var replacementDraw(default, null) = false;

	/** Someone has called a tile or declared a kong: no more double riichi or wins on the first go-around. **/
	public var anyCallThisHand(default, null) = false;

	/** Tiles the player who just called can't discard this turn (swap calling, WRC 8.3). **/
	public var barred(default, null):Array<Int> = [];

	/**
		For a table on screen: the claims on every tile stay open until `closeClaims`, also when nobody can make one.
		Otherwise the next turn begins at once whenever nobody can, and that would tell what the others hold.
	**/
	public var holdClaims = false;

	/** Claims the other seats may make on the current discard; null once a seat has decided. **/
	public final pending:Array<Null<Array<Claim>>> = [null, null, null, null];

	final decisions:Array<Null<Claim>> = [null, null, null, null];
	final decided:Array<Bool> = [false, false, false, false];

	/** Whose hands the current discard completes, with or without a yaku. **/
	final completes:Array<Bool> = [false, false, false, false];

	/** The seat whose riichi waits for its discard to pass before the stake goes down, or -1. **/
	var declaring = -1;

	var dealersPassed = 0;
	final rng:rng.IRng;

	public function new(variant:Variant, names:Array<String>, rng:rng.IRng) {
		this.variant = variant;
		this.rng = rng;
		players = [for (n in names) new MjPlayer(n)];
		for (p in players) p.score = variant == Riichi ? 25000 : 500;
	}

	public inline function seatWind(seat:Int):Int return (seat - dealer + 4) % 4;

	public static inline function next(seat:Int):Int return (seat + 1) % 4;

	public var tilesLeft(get, never):Int;

	inline function get_tilesLeft():Int return wall.length;

	public function startHand():Void {
		if (phase == GameOver) throw 'The game is over';
		handNumber++;
		result = null;
		lastDiscard = null;
		afterKong = replacementDraw = anyCallThisHand = false;
		barred = [];
		declaring = -1;
		doraShown = 1;
		for (i in 0...4) {
			pending[i] = null;
			decided[i] = false;
		}
		wall = Tiles.wall(variant == Classic, rng);
		if (variant == Riichi) {
			var dead = wall.splice(wall.length - 14, 14);
			rinshan = dead.slice(0, 4);
			indicators = dead.slice(4, 9);
			ura = dead.slice(9, 14);
		} else {
			rinshan = [];
			indicators = [];
			ura = [];
		}
		for (p in players) {
			p.hand.resize(0);
			p.melds.resize(0);
			p.discards.resize(0);
			p.claimed.resize(0);
			p.sideways.resize(0);
			p.flowers.resize(0);
			p.liabilities.resize(0);
			p.drawn = -1;
			p.riichi = p.doubleRiichi = p.ippatsu = p.furitenTemp = p.furitenRiichi = false;
			p.firstTurn = true;
		}
		for (_ in 0...13) for (k in 0...4) players[(dealer + k) % 4].hand.push(wall.shift());
		// Classic: bonus tiles are laid face up and replaced at once from the back of the wall, the dealer's first.
		if (variant == Classic) for (k in 0...4) {
			var p = players[(dealer + k) % 4];
			var i = 0;
			while (i < p.hand.length) {
				if (Tiles.isBonus(p.hand[i])) {
					p.flowers.push(p.hand[i]);
					PlayLog.play((dealer + k) % 4, "sets aside " + Tiles.name(p.hand[i]));
					p.hand[i] = wall.pop();
				} else i++;
			}
		}
		for (p in players) Tiles.sort(p.hand);
		turn = dealer;
		phase = Draw;
	}

	/** The current seat draws (a kong replacement after a kong). An empty wall ends the hand. **/
	public function draw():Void {
		if (phase != Draw) throw 'Not time to draw';
		var p = players[turn];
		if (wall.length == 0) {
			exhaustiveDraw();
			return;
		}
		p.furitenTemp = false;
		PlayLog.play(turn, afterKong ? "draws a replacement tile" : "draws a tile");
		var tile = afterKong ? replacement() : wall.shift();
		replacementDraw = afterKong;
		afterKong = false;
		while (variant == Classic && Tiles.isBonus(tile)) {
			p.flowers.push(tile);
			PlayLog.play(turn, "sets aside " + Tiles.name(tile) + " and draws again");
			if (wall.length == 0) {
				exhaustiveDraw();
				return;
			}
			tile = wall.pop();
			replacementDraw = true;
		}
		p.hand.push(tile);
		Tiles.sort(p.hand);
		p.drawn = tile;
		phase = Act;
	}

	/**
		A kong's extra tile. Riichi: from the dead wall, which the last live tile
		joins so that it stays at fourteen; then the next dora indicator is turned
		over, before the discard, whatever kind of kong it was (WRC 8.13).
	**/
	function replacement():Int {
		if (variant == Classic) return wall.pop();
		var t = rinshan.shift();
		rinshan.push(wall.pop());
		doraShown++;
		PlayLog.note("New dora indicator: " + Tiles.name(indicators[doraShown - 1]));
		return t;
	}

	// --- Acting on your own turn ---

	public function canTsumo(seat:Int):Bool {
		if (phase != Act || seat != turn) return false;
		var p = players[seat];
		// Only with a freshly drawn tile: never straight after a pung or chow.
		if (p.drawn < 0 || !Analysis.isComplete(Tiles.counts(p.hand), p.melds.length)) return false;
		return variant == Classic || Scoring.riichi(this, seat, p.hand, p.drawn, true).valid;
	}

	/**
		Kinds this seat may kong now: four in hand (closed) or a pung plus the fourth
		(added). Only on a turn with a tile from the wall, never straight after a call
		(WRC 8.7.2, 8.7.3).
	**/
	public function kongOptions(seat:Int):Array<Int> {
		var p = players[seat];
		if (phase != Act || seat != turn || p.drawn < 0 || !kongsLeft()) return [];
		if (p.riichi) return riichiKong(p) ? [p.drawn] : [];
		var out = [];
		for (k in 0...Tiles.KINDS) if (p.count(k) == 4) out.push(k);
		for (m in p.melds) if (m.type == Pung && p.count(m.kind) > 0) out.push(m.kind);
		return out;
	}

	/** There's a replacement tile to draw, and in Riichi fewer than four kongs on the table. **/
	function kongsLeft():Bool {
		if (wall.length == 0) return false;
		var made = 0;
		for (p in players) made += p.kongs();
		return variant == Classic || made < MAX_KONGS;
	}

	/**
		A closed kong after riichi (WRC 8.9.1): only with the tile just drawn, only
		when the other three can be nothing but a pung in the ready hand, however it's
		read (a wait that would need a fifth copy of a tile counts too), and never
		changing the waits.
	**/
	static function riichiKong(p:MjPlayer):Bool {
		var kind = p.drawn, c = Tiles.counts(p.hand);
		if (c[kind] != 4) return false;
		c[kind]--;
		var before = Analysis.waits(c, p.melds.length, p.melded());
		for (w in 0...Tiles.KINDS) {
			c[w]++;
			for (d in Analysis.decompositions(c, p.melds.length)) {
				var pung = false;
				for (set in d.sets) if (set.kind == kind && !set.chow) pung = true;
				if (!pung) return false;
			}
			c[w]--;
		}
		c[kind] = 0;
		var held = p.melded();
		held[kind] = 4;
		return Analysis.waits(c, p.melds.length + 1, held).join(",") == before.join(",");
	}

	/** Riichi: a closed, ready-after-discard hand with 1,000 to stake and at least four tiles left. **/
	public function canRiichi(seat:Int):Bool {
		if (variant != Riichi || phase != Act || seat != turn) return false;
		var p = players[seat];
		return !p.riichi && p.closed && p.score >= RIICHI_STAKE && wall.length >= 4 && riichiDiscards(seat).length > 0;
	}

	/** Discards that leave the hand ready. **/
	public function riichiDiscards(seat:Int):Array<Int> {
		var p = players[seat];
		var out = [];
		var c = Tiles.counts(p.hand);
		for (k in 0...Tiles.KINDS) if (c[k] > 0) {
			c[k]--;
			if (Analysis.shanten(c, p.melds.length) == 0 && Analysis.waits(c, p.melds.length, p.melded()).length > 0) out.push(k);
			c[k]++;
		}
		return out;
	}

	/** After riichi the drawn tile must go (unless it wins); after a call the tiles in `barred` can't. **/
	public function legalDiscards(seat:Int):Array<Int> {
		var p = players[seat];
		if (p.riichi) return [p.drawn];
		var out = [];
		for (t in p.hand) if (out.indexOf(t) < 0 && barred.indexOf(t) < 0) out.push(t);
		return out;
	}

	/**
		Swap calling (WRC 8.3): after calling a tile the same tile can't be discarded,
		nor the one from the other end of the run it was called for. Hong Kong tables
		only bar the same tile.
	**/
	public static function barredBy(variant:Variant, claim:Claim, tile:Int):Array<Int> {
		return switch claim {
			case Pon: [tile];
			case Chi(low):
				var out = [tile];
				if (variant == Riichi) {
					if (tile == low && Tiles.rank(low) <= 6) out.push(low + 3);
					if (tile == low + 2 && Tiles.rank(low) >= 2) out.push(low - 1);
				}
				out;
			default: [];
		}
	}

	public function tsumo(seat:Int):Void {
		if (!canTsumo(seat)) throw 'Seat $seat cannot win now';
		PlayLog.play(seat, "wins on a self-drawn " + Tiles.name(players[seat].drawn) + " (tsumo)");
		win(seat, players[seat].drawn, -1);
	}

	public function kong(seat:Int, kind:Int):Void {
		if (kongOptions(seat).indexOf(kind) < 0) throw 'Seat $seat cannot kong $kind';
		var p = players[seat];
		p.drawn = -1;
		if (p.count(kind) == 4) {
			PlayLog.play(seat, "declares a closed kong of " + Tiles.name(kind));
			p.removeTiles(kind, 4);
			p.melds.push({type: ClosedKong, kind: kind, from: -1, called: -1, added: false});
			kongMade(seat);
			return;
		}
		PlayLog.play(seat, "adds to a kong of " + Tiles.name(kind));
		p.removeTiles(kind, 1);
		setAdded(p, kind, true);
		// Anyone who needs the tile may rob the kong before it counts. A closed kong can't be robbed (WRC 8.11.1).
		lastDiscard = {seat: seat, tile: kind, kong: true};
		openClaims();
	}

	/** Adds the fourth tile to a called pung, or takes it off again when the kong is robbed. **/
	static function setAdded(p:MjPlayer, kind:Int, added:Bool):Void {
		for (m in p.melds) if (m.kind == kind && m.type == (added ? Pung : Kong)) {
			m.type = added ? Kong : Pung;
			m.added = added;
		}
	}

	/** The kong stands: the seat that made it draws a replacement tile and goes on with its turn. **/
	function kongMade(seat:Int):Void {
		interrupt();
		turn = seat;
		afterKong = true;
		lastDiscard = null;
		phase = Draw;
	}

	/** A call or a kong breaks ippatsu and the first go-around for everyone. **/
	function interrupt():Void {
		anyCallThisHand = true;
		for (q in players) {
			q.ippatsu = false;
			q.firstTurn = false;
		}
	}

	public function discard(seat:Int, tile:Int, declareRiichi = false):Void {
		if (phase != Act || seat != turn) throw 'Seat $seat cannot discard now';
		if (legalDiscards(seat).indexOf(tile) < 0) throw 'Seat $seat cannot discard $tile';
		var p = players[seat];
		if (declareRiichi) {
			if (!canRiichi(seat) || riichiDiscards(seat).indexOf(tile) < 0) throw 'Riichi is not allowed with that discard';
			p.riichi = true;
			p.doubleRiichi = p.firstTurn && !anyCallThisHand;
			p.ippatsu = true;
			declaring = seat;
		} else if (p.riichi) p.ippatsu = false;
		// One tile in the pond lies sideways after riichi: when it's claimed, the next discard does (WRC 8.9).
		var turned = p.riichi;
		for (i in 0...p.discards.length) if (p.sideways[i] && !p.claimed[i]) turned = false;
		p.hand.remove(tile);
		p.discards.push(tile);
		p.claimed.push(false);
		p.sideways.push(turned);
		PlayLog.play(seat, "discards " + Tiles.name(tile) + (declareRiichi ? " and declares riichi" : ""));
		p.drawn = -1;
		p.firstTurn = false;
		replacementDraw = false;
		barred = [];
		lastDiscard = {seat: seat, tile: tile, kong: false};
		openClaims();
	}

	// --- Claims on a discard ---

	/** What `seat` may claim on the current discard (empty when nothing). **/
	public function claimOptions(seat:Int):Array<Claim> {
		var d = lastDiscard;
		if (d == null || seat == d.seat) return [];
		var p = players[seat];
		var t = d.tile;
		var out:Array<Claim> = [];
		if (completedBy(seat, t) && (variant == Classic || (!furiten(seat) && Scoring.riichi(this, seat, p.hand.concat([t]), t, false).valid))) out.push(Ron);
		// A kong's tile and the last discard can only be won on (WRC 8.4).
		if (d.kong || p.riichi || wall.length == 0) return out;
		var have = p.count(t);
		if (have >= 2) out.push(Pon);
		if (have >= 3 && kongsLeft()) out.push(Kan);
		if (seat == next(d.seat) && Tiles.isSuited(t)) {
			for (low in t - 2...t + 1) {
				if (low < 0 || !Tiles.isSuited(low) || Tiles.suit(low) != Tiles.suit(t) || Tiles.rank(low) > 7) continue;
				var need = [low, low + 1, low + 2];
				need.remove(t);
				if (p.count(need[0]) == 0 || p.count(need[1]) == 0) continue;
				// Not a call that leaves nothing to discard but swapped tiles.
				var rest = p.hand.copy();
				for (n in need) rest.remove(n);
				for (b in barredBy(variant, Chi(low), t)) while (rest.remove(b)) {}
				if (rest.length > 0) out.push(Chi(low));
			}
		}
		return out;
	}

	function completedBy(seat:Int, tile:Int):Bool {
		var p = players[seat], c = Tiles.counts(p.hand);
		c[tile]++;
		return Analysis.isComplete(c, p.melds.length);
	}

	function openClaims():Void {
		var any = false;
		for (s in 0...4) {
			var opts = claimOptions(s);
			completes[s] = s != lastDiscard.seat && completedBy(s, lastDiscard.tile);
			pending[s] = opts.length > 0 ? opts : null;
			decided[s] = opts.length == 0;
			decisions[s] = null;
			if (opts.length > 0) any = true;
		}
		phase = Claims;
		if (!any && !holdClaims) resolveClaims();
	}

	/** A seat takes a claim or passes (null). The table resolves once every seat with options has decided (see `holdClaims`). **/
	public function decide(seat:Int, claim:Null<Claim>):Void {
		if (phase != Claims || pending[seat] == null || decided[seat]) throw 'Seat $seat has nothing to decide';
		if (claim != null) {
			var ok = false;
			for (o in pending[seat]) if (Type.enumEq(o, claim)) ok = true;
			if (!ok) throw 'Seat $seat cannot claim $claim';
		}
		decided[seat] = true;
		decisions[seat] = claim;
		if (claim != null) PlayLog.play(seat, "calls " + (switch (claim) {
			case Chi(low): 'chi (a run from the ${Tiles.name(low)})';
			case Ron: "ron";
			case other: Std.string(other).toLowerCase();
		}) + " on " + Tiles.name(lastDiscard.tile));
		for (s in 0...4) if (!decided[s]) return;
		if (!holdClaims) resolveClaims();
	}

	/** Goes on with what was claimed, if anything, once everyone has decided. Only for `holdClaims`. **/
	public function closeClaims():Void {
		if (phase != Claims || undecided().length > 0) throw "The claims can't be closed now";
		resolveClaims();
	}

	/** Seats still to decide on the current discard. **/
	public function undecided():Array<Int> return [for (s in 0...4) if (pending[s] != null && !decided[s]) s];

	/** A win beats a pung or kong, which beats a chow. Of several winners only the first in turn after the discarder wins (WRC 8.2). **/
	function resolveClaims():Void {
		var d = lastDiscard;
		for (s in 0...4) pending[s] = null;
		for (i in 1...4) {
			var s = (d.seat + i) % 4;
			if (decisions[s] == Ron) {
				win(s, d.tile, d.seat);
				return;
			}
		}
		passed();
		if (d.kong) {
			kongMade(d.seat);
			return;
		}
		for (s in 0...4) if (decisions[s] == Pon || decisions[s] == Kan) {
			takeDiscard(s, decisions[s]);
			return;
		}
		for (s in 0...4) if (decisions[s] != null) {
			takeDiscard(s, decisions[s]);
			return;
		}
		nextTurn();
	}

	/**
		Nobody won on the tile. A riichi declared with it stands, so its stake goes
		down now (WRC 8.9), and everyone whose hand it completed is furiten, even
		without a yaku: until their next draw or call, or for the hand after riichi
		(WRC 8.11.2).
	**/
	function passed():Void {
		if (declaring >= 0) {
			players[declaring].score -= RIICHI_STAKE;
			riichiSticks++;
			PlayLog.play(declaring, 'stakes $RIICHI_STAKE points on the riichi');
			declaring = -1;
		}
		if (variant == Riichi) for (s in 0...4) if (completes[s]) {
			if (players[s].riichi) players[s].furitenRiichi = true;
			else players[s].furitenTemp = true;
		}
	}

	function takeDiscard(seat:Int, claim:Claim):Void {
		var d = lastDiscard;
		var p = players[seat];
		var from = players[d.seat];
		from.claimed[from.claimed.length - 1] = true;
		p.furitenTemp = false;
		barred = barredBy(variant, claim, d.tile);
		switch claim {
			case Pon:
				p.removeTiles(d.tile, 2);
				p.melds.push({type: Pung, kind: d.tile, from: d.seat, called: d.tile, added: false});
			case Kan:
				p.removeTiles(d.tile, 3);
				p.melds.push({type: Kong, kind: d.tile, from: d.seat, called: d.tile, added: false});
			case Chi(low):
				for (t in [low, low + 1, low + 2]) if (t != d.tile) p.hand.remove(t);
				p.melds.push({type: Chow, kind: low, from: d.seat, called: d.tile, added: false});
			case Ron:
				throw "A win isn't a meld";
		}
		if (variant == Riichi) noteLiability(p, d.seat, d.tile);
		if (claim == Kan) {
			kongMade(seat);
			return;
		}
		interrupt();
		lastDiscard = null;
		turn = seat;
		phase = Act;
	}

	/** Feeding the set that shows all three dragons, all four winds or the fourth kong makes a player liable for that yakuman. **/
	static function noteLiability(p:MjPlayer, feeder:Int, tile:Int):Void {
		var dragons = 0, winds = 0;
		for (m in p.melds) if (m.type != Chow) {
			if (Tiles.isDragon(m.kind)) dragons++;
			if (Tiles.isWind(m.kind)) winds++;
		}
		if (Tiles.isDragon(tile) && dragons == 3) p.liabilities.push({yakuman: Scoring.BIG_DRAGONS, seat: feeder});
		if (Tiles.isWind(tile) && winds == 4) p.liabilities.push({yakuman: Scoring.BIG_WINDS, seat: feeder});
		if (p.melds[p.melds.length - 1].type == Kong && p.kongs() == 4) p.liabilities.push({yakuman: Scoring.FOUR_KONGS, seat: feeder});
	}

	function nextTurn():Void {
		turn = next(turn);
		phase = Draw;
	}

	/** In furiten: a tile this seat waits on is among its own discards (claimed ones too), or it let one go by. **/
	public function furiten(seat:Int):Bool {
		var p = players[seat];
		if (p.furitenTemp || p.furitenRiichi) return true;
		for (w in p.waits()) if (p.discards.indexOf(w) >= 0) return true;
		return false;
	}

	/** What `seat` can see of the table, for the AI (§9.1). **/
	public function view(seat:Int):SeatView return new SeatView(this, seat);

	// --- Ending a hand ---

	function win(seat:Int, tile:Int, from:Int):Void {
		var p = players[seat];
		var robbed = from >= 0 && lastDiscard.kong;
		var tiles = from < 0 ? p.hand : p.hand.concat([tile]);
		var deltas = [0, 0, 0, 0];
		var lines:Array<String>, value:String, bonus:Array<String> = [];
		if (variant == Riichi) {
			var s = Scoring.riichi(this, seat, tiles, tile, from < 0);
			lines = s.lines;
			value = s.label;
			deltas = Scoring.riichiPayments(s, seat, from, dealer, honba, p.liabilities);
			deltas[seat] += riichiSticks * RIICHI_STAKE;
			if (honba > 0) bonus.push('honba ${300 * honba}');
			if (riichiSticks > 0) bonus.push('riichi sticks ${riichiSticks * RIICHI_STAKE}');
			riichiSticks = 0;
		} else {
			var s = Scoring.classic(this, seat, tiles, tile, from < 0);
			lines = s.lines;
			value = s.label;
			if (from >= 0) {
				deltas[from] -= 2 * s.points;
				deltas[seat] += 2 * s.points;
			} else for (q in 0...4) if (q != seat) {
				deltas[q] -= s.points;
				deltas[seat] += s.points;
			}
		}
		if (from >= 0) {
			var f = players[from];
			// The robbed kong is a pung again. A Riichi winner leaves the tile in the discarder's pond (WRC 8.11); in Classic it's taken.
			if (robbed) setAdded(f, tile, false);
			else if (variant == Classic) f.claimed[f.claimed.length - 1] = true;
			if (declaring == from) {
				// Won on the declaring discard: the riichi never stood and its stake stays with the player.
				f.riichi = f.doubleRiichi = f.ippatsu = false;
				declaring = -1;
				PlayLog.play(from, "takes the riichi stake back");
			}
		}
		for (q in 0...4) players[q].score += deltas[q];
		var verb = seat == 0 ? "win" : "wins";
		result = {
			winner: seat,
			from: from,
			tile: tile,
			robbed: robbed,
			title: from < 0 ? '${p.name} $verb by self-draw' : robbed ? '${p.name} $verb by robbing ${whose(from)} kong' : '${p.name} $verb on ${whose(from)} discard',
			lines: lines,
			value: value,
			bonus: bonus.length == 0 ? "" : "Plus " + bonus.join(" and "),
			deltas: deltas,
			shown: [for (q in 0...4) q == seat],
			ura: p.riichi ? ura.slice(0, doraShown) : [],
		};
		PlayLog.note('${result.title}: $value');
		endHand(seat == dealer);
	}

	function whose(seat:Int):String return seat == 0 ? "your" : '${players[seat].name}\'s';

	function exhaustiveDraw():Void {
		PlayLog.note("The wall is empty: the hand is a draw");
		var tenpai = [for (q in players) q.waits().length > 0];
		var deltas = [0, 0, 0, 0];
		var ready = [for (i in 0...4) if (tenpai[i]) i];
		if (variant == Riichi) {
			for (i in ready) PlayLog.play(i, "shows a ready hand");
			// Noten payments: 3,000 in all, from the players not ready to those who are.
			if (ready.length > 0 && ready.length < 4) for (i in 0...4) {
				deltas[i] = tenpai[i] ? Std.int(3000 / ready.length) : -Std.int(3000 / (4 - ready.length));
				players[i].score += deltas[i];
			}
		}
		result = {
			winner: -1,
			from: -1,
			tile: -1,
			robbed: false,
			title: "The wall is empty: a drawn hand",
			lines: [],
			value: "",
			bonus: "",
			deltas: deltas,
			shown: [for (i in 0...4) variant == Riichi && tenpai[i]],
			ura: [],
		};
		endHand(variant == Classic || tenpai[dealer], true);
	}

	function endHand(dealerKeeps:Bool, draw = false):Void {
		for (p in players) p.drawn = -1;
		if (variant == Riichi) honba = dealerKeeps || draw ? honba + 1 : 0;
		if (!dealerKeeps) {
			dealer = next(dealer);
			dealersPassed++;
		}
		var busted = false;
		for (p in players) if (variant == Riichi && p.score < 0) busted = true;
		phase = dealersPassed >= 4 || busted || handNumber >= MAX_HANDS ? GameOver : HandOver;
	}

	/** Seats in final order, best first. **/
	public function standings():Array<Int> {
		var order = [0, 1, 2, 3];
		order.sort((a, b) -> players[b].score - players[a].score);
		return order;
	}

	/** Dora tiles currently in play (face-up indicators). **/
	public function dora():Array<Int> return [for (i in 0...doraShown) Tiles.doraFrom(indicators[i])];

	/** The round and hand, like "East 2" (plus honba in Riichi). **/
	public function roundLabel():String {
		var dealerNumber = dealersPassed + 1;
		return 'East ${Std.int(Math.min(4, dealerNumber))}' + (variant == Riichi && honba > 0 ? ', $honba honba' : "");
	}
}
