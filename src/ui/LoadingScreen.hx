// SPDX-License-Identifier: AGPL-3.0-or-later
package ui;

/**
	What the player sees while the manor is built, which takes seconds on a fast
	PC and up to a minute or more on a slow one: the title and a line that fills
	up, so a window that is still loading never looks like one that has failed.

	The native window draws it here, between the steps of the work. A browser
	can't show anything drawn while the page is busy, so there the page itself
	(web/index.html) shows it, and is told when the game is ready.
**/
class LoadingScreen {
	/** The game has drawn its first picture and goes on by itself. **/
	public var finished(default, null) = false;

	var frames = 0;

	/**
		Call every frame. The first picture is where a graphics driver may still
		refuse a shader, so only the second frame shows that the game is running.
	**/
	public function frame():Void {
		if (finished || ++frames < 2) return;
		finished = true;
		#if js
		js.Syntax.code("window.crownReady && window.crownReady()");
		#end
	}

	#if hl
	static inline var BAR = 160;

	final engine:h3d.Engine;
	final scene:h2d.Scene;
	final panel:h2d.Object;
	final bar:h2d.Bitmap;
	final started = haxe.Timer.stamp();

	public function new(engine:h3d.Engine) {
		this.engine = engine;
		engine.backgroundColor = 0xFF020308;
		scene = new h2d.Scene();
		panel = new h2d.Object(scene);
		var font = hxd.res.DefaultFont.get();
		function line(text:String, color:Int, scale:Int, y:Float) {
			var t = new h2d.Text(font, panel);
			t.text = text;
			t.textColor = color;
			t.setScale(scale);
			t.x = -Math.round(t.textWidth * scale / 2);
			t.y = y;
		}
		line("Crown & Card", 0xE8D8A8, 2, -34);
		line("Preparing the manor", 0xA89A78, 1, 14);
		new h2d.Bitmap(h2d.Tile.fromColor(0x2A2418, BAR, 2), panel).setPosition(-BAR / 2, 4);
		bar = new h2d.Bitmap(h2d.Tile.fromColor(0xE8D8A8, BAR, 2), panel);
		bar.setPosition(-BAR / 2, 4);
		show(0);
	}

	/** Draws the screen with `part` (0 to 1) of the line filled, and lets Windows see that the game is alive. **/
	public function show(part:Float):Void {
		sdl.Sdl.processEvents(@:privateAccess hxd.Window.dispatchEvent);
		if (!hxd.Window.hasWindow()) Sys.exit(0); // closed while loading
		bar.scaleX = Math.max(.001, Math.min(1, part));
		scene.checkResize();
		panel.setScale(Math.max(1, Math.floor(engine.height / 240)));
		panel.setPosition(engine.width >> 1, engine.height >> 1);
		if (engine.render(scene)) engine.driver.present();
	}

	/** The world is built: makes way for the game's own first picture. **/
	public function built():Void {
		show(1);
		scene.dispose();
		core.GameLog.info("window", 'Ready after ${Math.round((haxe.Timer.stamp() - started) * 10) / 10} s of loading');
	}
	#else
	public function new(engine:h3d.Engine) {}

	public function show(part:Float):Void {}

	public function built():Void {}
	#end
}
