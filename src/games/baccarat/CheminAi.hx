// SPDX-License-Identifier: AGPL-3.0-or-later
package games.baccarat;

import games.baccarat.CheminDeFer;

/** How someone plays chemin de fer. Chances run from 0 to 1. **/
typedef CheminStyle = {
	/** The bank they like to open with. **/
	var bank:Int;

	/** How likely they are to want the bank. **/
	var eager:Float;

	/** How likely they are to play on after a win, and after how many they stop in any case. **/
	var stay:Float;

	var stop:Int;

	/** How likely they are to call banco on a bank worth it (`worth` and up), and on one that has just beaten them. **/
	var banco:Float;

	var worth:Int;
	var suivi:Float;

	/** The share of the bank they stake otherwise. **/
	var share:Float;

	/** How likely they are to draw where the rules let them choose: 5 for the punters, and 3 against a 9 and 5 against a 4 for the bank. **/
	var five:Float;

	var nine:Float;
	var four:Float;

	/** What they say for a banco, and taking the bank. **/
	var words:{banco:String, bank:String};
}

/** What a seat knows when a bank is up: what everyone can see, and its own purse. **/
typedef BankView = {
	/** The bank and what's still open of it. **/
	var bank:Int;

	var open:Int;
	var purse:Int;
	var suivi:Bool;

	/** The player holds the bank. **/
	var players:Bool;

	/** Nobody has staked anything, and no house player will be asked after this one. **/
	var needed:Bool;
}

/**
	The house players at chemin de fer (§8.1, §9.2). Every decision is a function of what that seat can see: the
	money on the table, its own purse and, playing a hand, that hand's total and the punters' third card.
**/
class CheminAi {
	/** By the book: finishes the player's hand if they leave in the middle of one. **/
	public static final BOOK:CheminStyle = {bank: 5, eager: 0, stay: 0, stop: 0, banco: 0, worth: 0, suivi: 0, share: 0, five: 1, nine: 1, four: 1, words: {banco: "", bank: ""}};

	/** Loud, bold and superstitious: always a card on 5, and never a fourth coup with the same bank. **/
	public static final COLONEL:CheminStyle = {bank: 20, eager: .95, stay: .95, stop: 3, banco: .3, worth: 10, suivi: .4, share: .4, five: 1, nine: 1, four: 1,
		words: {banco: "Banco, by Jove!", bank: "I'll hold the fort"}};

	/** Bored by small stakes. Big banks, big bancos, and she never lets one that beat her go. **/
	public static final ILSE:CheminStyle = {bank: 40, eager: .9, stay: .9, stop: 20, banco: .5, worth: 20, suivi: .95, share: .5, five: .7, nine: 1, four: .8,
		words: {banco: "Banco. Naturally.", bank: "At last, my bank"}};

	/** Cool and needling: stands on 5 to make the bank guess, and goes after the player's bank before any other. **/
	public static final CRAKE:CheminStyle = {bank: 15, eager: .85, stay: .6, stop: 5, banco: .12, worth: 5, suivi: .3, share: .3, five: .15, nine: .7, four: .35,
		words: {banco: "Banco. Nervous?", bank: "My turn"}};

	/** Small stakes, and choices no one can read, herself included. **/
	public static final ZELENKA:CheminStyle = {bank: 10, eager: .6, stay: .55, stop: 7, banco: .08, worth: 5, suivi: .15, share: .2, five: .5, nine: .5, four: .5,
		words: {banco: "Fate says banco", bank: "The shoe calls me"}};

	/** The bank they'd put up, or 0 to decline. `again`: nobody wanted it the first time round. **/
	public static function open(style:CheminStyle, least:Int, purse:Int, again:Bool, rng:rng.IRng):Int {
		var most = Std.int(Math.min(CheminDeFer.MAX_BANK, purse));
		if (least > most) return 0;
		// A bank passed on for much more than they'd open themselves tempts them less, and so does one that would clean them out.
		var tempted = style.eager * (least > style.bank * 2 ? .4 : 1) * (least * 2 > purse ? .3 : 1);
		if (!again && !rng.chance(tempted)) return 0;
		var like = Std.int(Math.min(style.bank, purse / 2));
		return Std.int(Math.max(least, Math.min(most, like)));
	}

	/** The bank they'd play again with, or 0 to pass it. **/
	public static function keep(style:CheminStyle, bank:Int, least:Int, wins:Int, purse:Int, rng:rng.IRng):Int {
		if (bank + purse < least || wins >= style.stop || !rng.chance(style.stay)) return 0;
		return Std.int(Math.max(least, Math.min(CheminDeFer.MAX_BANK, bank)));
	}

	public static function call(style:CheminStyle, view:BankView, rng:rng.IRng):Call {
		var appetite = view.suivi ? style.suivi : view.bank < style.worth ? 0 : style.banco * (view.players && style == CRAKE ? 3.5 : 1);
		if (view.purse >= view.bank * 2 && rng.chance(appetite)) return Banco;
		if (view.suivi || view.open <= 0) return Pass;
		var stake = Math.round(view.bank * style.share * (.5 + rng.nextFloat()));
		if (view.bank < style.worth && !view.needed) stake = rng.chance(.5) ? Std.int(stake / 2) : 0;
		stake = Std.int(Math.min(Math.min(stake, view.open), view.purse / 3));
		if (stake < 1) return view.needed ? Stake(1) : Pass;
		return Stake(stake);
	}

	/** Whether to draw with a 5 for the punters. **/
	public static function punterDraws(style:CheminStyle, rng:rng.IRng):Bool return rng.chance(style.five);

	/** Whether the bank draws where it may choose: with 3 against a 9, or 5 against a 4. **/
	public static function bankerDraws(style:CheminStyle, total:Int, rng:rng.IRng):Bool
		return rng.chance(total == 3 ? style.nine : style.four);

	/** Plays whatever `table.toAct` has to decide, in that seat's style. **/
	public static function act(table:CheminDeFer, styles:Array<CheminStyle>, rng:rng.IRng):Void {
		var i = table.toAct, seat = table.seats[i], style = styles[i];
		switch table.phase {
			case Offering:
				var stake = open(style, table.least, seat.purse, table.offeredTwice, rng);
				if (stake > 0) {
					table.takeBank(stake);
					seat.said = style.words.bank;
				} else table.declineBank();
			case Calling:
				var view = {bank: table.bank, open: table.open, purse: seat.purse, suivi: table.suivi, players: table.banker == 0,
					needed: table.covered == 0 && table.lastHouseCaller};
				var c = call(style, view, rng);
				table.call(c);
				if (c == Banco && !view.suivi) seat.said = style.words.banco;
			case Keeping:
				var stake = keep(style, table.bank, table.least, table.wins, seat.purse, rng);
				if (stake > 0) table.keepBank(stake) else table.passBank();
			case PunterTurn:
				// Even alone, when the rules would let them, none of them breaks the table but on 5.
				table.draw(Tableau.punterMayChoose(table.punterTotal) ? punterDraws(style, rng) : table.mustDraw);
			case BankerTurn:
				table.draw(table.free ? bankerDraws(style, table.bankerTotal, rng) : table.mustDraw);
			case Ready, Showdown:
		}
	}
}
