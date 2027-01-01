// SPDX-License-Identifier: AGPL-3.0-or-later
package ui;

import ui.ButtonGlyph.MenuInput;
import world.PlayerController;
import world.Survey;

/**
	The walkthrough (§4.8): the manor without its rules, for judging the
	building itself. A panel measures the room you're in, Tab opens a floor
	plan you can jump around from, and there's a ghost mode, a speed setting
	and a switch for the crowd. F4 starts and stops it.
**/
class WalkthroughUI {
	public var active(default, null) = false;

	/** The floor plan covers the view and takes the controls. **/
	public var planOpen(default, null) = false;

	/** Whether guests and staff are shown. **/
	public var crowd(default, null) = true;

	static final SPEEDS = [1.0, 2.0, 4.0];
	static inline var WALK = 2.2;

	/** Where the floor plan's list of rooms starts, and how far apart its lines are. **/
	static inline var LIST_Y = 24;

	static inline var LIST_STEP = 15;

	var survey:Survey;
	final level:world.Level;
	final player:PlayerController;
	final root:h2d.Object;
	final hud:h2d.Object;
	final hudBack:h2d.Graphics;
	final hudTitle:h2d.Text;
	final hudBody:h2d.Text;
	final keys:h2d.Text;
	final keysBack:h2d.Bitmap;
	final plan:h2d.Object;
	final planBack:h2d.Graphics;
	final planCells:h2d.Graphics;
	final planMarks:h2d.Graphics;
	final planNumbers:h2d.Object;
	final planTitle:h2d.Text;
	final planList:h2d.Object;
	final planDetail:h2d.Text;
	final planKeys:h2d.Text;
	final planHit:h2d.Interactive;
	final input = new MenuInput();
	var speed = 0;
	var storey = 0;
	var selected = 0;

	/** The first room of the list that shows. A longer list than fits scrolls, keeping the highlight in view. **/
	var firstRow = 0;

	var listed:Array<SurveyedRoom> = [];
	var rows:Array<h2d.Text> = [];
	var drawnStorey = -99;
	var drawnWidth = 0;
	var scale = 3.0;
	var planX = 0.0;
	var planY = 0.0;
	var walkedFrom = 0.0;
	var seconds = 0.0;
	var measured = false;
	var measureCountdown = 0;

	/** Puts another type in a secret room (world.SecretRooms) while its wall is glass. **/
	public var onSwap:world.SecretRooms.SecretRoom->Void = _ -> {};

	static final TINTS = [0x5E4A2C, 0x3F5A48, 0x4A4668, 0x6A3E3A, 0x3C5866, 0x5C5230, 0x553C5E, 0x3E5C36];

	public function new(parent:h2d.Object, level:world.Level, player:PlayerController) {
		this.level = level;
		this.player = player;
		survey = new Survey(level);
		root = new h2d.Object(parent);
		hud = new h2d.Object(root);
		hudBack = new h2d.Graphics(hud);
		hudTitle = TableKit.text(hud, TableKit.GOLD);
		hudBody = TableKit.text(hud, TableKit.CREAM);
		keysBack = TableKit.strip(hud);
		keys = TableKit.text(hud, TableKit.DIM);
		plan = new h2d.Object(root);
		planBack = new h2d.Graphics(plan);
		planCells = new h2d.Graphics(plan);
		planNumbers = new h2d.Object(plan);
		planMarks = new h2d.Graphics(plan);
		planTitle = TableKit.text(plan, TableKit.GOLD);
		planList = new h2d.Object(plan);
		planDetail = TableKit.text(plan, TableKit.CREAM);
		planKeys = TableKit.text(plan, TableKit.DIM);
		planHit = new h2d.Interactive(10, 10, plan);
		planHit.onClick = e -> jumpTo(e.relX / scale, level.map.height - e.relY / scale);
		plan.visible = root.visible = false;
	}

	public function start():Void {
		active = root.visible = true;
		speed = 0;
		reset();
		apply();
	}

	public function stop():Void {
		active = root.visible = planOpen = plan.visible = false;
		crowd = true;
		player.setGhost(false);
		player.speedScale = 1;
	}

	/** Restarts the distance and time measurement. **/
	function reset():Void {
		walkedFrom = player.walked;
		seconds = 0;
	}

	function apply():Void player.speedScale = SPEEDS[speed];

	static function meters(v:Float):String return Std.string(Math.round(v * 10) / 10) + " m";

	static function clock(s:Float):String {
		var t = Math.round(s);
		return Std.int(t / 60) + ":" + (t % 60 < 10 ? "0" : "") + t % 60;
	}

	/** Runs every frame while the walkthrough is on. `free` is false while a table or dialog has the controls. **/
	public function update(w:Int, dt:Float, pad:hxd.Pad, free:Bool):Void {
		if (!active) return;
		var K = hxd.Key;
		root.visible = free;
		hud.visible = !planOpen;
		if (!free) return;
		var toggled = K.isPressed(K.TAB) || (pad.connected && pad.isPressed(pad.config.back));
		if (planOpen) {
			input.update(pad);
			if (toggled || input.back) {
				planOpen = plan.visible = false;
				return;
			}
			updatePlan(w);
			return;
		}
		if (toggled) {
			openPlan(pad);
			updatePlan(w);
			return;
		}
		if (player.isMoving) seconds += dt;
		if (K.isPressed(K.G)) player.setGhost(!player.ghost);
		if (K.isPressed(K.C)) crowd = !crowd;
		if (K.isPressed(K.T)) reset();
		var secret = secretHere();
		if (secret != null && K.isPressed(K.N)) {
			onSwap(secret);
			// Other furniture, so other places to stand.
			survey = new Survey(level);
			measured = false;
			drawnStorey = -99;
		}
		if (K.isPressed(K.V)) {
			speed = (speed + 1) % SPEEDS.length;
			apply();
		}
		drawHud(w);
	}

	/** The secret room the player is in or in front of, while secrets show. **/
	function secretHere():Null<world.SecretRooms.SecretRoom> {
		if (!level.secretsShow) return null;
		var here = level.map.roomAt(player.x, player.y, player.feetZ), within = Lambda.find(level.secretRooms, r -> r.sectors.indexOf(here) >= 0);
		return within != null ? within : Lambda.find(level.secretRooms, r -> r.near(player.x, player.y, player.feetZ, 3));
	}

	function drawHud(w:Int):Void {
		var map = level.map, here = map.roomAt(player.x, player.y, player.feetZ), room = survey.at(player.x, player.y, player.feetZ);
		var eye = player.feetZ + PlayerController.EYE_HEIGHT;
		hudTitle.text = here == null ? "OUTSIDE THE WALLS" : here.name.toUpperCase();
		var lines = [];
		if (room != null) {
			lines.push('${room.x1 - room.x0} x ${room.y1 - room.y0} m, ${meters(room.tall)} high');
			lines.push('${room.area} sq m of floor');
			if (room.stations.length > 0)
				lines.push('${room.stations.length} game table${room.stations.length == 1 ? "" : "s"}' + (room.gap == null ? "" : ', ${meters(room.gap)} apart or more'));
		} else if (map.grounds != null && here == map.grounds.room) lines.push('${map.grounds.x1 - map.grounds.x0} x ${map.grounds.y1 - map.grounds.y0} m, open air');
		else if (here != null && !level.isShaft(here) && !level.hides(here)) lines.push("a doorway");
		var secret = secretHere();
		if (secret != null) lines.push('Secret room type: ${secret.type.label} (N: next)');
		if (here != null) {
			var side = survey.wallAhead(player.x, player.y, eye, player.yaw + Math.PI / 2) + survey.wallAhead(player.x, player.y, eye, player.yaw - Math.PI / 2);
			lines.push('Wall ahead ${meters(survey.wallAhead(player.x, player.y, eye, player.yaw))}, side to side ${meters(side)}');
		}
		lines.push('Walked ${meters(player.walked - walkedFrom)} in ${clock(seconds)}');
		var flags = [];
		if (speed > 0) flags.push('${SPEEDS[speed]}x speed');
		if (player.ghost) flags.push("ghost");
		if (!crowd) flags.push("crowd hidden");
		if (flags.length > 0) lines.push(flags.join(", "));
		hudBody.text = lines.join("\n");
		hudTitle.x = hudBody.x = 12;
		hudTitle.y = 8;
		hudBody.y = 22;
		hudBack.clear();
		TableKit.panel(hudBack, 5, 4, Math.max(hudTitle.textWidth, hudBody.textWidth) + 14, hudBody.y + hudBody.textHeight + 2, .7);
		inline function line(reset:String) return "Tab floor plan   V speed   G ghost" + (player.ghost ? " (R up, X down)" : "") + "   C crowd   " + reset + "F4 finish";
		keys.text = line("T reset walk   ");
		if (keys.textWidth > w - 16) keys.text = line(""); // ghost mode on a 4:3 screen
		keys.x = Math.round((w - keys.textWidth) / 2);
		keys.y = 344;
		TableKit.fitStrip(keysBack, keys, w / 2);
	}

	function openPlan(pad:hxd.Pad):Void {
		planOpen = plan.visible = true;
		// Drawn first, measured a frame later, so the plan doesn't wait for the walking distances.
		measureCountdown = 2;
		input.open(pad);
		listStorey(storeyHere());
		var room = survey.at(player.x, player.y, player.feetZ);
		selected = Std.int(Math.max(0, listed.indexOf(room)));
	}

	inline function map():world.GridMap return level.map;

	/** The floor the player is on. **/
	function storeyHere():Int {
		var here = map().roomAt(player.x, player.y, player.feetZ);
		return here == null ? 0 : survey.storeyOf(level.isShaft(here) ? player.feetZ : here.floorZ);
	}

	function listStorey(s:Int):Void {
		storey = s;
		listed = survey.rooms.filter(r -> r.storey == s);
		listed.sort((a, b) -> b.area - a.area);
		selected = firstRow = 0;
		for (r in rows) r.remove();
		rows = [for (_ in listed) TableKit.text(planList)];
	}

	function changeStorey(step:Int):Void {
		var s = storey;
		do s = s + step > survey.highest ? survey.lowest : s + step < survey.lowest ? survey.highest : s + step while (s != storey && !Lambda.exists(survey.rooms, r -> r.storey == s));
		if (s != storey) listStorey(s);
	}

	/** Moves to a place on the plan's storey, if someone can stand there. **/
	function jumpTo(x:Float, y:Float):Void {
		var cx = Math.floor(x), cy = Math.floor(y), s = survey.sectorOn(cx, cy, storey);
		if (s == null || level.hides(s) || level.isShaft(s)) return;
		var z = map().floorAt(x, y, s.floorZ);
		if (map().blocked(x, y, PlayerController.RADIUS, z)) {
			x = cx + .5;
			y = cy + .5;
			z = map().floorAt(x, y, s.floorZ);
			if (map().blocked(x, y, PlayerController.RADIUS, z)) return;
		}
		arrive(x, y, z);
	}

	function arrive(x:Float, y:Float, z:Float):Void {
		player.setGhost(false);
		player.place(x, y, z);
		player.pitch = 0;
		planOpen = plan.visible = false;
		reset();
	}

	function updatePlan(w:Int):Void {
		if (!measured && --measureCountdown <= 0) {
			survey.measureWalks();
			measured = true;
		}
		if (input.left) changeStorey(-1);
		if (input.right) changeStorey(1);
		if (listed.length > 0) {
			if (input.up) selected = (selected + listed.length - 1) % listed.length;
			if (input.down) selected = (selected + 1) % listed.length;
			var spot = listed[selected].spot;
			if (input.confirm && spot != null) {
				arrive(spot.x, spot.y, spot.z);
				player.yaw = spot.yaw;
				return;
			}
		}
		var listW = 168.0, width = map().width, height = map().height;
		scale = Math.min((w - listW - 30) / width, 268 / height);
		planX = Math.round(10 + (w - listW - 20 - width * scale) / 2);
		planY = Math.round(26 + (268 - height * scale) / 2);
		if (drawnStorey != storey || drawnWidth != w) {
			drawnStorey = storey;
			drawnWidth = w;
			drawCells(w);
		}
		drawMarks();
		planTitle.text = survey.storeyName(storey).toUpperCase() + '   ${width} x ${height} m';
		planTitle.setPosition(12, 7);
		planDetail.text = listed.length == 0 ? "" : describe(listed[selected]);
		planDetail.maxWidth = w - 24;
		var go = "Up / Down room   Left / Right floor   Enter go there", rest = "click the plan to stand anywhere   Tab close";
		planKeys.textAlign = Center;
		planKeys.text = go + "   " + rest;
		var narrow = planKeys.textWidth > w - 16;
		if (narrow) planKeys.text = go + "\n" + rest;
		planKeys.setPosition(Math.round(w / 2), narrow ? 328 : 342);
		planDetail.setPosition(12, narrow ? Math.min(296, 326 - planDetail.textHeight) : 300);
		// The list ends where the description begins.
		var fit = Std.int((planDetail.y + 2 - LIST_Y) / LIST_STEP);
		firstRow = Std.int(Math.max(selected - fit + 1, Math.min(firstRow, selected)));
		for (i in 0...listed.length) {
			var t = rows[i], on = i == selected;
			t.visible = i >= firstRow && i < firstRow + fit;
			t.text = '${i + 1}  ${listed[i].name}';
			t.textColor = on ? TableKit.GOLD : TableKit.CREAM;
			t.setPosition(w - listW + (on ? 4 : 0), LIST_Y + (i - firstRow) * LIST_STEP);
		}
		planHit.setPosition(planX, planY);
		planHit.width = width * scale;
		planHit.height = height * scale;
	}

	function describe(r:SurveyedRoom):String {
		var s = '${r.name}: ${r.x1 - r.x0} x ${r.y1 - r.y0} m, ${r.area} sq m, ${meters(r.tall)} high.';
		if (r.stations.length > 0) {
			s += ' ${r.stations.length} game table${r.stations.length == 1 ? "" : "s"}, ${Math.round(r.area / r.stations.length)} sq m each';
			s += r.gap == null ? "." : ', at least ${meters(r.gap)} apart.';
		}
		if (measured) s += r.walk == null ? "\nNo way in on foot." : '\nAbout ${Math.round(r.walk)} m from the front desk: ${clock(r.walk / WALK)} walking.';
		return s;
	}

	function drawCells(w:Int):Void {
		var g = planCells, m = map();
		planBack.clear();
		planBack.beginFill(0x080B16, .94);
		planBack.drawRect(0, 0, w, 360);
		planBack.endFill();
		g.clear();
		planNumbers.removeChildren();
		inline function rect(x0:Float, y0:Float, x1:Float, y1:Float) g.drawRect(planX + x0 * scale, planY + (m.height - y1) * scale, (x1 - x0) * scale, (y1 - y0) * scale);
		// Rows of cells that share a color become one rectangle.
		for (cy in 0...m.height) {
			var from = 0, color = -1;
			for (cx in 0...m.width + 1) {
				var next = -1;
				if (cx < m.width) {
					var s = survey.sectorOn(cx, cy, storey), r = survey.on(cx, cy, storey);
					next = s == null || level.hides(s) ? -1 : r == null ? 0x8A7A58 : TINTS[listed.indexOf(r) % TINTS.length];
				}
				if (next == color) continue;
				if (color >= 0) {
					g.beginFill(color, 1);
					rect(from, cy, cx, cy + 1);
					g.endFill();
				}
				from = cx;
				color = next;
			}
		}
		// Furniture that's in the way, then game tables.
		for (p in m.props) {
			var base = p.baseZ == null ? 0. : p.baseZ, s = m.roomAt((p.x0 + p.x1) / 2, (p.y0 + p.y1) / 2, base + .05);
			if (p.solid == false || p.walkable == true || s == null || survey.storeyOf(s.floorZ) != storey || base > s.floorZ + 1.5 || level.hides(s)) continue;
			g.beginFill(0x141826, .75);
			rect(p.x0, p.y0, p.x1, p.y1);
			g.endFill();
		}
		for (r in listed) for (t in r.stations) {
			g.beginFill(0x2F8A5A, 1);
			rect(t.x0, t.y0, t.x1, t.y1);
			g.endFill();
		}
		// Curved stairs, tread by tread.
		for (a in m.arcs) if (a.walkable == true && survey.touches(a, storey)) {
			g.lineStyle(1, 0xD8C89A, .8);
			var n = a.kind == "stair" ? 14 : 1;
			for (i in 0...n + 1) {
				var t = a.a0 + (a.a1 - a.a0) * i / n, c = Math.cos(t), s = Math.sin(t);
				g.moveTo(planX + (a.cx + c * a.r0) * scale, planY + (m.height - a.cy - s * a.r0) * scale);
				g.lineTo(planX + (a.cx + c * Math.min(13, a.r1)) * scale, planY + (m.height - a.cy - s * Math.min(13, a.r1)) * scale);
			}
			g.lineStyle();
		}
		for (i in 0...listed.length) {
			var r = listed[i], t = TableKit.text(planNumbers, TableKit.GOLD), at = r.spot;
			t.text = Std.string(i + 1);
			var x = at == null ? (r.x0 + r.x1) / 2 : at.x, y = at == null ? (r.y0 + r.y1) / 2 : at.y;
			t.setPosition(Math.round(planX + x * scale - t.textWidth / 2), Math.round(planY + (m.height - y) * scale - t.textHeight / 2));
		}
	}

	function drawMarks():Void {
		var g = planMarks, m = map();
		g.clear();
		if (selected < listed.length) {
			var r = listed[selected];
			g.lineStyle(1, TableKit.GOLD, 1);
			g.drawRect(planX + r.x0 * scale, planY + (m.height - r.y1) * scale, (r.x1 - r.x0) * scale, (r.y1 - r.y0) * scale);
			g.lineStyle();
		}
		if (storey != storeyHere()) return;
		// Someone out on the drive is shown at the plan's edge.
		var x = planX + player.x * scale, y = planY + (m.height - Math.max(-1, player.y)) * scale, c = Math.cos(player.yaw), s = -Math.sin(player.yaw);
		g.beginFill(0xFFFFFF, 1);
		g.lineStyle(1, 0x000000, 1);
		g.moveTo(x + c * 7, y + s * 7);
		g.lineTo(x - c * 4 - s * 4, y - s * 4 + c * 4);
		g.lineTo(x - c * 4 + s * 4, y - s * 4 - c * 4);
		g.lineTo(x + c * 7, y + s * 7);
		g.endFill();
		g.lineStyle();
	}

	/** One line for the launcher's records. **/
	public function status():String return !active ? "" : planOpen ? "walkthrough floor plan" : "walkthrough";
}
