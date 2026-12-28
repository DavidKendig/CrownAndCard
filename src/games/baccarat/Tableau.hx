// SPDX-License-Identifier: AGPL-3.0-or-later
package games.baccarat;

import cards.Card;

/** What a baccarat coup can come to, and what punto banco takes bets on. **/
enum abstract Side(Int) to Int {
	var Player = 0;
	var Banker = 1;
	var Tie = 2;

	public static final ALL:Array<Side> = [Player, Banker, Tie];

	public var name(get, never):String;

	function get_name():String return ["Player", "Banker", "Tie"][this];

	/** The side across the table; a tie has none. **/
	public var other(get, never):Side;

	function get_other():Side return abstract == Player ? Banker : abstract == Banker ? Player : Tie;
}

/**
	What every baccarat game shares (§6.4): the card values, the naturals and the third-card table. Punto banco
	follows the table to the letter; chemin de fer leaves the players three choices in it.
**/
class Tableau {
	/** An ace counts 1, tens and court cards nothing, the rest their spots. **/
	public static function value(c:Card):Int
		return c.rank == Card.ACE ? 1 : c.rank >= 10 ? 0 : c.rank;

	/** The last digit of the sum. **/
	public static function total(cards:Array<Card>):Int {
		var sum = 0;
		for (c in cards) sum += value(c);
		return sum % 10;
	}

	/** An 8 or a 9 in two cards ends the coup at once. **/
	public static inline function natural(total:Int):Bool return total >= 8;

	/** The player's hand draws on 0 to 5. **/
	public static inline function playerDraws(total:Int):Bool return total <= 5;

	/** The banker's hand answers the player's third card, or draws like the player when there was none. `third` is that card's value. **/
	public static function bankerDraws(total:Int, third:Null<Int>):Bool {
		if (third == null) return total <= 5;
		return switch total {
			case 0, 1, 2: true;
			case 3: third != 8;
			case 4: third >= 2 && third <= 7;
			case 5: third >= 4 && third <= 7;
			case 6: third == 6 || third == 7;
			default: false;
		}
	}

	/**
		Chemin de fer: with 5, whoever plays for the punters may draw or stand. Playing `alone`, for nobody's chips but
		their own, they may on anything except 0 (pagat.com; Galicia's casino rules free whoever calls banco).
	**/
	public static inline function punterMayChoose(total:Int, alone = false):Bool return total == 5 || alone && total > 0;

	/**
		Chemin de fer: the two cases left to the banker, 3 against a third card of 9 and 5 against a 4
		(pagat.com, and Scarne's rules as Wizard of Odds gives them). They're the closest calls in the table.
	**/
	public static function bankerMayChoose(total:Int, third:Null<Int>):Bool
		return total == 3 && third == 9 || total == 5 && third == 4;

	public static function winner(player:Int, banker:Int):Side
		return player > banker ? Player : banker > player ? Banker : Tie;
}
