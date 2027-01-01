// SPDX-License-Identifier: AGPL-3.0-or-later

import hxd.Key as K;

/** A stretch of film. Places are [x, y, z] in meters, z being the height of the eye. **/
typedef Shot = {
	var seconds:Float;

	/** Shown in the corner while it lasts. **/
	@:optional var caption:String;

	/** The camera glides through these. **/
	@:optional var path:Array<Array<Float>>;

	/** What it looks at, at the same moments as `path`: as many places, or one for the whole shot. **/
	@:optional var look:Array<Array<Float>>;

	/** Instead of a gliding camera, the player: starts at the first [x, y] and walks to the others, on real key presses. A third number is a pause there, in seconds; a fourth the way to turn meanwhile, in degrees. **/
	@:optional var walk:Array<Array<Float>>;

	@:optional var run:Bool;

	/** Lightning: seconds into the shot, and which way it strikes (degrees). **/
	@:optional var strikes:Array<Array<Float>>;
}

/**
	Films the game: it's the real one, stepped frame by frame along a script, so that a video is as smooth on a slow PC as
	on a fast one. `tools/film/film.py` starts it, and puts the sound to it. Not in the game that ships.

	    --script=shots.json   the shots (`Shot`)
	    --only=2,3            just these, counted from 0
	    --out=part.mkv        a film, through ffmpeg; or a folder for stills, one from the middle of each shot
	    --fps=60
**/
class Film extends Main {
	static function main() {
		core.GameLog.init(true);
		new Film();
	}

	var began = false;
	var caption:h2d.Text;
	var captionBack:h2d.Bitmap;

	override function quitGame():Void {}

	override function update(dt:Float):Void {
		if (!built || !loading.finished) {
			super.update(dt);
			return;
		}
		if (began) return;
		began = true;
		pacer.setTarget(100000);
		refreshCheckedAt = 1e9;
		var options = core.LaunchOptions.read(), out = options.get("out"), fps = Std.parseInt(options.exists("fps") ? options.get("fps") : "60");
		var shots:Array<Shot> = haxe.Json.parse(sys.io.File.getContent(options.get("script")));
		var asked = options.exists("only") ? options.get("only").split(",") : null;
		var only = [for (i in 0...shots.length) if (asked == null || asked.indexOf(Std.string(i)) >= 0) i];
		captionBack = new h2d.Bitmap(h2d.Tile.fromColor(0x05070D, 1, 1, .62), @:privateAccess view.layer);
		caption = new h2d.Text(hxd.res.DefaultFont.get(), @:privateAccess view.layer);
		caption.textColor = 0xF4DBA5;
		var stills = !StringTools.endsWith(out, ".mkv"), film:Null<sys.io.Process> = null;
		for (n in only) {
			var frames = Math.round(shots[n].seconds * fps), started = haxe.Timer.stamp();
			play(shots[n], frames, 1 / fps, i -> {
				if (stills) {
					if (i == frames >> 1) sys.io.File.saveBytes('$out/shot-${StringTools.lpad(Std.string(n), "0", 2)}.png', view.capture().toPNG());
					return;
				}
				var px = view.capture();
				px.convert(hxd.PixelFormat.RGBA);
				if (film == null) film = new sys.io.Process("ffmpeg", ["-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgba", "-s", '${px.width}x${px.height}', "-r", Std.string(fps),
					"-i", "-", "-vf", "scale=1920:1080:flags=neighbor", "-c:v", "libx264", "-preset", "veryfast", "-crf", "12", "-pix_fmt", "yuv444p", out]);
				film.stdin.writeFullBytes(px.bytes, px.offset, px.width * px.height * 4);
			}, stills);
			Sys.println('SHOT $n ends at ${rounded(player.x)} ${rounded(player.y)} ${rounded(player.feetZ)}, ${rounded((haxe.Timer.stamp() - started) * 1000 / frames)} ms a frame');
			Sys.stdout().flush();
		}
		if (film != null) {
			film.stdin.close();
			var code = film.exitCode();
			Sys.println('FILM $code');
		}
		Sys.exit(0);
	}

	static function rounded(v:Float):Float return Math.round(v * 100) / 100;

	function play(s:Shot, frames:Int, dt:Float, done:Int->Void, stills:Bool):Void {
		caption.text = s.caption == null ? "" : s.caption;
		// At the top in the middle, where the game says nothing.
		caption.x = Math.round((view.width - caption.textWidth) / 2);
		caption.y = 12;
		captionBack.visible = caption.text != "";
		captionBack.x = caption.x - 6;
		captionBack.y = 9;
		captionBack.scaleX = caption.textWidth + 12;
		captionBack.scaleY = caption.textHeight + 5;
		var walking = s.walk != null, next = 1, pause = 0.;
		player.perspectiveLook = !walking;
		player.setGhost(false);
		player.pitch = 0;
		view.hud.visible = walking;
		if (walking) {
			player.place(s.walk[0][0], s.walk[0][1]);
			player.yaw = toward(s.walk[0], s.walk[1]);
			level.drive.doors.set(false);
		} else player.setGhost(true);
		var struck = 0;
		// A moment beforehand, so that doors, rain and sprites have settled.
		for (i in -20...frames) {
			var t = i * dt;
			if (walking) {
				var at = s.walk[next];
				key(K.W, false);
				if (i < 0 || at == null) {} else if (pause > 0) {
					pause -= dt;
					if (at.length > 3) turn(at[3] * Math.PI / 180, dt * 1.7);
					if (pause <= 0) next++;
				} else {
					var dx = at[0] - player.x, dy = at[1] - player.y;
					if (dx * dx + dy * dy < .12) {
						if (at.length > 2 && at[2] > 0) pause = at[2] else next++;
					} else {
						turn(Math.atan2(dy, dx), dt * 2.6);
						key(K.W, true);
					}
				}
				key(K.SHIFT, s.run == true);
			} else {
				var k = Math.max(0, i / Math.max(1, frames - 1)), eye = along(s.path, k), to = along(s.look, k), dx = to[0] - eye[0], dy = to[1] - eye[1];
				player.x = eye[0];
				player.y = eye[1];
				player.feetZ = eye[2] - world.PlayerController.EYE_HEIGHT;
				player.yaw = Math.atan2(dy, dx);
				player.pitch = Math.atan2(to[2] - eye[2], Math.sqrt(dx * dx + dy * dy));
			}
			if (s.strikes != null && struck < s.strikes.length && t >= s.strikes[struck][0]) {
				@:privateAccess storm.strike = null;
				storm.summon(Middle, s.strikes[struck][1] * Math.PI / 180);
				struck++;
			}
			frame(dt, i >= 0 && (!stills || i == frames >> 1));
			if (i >= 0) done(i);
		}
		key(K.W, false);
		key(K.SHIFT, false);
	}

	static inline function toward(a:Array<Float>, b:Array<Float>):Float return Math.atan2(b[1] - a[1], b[0] - a[0]);

	/** Turns the player toward a direction the short way, easing in. **/
	function turn(to:Float, most:Float):Void {
		var d = to - player.yaw;
		d -= Math.PI * 2 * Math.round(d / (Math.PI * 2));
		var step = Math.min(most, Math.abs(d) * .12);
		player.yaw += d > 0 ? step : -step;
	}

	/** A place along a smooth curve through some places, for `k` from 0 to 1. **/
	static function along(at:Array<Array<Float>>, k:Float):Array<Float> {
		if (at.length == 1) return at[0];
		// Gently off and gently to a stop.
		k = k * .55 + (k * k * (3 - 2 * k)) * .45;
		var p = k * (at.length - 1), i = Std.int(Math.min(at.length - 2, Math.floor(p))), t = p - i;
		inline function of(n:Int) return at[n < 0 ? 0 : n >= at.length ? at.length - 1 : n];
		return [for (c in 0...3) {
			var a = of(i - 1)[c], b = of(i)[c], d = of(i + 1)[c], e = of(i + 2)[c];
			.5 * (2 * b + (d - a) * t + (2 * a - 5 * b + 4 * d - e) * t * t + (3 * b - a - 3 * d + e) * t * t * t);
		}];
	}

	static function key(code:Int, down:Bool):Void {
		if (K.isDown(code) == down) return;
		var e = new hxd.Event(down ? EKeyDown : EKeyUp);
		e.keyCode = code;
		hxd.Window.getInstance().event(e);
	}

	function frame(dt:Float, draw:Bool):Void {
		hxd.Timer.frameCount++;
		hxd.Timer.dt = dt;
		super.update(dt);
		s2d.setElapsedTime(dt);
		s3d.setElapsedTime(dt);
		if (draw) engine.render(this);
	}
}
