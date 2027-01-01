// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

/** The heights of the drive's fountain (§4.1) and the arc of its cherub's own contribution, from the middle of the basin toward the front doors. **/
class CherubStream {
	/** The water in the basin and in the bowl over it, and how wide the bowl is. **/
	public static inline var POOL = .5;

	public static inline var BOWL_WATER = 1.88;
	public static inline var BOWL = 1.75;

	/** What the cherub stands on. **/
	public static inline var STAND = 2.55;

	/** Where the stream starts, behind his hand, and how fast it leaves, forward and up. **/
	public static inline var FROM_Y = .28;

	public static inline var FROM_Z = STAND + .79;
	public static inline var FORWARD = 2.7;
	public static inline var UPWARD = 1.75;

	/** Seconds from his hip to the basin. **/
	public static function flight():Float return (UPWARD + Math.sqrt(UPWARD * UPWARD + 2 * FountainFlow.GRAVITY * (FROM_Z - POOL))) / FountainFlow.GRAVITY;

	/** How far out it is after `t` seconds, and how high. **/
	public static inline function out(t:Float):Float return FROM_Y + FORWARD * t;

	public static inline function height(t:Float):Float return FROM_Z + UPWARD * t - .5 * FountainFlow.GRAVITY * t * t;

	/** How far out it lands. **/
	public static function lands():Float return out(flight());
}
