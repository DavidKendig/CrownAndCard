// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

/** How a game's station is built. **/
enum abstract StationShape(String) to String {
	/** A rectangular table with a dealer's side. **/
	var Table = "table";

	/** A round table, played from any side. **/
	var Round = "round";

	/** The craps tub: a table with a raised rail all round. **/
	var Tub = "tub";

	/** An upright wheel behind a betting counter. **/
	var Wheel = "wheel";

	/** A bank of machines, one per meter. **/
	var Machines = "machines";
}

/** A table (or machine bank) for one game, at its real size. **/
typedef Station = {
	/** The name map files use. **/
	var game:String;

	var label:String;

	/** The game it opens in ui.CardTableUI, or null while that game hasn't been written. **/
	var play:Null<String>;

	var shape:StationShape;

	/** Width along the guests' side and depth, in meters. **/
	var w:Float;

	var d:Float;

	/** Its picture, a PNG under res/: the playing surface, the wheel, or a machine's front. **/
	var top:String;

	/** The wheel's betting layout, or a bank's other machine fronts. **/
	@:optional var more:Array<String>;
}

/**
	The catalog of game stations a map can place with the `gameTable` fixture
	(§4.3). Sizes are what each game really needs, so the walkthrough shows
	whether a room can hold them. The guests' side faces south until turned.
**/
class GameTables {
	/** How thick the craps tub's rail is; its layout fills the floor inside it. **/
	public static inline var RAIL = .14;

	/** Depth of the Big Six wheel's betting counter. **/
	public static inline var COUNTER = .7;

	/** How far the wheel's face stands in front of its station's back edge. **/
	public static inline var WHEEL_BACK = .32;

	/** Each game has its own table top, named after it. **/
	static function picture(game:String):String return 'manor/table-$game.png';

	static function table(game:String, label:String, play:Null<String>, w:Float, d:Float):Station
		return {game: game, label: label, play: play, shape: Table, w: w, d: d, top: picture(game)};

	static function round(game:String, label:String, play:Null<String>, size:Float):Station
		return {game: game, label: label, play: play, shape: Round, w: size, d: size, top: picture(game)};

	public static final ALL:Array<Station> = [
		// The casino
		table("blackjack", "Blackjack", "Blackjack", 2.4, 1.2),
		table("baccarat", "Baccarat", "Baccarat", 4.2, 1.6),
		table("three-card-poker", "Three Card Poker", "Three Card Poker", 2.4, 1.2),
		table("roulette", "Roulette", "Roulette", 2.8, 1.575),
		{game: "craps", label: "Craps", play: "Craps", shape: Tub, w: 3.7, d: 1.7, top: picture("craps")},
		table("holdem", "Texas Hold'em", "Texas Hold'em", 2.8, 1.575),
		table("stud", "Seven-Card Stud", "Seven-card stud", 2.8, 1.575),
		table("draw", "Five-Card Draw", "Five-card draw", 2.4, 1.35),
		table("chemin-de-fer", "Chemin de Fer", "Chemin de Fer", 4.2, 1.6),
		round("liars-dice", "Liar's Dice", "Liar's Dice", 1.6),
		table("chuck-a-luck", "Chuck-a-luck", "Chuck-a-luck", 2.4, 1.2),
		{game: "big-six", label: "Big Six Wheel", play: "Big Six Wheel", shape: Wheel, w: 2.6, d: 1.8, top: picture("big-six"), more: ["manor/big-six-layout.png"]},
		{game: "slots", label: "Slots", play: "Slots", shape: Machines, w: 8, d: .8, top: "manor/machine-slots-1.png",
			more: ["manor/machine-slots-2.png", "manor/machine-slots-3.png"]},
		{game: "video-poker", label: "Video Poker", play: "Video Poker", shape: Machines, w: 6, d: .8, top: "manor/machine-poker.png"},
		table("mahjong", "Classic Mahjong", "Classic Mahjong", 1.1, 1.1),
		table("riichi", "Riichi Mahjong", "Riichi Mahjong", 1.1, 1.1),
		// The library: partnership and rummy games
		table("euchre", "Euchre", "Euchre", 1.3, 1.3),
		table("hearts", "Hearts", "Hearts", 1.3, 1.3),
		table("spades", "Spades", "Spades", 1.3, 1.3),
		table("bridge", "Bridge", "Bridge", 1.3, 1.3),
		table("canasta", "Canasta", "Canasta", 1.3, 1.3),
		table("gin-rummy", "Gin Rummy", "Gin Rummy", 1.3, 1.3),
		// The saloon: parlour games
		round("go-fish", "Go Fish", "Go Fish", 1.4),
		round("slapjack", "Slapjack", "Slapjack", 1.4),
		round("war", "War", "War", 1.4),
		round("rat-screw", "Egyptian Rat Screw", "Egyptian Rat Screw", 1.4),
		round("durak", "Durak", "Durak", 1.4),
		round("solitaire", "Solitaire", "Solitaire", 1.2),
	];

	/** Every picture a station shows. **/
	public static function pictures(s:Station):Array<String> return s.more == null ? [s.top] : [s.top].concat(s.more);

	/** The front of the machine at place `i` in its bank. They take turns, so neighbors never show the same reels. **/
	public static function front(s:Station, i:Int):String {
		var fronts = pictures(s);
		return fronts[i % fronts.length];
	}

	public static function get(game:Null<String>):Null<Station> {
		for (s in ALL) if (s.game == game) return s;
		return null;
	}

	/** Quarter turns counter-clockwise from the south-facing default, from a facing in degrees. **/
	public static function turns(facing:Null<Float>):Int {
		if (facing == null) return 0;
		var t = Math.round((facing + 90) / 90) % 4;
		return t < 0 ? t + 4 : t;
	}

	/** Turns a point given relative to an anchor. **/
	public static function turn(x:Float, y:Float, turns:Int):{x:Float, y:Float} {
		return switch turns & 3 {
			case 1: {x: -y, y: x};
			case 2: {x: -x, y: -y};
			case 3: {x: y, y: -x};
			default: {x: x, y: y};
		}
	}

	/** Adds a station's collision and woodwork, on a floor at height `z`. **/
	public static function furnish(map:GridMap, s:Station, ax:Float, ay:Float, facing:Null<Float>, z:Float = 0):Void {
		var t = turns(facing);
		function box(x0:Float, y0:Float, x1:Float, y1:Float, base:Float, top:Float, topTex:String, sideTex:String, solid = true, hidden = false) {
			var a = turn(x0, y0, t), b = turn(x1, y1, t);
			map.props.push({
				x0: ax + Math.min(a.x, b.x), y0: ay + Math.min(a.y, b.y), x1: ax + Math.max(a.x, b.x), y1: ay + Math.max(a.y, b.y),
				baseZ: base + z, height: top + z, topTex: topTex, sideTex: sideTex, solid: solid, hidden: hidden,
			});
		}
		var w = s.w / 2, d = s.d / 2;
		switch s.shape {
			case Table:
				// A deep apron on four turned legs; the hidden box stops anyone walking under it.
				box(-w, -d, w, d, 0, .9, "tableWood", "tableWood", true, true);
				box(-w, -d, w, d, .66, .9, "tableWood", "tableApron", false);
				for (dx in [-w + .14, w - .14]) for (dy in [-d + .14, d - .14])
					box(dx - .07, dy - .07, dx + .07, dy + .07, 0, .66, "banisterWood", "banisterWood", false);
				if (s.w > 3) box(-.3, -.3, .3, .3, 0, .66, "tableWood", "tableWood", false);
			case Tub:
				box(-w, -d, w, d, 0, .54, "tableWood", "flutedWood");
				box(-w - .02, -d - .02, w + .02, d + .02, .54, .78, "tableWood", "tableApron", false);
				// A wooden rail all round, lined with studded rubber for the dice to bounce off.
				var lining = RAIL - .02;
				function rail(x0:Float, y0:Float, x1:Float, y1:Float, tex:String) {
					box(x0, y0, x1, y1, .78, 1.04, "banisterWood", tex, false);
					box(-x1, -y1, -x0, -y0, .78, 1.04, "banisterWood", tex, false);
				}
				rail(-w, d - lining, w, d, "tableWood");
				rail(w - lining, lining - d, w, d - lining, "tableWood");
				rail(lining - w, d - RAIL, w - lining, d - lining, "crapsRubber");
				rail(w - RAIL, RAIL - d, w - lining, d - RAIL, "crapsRubber");
			case Round:
				map.props.push({x0: ax - w, y0: ay - w, x1: ax + w, y1: ay + w, baseZ: z, height: .78 + z, topTex: "banisterWood", sideTex: "banisterWood",
					kind: "roundTable", collisionRadius: w});
			case Wheel:
				// Betting counter in front; the wheel stands on a post behind it.
				box(-w, -d, w, -d + COUNTER, 0, .71, "tableWood", "flutedWood");
				box(-w, -d - .02, w, -d + COUNTER + .02, .71, .95, "tableWood", "tableApron", false);
				box(-.12, d - .3, .12, d - .06, 0, 1.2, "banisterWood", "banisterWood", false);
				box(-.7, d - .45, .7, d, 0, .14, "tableWood", "tableWood");
				box(-w, d - .45, w, d, 0, 2, "tableWood", "tableWood", true, true);
				// The pointer hangs from an arm over the wheel's rim: a leather tongue that its pins flick as they pass.
				var face = d - WHEEL_BACK;
				box(-.02, face + .04, .02, face + .07, 1.2, 2.72, "brass", "brass", false);
				box(-.03, face - .05, .03, face + .07, 2.72, 2.75, "brass", "brass", false);
				box(-.05, face - .05, .05, face - .01, 2.65, 2.72, "brass", "brass", false);
				box(-.03, face - .035, .03, face - .015, 2.53, 2.65, "leather", "leather", false);
				box(-.03, face - .04, .03, face - .01, 2.5, 2.53, "brass", "brass", false);
			case Machines:
				box(-w, -d, w, d, 0, .12, "brass", "brass");
				box(-w, -d + .04, w, d, .12, 2.0, "tableWood", "tableWood");
		}
	}

	/** Standing at a station and facing it, from the guests' side (any side of a round table). **/
	public static function at(s:Station, ax:Float, ay:Float, facing:Null<Float>, x:Float, y:Float, yaw:Float):Bool {
		var t = turns(facing), p = turn(x - ax, y - ay, -t & 3), look = turn(Math.cos(yaw), Math.sin(yaw), -t & 3);
		var w = s.w / 2, d = s.d / 2;
		// Four-handed tables have no dealer, so every side is a seat.
		var anySide = s.shape == Round || s.w == s.d;
		if (!anySide && p.y > (s.shape == Wheel ? -d + COUNTER : d)) return false;
		var nx = Math.max(-w, Math.min(w, p.x)), ny = Math.max(-d, Math.min(d, p.y));
		var dx = p.x - nx, dy = p.y - ny;
		// Close enough to lean over from behind the chairs.
		if (dx * dx + dy * dy > 1.4 * 1.4) return false;
		// Facing the nearest part of the table's middle, within about 55 degrees.
		var reach = Math.max(0, w - d), tx = Math.max(-reach, Math.min(reach, p.x)) - p.x, ty = -p.y;
		var len = Math.sqrt(tx * tx + ty * ty);
		return len < 1e-6 || (look.x * tx + look.y * ty) / len > .57;
	}
}
