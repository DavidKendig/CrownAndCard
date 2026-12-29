// SPDX-License-Identifier: AGPL-3.0-or-later
package dev;

#if devtools
import hxd.Key;
import world.PlayerController;

/** Local developer commands. No interpreter, networking or changes to the map file. **/
@:access(Main)
class GameConsole extends h2d.Object {
	final game:Main;
	final panel:h2d.Graphics;
	final output:h2d.Text;
	final prompt:h2d.Text;
	final shield:h2d.Interactive;
	final history:Array<String> = [];
	final lines:Array<String> = [];
	var cursor = 0;
	var input = "";
	var closing = false;
	var width = 0;
	static inline var USAGE = "tp X Y [Z [yaw [pitch]]]   (metres, degrees)";
	static inline var HELP = "state   inspect   home   storm   walk   clear   help\n" + USAGE;

	public function new(game:Main) {
		super(game.view.hud);
		this.game = game;
		visible = false;
		panel = new h2d.Graphics(this);
		var title = ui.TableKit.text(this, 0xE8C882);
		title.text = "DEVELOPER     /     Enter run     Up/Down history     Esc close";
		title.setPosition(14, 10);
		output = ui.TableKit.text(this, 0xF7EED7);
		output.setPosition(14, 32);
		prompt = ui.TableKit.text(this, 0x99DFCB);
		prompt.setPosition(14, 146);
		shield = new h2d.Interactive(1, render.LowResView.HEIGHT, this);
		shield.cursor = Default;
		lines.push(HELP);
	}

	/** Consume the opening and closing frames too, so typing never moves the player. **/
	public function update(w:Int, canOpen:Bool):Bool {
		var window = hxd.Window.getInstance();
		if (!visible) {
			if (!canOpen || !Key.isPressed(Key.F8)) return false;
			visible = true;
			input = "";
			cursor = history.length;
			window.mouseMode = Absolute;
			window.addEventTarget(onEvent);
		} else if (closing || Key.isPressed(Key.F8)) {
			window.removeEventTarget(onEvent);
			closing = visible = false;
			game.firstDragFrame = true;
			game.clickFrame = -10;
			return true;
		}
		if (width != w) {
			width = w;
			shield.width = w;
			panel.clear();
			panel.beginFill(0x091422);
			panel.drawRect(0, 0, w, 169);
			panel.beginFill(0xB28B50);
			panel.drawRect(12, 28, w - 24, 1);
			panel.drawRect(12, 142, w - 24, 1);
			panel.endFill();
			output.maxWidth = w - 28;
		}
		output.text = lines.join("\n");
		while (output.textHeight > 108 && lines.length > 1) {
			lines.shift();
			output.text = lines.join("\n");
		}
		var tail = input;
		prompt.text = "> " + tail + "_";
		while (prompt.textWidth > w - 28 && tail.length > 0) {
			tail = tail.substr(1);
			prompt.text = "> ..." + tail + "_";
		}
		return true;
	}

	// Commands use a small ASCII alphabet. SDL key events also work when OS
	// text input isn't active, and preserve taps made between rendered frames.
	function onEvent(e:hxd.Event):Void {
		if (closing || e.kind != EKeyDown || Key.isDown(Key.ALT)) return;
		var k = e.keyCode;
		switch k {
			case Key.ESCAPE: closing = true;
			case Key.ENTER, Key.NUMPAD_ENTER:
				var line = StringTools.trim(input);
				if (line == "") return;
				if (history.length == 0 || history[history.length - 1] != line) history.push(line);
				if (history.length > 32) history.shift();
				cursor = history.length;
				input = "";
				if (line == "clear") lines.resize(0);
				else {
					var answer = execute(line);
					core.GameLog.info("console", "> " + line + "\n" + answer);
					lines.push("> " + line);
					for (s in answer.split("\n")) lines.push(s);
				}
			case Key.BACKSPACE: input = input.substr(0, input.length - 1);
			case Key.UP, Key.DOWN:
				cursor = Std.int(Math.max(0, Math.min(history.length, cursor + (k == Key.UP ? -1 : 1))));
				input = cursor == history.length ? "" : history[cursor];
			default:
				if (input.length >= 96 || Key.isDown(Key.CTRL)) return;
				if (k >= Key.A && k <= Key.Z || k >= 48 && k <= 57) input += String.fromCharCode(k).toLowerCase();
				else if (k >= Key.NUMPAD_0 && k <= Key.NUMPAD_9) input += Std.string(k - Key.NUMPAD_0);
				else if (k == Key.SPACE) input += " ";
				else if (k == Key.QWERTY_MINUS || k == Key.NUMPAD_SUB) input += "-";
				else if (k == Key.QWERTY_PERIOD || k == Key.NUMPAD_DOT) input += ".";
		}
	}

	function execute(line:String):String {
		var args = ~/ +/g.split(line);
		var command = args.shift(), p = game.player;
		if (command == "tp" || command == "teleport") {
			if (args.length < 2 || args.length > 5) return USAGE;
			var numbers = [];
			for (arg in args) {
				var n = Std.parseFloat(arg);
				if (!~/^-?([0-9]+([.][0-9]*)?|[.][0-9]+)$/.match(arg) || !Math.isFinite(n)) return USAGE;
				numbers.push(n);
			}
			return teleport(numbers[0], numbers[1], numbers.length > 2 ? numbers[2] : p.feetZ,
				numbers.length > 3 ? numbers[3] : null, numbers.length > 4 ? numbers[4] : null);
		}
		if (args.length != 0) return "Unexpected arguments. Type help.";
		return switch command {
			case "help": HELP;
			case "state": state();
			case "inspect": inspect();
			case "home":
				var start = game.level.data.start;
				teleport(start.x, start.y, game.level.startFeetZ(), game.level.startYaw * 180 / Math.PI, 0);
			case "storm" if (game.storm != null):
				game.storm.summon(Near, p.yaw);
				"Requested lightning. Close the console to resume.";
			case "storm": "No storm on this map.";
			case "walk":
				if (game.walkthrough.active) game.walkthrough.stop() else game.walkthrough.start();
				"Walkthrough " + (game.walkthrough.active ? "on" : "off");
			default: "Unknown command. Type help.";
		}
	}

	function state():String {
		var s = game.gameState();
		return '${s.room}   x ${Std.string(s.x)}   y ${Std.string(s.y)}   z ${Std.string(s.z)}'
			+ '   yaw ${Std.string(s.yawDeg)}   pitch ${Std.string(s.pitchDeg)}\n'
			+ '${Std.string(s.fps)} fps   ${s.view}   ${Std.string(s.sovereigns)} Sov   ${s.mode}';
	}

	function teleport(x:Float, y:Float, z:Float, yaw:Null<Float>, pitch:Null<Float>):String {
		var map = game.map, p = game.player;
		if (x < 0 || x >= map.width || y < 0 || y >= map.height || map.roomAt(x, y, z) == null)
			return "No floor there. Specify Z for another storey.";
		var floor = map.floorAt(x, y, z);
		if (map.blocked(x, y, PlayerController.RADIUS, floor) || game.level.isShaft(map.roomAt(x, y, floor)))
			return "Blocked destination.";
		if (pitch != null && Math.abs(pitch) > 75) return "Pitch must be between -75 and 75.";
		p.setGhost(false);
		p.place(x, y, floor);
		if (yaw != null) p.yaw = (yaw % 360) * Math.PI / 180;
		if (pitch != null) p.pitch = pitch * Math.PI / 180;
		// Show the destination immediately so F12 can capture the object and its details together.
		p.applyTo(game.s3d.camera);
		for (sprite in game.sprites) sprite.update(p.x, p.y, p.yaw);
		for (art in game.chessArt) art.update(p.x, p.y);
		game.doorArmed = false;
		return state();
	}

	/** Report the nearest authored fixture and physical prop on this floor. **/
	function inspect():String {
		var p = game.player, room = game.roomHere();
		if (room == null) return "Outside the map.";
		var lines = ['${room.name}   floor ${room.floorZ}   ceiling ${room.ceilZ}   wall ${room.wallTex}'];
		var best = 8., label = "No fixture within 8 m.";
		for (f in game.level.data.fixtures) {
			var dx = p.x - f.x, dy = p.y - f.y, d = Math.sqrt(dx * dx + dy * dy);
			if (d >= best || Math.abs((f.z == null ? 0 : f.z) - p.feetZ) > .6) continue;
			best = d;
			label = 'Fixture: ${f.type}' + (f.game == null ? "" : ' ${f.game}') + ' at ${f.x}, ${f.y}';
		}
		lines.push(label);
		best = 4.;
		label = "No prop within 4 m.";
		for (prop in game.map.props) {
			if (prop.height <= p.feetZ || (prop.baseZ != null && prop.baseZ > p.feetZ + 2)) continue;
			var dx = Math.max(0, Math.max(prop.x0 - p.x, p.x - prop.x1));
			var dy = Math.max(0, Math.max(prop.y0 - p.y, p.y - prop.y1));
			var d = Math.sqrt(dx * dx + dy * dy);
			if (d >= best) continue;
			best = d;
			label = 'Prop: ${prop.sideTex} / ${prop.topTex}   top ${prop.height}   solid ${prop.solid != false}';
		}
		lines.push(label);
		return lines.join("\n");
	}
}
#end
