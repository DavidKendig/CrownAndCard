// SPDX-License-Identifier: AGPL-3.0-or-later

import hxd.Key as K;
import render.FrameFit;
import render.LowResView;

/**
	Plays the real game and checks what the unit tests can't reach: keys, mouse,
	controllers, the menus and the screen. It's the game with these checks in
	it, stepped frame by frame; none of this is in the game that ships.

	    python tests/game/game_checks.py

	builds and runs it, away from the player's screen and saves. It starts this
	program with `--checks=a,b`, and reads a line for each: `CHECK ok a`, or
	`CHECK FAILED b: ...`.
**/
class GameChecks extends Main {
	static function main() {
		core.GameLog.init(core.LaunchOptions.read().exists("telemetry"));
		new GameChecks();
	}

	/** A controller to press buttons on. The real ones are left out. **/
	var pad:hxd.Pad;

	/** The game was asked to quit. **/
	var left = false;

	var began = false;
	var reporting = false;

	/** With `--trouble=1` the world can't be built. **/
	override function buildWorld(options:Map<String, String>, data:world.MapData.MapFile):Void {
		if (options.get("trouble") == "1") {
			loading.show(.3);
			throw "no room for a texture";
		}
		super.buildWorld(options, data);
	}

	override function quitGame():Void left = true;

	override function update(dt:Float):Void {
		if (!built || !loading.finished) {
			super.update(dt);
			return;
		}
		if (reporting) {
			// The real Heaps error trap handled F10. Wait behind the error
			// event on the same worker queue before terminating this test.
			reporting = false;
			var api = core.LaunchOptions.read().get("telemetry");
			core.LocalHttp.request("GET", api + "/maps", null, (_, _) -> {
				telemetry.event("quit", "Report test finished");
				Sys.exit(0);
			});
		}
		if (began) return;
		began = true;
		var checks = core.LaunchOptions.read().get("checks");
		if (checks == null) {
			// Started by VerifyLocalApi through the launcher's ordinary PLAY path.
			must(rng.Entropy.isStrong, "No system randomness in the launcher build");
			var first = rng.Entropy.bytes(32).toHex(), second = rng.Entropy.bytes(32).toHex();
			must(first.length == 64 && first != second && rng.Entropy.isStrong, "System random bytes unavailable");
			haxe.Timer.delay(() -> Sys.exit(2), 15000);
			tidy();
			reporting = true;
			key(EKeyDown, K.F10);
			frame();
			throw "F10 did not raise its test error";
		}
		pacer.setTarget(1000);
		refreshCheckedAt = 1e9; // it stays at that
		var bad = 0;
		for (name in checks.split(",")) {
			try {
				tidy();
				(Reflect.field(this, "check_" + name) : Void->Void)();
				say('ok $name');
			} catch (e:haxe.Exception) {
				bad++;
				say('FAILED $name: ${e.message}\n${e.stack}');
			}
		}
		Sys.exit(bad);
	}

	static function say(line:String):Void {
		Sys.println("CHECK " + line);
		Sys.stdout().flush();
	}

	static function must(ok:Bool, ?otherwise:Dynamic):Void
		if (!ok) throw otherwise == null ? "it isn't so" : Std.string(otherwise);

	// --- Hands and eyes ---

	/** Lets `n` frames go by, `dt` seconds each. **/
	function frame(n = 1, dt = .016):Void for (_ in 0...n) {
		hxd.Timer.frameCount++;
		hxd.Timer.dt = dt;
		sevents.checkEvents();
		super.update(dt);
		s2d.setElapsedTime(dt);
		s3d.setElapsedTime(dt);
		engine.render(this);
		@:privateAccess for (i in 0...pad.buttons.length) pad.prevButtons[i] = pad.buttons[i];
	}

	/** Everything as it is when the player has just come in: nothing pressed, open or carried, no controller. **/
	function tidy():Void {
		left = false;
		pad = hxd.Pad.createDummy();
		for (i in 0...32) pad.buttons[i] = false;
		connectedPads.resize(0);
		takePad();
		hxd.Window.getInstance().event(new hxd.Event(EFocusLost));
		hxd.Window.getInstance().event(new hxd.Event(EFocus));
		if (pauseMenu.open) pauseMenu.close();
		if (walkthrough.active) walkthrough.stop();
		if (rangeUI.range.equipped) rangeUI.range.putBack();
		stand(53, 12, 90);
		frame(3);
		must(!busy(), "something is still open from the check before");
	}

	function stand(x:Float, y:Float, yawDegrees:Float, ?z:Float):Void {
		player.place(x, y, z);
		player.yaw = yawDegrees * Math.PI / 180;
		player.pitch = 0;
	}

	static function key(kind:hxd.Event.EventKind, code:Int):Void {
		var e = new hxd.Event(kind);
		e.keyCode = code;
		hxd.Window.getInstance().event(e);
	}

	/** Presses each key and lets it go again. **/
	function press(...keys:Int):Void for (code in keys) {
		key(EKeyDown, code);
		frame(2);
		key(EKeyUp, code);
		frame(2);
	}

	@:access(hxd.Pad)
	function plug(p:hxd.Pad):Void {
		p.connected = true;
		connectedPads.push(p);
		takePad();
		frame(2);
	}

	@:access(hxd.Pad)
	function stick(x:Float, y:Float):Void {
		pad.rawXAxis = x;
		pad.rawYAxis = y;
	}

	/** The mouse, on the layout grid. **/
	@:access(render.LowResView)
	function mouse(kind:hxd.Event.EventKind, x:Float, y:Float):Void
		hxd.Window.getInstance().event(new hxd.Event(kind, view.layer.x + x * view.scale, view.layer.y + y * view.scale));

	function click(x:Float, y:Float):Void {
		mouse(EMove, x, y);
		frame(2);
		mouse(EPush, x, y);
		frame();
		mouse(ERelease, x, y);
		frame(2);
	}

	/** Every line of text that shows, with its place on the layout grid. **/
	function words():Map<String, h2d.col.Bounds> {
		var found = new Map();
		function look(o:h2d.Object):Void {
			if (!o.visible) return;
			var t = Std.downcast(o, h2d.Text);
			if (t != null && t.text != "") found.set(t.text, t.getBounds(view.hud));
			for (c in o) look(c);
		}
		look(view.hud);
		return found;
	}

	static function listed(seen:Map<String, h2d.col.Bounds>):String return [for (t in seen.keys()) t].join(" | ");

	function room():String return roomHere() == null ? "" : roomHere().name;

	// --- The screen and the game menu ---

	@:keep function check_console():Void {
		must(hxd.Window.getInstance().displayMode == Windowed, "Developer window flag ignored");
		press(K.F8);
		must(console.visible && busy() && hxd.Window.getInstance().mouseMode == Absolute);
		function submit(text:String):String {
			for (i in 0...text.length) {
				var c = text.toUpperCase().charCodeAt(i);
				var code = c == 45 ? K.QWERTY_MINUS : c == 46 ? K.QWERTY_PERIOD : c;
				key(EKeyDown, code);
				key(EKeyUp, code);
			}
			press(K.ENTER);
			return @:privateAccess console.output.text;
		}
		must(submit("state").indexOf("x 53") >= 0);
		must(submit("inspect").indexOf("ceiling") >= 0);
		must(submit("tp -1 0").indexOf("No floor") >= 0 && player.x == 53);
		must(submit("tp 53 13.5 0").indexOf("Blocked") >= 0 && player.y == 12, "Teleported inside the fountain");
		must(submit("tp 53 4.5 0 -90 12").indexOf("yaw 270") >= 0 && player.y == 4.5, "Couldn't move to the entry");
		must(s3d.camera.pos.y == player.y, "Console still shows the previous location");
		must(submit("tp 53 4 0 0 80").indexOf("Pitch must") >= 0 && player.y == 4.5);
		submit("walk");
		must(walkthrough.active);
		press(K.UP, K.ENTER);
		must(!walkthrough.active, "History didn't recall walk");
		submit("home");
		must(player.x == level.data.start.x && player.y == level.data.start.y);
		submit("inspect");
		press(K.F12);
		@:privateAccess must(console.output.y + console.output.textHeight < console.prompt.y, "Text overlaps console prompt");
		must(submit("clear") == "");
		press(K.ESCAPE);
		must(!busy() && !console.visible && !pauseMenu.open);
		press(K.ESCAPE, K.F8);
		must(pauseMenu.open && !console.visible);
		press(K.ESCAPE);
	}

	/** The game has the whole screen and keeps it, whatever is pressed and whatever an old launcher asks for. **/
	@:keep function check_screen():Void {
		var window = hxd.Window.getInstance();
		function full(when:String):Void {
			must(window.displayMode == Borderless, '$when: ${window.displayMode}');
			var primary = sdl.Sdl.getDisplays()[0];
			must(window.currentMonitorIndex == primary.handle, '$when: wrong display ${window.currentMonitorIndex}, expected ${primary.handle}');
			var w = view.width * view.scale, h = LowResView.HEIGHT * view.scale;
			must(w >= window.width - 1, '$when: $w of ${window.width} pixels across');
			var visibleHeight = primary.bottom - primary.top;
			must(h <= visibleHeight + 1 && (h >= visibleHeight - 1 || view.width == FrameFit.NARROWEST),
				'$when: $h of $visibleHeight visible pixels down');
		}
		full("at the start");
		key(EKeyDown, K.ALT);
		press(K.ENTER);
		key(EKeyUp, K.ALT);
		frame(2);
		full("after Alt+Enter");
		press(K.F11);
		full("after F11");
	}

	/** Esc opens the game menu at once. Its settings have nothing about windows, change with the keys, and all fit. **/
	@:keep function check_menu():Void {
		press(K.ESCAPE);
		must(pauseMenu.open, "Esc didn't open it");
		press(K.DOWN, K.ENTER);
		var seen = words(), rows = ["Render resolution", "Field of view", "Head bob and sway", "Looking up and down", "Mouse sensitivity", "Show frame rate",
			"Master volume", "Music", "Effects", "Voices", "Mute in the background", "Back"];
		for (row in rows) must(seen.exists(row), '$row is missing: ${listed(seen)}');
		for (text => at in seen) {
			must(!~/window|display|fullscreen|scaling/i.match(text), text);
			if (rows.indexOf(text) >= 0) must(at.yMin >= 0 && at.yMax <= 360, '$text is off the screen');
		}
		var fov = settings.fov;
		press(K.DOWN, K.RIGHT);
		must(settings.fov == fov + 5, 'the field of view went from $fov to ${settings.fov}');
		press(K.LEFT, K.ESCAPE, K.ESCAPE);
		must(!pauseMenu.open && settings.fov == fov);
		press(K.ESCAPE, K.UP, K.ENTER, K.RIGHT, K.ENTER);
		must(left, "Quit doesn't quit");
	}

	/** Start on a controller opens it too, and closes it. **/
	@:keep function check_start():Void {
		plug(pad);
		for (open in [true, false]) {
			pad.buttons[pad.config.start] = true;
			frame(2);
			pad.buttons[pad.config.start] = false;
			frame(2);
			must(pauseMenu.open == open, open ? "it didn't open" : "it didn't close");
		}
	}

	/** The mouse looks around from the start. M frees it, a click takes it back, and it's free in the game menu. **/
	@:keep function check_mouse():Void {
		var window = hxd.Window.getInstance();
		if (!window.isFocused) throw "the game doesn't have the focus, so there's nothing to see";
		function captured():Bool return window.mouseMode != Absolute;
		must(captured(), "it's free at the start");
		press(K.M);
		must(!captured(), "M doesn't free it");
		click(320, 100);
		must(captured(), "a click doesn't take it back");
		press(K.ESCAPE);
		must(pauseMenu.open && !captured(), "it's captured in the menu");
		press(K.ESCAPE);
		must(!pauseMenu.open && captured(), "it stays free after the menu");
		press(K.M, K.M);
		must(captured(), "M doesn't take it back");
	}

	/** The controller that came last drives. When it goes, the one before it does again, and then nobody. **/
	@:keep function check_pads():Void {
		var other = hxd.Pad.createDummy();
		plug(pad);
		must(player.pad == pad && controllerState().indexOf("also") < 0, controllerState());
		plug(other);
		must(player.pad == other && controllerState().indexOf("also") > 0, controllerState());
		connectedPads.remove(other);
		takePad();
		must(player.pad == pad);
		connectedPads.remove(pad);
		takePad();
		must(!player.pad.connected && controllerState() == "none", controllerState());
		frame(2);
	}

	// --- Walking about ---

	/** A stick that's held to one side when the weapons rack opens doesn't move the choice. **/
	@:keep function check_rack():Void {
		stand(58.5, 60.3, 180);
		plug(pad);
		stick(.8, 0);
		frame();
		for (down in [true, false, true]) {
			pad.buttons[pad.config.A] = down;
			frame(2, .001);
		}
		var range = rangeUI.range;
		must(range.equipped && range.weapon.name == "M16A4", 'open ${rangeUI.open}, equipped ${range.equipped}, ${range.weapon.name}');
	}

	/** Nor when the walkthrough's floor plan opens: it starts at the room the player is in. **/
	@:keep function check_plan():Void {
		stand(53, 10, 90);
		plug(pad);
		press(K.F4);
		stick(0, -.9);
		frame();
		pad.buttons[pad.config.back] = true;
		frame();
		pad.buttons[pad.config.back] = false;
		frame(2);
		must(walkthrough.status() == "walkthrough floor plan", walkthrough.status());
		press(K.ENTER);
		must(room() == "Entrance Hall", room());
	}

	/** A key pressed and let go between two frames still counts, once each time. **/
	@:keep function check_tap():Void {
		for (want in ["walkthrough", "", "walkthrough"]) {
			key(EKeyDown, K.F4);
			key(EKeyUp, K.F4);
			frame();
			must(walkthrough.status() == want, 'wanted "$want", got "${walkthrough.status()}"');
		}
		frame(3);
		must(walkthrough.status() == "walkthrough", "a tap counts again later");
		stand(53, 12, 270);
		frame();
		var from = player.y;
		key(EKeyDown, K.W);
		key(EKeyUp, K.W);
		frame(2);
		var y = player.y;
		must(y < from, "a tap doesn't walk");
		frame(5);
		must(player.y == y, "still walking after a tap");
	}

	/** The question at the way out, the gates or on older maps the front doors, takes the left stick too, and isn't answered by a press that came before it. **/
	@:keep function check_door():Void {
		var x = level.frontX(), from = level.drive == null ? 7. : -51.;
		/** Walks up to it, pressing F at step `at`. Returns the step the question came up at. **/
		function walk(at:Int):Int {
			key(EKeyUp, K.W);
			stand(x, from, 270);
			frame(3);
			stand(x, from - 4, 270);
			frame();
			key(EKeyDown, K.W);
			for (i in 0...200) {
				if (i == at) key(EKeyDown, K.F);
				frame();
				if (i == at) key(EKeyUp, K.F);
				if (entrance.open) return i;
			}
			throw "no question";
		}
		var asked = walk(-1);
		for (at in asked - 2...asked + 1) {
			press(K.F);
			must(!entrance.open, "F doesn't choose Stay");
			walk(at);
			frame(4);
			must(entrance.open && !left, "answered before it could be read");
		}
		key(EKeyUp, K.W);
		plug(pad);
		stick(.9, 0);
		frame(2);
		stick(0, 0);
		frame(2);
		pad.buttons[pad.config.A] = true;
		frame(2);
		must(left, "the stick can't choose Leave");
		press(K.ESCAPE);
	}

	/** Out by the front doors, which open by themselves, up into the delivery van and back in, on foot. **/
	@:keep function check_drive():Void {
		var doors = level.drive.doors, van = Lambda.find(level.drive.vehicles, v -> v.type == "van");
		/** Walks straight to a place, pressing W. **/
		function to(x:Float, y:Float):Void {
			player.yaw = Math.atan2(y - player.y, x - player.x);
			key(EKeyDown, K.W);
			for (_ in 0...600) {
				var dx = x - player.x, dy = y - player.y;
				if (dx * dx + dy * dy < .01) break;
				player.yaw = Math.atan2(dy, dx);
				frame();
				must(!busy(), 'something opened at ${player.x}, ${player.y}');
			}
			key(EKeyUp, K.W);
			frame(2);
			var off = Math.sqrt((player.x - x) * (player.x - x) + (player.y - y) * (player.y - y));
			must(off < .2, 'stuck at ${player.x}, ${player.y} on the way to $x, $y');
		}
		inline function at(forward:Float) return world.Vehicles.placed(van.x, van.y, van.angle, forward, 0);
		stand(53, 12, 270);
		frame(60);
		must(doors.open == 0, "the front doors stand open");
		stand(53, 5, 270);
		to(53, -1.4);
		must(doors.open == 1 && room() == "Front Drive", '${room()}, doors ${doors.open}');
		must(level.map.sheltered(player.x, player.y, player.feetZ), "no porch overhead");
		var step = at(-4), deep = at(.3);
		to(step.x, step.y);
		to(deep.x, deep.y);
		must(Math.abs(player.feetZ - world.Vehicles.HOLD_FLOOR) < .01, 'feet at ${player.feetZ} in the van');
		must(doors.open == 0, "the front doors stay open");
		press(K.F4);
		frame(2);
		must(walkthrough.status() == "walkthrough", walkthrough.status());
		press(K.F4);
		to(step.x, step.y);
		to(53, -1.4);
		to(53, 4.5);
		must(room() == "Entrance Hall", room());
	}

	/**
		Every sitting starts on the first choice, also when the last one ended with "Leave table", and so does the
		dumbwaiter's menu. The slots offer no keys while the reels turn.
	**/
	@:keep function check_sitting():Void {
		function sit(game:String, sovereigns:Int):Void {
			wallet.sovereigns = sovereigns;
			wallet.marker = 0;
			table.showGame(game);
			frame(3);
		}
		for (game in ["Blackjack", "Roulette", "Craps", "Slots", "Texas Hold'em", "Five-card draw", "Seven-card stud", "Baccarat", "Chemin de Fer", "Three Card Poker", "Video Poker",
			"Liar's Dice", "Chuck-a-luck", "Big Six Wheel"]) {
			sit(game, 0);
			press(K.RIGHT, K.DOWN, K.F);
			must(table.status == "", '$game: still seated');
			sit(game, 0);
			press(K.F);
			must(wallet.marker == 500, '$game: no marker the second time');
			@:privateAccess table.close();
		}
		sit("Slots", 50);
		must(words().exists("Choose"));
		press(K.F);
		frame(20);
		must(words().exists("Reels spinning...") && !words().exists("Choose"), listed(words()));
		frame(400);
		must(!words().exists("Reels spinning...") && words().exists("Choose"), listed(words()));
		@:privateAccess table.close();
		stand(23, 46, 0, .1);
		frame(2);
		press(K.F, K.UP, K.F);
		must(words().exists("Dumbwaiter - choose a floor"), listed(words()));
		press(K.F, K.F);
		frame(120);
		must(player.feetZ > .2, "the dumbwaiter's menu starts on \"Stay here\" the second time");
		frame(600); // and off it again, wherever it went
	}

	/** A game of garden chess by mouse: the square under the pointer is the one that's played, and the other side answers. **/
	@:keep function check_chess():Void {
		var board = level.chessboards[0];
		stand(board.x, board.y, 0);
		chess.show(board);
		frame(2);
		press(K.DOWN, K.F);
		for (_ in 0...300) if (chess.report().raised < 1 || !chess.report().settled) frame();
		must(chess.report().page == "Playing" && chess.report().moves == "" && chess.pending() != "", chess.report());
		must(chess.legal().length == 20, 'legal: ${chess.legal()}');
		for (square in ["a1", "h8", "e2", "e4"]) {
			var at = chess.whereIs(square, view.width);
			must(chess.whatIsAt(at.x, at.y, view.width) == square, '$square is seen as ${chess.whatIsAt(at.x, at.y, view.width)}');
		}
		for (square in ["e2", "e4"]) {
			var at = chess.whereIs(square, view.width);
			click(at.x, at.y);
		}
		var moves = "";
		for (_ in 0...3000) if ((moves = chess.report().moves).split(" ").length < 2) frame();
		must(StringTools.startsWith(moves, "e4 "), 'the moves are "$moves"');
		chess.set("6k1/5ppp/8/8/8/8/5PPP/3R2K1 w - - 0 1");
		must(chess.move("Rd8#"), "Rd8 isn't taken");
		must(chess.report().result == "1-0", chess.report().result);
		for (_ in 0...600) if (busy()) {
			press(K.ESCAPE);
			if (words().exists("Step away")) {
				var at = words().get("Step away");
				click((at.xMin + at.xMax) / 2, (at.yMin + at.yMax) / 2);
			}
		}
	}

	/** Lightning lights the hall for a moment. **/
	@:keep function check_storm():Void {
		@:privateAccess {
			var light = storm.light.light;
			storm.summon(Near, 0, 0);
			frame();
			var most = 0.;
			for (i in 0...30) {
				storm.summon(Near, 0, i * .02);
				frame();
				most = Math.max(most, light.w);
			}
			must(most > 1, 'its light is $most at most');
			storm.summon(Near, 0, 20);
			frame();
			must(light.w < .01, 'its light stays at ${light.w}');
			storm.frozen = null;
		}
	}

	// --- Custom maps ---

	@:keep function check_mapFiles():Void {
		for (name in ["missing", "unreadable", "broken", "oversize", "rope"]) {
			var calls = 0;
			core.MapSource.load(name, (data, notice) -> {
				calls++;
				must(data.rows.length > 0 && (notice == null) == (name == "rope"), name);
			});
			must(calls == 1, 'Map $name loaded $calls times');
		}
	}

	/** A rope says why it's there, and the sprite preview's buttons stand clear of the prompt. **/
	@:keep function check_prompts():Void {
		frame(120, .1); // the welcome goes by
		function prompt(text:String):Void must(words().exists(text), '"$text" isn\'t among: ${listed(words())}');
		stand(53, 13.2, -90);
		frame(2);
		prompt("Roped off - this way is closed.");
		stand(7, 22.4, 90);
		frame(2);
		prompt("Roped off - playing with friends isn't open yet.");
		stand(90.5, 10.3, -90);
		frame(2);
		press(K.F2);
		prompt("R: Rotate");
		var seen = words(), chess = seen.get("Play garden chess");
		must(chess != null, listed(seen));
		for (button in ["C: Next", "R: Rotate", "F2: Close", "H: Cast", "J: Dress", "K: Pose"])
			must(seen.exists(button) && seen.get(button).yMax <= chess.yMin, '$button is under the prompt');
		press(K.F2);
	}

	/** A floor with more rooms than the plan's list has lines for: it scrolls to the one that's chosen, clear of the words under it. **/
	@:keep function check_rooms():Void {
		stand(level.data.start.x, level.data.start.y, 90); // in the Entrance Hall
		press(K.F4, K.TAB);
		for (first in ["1  Entrance Hall", "24  Corridor"]) {
			var seen = words(), rows = [for (t => at in seen) if (~/^[0-9]+  /.match(t)) at];
			var below = [for (t => at in seen) if (t.indexOf("from the front desk") >= 0 || t.indexOf("No way in") >= 0) at];
			must(seen.exists(first) && rows.length > 15 && below.length == 1, '$first, ${rows.length} rows, ${below.length} below: ${listed(seen)}');
			for (at in rows) must(at.yMax <= below[0].yMin + 2, "the list runs into the words below it");
			press(K.UP);
		}
		press(K.TAB);
	}
}
