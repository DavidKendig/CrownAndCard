// SPDX-License-Identifier: AGPL-3.0-or-later
package world;

/** One area of the manor with Build-style sector properties (§5.4, §13.6). **/
typedef Sector = {
	/** Room name, for error reports and debugging. **/
	var name:String;

	var floorZ:Float;
	var ceilZ:Float;
	var floorTex:String;
	var ceilTex:String;

	/** Lower 3 m of walls (wainscot, paper, crown molding). **/
	var wallTex:String;

	/** Walls above 3 m, and the step between a high and a low ceiling. **/
	var upperTex:String;

	/** Base shade level: 0 is brightest, 31 is black. **/
	var shade:Float;

	/** Shade levels added per meter of distance; the game's default when unset. **/
	@:optional var visibility:Float;

	/** Glazed and open-air rooms: the texture of walls shared with the rest of the house. **/
	@:optional var innerTex:String;

	/** The edge of a floor slab seen from this room (a gallery's front); `upperTex` when unset. **/
	@:optional var edgeTex:String;
}

/**
	A curved solid: a slice of a ring, for sweeping stairs, landings and round
	walls. Its top runs from `z0` at angle `a0` to `z1` at `a1`.
**/
typedef Arc = {
	var cx:Float;
	var cy:Float;
	var r0:Float;
	var r1:Float;

	/** Radians, counter-clockwise from east, `a0` < `a1`. **/
	var a0:Float;

	var a1:Float;
	var z0:Float;
	var z1:Float;

	/** Underside at `a0` and `a1` (the floor when unset). **/
	@:optional var base0:Float;

	@:optional var base1:Float;
	@:optional var walkable:Bool;
	@:optional var kind:String;
}

/** A solid box turned to any angle: a parked car, a door standing open. **/
typedef Block = {
	/** Its middle. **/
	var x:Float;

	var y:Float;

	/** Where its length points, in radians counter-clockwise from east. **/
	var angle:Float;

	/** Half its length and half its width. **/
	var long:Float;

	var wide:Float;
	var base:Float;
	var top:Float;
	@:optional var walkable:Bool;
	@:optional var kind:String;
}

/**
	The part of the grounds people can walk on, in front of the house: a rectangle of whole meters south of the grid
	(`y1` is 0 at most). Nothing is painted there; `room` stands for all of it.
**/
typedef Grounds = {
	var room:Sector;
	var x0:Int;
	var y0:Int;
	var x1:Int;
	var y1:Int;
}

/** A solid box standing on the floor: tables, desks. **/
typedef Prop = {
	var x0:Float;
	var y0:Float;
	var x1:Float;
	var y1:Float;
	var height:Float;
	var topTex:String;
	var sideTex:String;
	@:optional var baseZ:Float;
	@:optional var solid:Bool;
	@:optional var walkable:Bool;
	@:optional var hidden:Bool;
	@:optional var kind:String;
	@:optional var collisionRadius:Float;

	/** Added to its room's shade. **/
	@:optional var shade:Float;
}

/**
	A grid of 1 m cells (§13.6). Each open cell belongs to a sector; `#` is
	solid. The first text row is the north edge (+Y), so the map reads like a
	floor plan.

	Further storeys are plans of the same size stacked over or under the first:
	a cell can hold one room per storey, each with its own floor and ceiling
	heights, and `#` there means "no room on this storey".
**/
class GridMap {
	public final width:Int;
	public final height:Int;
	public final props:Array<Prop> = [];
	public final windows:Array<HouseWindows.HouseWindow> = [];

	/** Windows that are pictures on the wall. **/
	public final paintedWindows:Array<HouseWindows.PaintedWindow> = [];

	/** The holes behind the glass of those pictures, wherever the wall could be opened (`HouseWindows.opening`). **/
	public final curtained:Array<HouseWindows.HouseWindow> = [];

	public final plants:Array<Conservatory.PlantPlacement> = [];
	public final arcs:Array<Arc> = [];

	/** Solids that stand at an angle. They may be turned and moved freely. **/
	public final blocks:Array<Block> = [];

	/** Roofs out on the grounds that keep the rain off: from `base`, the underside, to `top`. They stop nobody. **/
	public final shelters:Array<Block> = [];

	/** The grounds people can walk out on, or null when the house is all there is. **/
	public var grounds:Null<Grounds> = null;

	/** Headroom a walker needs, and the highest step they take. **/
	public static inline var HEADROOM = 1.75;

	public static inline var STEP = 0.26;

	/** The player's radius. **/
	public static inline var WALKER = 0.25;

	/** The first storey's room in each cell. **/
	final cells:Array<Null<Sector>>;

	/** Every storey's rooms in each cell, lowest first. **/
	final stacks:Array<Array<Sector>>;

	static final EMPTY:Array<Sector> = [];

	/** Props by the cells they touch, rebuilt when props are added. A prop's height may change freely; its outline only moves through `moveProp`. **/
	var propCells:Array<Array<Prop>> = [];

	var indexed = -1;

	static final NO_PROPS:Array<Prop> = [];

	public function new(rows:Array<String>, sectors:Map<String, Sector>, ?storeys:Array<Array<String>>) {
		height = rows.length;
		width = rows[0].length;
		cells = [for (_ in 0...width * height) null];
		stacks = [for (_ in 0...width * height) []];
		addStorey(rows, sectors, true);
		if (storeys != null) for (s in storeys) addStorey(s, sectors, false);
		for (stack in stacks) if (stack.length > 1) stack.sort((a, b) -> Reflect.compare(a.floorZ, b.floorZ));
	}

	function addStorey(rows:Array<String>, sectors:Map<String, Sector>, ground:Bool):Void {
		if (rows.length != height) throw 'A storey has ${rows.length} rows, expected $height';
		for (row in 0...height) {
			if (rows[row].length != width)
				throw 'Map row $row is ${rows[row].length} wide, expected $width';
			for (cx in 0...width) {
				var ch = rows[row].charAt(cx);
				if (ch == "#")
					continue;
				var sector = sectors.get(ch);
				if (sector == null)
					throw 'Map uses unknown sector "$ch"';
				var cell = (height - 1 - row) * width + cx;
				if (ground) cells[cell] = sector;
				stacks[cell].push(sector);
			}
		}
	}

	/** The rooms stacked in a cell, lowest first (empty for solid cells and outside the map). **/
	public function stackAt(cx:Int, cy:Int):Array<Sector> {
		if (cx < 0 || cy < 0 || cx >= width || cy >= height) return EMPTY;
		return stacks[cy * width + cx];
	}

	/** The room at a height: the highest one whose floor is at or just above `z`'s feet and that reaches over it. **/
	public function roomAt(x:Float, y:Float, z:Float):Null<Sector> {
		var found = null;
		for (s in stackAt(Math.floor(x), Math.floor(y)))
			if (s.floorZ <= z + STEP && s.ceilZ > z) found = s;
		if (found == null && outside(Math.floor(x), Math.floor(y)) && grounds.room.floorZ <= z + STEP && grounds.room.ceilZ > z) return grounds.room;
		return found;
	}

	/** Whether a cell is part of the grounds people can walk on. **/
	public inline function outside(cx:Int, cy:Int):Bool
		return grounds != null && cy < grounds.y1 && cy >= grounds.y0 && cx >= grounds.x0 && cx < grounds.x1;

	/** Whether a point is under one of the `shelters`. **/
	public function sheltered(x:Float, y:Float, z:Float):Bool {
		for (s in shelters) if (z < s.top && under(s, x, y)) return true;
		return false;
	}

	/** Whether a point is in open air inside any room. **/
	public function openAt(x:Float, y:Float, z:Float):Bool {
		for (s in stackAt(Math.floor(x), Math.floor(y))) if (z >= s.floorZ && z <= s.ceilZ) return true;
		return outside(Math.floor(x), Math.floor(y)) && z >= grounds.room.floorZ && z <= grounds.room.ceilZ;
	}

	/** A point on a shot's path. Hidden collision boxes only stop walkers. **/
	public function solidAt(x:Float, y:Float, z:Float):Bool {
		if (!openAt(x, y, z)) return true;
		for (p in propsIn(Math.floor(x), Math.floor(y)))
			if (p.hidden != true && p.solid != false && x >= p.x0 && x <= p.x1 && y >= p.y0 && y <= p.y1
				&& z <= p.height && z >= (p.baseZ == null ? 0 : p.baseZ)) return true;
		return false;
	}

	/** The top of the highest room in a cell, or null when there's none. **/
	public function roofAt(cx:Int, cy:Int):Null<Float> {
		var stack = stackAt(cx, cy);
		return stack.length == 0 ? null : Lambda.fold(stack, (s, z:Float) -> Math.max(z, s.ceilZ), stack[0].ceilZ);
	}

	/**
		How high the house stands in a cell, seen from outdoors: the top of its highest room that isn't glass or open to
		the grounds. Null when there's none, or one of those is the lowest room.
	**/
	public function houseAt(cx:Int, cy:Int):Null<Float> {
		var stack = stackAt(cx, cy), top:Null<Float> = null;
		if (stack.length == 0 || airy(stack[0])) return null;
		for (s in stack) if (!airy(s) && (top == null || s.ceilZ > top)) top = s.ceilZ;
		return top;
	}

	/** Whether a room has glass walls, or none toward the grounds. **/
	public static inline function airy(s:Sector):Bool return s.wallTex == "glass" || s.wallTex == "open";

	/** Whether any room lies below ground level. **/
	public function hasCellar():Bool {
		for (stack in stacks) if (stack.length > 0 && stack[0].floorZ < 0) return true;
		return false;
	}

	/** Whether nothing but wall lies between a cell and the map's edge in one direction. **/
	public function facesOutside(cx:Int, cy:Int, dx:Int, dy:Int):Bool {
		var x = cx + dx, y = cy + dy;
		while (x >= 0 && y >= 0 && x < width && y < height) {
			if (stackAt(x, y).length > 0) return false;
			x += dx;
			y += dy;
		}
		return true;
	}

	/**
		How high up a cell looks out over the grounds in one direction, for light that climbs `rise` for each meter it
		has come: `bottom` with nothing but wall in between, more behind other rooms, up to `top` or past it.
	**/
	public function clearFrom(cx:Int, cy:Int, dx:Int, dy:Int, bottom:Float, top:Float, rise:Float):Float {
		var x = cx + dx, y = cy + dy, away = 0;
		while (x >= 0 && y >= 0 && x < width && y < height) {
			for (s in stackAt(x, y))
				if (s.floorZ < top)
					bottom = Math.max(bottom, s.ceilZ - away * rise);
			x += dx;
			y += dy;
			away++;
		}
		return bottom;
	}

	/** Whether someone whose feet are at `feetZ` fits in a cell. Without a height, any first-storey room will do. **/
	function fits(cx:Int, cy:Int, feetZ:Null<Float>):Bool {
		if (outside(cx, cy)) return feetZ == null || grounds.room.floorZ <= feetZ + STEP && grounds.room.ceilZ >= feetZ + HEADROOM;
		if (feetZ == null) return sectorAt(cx, cy) != null;
		for (s in stackAt(cx, cy)) if (s.floorZ <= feetZ + STEP && s.ceilZ >= feetZ + HEADROOM) return true;
		return false;
	}

	/** The sector of a cell, or null for solid cells and anything outside the map. **/
	public function sectorAt(cx:Int, cy:Int):Null<Sector> {
		if (cx < 0 || cy < 0 || cx >= width || cy >= height)
			return null;
		return cells[cy * width + cx];
	}

	public function sectorAtWorld(x:Float, y:Float):Null<Sector> {
		return sectorAt(Math.floor(x), Math.floor(y));
	}

	/** Takes some props out and puts others in, while the map is in use. **/
	public function swapProps(out:Array<Prop>, into:Array<Prop>):Void {
		for (p in out) props.remove(p);
		for (p in into) props.push(p);
		indexed = -1;
	}

	/** The props touching a cell. **/
	function propsIn(cx:Int, cy:Int):Array<Prop> {
		if (indexed != props.length) {
			indexed = props.length;
			propCells = [for (_ in 0...width * height) NO_PROPS];
			for (p in props) for (i in cellsOf(p)) file(p, i);
		}
		return cx < 0 || cy < 0 || cx >= width || cy >= height ? NO_PROPS : propCells[cy * width + cx];
	}

	inline function file(p:Prop, cell:Int):Void {
		if (propCells[cell] == NO_PROPS) propCells[cell] = [];
		propCells[cell].push(p);
	}

	/** The cells a prop touches. **/
	function cellsOf(p:Prop):Array<Int> {
		// A round footprint can be wider or deeper than the box.
		var round = p.collisionRadius == null ? 0. : p.collisionRadius;
		var rx = Math.max(0, round - (p.x1 - p.x0) / 2), ry = Math.max(0, round - (p.y1 - p.y0) / 2);
		return [for (y in clampY(p.y0 - ry)...clampY(p.y1 + ry) + 1) for (x in clampX(p.x0 - rx)...clampX(p.x1 + rx) + 1) y * width + x];
	}

	/** Moves one of the map's props, keeping its size, so that its middle stands at (x, y). **/
	public function moveProp(p:Prop, x:Float, y:Float):Void {
		// With props added since, the whole index is due to be rebuilt anyway.
		var indexed = this.indexed == props.length;
		if (indexed) for (i in cellsOf(p)) propCells[i].remove(p);
		var rx = (p.x1 - p.x0) / 2, ry = (p.y1 - p.y0) / 2;
		p.x0 = x - rx;
		p.x1 = x + rx;
		p.y0 = y - ry;
		p.y1 = y + ry;
		if (indexed) for (i in cellsOf(p)) file(p, i);
	}

	inline function clampX(x:Float):Int return Std.int(Math.max(0, Math.min(width - 1, Math.floor(x))));

	inline function clampY(y:Float):Int return Std.int(Math.max(0, Math.min(height - 1, Math.floor(y))));

	/** Whether a circle at (x, y) overlaps a solid cell or a prop. **/
	public function blocked(x:Float, y:Float, radius:Float, ?feetZ:Float):Bool {
		for (cy in Math.floor(y - radius)...Math.floor(y + radius) + 1)
			for (cx in Math.floor(x - radius)...Math.floor(x + radius) + 1)
				if (!fits(cx, cy, feetZ) && circleHitsBox(x, y, radius, cx, cy, cx + 1, cy + 1))
					return true;
		for (cy in clampY(y - radius)...clampY(y + radius) + 1)
			for (cx in clampX(x - radius)...clampX(x + radius) + 1)
				for (p in propsIn(cx, cy))
					if (blocksAtHeight(p,feetZ) && propOverlap(x,y,radius,p)>0)
						return true;
		for (a in arcs) if (arcOverlap(x, y, radius, a, feetZ) > 0) return true;
		for (b in blocks) if (blockOverlap(x, y, radius, b, feetZ) > 0) return true;
		return false;
	}

	/**
		Moves a circle by (dx, dy), one axis at a time so it slides along walls.
		A step is allowed when it doesn't push the circle any deeper into
		geometry, so a circle that starts overlapping a wall can always walk
		out instead of getting stuck.
	**/
	public function slide(x:Float, y:Float, dx:Float, dy:Float, radius:Float, ?feetZ:Float):{x:Float, y:Float, z:Float} {
		var z=feetZ==null?floorAt(x,y):feetZ;
		// Substeps prevent a slow frame from tunnelling through ropes or stair risers.
		var count = Std.int(Math.ceil(Math.max(Math.abs(dx), Math.abs(dy)) / 0.1));
		if (count > 1) {
			for (_ in 0...count) {
				var p = slide(x, y, dx / count, dy / count, radius, feetZ==null?null:z);
				x = p.x; y = p.y; z=p.z;
			}
			return {x: x, y: y, z:z};
		}
		var x0 = x, y0 = y, z0 = z;
		if (dx != 0 && canStep(x, y, x + dx, y, radius,feetZ==null?null:z))
			x += dx;
		z=floorAt(x,y,feetZ==null?null:z);
		if (dy != 0 && canStep(x, y, x, y + dy, radius,feetZ==null?null:z))
			y += dy;
		z=floorAt(x,y,feetZ==null?null:z);
		// Something that stands at an angle can shut both ways at once, and there's still a way along it.
		if ((x - x0) * dx + (y - y0) * dy < .25 * (dx * dx + dy * dy)) for (k in [1, -1, 2, -2, 3, -3, 4, -4]) {
			var c = Math.cos(k * Math.PI / 12), s = Math.sin(k * Math.PI / 12), tx = (dx * c - dy * s) * c, ty = (dx * s + dy * c) * c;
			if (canStep(x0, y0, x0 + tx, y0 + ty, radius, feetZ == null ? null : z0))
				return {x: x0 + tx, y: y0 + ty, z: floorAt(x0 + tx, y0 + ty, feetZ == null ? null : z0)};
		}
		return {x: x, y: y, z:z};
	}

	/** How far a circle at (x, y) overlaps solid cells and props, in meters (0 when clear). **/
	public function penetration(x:Float, y:Float, radius:Float, ?feetZ:Float):Float {
		var deepest = 0.0;
		for (cy in Math.floor(y - radius)...Math.floor(y + radius) + 1)
			for (cx in Math.floor(x - radius)...Math.floor(x + radius) + 1)
				if (!fits(cx, cy, feetZ))
					deepest = Math.max(deepest, overlap(x, y, radius, cx, cy, cx + 1, cy + 1));
		for (cy in clampY(y - radius)...clampY(y + radius) + 1)
			for (cx in clampX(x - radius)...clampX(x + radius) + 1)
				for (p in propsIn(cx, cy))
					if (blocksAtHeight(p,feetZ))
						deepest = Math.max(deepest, propOverlap(x,y,radius,p));
		for (a in arcs) deepest = Math.max(deepest, arcOverlap(x, y, radius, a, feetZ));
		for (b in blocks) deepest = Math.max(deepest, blockOverlap(x, y, radius, b, feetZ));
		return deepest;
	}

	function canStep(x0:Float, y0:Float, x1:Float, y1:Float, radius:Float, ?feetZ:Float):Bool {
		var from=feetZ==null?floorAt(x0,y0):feetZ, to=floorAt(x1,y1,feetZ);
		if (Math.abs(to-from) > STEP) return false;
		var targetZ=feetZ==null?null:to;
		return !blocked(x1,y1,radius,targetZ) || penetration(x1,y1,radius,targetZ)<=penetration(x0,y0,radius,feetZ);
	}

	static function blocksAtHeight(p:Prop,feetZ:Null<Float>):Bool {
		if(p.solid==false) return false;
		if(feetZ==null) return p.walkable!=true;
		var base=p.baseZ==null?0.:p.baseZ;
		if(p.height<=feetZ+.01 || base>=feetZ+1.75) return false;
		return p.walkable!=true || p.height>feetZ+.26;
	}

	static function propOverlap(x:Float,y:Float,r:Float,p:Prop):Float {
		if(p.collisionRadius!=null) {
			var dx=x-(p.x0+p.x1)/2,dy=y-(p.y0+p.y1)/2;
			return Math.max(0,r+p.collisionRadius-Math.sqrt(dx*dx+dy*dy));
		}
		return overlap(x,y,r,p.x0,p.y0,p.x1,p.y1);
	}

	/** An angle from an arc's center, shifted into the turn that suits the arc's range. **/
	static function arcAngle(a:Arc, x:Float, y:Float):Float {
		var t = Math.atan2(y - a.cy, x - a.cx), mid = (a.a0 + a.a1) / 2;
		return t - Math.PI * 2 * Math.round((t - mid) / (Math.PI * 2));
	}

	static inline function along(a:Arc, angle:Float):Float
		return Math.max(0, Math.min(1, (angle - a.a0) / (a.a1 - a.a0)));

	/** The arc's top at an angle (clamped to its ends). **/
	public static function arcTop(a:Arc, angle:Float):Float return a.z0 + (a.z1 - a.z0) * along(a, angle);

	static function arcBase(a:Arc, angle:Float):Float {
		var b0 = a.base0 == null ? 0. : a.base0, b1 = a.base1 == null ? b0 : a.base1;
		return b0 + (b1 - b0) * along(a, angle);
	}

	/** How deep a circle reaches into an arc that blocks it at this height (0 when clear). **/
	static function arcOverlap(x:Float, y:Float, r:Float, a:Arc, feetZ:Null<Float>):Float {
		var dx = x - a.cx, dy = y - a.cy, rho = Math.sqrt(dx * dx + dy * dy);
		if (rho < a.r0 - r || rho > a.r1 + r) return 0;
		var t = arcAngle(a, x, y);
		var radial = Math.max(0, Math.max(a.r0 - rho, rho - a.r1));
		var around = Math.max(0, Math.max(a.a0 - t, t - a.a1)) * rho;
		var d = Math.sqrt(radial * radial + around * around);
		if (d >= r) return 0;
		var feet = feetZ == null ? 0. : feetZ;
		if (arcBase(a, t) >= feet + HEADROOM) return 0;
		var top = arcTop(a, t);
		if (top <= feet + (a.walkable == true ? STEP : .01)) return 0;
		return r - d;
	}

	/** A point as a block sees it: how far along its length, and how far to its left. **/
	static inline function inTerms(b:Block, x:Float, y:Float):{a:Float, l:Float} {
		var c = Math.cos(b.angle), s = Math.sin(b.angle), dx = x - b.x, dy = y - b.y;
		return {a: dx * c + dy * s, l: dy * c - dx * s};
	}

	/** Whether a point is over or under a block. **/
	public static function under(b:Block, x:Float, y:Float):Bool {
		var p = inTerms(b, x, y);
		return Math.abs(p.a) <= b.long && Math.abs(p.l) <= b.wide;
	}

	/** How deep a circle reaches into a block that's in its way at this height (0 when clear). **/
	static function blockOverlap(x:Float, y:Float, r:Float, b:Block, feetZ:Null<Float>):Float {
		var reach = b.long + b.wide + r;
		if (Math.abs(x - b.x) > reach || Math.abs(y - b.y) > reach) return 0;
		var feet = feetZ == null ? 0. : feetZ;
		if (b.base >= feet + HEADROOM || b.top <= feet + (b.walkable == true ? STEP : .01)) return 0;
		var p = inTerms(b, x, y), a = Math.max(0, Math.abs(p.a) - b.long), l = Math.max(0, Math.abs(p.l) - b.wide);
		return Math.max(0, r - Math.sqrt(a * a + l * l));
	}

	/** Stair treads share their rendered heights with movement; ropes are separate. */
	public function floorAt(x:Float, y:Float, ?feetZ:Float):Float {
		var sector = feetZ == null ? sectorAtWorld(x, y) : roomAt(x, y, feetZ);
		if (sector == null) sector = sectorAtWorld(x, y);
		var z = sector == null ? 0.0 : sector.floorZ;
		for (a in arcs) if (a.walkable == true) {
			var dx = x - a.cx, dy = y - a.cy, rho2 = dx * dx + dy * dy;
			if (rho2 < a.r0 * a.r0 || rho2 > a.r1 * a.r1) continue;
			var t = arcAngle(a, x, y);
			if (t < a.a0 || t > a.a1) continue;
			var top = arcTop(a, t);
			if (feetZ == null || top <= feetZ + STEP) z = Math.max(z, top);
		}
		for (b in blocks) if (b.walkable == true && (feetZ == null || b.top <= feetZ + STEP) && under(b, x, y)) z = Math.max(z, b.top);
		for (p in propsIn(Math.floor(x), Math.floor(y)))
			if (p.walkable == true && (feetZ==null || p.height<=feetZ+.26) && x >= p.x0 && x < p.x1 && y >= p.y0 && y < p.y1)
				z = Math.max(z, p.height);
		return z;
	}

	static function circleHitsBox(x:Float, y:Float, r:Float, x0:Float, y0:Float, x1:Float, y1:Float):Bool {
		var nx = Math.max(x0, Math.min(x, x1));
		var ny = Math.max(y0, Math.min(y, y1));
		var dx = x - nx, dy = y - ny;
		return dx * dx + dy * dy < r * r;
	}

	/** Overlap depth of a circle with a box: radius minus the distance to the box (0 if apart). **/
	static function overlap(x:Float, y:Float, r:Float, x0:Float, y0:Float, x1:Float, y1:Float):Float {
		var nx = Math.max(x0, Math.min(x, x1));
		var ny = Math.max(y0, Math.min(y, y1));
		var d = Math.sqrt((x - nx) * (x - nx) + (y - ny) * (y - ny));
		return d < r ? r - d : 0;
	}
}
