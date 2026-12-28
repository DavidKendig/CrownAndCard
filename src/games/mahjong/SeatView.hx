// SPDX-License-Identifier: AGPL-3.0-or-later
package games.mahjong;

import games.mahjong.MahjongGame;

/** What everyone can see of a player: their pond and melds, and whether they declared riichi. **/
typedef OpenSeat = {discards:Array<Int>, claimed:Array<Bool>, melds:Array<Meld>, riichi:Bool};

/**
	The table as one seat sees it (§9.1): its own tiles, everything lying face up,
	and the choices it has. The house players decide from this alone, so they
	can't know another hand, the wall or a face-down dora indicator.
**/
class SeatView {
	public final variant:Variant;
	public final seat:Int;

	/** This seat's concealed tiles, sorted, the drawn one included. **/
	public final hand:Array<Int>;

	/** The tile drawn this turn, or -1. **/
	public final drawn:Int;

	public final seats:Array<OpenSeat>;

	/** The dora indicators that are face up. **/
	public final indicators:Array<Int>;

	/** This seat's wind and the round's, as tile kinds. **/
	public final seatWind:Int;

	public final roundWind:Int;

	/** On this seat's turn: whether it can win, the kongs and discards it may make, and the discards it may declare riichi with. **/
	public final canWin:Bool;

	public final kongs:Array<Int>;
	public final legal:Array<Int>;
	public final riichi:Array<Int>;

	/** What this seat may claim of `offered`, the tile the others can take; empty when nothing. **/
	public final claims:Array<Claim>;

	public final offered:Int;

	public function new(game:MahjongGame, seat:Int) {
		var p = game.players[seat], mine = game.phase == Act && game.turn == seat;
		variant = game.variant;
		this.seat = seat;
		hand = p.hand.copy();
		drawn = p.drawn;
		seats = [for (q in game.players) {discards: q.discards.copy(), claimed: q.claimed.copy(), melds: q.melds.copy(), riichi: q.riichi}];
		indicators = variant == Riichi ? game.indicators.slice(0, game.doraShown) : [];
		seatWind = Tiles.EAST + game.seatWind(seat);
		roundWind = Tiles.EAST + game.roundWind;
		canWin = game.canTsumo(seat);
		kongs = game.kongOptions(seat);
		legal = mine ? game.legalDiscards(seat) : [];
		riichi = game.canRiichi(seat) ? game.riichiDiscards(seat) : [];
		claims = game.pending[seat] == null ? [] : game.pending[seat].copy();
		offered = game.lastDiscard == null ? -1 : game.lastDiscard.tile;
	}

	public var melds(get, never):Array<Meld>;

	function get_melds():Array<Meld> return seats[seat].melds;
}
