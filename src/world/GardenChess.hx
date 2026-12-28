// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

import games.chess.ChessGame;
import games.chess.Move;
import games.chess.Position;
import world.GridMap.Prop;

/** One stretch of a man's way across the garden: where it ends, and how it's covered. **/
private typedef Way = {
	var x:Float;
	var y:Float;
	var z:Float;

	/** Seconds of standing still first, then of moving. **/
	var wait:Float;

	var time:Float;

	/** How high he jumps on the way (0: he glides). **/
	var hop:Float;

	/** Walks off with short steps instead of gliding. **/
	var walks:Bool;

	/** What he is once he's there. **/
	var type:Int;
}

/** One of the thirty-two men of a garden chess set, and where he stands in the world. **/
class Chessman {
	/** 0 for a white man, 1 for a black one. **/
	public final side:Int;

	/** What he is in the game (Position.PAWN to KING), and what he looks like: a pawn changes only once he has arrived. **/
	public var type:Int;

	public var shape(default, null):Int;

	/** The square he stands on, or -1 for one who's been taken. **/
	public var square = -1;

	/** Which of the places beside the board he has, once he's been taken. -1 when there's none for him, and he's put away. **/
	public var spot = -1;

	/** What walkers bump into. It's where he's going, not where he is. **/
	public final prop:Prop;

	/** Where he's seen, in the world, with his foot at `z`. **/
	public var x(default, null):Float;

	public var y(default, null):Float;
	public var z(default, null):Float;
	public var moving(get, never):Bool;

	inline function get_moving():Bool return ways.length > 0;

	final ways:Array<Way> = [];
	var clock = 0.;

	// Where the stretch he's on began.
	var fromX:Float;
	var fromY:Float;
	var fromZ:Float;

	/** Meters between two short steps of a man walking off, and how high they are. **/
	static inline var STEP = .34;

	static inline var STEP_UP = .05;

	public function new(side:Int, type:Int, prop:Prop, x:Float, y:Float, z:Float) {
		this.side = side;
		this.type = shape = type;
		this.prop = prop;
		this.x = fromX = x;
		this.y = fromY = y;
		this.z = fromZ = z;
	}

	/** Adds a stretch to his way. **/
	public function go(x:Float, y:Float, z:Float, time:Float, wait = 0., hop = 0., walks = false):Void {
		if (ways.length == 0) clock = 0;
		ways.push({x: x, y: y, z: z, wait: wait, time: time, hop: hop, walks: walks, type: type});
	}

	/** Forgets the rest of his way and stays where he's got to. **/
	public function halt():Void {
		ways.resize(0);
		fromX = x;
		fromY = y;
		fromZ = z;
	}

	/** Where he's going, or stands. **/
	public function goal():{x:Float, y:Float}
		return ways.length > 0 ? {x: ways[ways.length - 1].x, y: ways[ways.length - 1].y} : {x: x, y: y};

	public function update(dt:Float):Void {
		if (ways.length == 0) return;
		clock += dt;
		while (ways.length > 0) {
			var w = ways[0], t = w.time <= 0 ? 1. : (clock - w.wait) / w.time;
			if (t < 1) {
				if (t < 0) t = 0;
				var far = Math.sqrt((w.x - fromX) * (w.x - fromX) + (w.y - fromY) * (w.y - fromY)), k = w.walks ? t : t * t * (3 - 2 * t);
				x = fromX + (w.x - fromX) * k;
				y = fromY + (w.y - fromY) * k;
				z = fromZ + (w.z - fromZ) * k + w.hop * 4 * t * (1 - t) + (w.walks ? STEP_UP * Math.abs(Math.sin(Math.PI * far * t / STEP)) : 0);
				return;
			}
			x = fromX = w.x;
			y = fromY = w.y;
			z = fromZ = w.z;
			shape = w.type;
			clock -= w.wait + w.time;
			ways.shift();
		}
	}
}

/**
	A garden chess board (§4.3) with its knee-high men: the game standing on
	it, and where every man is while it's played. It starts with an unfinished
	Italian Game, and whoever plays leaves it as it stands.

	The men glide to their squares and knights hop. One who's taken walks off
	between the ranks and stands in the rows beside the board, at the right
	hand of the side that took him. Walkers bump into the men where they're
	going to stand from the moment they set off.
**/
class GardenChess {
	public static inline var SQUARE = .75;

	/** From the middle of the board to its edge. **/
	public static inline var HALF = 4 * SQUARE;

	/** How close to the board's edge the player has to be to join in. **/
	static inline var REACH = 1.7;

	/** A man's foot, and the round space he takes up. **/
	static inline var FOOT = .2;

	static inline var ROUND = .19;

	/** The rows beside the board, from its middle. The outer one fills first, so nobody has to walk through the inner one. The last is for boards with something in the way. **/
	static final ROWS = [3.9, 3.4, 4.4];

	/** The most of one side that can be taken. **/
	static inline var TAKEN = 15;

	/** Meters a second of a man walking off. **/
	static inline var WALK = 3.4;

	/** The middle of the board, and the floor it's on. **/
	public final x:Float;

	public final y:Float;
	public final floor:Float;
	public final men:Array<Chessman> = [];
	public var game(default, null):ChessGame;

	final map:GridMap;

	/** Places beside the board for the men taken from each side. Looked for once the first one falls, when everything else has its place. **/
	var beside:Null<Array<Array<{x:Float, y:Float}>>> = null;

	public function new(map:GridMap, x:Float, y:Float, floor = 0.) {
		this.map = map;
		this.x = x;
		this.y = y;
		this.floor = floor;
		game = ChessGame.unfinished();
		// Kings first, as Position counts them, then whoever stands on the board. What has been taken already waits beside it.
		for (n in 0...32) {
			var at = game.position.men[n], man = at < 0 ? 0 : game.position.board[at];
			if (man == 0) continue;
			var spot = placeOf(at);
			var prop:Prop = {x0: spot.x - FOOT, y0: spot.y - FOOT, x1: spot.x + FOOT, y1: spot.y + FOOT, height: floor + height(Position.typeOf(man)), baseZ: floor,
				topTex: "ivory", sideTex: "ivory", hidden: true, collisionRadius: ROUND, kind: "chessman"};
			map.props.push(prop);
			var m = new Chessman(Position.sideOf(man), Position.typeOf(man), prop, spot.x, spot.y, floor);
			m.square = at;
			men.push(m);
		}
	}

	/** How tall a man is, by type. **/
	public static function height(type:Int):Float return switch type {
		case Position.PAWN: .5;
		case Position.ROOK: .56;
		case Position.KNIGHT: .64;
		case Position.BISHOP: .7;
		case Position.QUEEN: .82;
		default: .92;
	}

	/** The middle of a square in the world. White plays from the south. **/
	public function placeOf(square:Int):{x:Float, y:Float}
		return {x: x + (Position.file(square) - 3.5) * SQUARE, y: y + (Position.rank(square) - 3.5) * SQUARE};

	/** The square under a point, or -1 beside the board. **/
	public function squareAt(px:Float, py:Float):Int {
		var f = Math.floor((px - x) / SQUARE) + 4, r = Math.floor((py - y) / SQUARE) + 4;
		return f < 0 || r < 0 || f > 7 || r > 7 ? -1 : Position.square(f, r);
	}

	/** The man on a square. **/
	public function manOn(square:Int):Null<Chessman> return Lambda.find(men, m -> m.square == square);

	/**
		The square someone points at along a line of sight from (ox, oy, oz) toward (dx, dy, dz): that of the man it
		meets first, or else the one it meets the board on. -1 for neither.
	**/
	public function squareSeen(ox:Float, oy:Float, oz:Float, dx:Float, dy:Float, dz:Float):Int {
		if (dz >= 0) return -1;
		var t = (floor - oz) / dz, found = squareAt(ox + dx * t, oy + dy * t);
		for (m in men) if (m.square >= 0) {
			// He's as wide as his foot at the bottom and half that from the waist up. Two upright posts are close enough.
			for (post in [{r: .15, z: .3 * height(m.type)}, {r: .09, z: height(m.type)}]) {
				var hit = meets(m, ox, oy, oz, dx, dy, dz, post.r, post.z);
				if (hit < t) {
					t = hit;
					found = m.square;
				}
			}
		}
		return found;
	}

	/** How far along a line of sight it meets an upright post around a man, or infinity. **/
	static function meets(m:Chessman, ox:Float, oy:Float, oz:Float, dx:Float, dy:Float, dz:Float, r:Float, tall:Float):Float {
		var ex = ox - m.x, ey = oy - m.y, top = (m.z + tall - oz) / dz;
		// Through the top.
		var tx = ex + dx * top, ty = ey + dy * top;
		if (top > 0 && tx * tx + ty * ty <= r * r) return top;
		// Through the side facing the eye.
		var a = dx * dx + dy * dy, b = ex * dx + ey * dy, c = ex * ex + ey * ey - r * r, d = b * b - a * c;
		if (a < 1e-9 || d < 0) return Math.POSITIVE_INFINITY;
		var t = (-b - Math.sqrt(d)) / a, z = oz + dz * t;
		return t > 0 && z >= m.z && z <= m.z + tall ? t : Math.POSITIVE_INFINITY;
	}

	/** Whether someone at (px, py) is close to the board, on any side of it or on it, and looks toward its middle. **/
	public function near(px:Float, py:Float, yaw:Float):Bool {
		var dx = x - px, dy = y - py, ox = Math.max(0, Math.abs(dx) - HALF), oy = Math.max(0, Math.abs(dy) - HALF);
		if (ox * ox + oy * oy > REACH * REACH) return false;
		var far = Math.sqrt(dx * dx + dy * dy);
		return far < 1 || dx * Math.cos(yaw) + dy * Math.sin(yaw) > far * .6;
	}

	// --- Playing ---

	/** Starts a new game: every man goes to his place, from wherever he is. **/
	public function begin(?fen:String):Void {
		game = new ChessGame(fen);
		var free = men.copy();
		for (n in 0...32) {
			var at = game.position.men[n];
			if (at < 0) continue;
			var man = game.position.board[at], type = Position.typeOf(man), spot = placeOf(at);
			// Whoever is there already, else the nearest of his kind. If none is left, another becomes one.
			var best:Null<Chessman> = null, least = Math.POSITIVE_INFINITY;
			for (m in free) if (m.side == Position.sideOf(man)) {
				var dx = m.x - spot.x, dy = m.y - spot.y, cost = Math.sqrt(dx * dx + dy * dy) + (m.type == type ? 0 : m.type == Position.KING ? 200 : 100);
				if (cost < least) {
					least = cost;
					best = m;
				}
			}
			free.remove(best);
			best.halt();
			place(best, at, type);
			var far = Math.sqrt((best.x - spot.x) * (best.x - spot.x) + (best.y - spot.y) * (best.y - spot.y));
			if (best.shape != type) turnInto(best, spot.x, spot.y);
			else if (far > .01 || best.z != floor) best.go(spot.x, spot.y, floor, .5 + .05 * far, .012 * (n & 15), far > .01 ? .9 : 0);
		}
		for (m in free) {
			m.halt();
			m.square = -1;
			setAside(m);
		}
	}

	/** Makes a move in the game and sets the men in motion. **/
	public function play(m:Move):Void {
		var side = game.side, man = manOn(m.from), taken = manOn(m.kind == Move.EN_PASSANT ? Position.square(Position.file(m.to), Position.rank(m.from)) : m.to);
		var hops = man.type == Position.KNIGHT, wait = 0.;
		game.play(m);
		if (taken != null) {
			taken.square = -1;
			setAside(taken);
			// He gets a head start.
			wait = .3;
		}
		place(man, m.to, man.type);
		var spot = placeOf(m.to), far = Math.sqrt((man.x - spot.x) * (man.x - spot.x) + (man.y - spot.y) * (man.y - spot.y));
		man.go(spot.x, spot.y, floor, .35 + .09 * far, wait, hops ? 1 : 0);
		if (m.promotion != 0) {
			place(man, m.to, m.promotion);
			turnInto(man, spot.x, spot.y);
		}
		if (m.kind == Move.CASTLE) {
			// The rook jumps over the king.
			var row = side == 0 ? 0 : 7, short = m.to > m.from, rook = manOn(Position.square(short ? 7 : 0, row)), to = Position.square(short ? 5 : 3, row), at = placeOf(to);
			place(rook, to, Position.ROOK);
			rook.go(at.x, at.y, floor, .7, .3, 1.1);
		}
	}

	/** Gives a man his square, and moves what walkers bump into there. **/
	function place(m:Chessman, square:Int, type:Int):Void {
		var spot = placeOf(square);
		m.type = type;
		m.square = square;
		stand(m, spot.x, spot.y);
	}

	function stand(m:Chessman, px:Float, py:Float):Void {
		map.moveProp(m.prop, px, py);
		m.prop.height = floor + height(m.type);
		m.prop.solid = m.square >= 0 || m.spot >= 0;
	}

	/** A man sinks into the floor and comes up at (px, py) as another. **/
	function turnInto(m:Chessman, px:Float, py:Float):Void {
		var from = m.goal();
		m.go(from.x, from.y, floor - 1, .3, .05);
		m.go(px, py, floor - 1, 0);
		m.go(px, py, floor, .4);
	}

	/** Sends a man who's been taken to the rows beside the board, along the lines between the squares. **/
	function setAside(m:Chessman):Void {
		var row = rows()[m.side], from = m.goal();
		m.spot = -1;
		m.spot = Lambda.findIndex(row, s -> !Lambda.exists(men, o -> o.side == m.side && o.square < 0 && o.spot >= 0 && row[o.spot] == s));
		var goal = m.spot < 0 ? from : row[m.spot];
		stand(m, goal.x, goal.y);
		if (m.spot < 0) return m.go(goal.x, goal.y, floor - 1, .5);
		var lane = from.y + (goal.y > from.y ? .5 : -.5) * SQUARE, edge = x + (goal.x > x ? HALF : -HALF);
		function walk(px:Float, py:Float) {
			var dx = px - from.x, dy = py - from.y;
			m.go(px, py, floor, Math.sqrt(dx * dx + dy * dy) / WALK, 0, 0, true);
			from = {x: px, y: py};
		}
		walk(from.x, lane);
		walk(edge, lane);
		walk(edge, goal.y);
		walk(goal.x, goal.y);
	}

	function rows():Array<Array<{x:Float, y:Float}>>
		return beside == null ? beside = [for (side in 0...2) roomBeside(side)] : beside;

	/** The free places beside the board for the men taken from `side`, starting at the player who takes them. **/
	function roomBeside(side:Int):Array<{x:Float, y:Float}> {
		// White, in the south, has the east at the right hand.
		var out = side == 1 ? 1 : -1, all = [];
		for (row in ROWS) for (i in 0...8) {
			var px = x + out * row, py = y - out * (3.5 - i) * SQUARE, room = map.roomAt(px, py, floor);
			if (all.length < TAKEN && room != null && Math.abs(map.floorAt(px, py, floor) - floor) < .1 && !map.blocked(px, py, FOOT, floor)) all.push({x: px, y: py});
		}
		return all;
	}

	/** Whether someone of a walker's size at (px, py) is where a man may come to stand. **/
	public function inTheWay(px:Float, py:Float):Bool {
		var clear = ROUND + GridMap.WALKER + .02;
		if (Math.abs(px - x) < 3.5 * SQUARE + clear && Math.abs(py - y) < 3.5 * SQUARE + clear) return true;
		for (row in rows()) for (s in row) if ((px - s.x) * (px - s.x) + (py - s.y) * (py - s.y) < clear * clear) return true;
		return false;
	}

	/** The nearest place to (px, py) out of every man's way, in the same room. Where there is none, (px, py) itself. **/
	public function stepBack(px:Float, py:Float, feetZ:Float):{x:Float, y:Float} {
		if (!inTheWay(px, py)) return {x: px, y: py};
		var room = map.roomAt(px, py, feetZ);
		for (ring in 1...80) for (i in 0...32) {
			var a = i * Math.PI / 16, tx = px + Math.cos(a) * ring * .1, ty = py + Math.sin(a) * ring * .1;
			if (map.roomAt(tx, ty, feetZ) == room && Math.abs(map.floorAt(tx, ty, feetZ) - feetZ) < .1 && !inTheWay(tx, ty) && !map.blocked(tx, ty, GridMap.WALKER, feetZ))
				return {x: tx, y: ty};
		}
		return {x: px, y: py};
	}

	public function update(dt:Float):Void for (m in men) m.update(dt);

	/** Whether every man on the board has arrived. One who's walking off doesn't hold up the game. **/
	public function settled():Bool return !Lambda.exists(men, m -> m.square >= 0 && m.moving);

	// --- The view ---

	/** Where to look on from while playing `side`: over the player's own men, as high as the room and as far back as its walls allow. **/
	public function viewpoint(side:Int):{x:Float, y:Float, z:Float} {
		var back = side == 0 ? -1 : 1, room = map.roomAt(x, y, floor), ceiling = room == null ? 9. : room.ceilZ - floor;
		var up = Math.min(7.8, ceiling - .35), away = up * .67;
		while (away > 0 && !(map.openAt(x, y + back * (away + .4), floor + up) && map.openAt(x, y + back * (away + .4), floor + 1))) away -= .1;
		return {x: x, y: y + back * Math.max(0, away), z: floor + up};
	}
}
