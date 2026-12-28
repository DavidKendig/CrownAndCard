// SPDX-License-Identifier: AGPL-3.0-or-later
package games.chess;

/**
	One chess move packed into an Int: the squares it goes from and to, the
	piece a pawn turns into, and what kind of move it is. Squares are
	`rank * 16 + file`, both from 0, so a1 is 0 and h8 is 0x77 (see Position).
**/
abstract Move(Int) from Int to Int {
	/** No move at all. a1 to a1 can't be played, so 0 is free. **/
	public static inline var NONE:Move = 0;

	public static inline var PLAIN = 0;
	public static inline var CASTLE = 1;
	public static inline var EN_PASSANT = 2;
	public static inline var DOUBLE_STEP = 3;

	public var from(get, never):Int;
	public var to(get, never):Int;

	/** The piece type a pawn becomes, or 0. **/
	public var promotion(get, never):Int;

	public var kind(get, never):Int;

	public static inline function make(from:Int, to:Int, promotion = 0, kind = PLAIN):Move
		return from | to << 7 | promotion << 14 | kind << 17;

	inline function get_from():Int return this & 127;

	inline function get_to():Int return (this >> 7) & 127;

	inline function get_promotion():Int return (this >> 14) & 7;

	inline function get_kind():Int return this >> 17;
}
