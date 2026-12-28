// SPDX-License-Identifier: AGPL-3.0-or-later
package games.chess;

/** How well the opponent plays. **/
typedef Strength = {
	var name:String;

	/** Half-moves looked ahead at the most, with captures followed further, and positions looked at. **/
	var depth:Int;

	var positions:Int;

	/** How often a slightly worse move is played, and how much worse it may be, in hundredths of a pawn. **/
	var slips:Float;

	var within:Int;
}

/**
	The opponent at the garden chess board. Everything about a chess position
	is in plain sight, so this player is given the whole game. It thinks in
	slices: `begin`, then `think` until that gives a move.
**/
class ChessPlayer {
	public static final STRENGTHS:Array<Strength> = [
		{name: "Friendly", depth: 1, positions: 20000, slips: .5, within: 150},
		{name: "Club", depth: 3, positions: 60000, slips: .25, within: 60},
		{name: "Master", depth: 12, positions: 300000, slips: 0, within: 0},
	];

	public var strength:Strength;

	final rng:rng.IRng;
	var search:Null<ChessSearch> = null;
	var known = Move.NONE;

	public function new(strength:Strength, rng:rng.IRng) {
		this.strength = strength;
		this.rng = rng;
	}

	public var thinking(get, never):Bool;

	inline function get_thinking():Bool return search != null || known != Move.NONE;

	/** Starts on the position the game is in. **/
	public function begin(game:ChessGame):Void {
		var p = game.replay();
		known = Openings.pick(p, rng);
		search = known == Move.NONE ? new ChessSearch(p, strength.depth, strength.positions, strength.within) : null;
	}

	/** Drops what it was thinking about. **/
	public function forget():Void {
		search = null;
		known = Move.NONE;
	}

	/** Thinks about `positions` more positions. Gives the move once it has made up its mind, and NONE until then. **/
	public function think(positions:Int):Move {
		if (known != Move.NONE) {
			var m = known;
			forget();
			return m;
		}
		if (search == null || !search.think(positions)) return Move.NONE;
		var m = choose(search.ranked);
		search = null;
		return m;
	}

	/** The best move, or now and then one that's nearly as good. Never while there's a forced mate to give or to escape. **/
	function choose(ranked:Array<ChessSearch.RankedMove>):Move {
		var best = ranked[0];
		if (strength.slips <= 0 || Math.abs(best.score) > ChessSearch.MATED || !rng.chance(strength.slips)) return best.move;
		var near = [for (r in ranked) if (r != best && best.score - r.score < strength.within) r.move];
		return near.length == 0 ? best.move : near[rng.below(near.length)];
	}

	/** Starts to consider a draw that the other side, whose move it is, has offered. **/
	public function consider(game:ChessGame):Void {
		known = Move.NONE;
		search = new ChessSearch(game.replay(), strength.depth, strength.positions);
	}

	/** Considers it for `positions` more positions. Gives the answer once there is one, and null until then. **/
	public function answer(positions:Int):Null<Bool> {
		if (search == null || !search.think(positions)) return null;
		var yes = takesDraw(-search.ranked[0].score, search.position);
		search = null;
		return yes;
	}

	/**
		Whether it takes a draw, for what the position is worth to it: gladly when it stands clearly worse, and when an
		ending that has gone on for a while is about even.
	**/
	public static function takesDraw(worth:Int, p:Position):Bool
		return worth < -80 || worth <= 20 && p.number >= 30 && p.phase <= 10;
}
