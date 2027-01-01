// SPDX-License-Identifier: AGPL-3.0-or-later

import art.DecalArt;
import art.FoyerArt;
import art.SpriteArt;
import art.WorldTextures;
import ui.ButtonGlyph.InputMode;
import core.LaunchOptions;
import core.Settings;
import core.Telemetry;
import core.Version;
import render.BuildShader;
import render.BuildSprite;
import render.LowResView;
import render.Palette;
import render.Resolution;
import world.Level;
import world.MapData.MapFile;
import world.PlayerController;
import world.WorldBuilder;
import world.WorldMesh;

/**
	Phase 0 render spike (§14.2): walk the manor (or a custom Haxen map) in
	the HD pixel / Build look. Proves the 360p pixel grid, palette shade
	tables, 8-angle face sprites, y-shearing and the first-person hands.
**/
class Main extends hxd.App {
	/** Shade levels added per meter of distance. **/
	static inline var VISIBILITY = 0.55;

	var view:LowResView;
	var player:PlayerController;
	final sprites:Array<BuildSprite> = [];
	final spinners:Array<BuildSprite> = [];
	/** Guests and staff, which the walkthrough can hide (chairs and statues stay). **/
	final crowd:Array<BuildSprite> = [];

	/** Guests that turn to face the player (a map guest's "turns"). **/
	final turners:Array<BuildSprite> = [];
	final walkers:Array<{sprite:BuildSprite, path:world.GuestWalkPath, z:Float}> = [];

	/** Guests on their rounds: a sprite for each of their poses, and an empty chair for each stop they sit at. **/
	final rounds:Array<{name:String, path:world.GuestRounds, z:Float, sprites:Array<BuildSprite>, chairs:Map<Int, BuildSprite>}> = [];
	final securityGuards:Array<BuildSprite> = [];
	final seatedGuests:Array<BuildSprite> = [];
	var hands:ui.PlayerHand;
	var rangeUI:ui.RangeUI;
	var crosshair:h2d.Bitmap;
	var info:h2d.Text;
	var time = 0.0;
	var spritePreview:art.SpritePreview;
	var map:world.GridMap;

	/** The map being played, with its fixtures' interactions (§13.6). Null until it has loaded. **/
	var level:Null<Level>;

	/** The world is whole. An error while it's built leaves this false: with half a world, every frame would be another error. **/
	var built = false;

	var entrance:ui.EntranceUI;
	var register:core.GuestRegister;

	/** The Card Room table's game menu and seated games (§4.3). **/
	var table:ui.CardTableUI;
	/** The Private Party table, where multiplayer starts (§13.13). **/
	var privateTable:ui.PrivateTableUI;

	/** The garden chess boards, and playing at them. **/
	var chess:ui.GardenChessUI;

	final chessArt:Array<world.GardenChessArt> = [];

	/** The controllers that are plugged in, in the order they came. The last one drives the player (`takePad`). **/
	final connectedPads:Array<hxd.Pad> = [];

	/** Logs the window, controllers and hitches (GameLog). **/
	var windowWatch:core.WindowWatch;

	var keyTaps:core.KeyTaps;

	/** Frame pacing, rechecked now and then in case the game moves to another display. **/
	var pacer:core.FramePacer;
	var refreshCheckedAt = 0.0;

	/** Set the display before building the manor. Only the separate developer build accepts a window. **/
	function setUpWindow():Void {
		var window = hxd.Window.getInstance();
		window.title = "Crown & Card";
		#if devtools
		if (LaunchOptions.read().get("dev-windowed") == "1") {
			window.title = "Crown & Card - Developer";
			window.displayMode = Windowed;
		} else
		#end
		{
			// SDL 3 returns an opaque display ID. Heaps 2.1 uses it as an array index
			// unless given one explicitly. SDL lists the primary display first.
			window.monitor = 0;
			window.displayMode = Borderless;
			if (window.displayMode != Borderless) throw "Could not enter borderless fullscreen";
		}
		// The game paces itself at the display's refresh rate instead of the driver's vsync (see FramePacer).
		window.vsync = false;
		pacer = new core.FramePacer(displayRefreshRate());
		core.GameLog.info("window", 'Pacing frames at ${pacer.targetFps} fps (the display\'s refresh rate)');
		window.onClose = () -> {
			// Alt+F4, or closed from the taskbar; the launcher learns the visit ended on purpose.
			core.GameLog.flush();
			core.GameLog.info("window", "Closed by the player");
			if (pauseMenu != null) pauseMenu.saveChanges(true);
			telemetry.event("quit", "Closed the game window");
			true;
		};
	}

	/** The refresh rate of the display the window is on, or 0 if SDL can't say. **/
	static function displayRefreshRate():Int {
		return try sdl.Sdl.getFramerate(@:privateAccess hxd.Window.getInstance().window.win) catch (_:Dynamic) 0;
	}

	/** Walking the building to judge its size (§4.8). **/
	var walkthrough:ui.WalkthroughUI;

	/** The map's lights when they're baked in rather than drawn by the shader. **/
	var lightField:Null<world.LightField>;

	var lifts:Array<world.LiftArt> = [];
	var dumbwaiters:Array<world.DumbwaiterArt> = [];

	/** What the secret rooms look like (§4.5). **/
	var secrets:Array<world.SecretRoomArt> = [];

	/** The floors to choose from in a dumbwaiter. **/
	var dumbwaiterUI:ui.DumbwaiterUI;

	/** The front drive, whose doors open for the player. Null on maps without one. **/
	var drive:Null<world.FrontDriveArt>;

	/** The purse, saved with each check-in (§10.1). **/
	final wallet = new core.Wallet();
	var visited:Array<String> = [];
	var doorArmed = true;
	var fountainWater:Array<BuildShader> = [];
	var fountainAnimations:Array<Float->Void> = [];
	var waterTime=0.0;
	var storm:world.FoyerStorm;
	#if devtools
	var showDebug = false;
	var console:dev.GameConsole;
	#end

	/** Graphics and audio options passed in by the launcher. **/
	var settings:Settings;

	/** Heartbeats and error reports to the launcher (§13.12). **/
	var telemetry:Telemetry;

	/** Shown until the world is built. **/
	var loading:ui.LoadingScreen;

	static function main() {
		// Without this the player gets Heaps' own message box, and the launcher no reason.
		var standard = sdl.Sdl.onGlContextError, underLauncher = LaunchOptions.read().get("telemetry") != null;
		core.GameLog.init(underLauncher);
		sdl.Sdl.onGlContextError = () -> {
			core.GameLog.error("window", 'The graphics driver offers no OpenGL ${sdl.Sdl.requiredGLMajor}.${sdl.Sdl.requiredGLMinor}, which the game needs');
			if (!underLauncher) standard();
			Sys.exit(CANT_START);
		};
		new Main();
	}

	/** Exit code when the game can't start on this PC; the launcher then says so, and why. **/
	static inline var CANT_START = 3;

	override function init() {
		var options = LaunchOptions.read();
		// Every play at the tables, the player's and the house players', goes into the log (§13.12).
		games.PlayLog.sink = (table, text) -> core.GameLog.info("play", '$table · $text');
		settings = Settings.fromOptions(options);
		// Before any art is made: the frame and all art that follows are drawn at this resolution.
		Resolution.set(settings.renderHeight);
		telemetry = new Telemetry(options.get("telemetry"));
		// An error before the first picture would leave a black window behind: say what it was, and end.
		var report = hxd.System.reportError;
		hxd.System.reportError = e -> {
			report(e);
			if (loading == null || !loading.finished) Sys.exit(CANT_START);
		};
		// Heaps stops a program that is busy for 30 seconds. A slow PC needs longer to build the manor.
		hxd.System.allowTimeout = false;
		setUpWindow();
		loading = new ui.LoadingScreen(engine);

		hxd.Res.initEmbed();
		core.MapSource.load(options.get("map"), (data, notice) -> {
			buildWorld(options, data);
			built = true;
			telemetry.stateProvider = gameState;
			telemetry.start(settings);
			loading.built();
			if (notice != null) {
				telemetry.event("map", notice);
				entrance.notify(notice, 10);
			}
		});
	}

	/** Builds the world from the loaded map, then everything that plays in it. **/
	function buildWorld(options:Map<String, String>, data:MapFile):Void {
		level = new Level(data);
		var palette = new Palette();
		// The shader draws eight lights; maps with more have theirs baked in and use the painted surfaces.
		var baked = data.lights.length > BuildShader.MAX_LIGHTS;
		var shadeLut = h3d.mat.Texture.fromPixels(palette.buildShadeLut(baked));
		shadeLut.filter = Nearest;
		shadeLut.wrap = Clamp;

		map = level.map;
		if (baked) lightField = new world.LightField(map, level.lights(), level.drive == null ? null : level.drive.lights);
		loading.show(.06);
		var textures = new WorldTextures(palette, lightField != null);
		loading.show(.07);
		var glow = lightField == null ? null : lightField.reduce;
		var mesh = new WorldMesh(textures, shadeLut, VISIBILITY, glow), decals = new DecalArt(map, palette, shadeLut, glow);
		WorldBuilder.build(map, mesh, level.secretRooms);
		loading.show(.19);
		for (ch in data.chandeliers) if (glow != null) {
			// Tall rooms hang theirs on a rod.
			var room = map.roomAt(ch.x, ch.y, ch.z), hook = ch.z + ch.width * .74;
			if (room == null || room.ceilZ < hook + .1) continue;
			mesh.enter(map, room);
			mesh.box("brass", "brass", ch.x - .02, ch.y - .02, hook, ch.x + .02, ch.y + .02, room.ceilZ, 6);
		}
		var fixtureArt = world.FixtureArt.build(level, palette, shadeLut, s3d, mesh, decals, VISIBILITY);
		loading.show(.26);
		var shaders = mesh.finish(s3d).concat(decals.finish(s3d)).concat(fixtureArt.shaders);
		fountainWater = fixtureArt.water;
		fountainAnimations = fixtureArt.animations;
		drive = fixtureArt.drive;
		for (l in level.lifts) {
			var lift = new world.LiftArt(l, textures, shadeLut, s3d);
			shaders = shaders.concat(lift.shaders);
			lifts.push(lift);
		}
		for (b in level.chessboards) {
			var art = new world.GardenChessArt(b, map, textures, shadeLut, VISIBILITY, glow, s3d);
			shaders = shaders.concat(art.shaders);
			chessArt.push(art);
		}
		for (d in level.dumbwaiters) {
			var car = new world.DumbwaiterArt(d, textures, shadeLut, s3d);
			shaders = shaders.concat(car.shaders);
			dumbwaiters.push(car);
		}
		secrets = [for (r in level.secretRooms) new world.SecretRoomArt(r, level, textures, palette, shadeLut, s3d, VISIBILITY, baked)];

		var plantTextures=[for(name in ["palm","fern"])
			FoyerArt.texture(true,false,"sprites/conservatory-"+name+".png",palette,192,name=="palm"?288:192,0,1,true)];
		for(p in map.plants) {
			var plant=new BuildSprite(plantTextures[p.palm?0:1],shadeLut,1,p.palm?2.4:1.65,p.palm?3.6:1.65,s3d);
			plant.setPosition(p.x,p.y,p.z); sprites.push(plant);
		}

		for (fixture in world.BathroomArt.build(map, palette, shadeLut, s3d)) sprites.push(fixture);

		loading.show(.38);
		// Cache by character identity; keep authored colors (no implicit brown swap).
		var sheetsDone = 0;
		function sheetOf(name:String) {
			loading.show(.38 + .32 * sheetsDone++ / SpriteArt.CHARACTERS.length); // the longest step
			return SpriteArt.characterSheet(name, palette);
		}
		var characterSheets = [for (name in SpriteArt.CHARACTERS) name => sheetOf(name)];
		loading.show(.7);
		var texturesByCharacter = new Map<String, h3d.mat.Texture>();
		function character(art:String, x:Float, y:Float, z:Float, facing:Float):BuildSprite {
			if (!texturesByCharacter.exists(art)) texturesByCharacter.set(art, SpriteArt.texture(art, palette, characterSheets.get(art)));
			var s = new BuildSprite(texturesByCharacter.get(art), shadeLut, BuildSprite.DRAWN_ANGLES,
				SpriteArt.frameWidth(art) / SpriteArt.density(art), SpriteArt.frameHeight(art) / SpriteArt.density(art),
				s3d, SpriteArt.animationRows(art));
			s.setPosition(x, y, z);
			s.facing = facing * Math.PI / 180;
			s.strides = SpriteArt.walks(art);
			sprites.push(s);
			return s;
		}
		for (g in data.guests) {
			if (!SpriteArt.known(g.art)) continue;
			var z = level.guestZ(g);
			if (g.stops != null && world.MapData.ROUNDS.indexOf(g.art) >= 0) {
				var poses:Array<world.GuestRounds.Pose> = [Standing, Walking, Seated];
				if (g.art == "legionnaire") poses.push(Talking);
				rounds.push({
					name: g.name,
					path: new world.GuestRounds(g, SpriteArt.stride(SpriteArt.sheetFor(g.art, Walking)), SpriteArt.WALK_STEPS),
					z: z,
					sprites: [for (pose in poses) character(SpriteArt.sheetFor(g.art, pose), g.x, g.y, z, g.facing)],
					chairs: [for (i => stop in g.stops) if (stop.sits == true) i => character("party_chair", stop.x, stop.y, z, stop.facing)],
				});
				continue;
			}
			var s = character(g.art, g.x, g.y, z, g.facing);
			if (g.art != "party_chair" && !SpriteArt.STATUES.exists(g.art)) crowd.push(s);
			if (StringTools.startsWith(g.art, "security_")) securityGuards.push(s);
			if (SpriteArt.ensemble(g.art) && StringTools.endsWith(g.art, "_seated")) seatedGuests.push(s);
			if (g.turns == true && g.walkTo == null)
				turners.push(s);
			if (g.spins == true)
				spinners.push(s);
			if (g.walkTo != null)
				walkers.push({sprite: s, path: new world.GuestWalkPath(g.x, g.y, g.walkTo.x, g.walkTo.y, SpriteArt.stride(g.art), z == 0 ? null : z), z: z});
		}

		var chandeliers:Array<BuildSprite> = [];
		var chandelierTex = SpriteArt.chandelierTexture(palette);
		for (ch in data.chandeliers) {
			var chandelier = new BuildSprite(chandelierTex, shadeLut, 1, ch.width, ch.width * .75, s3d);
			chandelier.setPosition(ch.x, ch.y, ch.z);
			sprites.push(chandelier);
			chandeliers.push(chandelier);
		}

		for (s in sprites)
			shaders.push(s.shader);
		loading.show(.78);
		if(level.hasStorm()) {
			storm=new world.FoyerStorm(map,level.frontX(),textures,shadeLut,s3d,settings,palette,level.drive);
			for(sh in storm.frames) shaders.push(sh);
			storm.lightWorld(shaders);
		}
		for (sh in shaders) {
			sh.visibility = VISIBILITY;
			sh.setLights(lightField == null ? data.lights : []);
		}
		for (r in secrets) drawSecretRoom(r);
		for (s in sprites) shadeSprite(s, lightField == null && s.isStill);
		for (c in chandeliers) c.shader.shadeOffset = -8; // candlelit: nearly full bright
		if (lightField != null) {
			// Set pieces with meshes of their own take the light of the spot they stand on.
			for (p in fixtureArt.placed) for (sh in p.shaders) {
				setRoom(sh, p.room);
				if (p.room != null) sh.shadeOffset = Math.max(-3, p.room.shade - 6 - lightField.reduce(p.x, p.y, p.z));
			}
			for (sh in fountainWater) if (!Lambda.exists(fixtureArt.placed, p -> p.shaders.indexOf(sh) >= 0)) setRoom(sh, level.startRoom());
			for (l in lifts) for (sh in l.shaders) {
				setRoom(sh, map.roomAt(l.lift.x, l.lift.y, l.lift.bottom));
				sh.shadeOffset = 2;
			}
			for (d in dumbwaiters) for (sh in d.shaders) {
				setRoom(sh, map.roomAt(d.car.x, d.car.y, d.car.z));
				sh.shadeOffset = 2;
			}
			if (storm != null) for (sh in storm.frames) {
				setRoom(sh, level.startRoom());
				sh.stormExposure = 1; // they stand in the windows
			}
		}

		loading.show(.92);
		var cam = s3d.camera;
		// World is right-handed with Z up: facing north (+Y), east (+X) is on the right.
		cam.rightHanded = true;
		cam.fovY = settings.verticalFov(); // horizontal FOV measured at 16:9 (§5.5)
		cam.zNear = 0.05;
		cam.zFar = Math.max(120, map.width * 1.6 + map.height);
		if (storm != null) cam.zFar = Math.max(cam.zFar, storm.skyDistance);

		player = new PlayerController(map, data.start.x, data.start.y, level.startYaw);
		player.feetZ = level.startFeetZ();
		player.bobAmount = settings.headBob / 100;
		player.mouseScale = settings.mouseSensitivity / 100;
		player.perspectiveLook = settings.lookStyle == Perspective;
		#if devtools
		// A set view for repeatable visual checks: view=x,y,yawDegrees,pitchDegrees,feetHeight (all but x and y optional).
		if (options.exists("view")) {
			var at = [for (n in options.get("view").split(",")) Std.parseFloat(n)];
			if (at.length > 1) player.place(at[0], at[1], at.length > 4 ? at[4] : null);
			if (at.length > 2) player.yaw = at[2] * Math.PI / 180;
			if (at.length > 3) player.pitch = at[3] * Math.PI / 180;
		}
		#end

		windowWatch = new core.WindowWatch();

		view = new LowResView(s2d);
		hands = new ui.PlayerHand(palette, view.hud);
		rangeUI = new ui.RangeUI(view.hud, s3d, level, player, settings);
		crosshair = new h2d.Bitmap(h2d.Tile.fromColor(0xE8E0C8, 2, 2), view.hud);
		info = new h2d.Text(hxd.res.DefaultFont.get(), view.hud);
		info.textColor = 0xE8D8A8;
		info.dropShadow = {dx: 1, dy: 1, color: 0x000000, alpha: 1};
		info.x = 6;
		info.y = 4;
		spritePreview = new art.SpritePreview(characterSheets, palette, view.hud);
		entrance = new ui.EntranceUI(view.hud);
		entrance.onLeave = quitGame;
		entrance.onPrompt = interact;
		entrance.onStay = () -> { firstDragFrame=true; };
		register = new core.GuestRegister();
		// Outcome streams fork from one master key per visit (§7.3). Saving it in the register comes later.
		var chances = rng.ChaChaRng.fromEntropy();
		table = new ui.CardTableUI(view.hud, palette, wallet, chances);
		if (!rng.Entropy.isStrong) core.GameLog.warn("rng", "System randomness unavailable. Shuffles are using clock and timing noise.");
		// Multiplayer starts at the Private Party table (§13.13).
		privateTable = new ui.PrivateTableUI(view.hud, palette, options.get("telemetry"));
		chess = new ui.GardenChessUI(view.hud, s3d.camera, player, [for (i => b in level.chessboards) {
			var partner = level.chessPartner(b);
			{board: b, art: chessArt[i], name: partner == null ? "Your opponent" : partner.name};
		}], chances);
		dumbwaiterUI = new ui.DumbwaiterUI(view.hud);
		dumbwaiterUI.onSend = sendDumbwaiter;
		walkthrough = new ui.WalkthroughUI(view.hud, level, player);
		walkthrough.onSwap = room -> swapSecretRoom(room, world.SecretRooms.after(room.type));
		if (options.get("walk") == "1") walkthrough.start();
		pauseMenu = new ui.PauseMenu(view.hud, settings);
		pauseMenu.onChange = applySetting;
		pauseMenu.onClose = () -> mouseFree = false; // back to looking around
		pauseMenu.onSave = closing -> core.GameLog.info("settings", core.SettingsSync.save(options.get("telemetry"), settings, closing)
			? "Sent to the launcher to keep for next time" : "Changed for this visit (no launcher to keep them)");
		pauseMenu.onQuit = () -> {
			quitReason = "Quit from the game menu";
			quitGame();
		};
		lookMode = Relative(e -> if (!busy()) player.look(e.relX, e.relY), true);
		keyTaps = new core.KeyTaps();
		#if devtools
		console = new dev.GameConsole(this);
		#end
		hxd.Window.getInstance().addEventTarget(e -> switch (e.kind) {
			case EPush if (e.button == 0): clickFrame = hxd.Key.getFrame();
			// Nobody says which keys are let go in another program. Without this they'd stay down here.
			case EFocusLost: @:privateAccess hxd.Key.keyPressed = [];
			default:
		});
		register.load(error -> {
			if(error!=null) entrance.notify(error,8);
			else {
				var saved = register.wallet();
				wallet.sovereigns = saved.sovereigns;
				wallet.marker = saved.marker;
				for(room in register.checkpoint.rooms) if(visited.indexOf(room)<0) visited.push(room);
				if (register.restored) entrance.notify("Your last page in the Guest Register could not be read. This is the one before it.", 8);
				else if (walkthrough.active) entrance.notify("Walkthrough: look around freely. Tab opens the floor plan.", 6);
				else if (data.name != "Dodriec Manor") entrance.notify('Welcome to ${data.name}.');
				else entrance.notify(register.checkpoint.checkIns>0?"Welcome back. Your Guest Register page has been restored.":"Welcome to Dodriec Manor. Check in with the hooded keeper.");
			}
		});

		// Controllers: the last one to connect drives; back to one that's still plugged in, or to keyboard and mouse, if it goes away.
		InputMode.listen();
		hxd.Pad.wait(p -> {
			// Heaps closes the SDL handle before it calls onDisconnect.
			var name = p.name, index = p.index;
			core.WindowWatch.padConnected(name, index);
			connectedPads.push(p);
			takePad();
			InputMode.usingPad = true;
			p.onDisconnect = () -> {
				connectedPads.remove(p);
				takePad();
				core.WindowWatch.padDisconnected(name, index);
			};
		});
		// Heaps looks for controllers by number, but SDL 3 knows them by id: without this, one that
		// was plugged in before the game started stays unseen until it's plugged in again.
		for (id in sdl.Sdl.getJoysticks()) @:privateAccess hxd.Pad.initPad(id);

		FoyerArt.release();
	}

	/** Something in front of the world has the controls: the way out, a table, the rack, the floor plan or the game menu. **/
	function busy():Bool
		return #if devtools (console != null && console.visible) || #end
			entrance.open || table.open || privateTable.open || chess.open || rangeUI.open || dumbwaiterUI.open || walkthrough.planOpen || pauseMenu.open;

	/**
		Mouse look (§11.4): while the player walks the manor the mouse is
		captured and turns the camera, like any first-person game. M frees it,
		for another screen; M or a click takes it back. The game menu, tables
		and the floor plan free it on their own and it comes back when they close.

		It's captured straight away, and again whenever the game regains focus.
		While the mouse is free, dragging with the left button still looks.
	**/
	function updateMouseLook():Void {
		var window = hxd.Window.getInstance();
		var captured = window.mouseMode != Absolute;
		// Key.isPressed misses a click that's pressed and released within one frame; the push event doesn't.
		var click = clickFrame >= hxd.Key.getFrame() - 1;
		if (captured && hxd.Key.isPressed(hxd.Key.M)) mouseFree = true;
		else if (!captured && (click || hxd.Key.isPressed(hxd.Key.M))) mouseFree = false;
		var want = !mouseFree && window.isFocused;
		if (want != captured) window.mouseMode = want ? lookMode : Absolute;
		var nowCaptured = window.mouseMode != Absolute;
		if (nowCaptured != captured)
			core.GameLog.info("input", nowCaptured ? "Mouse captured for looking" : mouseFree ? "Mouse freed (click the game to look again)" : "Mouse released");
		if (window.mouseMode == Absolute) {
			var mx = window.mouseX, my = window.mouseY;
			// Right after controller input, mouse drags are the controller in disguise (Steam's desktop layout).
			if (hxd.Key.isDown(hxd.Key.MOUSE_LEFT) && !firstDragFrame && !InputMode.padRecent)
				player.look(mx - lastMouseX, my - lastMouseY);
			firstDragFrame = !hxd.Key.isDown(hxd.Key.MOUSE_LEFT);
			lastMouseX = mx;
			lastMouseY = my;
		}
	}

	/** Hands the player the controller that came last, or a dummy when none is plugged in. **/
	function takePad():Void
		player.pad = connectedPads.length > 0 ? connectedPads[connectedPads.length - 1] : hxd.Pad.createDummy();

	var lastMouseX = 0.0;
	var lastMouseY = 0.0;
	var firstDragFrame = true;

	/** The game menu: Esc or Start on a controller opens it. Returns true when it opened. **/
	function openMenuIfAsked():Bool {
		var esc = hxd.Key.isPressed(hxd.Key.ESCAPE);
		var start = player.pad.connected && player.pad.isPressed(player.pad.config.start);
		if (!esc && !start) return false;
		pauseMenu.show(player.pad);
		core.GameLog.info("menu", "Opened the game menu");
		return true;
	}

	/** Applies a setting changed in the game menu. Frame rate and volumes are read every frame, so they need nothing. **/
	function applySetting(key:String):Void {
		switch (key) {
			case "renderHeight":
				// Redrawing every piece of art takes a few seconds: say so first, and change over once that's on screen.
				pendingLines = settings.renderHeight;
				pendingFrames = 2;
				pauseMenu.notice = 'Redrawing everything at ${settings.renderHeight} lines...';
			case "fov": s3d.camera.fovY = settings.verticalFov();
			case "headBob": player.bobAmount = settings.headBob / 100;
			case "lookStyle": player.perspectiveLook = settings.lookStyle == Perspective;
			case "mouseSensitivity": player.mouseScale = settings.mouseSensitivity / 100;
			default:
		}
		core.GameLog.info("settings", '$key = ${settings.toOptions().get(key)}');
	}

	/** Set by M: the player freed the mouse; M or a click captures it again. **/
	var mouseFree = false;

	/** The game menu (Esc, or Start on a controller). **/
	var pauseMenu:ui.PauseMenu;

	/** A render resolution chosen in the game menu, applied a couple of frames later (after its notice shows), or 0. **/
	var pendingLines = 0;
	var pendingFrames = 0;

	/** Redraws every piece of art for a new render resolution, then the frame (render.Resolution). **/
	function applyResolution():Void {
		var redrew = Resolution.set(pendingLines);
		FoyerArt.release();
		view.resize(s2d.width, s2d.height);
		core.GameLog.info("settings", 'Render resolution now ${Resolution.lines} lines (${view.renderWidth}x${view.renderHeight}); redrew $redrew');
		pendingLines = 0;
		pauseMenu.notice = "";
	}

	/** What the launcher is told when the game quits. **/
	var quitReason = "Left the manor";

	/** hxd.Key's frame of the last left click in the game. **/
	var clickFrame = -10;

	/**
		The captured mode, made once: Heaps compares modes by value, so a new
		closure every frame would count as a change and reset the capture.
	**/
	var lookMode:Null<hxd.impl.MouseMode>;

	function checkIn():Void {
		if(entrance.open || !level.atDesk(player.x,player.y,player.yaw,player.feetZ) || register.busy) return;
		entrance.notify("Signing the Guest Register...");
		register.checkIn(visited,wallet,error -> entrance.notify(error==null?'Check-in saved with ${wallet.sovereigns} Sovereigns. Fortune favors the bold.':error,6));
	}

	/** F / A (or a click on the prompt): whatever the player is standing at. **/
	function interact():Void {
		if (busy()) return;
		var lift = liftAction();
		if (rangeUI.atRack()) rangeUI.interact();
		else if (lift != null) lift.go();
		else if (level.atDesk(player.x,player.y,player.yaw,player.feetZ)) checkIn();
		else if (level.atTable(player.x,player.y,player.yaw,player.feetZ)) table.show();
		else if (level.atPrivateTable(player.x,player.y,player.yaw,player.feetZ)) {
			if (!Level.MULTIPLAYER_OPEN) {
				entrance.notify("The Private Party isn't open yet. Playing with friends is still being finished.", 4);
				return;
			}
			games.PlayLog.sitAt("Private Party Hold'em", []);
			privateTable.show();
		} else {
			var station = stationHere();
			if (station == null) {
				var board = level.chessAt(player.x, player.y, player.yaw, player.feetZ);
				if (board != null) {
					entrance.notify("", 0); // it would lie over the board
					chess.show(board);
				}
				return;
			}
			if (ui.CardTableUI.has(station.play)) table.showGame(station.play);
			else entrance.notify('${station.label} is set out, but nobody deals it yet.', 4);
		}
	}

	/** The game table in front of the player, if they're on the floor with it. **/
	function stationHere():Null<world.GameTables.Station>
		return level.stationAt(player.x, player.y, player.yaw, player.feetZ);

	/** The name of a guest on their rounds, up close and looking at them. **/
	function guestHere():Null<String> {
		if (!walkthrough.crowd) return null;
		for (r in rounds) {
			var dx = r.path.x - player.x, dy = r.path.y - player.y, away = Math.sqrt(dx * dx + dy * dy);
			if (away < 2.6 && Math.abs(r.z - player.feetZ) < .5 && dx * Math.cos(player.yaw) + dy * Math.sin(player.yaw) > away * .92
				&& roomHere() == map.roomAt(r.path.x, r.path.y, r.z)) return r.name;
		}
		return null;
	}

	/** Puts another type in a secret room (§4.5) while the game runs: its furniture, its light and what it looks like. **/
	function swapSecretRoom(room:world.SecretRooms.SecretRoom, type:world.SecretRooms.SecretRoomType):Void {
		room.fill(type);
		drawSecretRoom(Lambda.find(secrets, r -> r.room == room));
		if (lightField != null) lightField = new world.LightField(map, level.lights(), level.drive == null ? null : level.drive.lights);
		FoyerArt.release();
		core.GameLog.info("secret", '${room.def.name} is now: ${type.label}');
	}

	/** Draws a secret room as it is now. Where lights aren't baked, its own come first and only it gets them, or they'd shine through its walls. **/
	function drawSecretRoom(r:world.SecretRoomArt):Void {
		var shaders = r.build(), lights = lightField == null ? r.room.lights.concat(level.data.lights) : [];
		if (storm != null) storm.lightWorld(shaders);
		for (sh in shaders) {
			sh.visibility = VISIBILITY;
			sh.setLights(lights);
		}
	}

	/** What F does at a lift or a dumbwaiter: ride it from inside, step into it from a landing, or call it there. **/
	function liftAction():Null<{label:String, go:Void->Void}> {
		for (l in level.lifts) {
			if (l.moving) continue;
			if (l.carries(player.x, player.y, player.feetZ))
				return {label: l.z > l.bottom ? "Ride the lift down" : "Ride the lift up", go: l.ride};
			var floor = l.callableFrom(player.x, player.y, player.feetZ);
			if (floor != null) return floor != l.z ? {label: "Call the lift", go: () -> l.send(floor)}
				: {label: "Step into the lift", go: () -> player.place(l.x, l.y, l.z + world.Lift.THICKNESS)};
		}
		for (d in level.dumbwaiters) {
			if (d.moving) continue;
			if (d.carries(player.x, player.y, player.feetZ)) {
				var across = d.facing(player.x, player.y, player.yaw, level.secretsShow);
				if (across == null) return {label: "Dumbwaiter - choose a floor", go: () -> dumbwaiterUI.show(d, player.pad)};
				return {label: across.secret ? "Slide the panel up" : 'Open the hatch - ${across.room}', go: () -> sendDumbwaiter(d, across)};
			}
			var hatch = d.at(player.x, player.y, player.feetZ);
			if (hatch != null) return hatch != d.bound ? {label: "Call the dumbwaiter", go: () -> sendDumbwaiter(d, hatch)}
				: {label: "Climb into the dumbwaiter", go: () -> player.place(d.x, d.y, d.z + world.Dumbwaiter.THICKNESS)};
		}
		return null;
	}

	/** Sends a dumbwaiter to a hatch, with whoever is in it. **/
	function sendDumbwaiter(d:world.Dumbwaiter, to:world.Dumbwaiter.Landing):Void {
		if (d.carries(player.x, player.y, player.feetZ)) {
			var at = d.clear(player.x, player.y);
			player.place(at.x, at.y, d.z + world.Dumbwaiter.THICKNESS);
		}
		d.send(to);
	}

	/** Moves the lifts, carrying the player along. **/
	function updateLifts(dt:Float):Void {
		for (l in level.lifts) {
			var riding = !player.ghost && l.carries(player.x, player.y, player.feetZ);
			l.update(dt);
			if (riding) player.feetZ = l.z + world.Lift.THICKNESS;
		}
		for (l in lifts) l.update(dt);
		for (d in level.dumbwaiters) {
			var riding = !player.ghost && d.carries(player.x, player.y, player.feetZ);
			d.update(dt);
			if (riding) player.feetZ = d.z + world.Dumbwaiter.THICKNESS;
		}
		for (d in dumbwaiters) d.update();
	}

	/** The front doors open for the player, and shut behind them. **/
	function updateDoors(dt:Float):Void if (drive != null) {
		level.drive.doors.update(dt, player.x, player.y, player.feetZ);
		drive.update();
	}

	/** The room at the player's feet. **/
	inline function roomHere():Null<world.GridMap.Sector> return map.roomAt(player.x, player.y, player.feetZ);

	function quitGame():Void {
		if(storm!=null) storm.stop();
		hxd.Window.getInstance().mouseMode=Absolute;
		core.GameLog.flush();
		telemetry.event("quit",quitReason);
		Sys.exit(0);
	}

	/** What the launcher records with every heartbeat and error report. **/
	function gameState():Dynamic {
		if (!built) return {room: "loading the map"};
		var sector = roomHere();
		// Heaps reports a huge rate until a few frames have been timed; leave it out until then.
		var fps = hxd.Timer.fps();
		return {
			map: level.data.name,
			room: sector == null ? "outside the map" : sector.name,
			x: Math.round(player.x * 100) / 100,
			y: Math.round(player.y * 100) / 100,
			z: Math.round(player.feetZ * 100) / 100,
			yawDeg: ((Math.round(player.yaw * 180 / Math.PI) % 360) + 360) % 360,
			pitchDeg: Math.round(player.pitch * 180 / Math.PI),
			fps: fps > 1000 ? null : Math.round(fps),
			view: '${view.renderWidth}x${view.renderHeight} at ${Math.round(view.scale * 100) / 100}x',
			table: privateTable != null && privateTable.open ? privateTable.status : chess != null && chess.open ? chess.status : table == null ? "" : table.status,
			mode: walkthrough == null ? "" : walkthrough.status(),
			sovereigns: wallet.sovereigns,
			controller: controllerState(),
		};
	}

	/** Which controller drives the player and what its left stick reads, for the launcher's session records. **/
	function controllerState():String {
		if (player == null) return "starting";
		var p = player.pad;
		if (!p.connected) return "none";
		var stick = ' stick ${Math.round(p.xAxis * 100) / 100},${Math.round(p.yAxis * 100) / 100}';
		var others = [for (o in connectedPads) if (o != p) o.name];
		return p.name + stick + (others.length > 0 ? '; also ${others.join(", ")}' : "");
	}

	/** Lights a sprite for where it stands: its room's shade, less any baked lights near its middle. **/
	function shadeSprite(s:BuildSprite, plain = false):Void {
		var room = map.roomAt(s.mesh.x, s.mesh.y, s.mesh.z + .1);
		if (room == null) room = map.sectorAtWorld(s.mesh.x, s.mesh.y);
		s.shader.shadeOffset = plain ? 0 : room == null ? 8 : room.shade;
		if (lightField == null) return;
		s.shader.shadeOffset -= lightField.reduce(s.mesh.x, s.mesh.y, s.mesh.z + 1.1);
		setRoom(s.shader, room);
	}

	/** Gives an object of its own the distance falloff and storm shelter of the room it's in. **/
	function setRoom(sh:BuildShader, room:Null<world.GridMap.Sector>):Void {
		sh.visibility = room == null || room.visibility == null ? VISIBILITY : room.visibility;
		sh.stormExposure = world.StormLight.reachesRoom(map, room) ? 1 : 0;
	}

	override function onResize() {
		if (view != null)
			view.resize(s2d.width, s2d.height);
	}

	override function update(dt:Float) {
		if (!built) return;
		pacer.wait();
		if (time - refreshCheckedAt > 2) {
			refreshCheckedAt = time;
			var rate = displayRefreshRate();
			if (rate > 0 && rate != Math.round(pacer.targetFps)) {
				pacer.setTarget(rate);
				core.GameLog.info("window", 'Pacing frames at ${pacer.targetFps} fps (the display\'s refresh rate)');
			}
		}
		windowWatch.update();
		keyTaps.update();
		if (pendingLines != 0 && --pendingFrames <= 0) applyResolution();
		dt=Math.min(dt,.1);
		time += dt;
		// The launcher takes the first heartbeat as a sign that the game runs.
		if (loading.finished) telemetry.update(dt);
		#if devtools
		if (hxd.Key.isPressed(hxd.Key.F12)) screenshotWanted = true;
		if (console.update(view.width, !busy() && !spritePreview.visible)) return;
		#end
		InputMode.update(player.pad);
		// Whatever has the controls keeps them for the whole frame, so the key that closes it does nothing else.
		var wasBusy = busy();
		// The game menu pauses the world.
		var paused = pauseMenu.open, seated = table.open || privateTable.open || chess.open || rangeUI.open || dumbwaiterUI.open;
		if (paused) pauseMenu.update(view.width,player.pad);
		if (!entrance.open && !seated && !paused && hxd.Key.isPressed(hxd.Key.F4)) {
			if (walkthrough.active) walkthrough.stop();
			else walkthrough.start();
		}
		walkthrough.update(view.width, dt, player.pad, !entrance.open && !seated && !paused);
		if (table.open) table.update(view.width,dt,player.pad);
		if (privateTable.open) privateTable.update(view.width,dt,player.pad);
		if (chess.open) chess.update(view.width, dt, player.pad);
		rangeUI.updateMenu();
		dumbwaiterUI.update(view.width, player.pad);
		if (!entrance.open && !paused) {
			updateLifts(dt);
			updateDoors(dt);
		}
		if (!wasBusy && !busy() && !openMenuIfAsked()) {
			updateMouseLook();
			player.update(dt);
			var room=roomHere();
			if(room!=null && visited.indexOf(room.name)<0) visited.push(room.name);
			if (!level.atWayOut(player.x,player.y,player.feetZ)) {
				if(level.awayFromWayOut(player.x,player.y,player.feetZ)) doorArmed=true;
			} else if(doorArmed) {
				doorArmed=false; entrance.show();
			}
			if(!entrance.open && (hxd.Key.isPressed(hxd.Key.F) || (player.pad.connected && player.pad.isPressed(player.pad.config.A))))
				interact();
		}
		var free = !wasBusy && !busy(), worldPaused = entrance.open || pauseMenu.open;
		if (busy() && hxd.Window.getInstance().mouseMode != Absolute) hxd.Window.getInstance().mouseMode = Absolute;
		rangeUI.raised = walkthrough.active;
		rangeUI.update(worldPaused ? 0 : dt, view.width, free, roomHere());
		player.applyTo(s3d.camera, rangeUI.recoil(), rangeUI.drift());
		chess.look(view.width, dt);
		var eye = s3d.camera.pos;
		if (!worldPaused) for (b in level.chessboards) b.update(dt);
		for (art in chessArt) art.update(eye.x, eye.y);
		if(storm!=null) storm.update(dt,player.x,player.y,player.feetZ,player.yaw);
		if(!worldPaused) {
			waterTime+=dt;
			for(sh in fountainWater) {
				sh.waterTime=waterTime;
				if(sh.waterSurface) sh.uvOffset.set(waterTime*.012,-waterTime*.008);
			}
			for(animate in fountainAnimations) animate(waterTime);
		}
		if(!worldPaused) for (s in spinners)
			s.facing = time * 0.7;
		if(!worldPaused) for (s in turners) {
			// Swing round toward the player at up to 3 rad/s, the short way.
			var d = Math.atan2(player.y - s.mesh.y, player.x - s.mesh.x) - s.facing;
			d -= Math.PI * 2 * Math.round(d / (Math.PI * 2));
			var step = dt * 3;
			s.facing += d > step ? step : d < -step ? -step : d;
		}
		if(!worldPaused) for (walker in walkers) {
			walker.path.update(dt, map);
			walker.sprite.setPosition(walker.path.x, walker.path.y, walker.z);
			walker.sprite.facing = walker.path.facing;
			walker.sprite.animationFrame = walker.path.phase;
			shadeSprite(walker.sprite);
		}
		if(!worldPaused) for (i in 0...securityGuards.length) {
			// Offset the radio checks so the sentries do not move in unison.
			securityGuards[i].animationFrame = (time + i * 5) % 13 >= 10.5 ? 1 : 0;
		}
		if (!worldPaused) for (i => s in seatedGuests) s.animationFrame = world.Masquerade.seatedRow(time + i * 3.7);
		for (s in crowd) s.shown = walkthrough.crowd;
		for (r in rounds) {
			if (!worldPaused) r.path.update(dt, player.x, player.y, roomHere() == map.roomAt(r.path.x, r.path.y, r.z));
			for (pose => s in r.sprites) {
				s.shown = walkthrough.crowd && pose == (cast r.path.pose:Int);
				if (!s.shown) continue;
				s.setPosition(r.path.x, r.path.y, r.z);
				s.facing = r.path.facing;
				s.animationFrame = r.path.row;
				shadeSprite(s);
			}
			// The seated sheet has the chair in it.
			for (i => chair in r.chairs) chair.shown = !walkthrough.crowd || i != r.path.chairTaken();
		}
		for (s in sprites)
			s.update(eye.x, eye.y, chess.yaw);

		crosshair.x = Std.int(view.width / 2) - 1;
		crosshair.y = Std.int(LowResView.HEIGHT / 2) - 1;

		#if devtools
		var spinner = spinners.length > 0 ? spinners[0] : null;
		var angleNames = ["front", "front 3/4", "side", "back 3/4", "back", "back 3/4 (mirrored)", "side (mirrored)", "front 3/4 (mirrored)"];
		info.text = 'CROWN & CARD  ${Version.CURRENT}  render spike  ${view.renderWidth}x${view.renderHeight}\n'
			+ (player.pad.connected
				? 'Controller: left stick move  |  right stick look  |  LB run  |  R3 re-center\n'
				: 'WASD move  |  Q/E turn  |  mouse or arrows look  |  F use  |  Shift run  |  Esc game menu\n')
			+ (settings.showFps ? 'FPS ${Math.round(hxd.Timer.fps())}  |  ' : '') + 'F2 sprite preview  |  F8 console'
			+ (spinner != null ? '   spinning guest angle: ${angleNames[spinner.angleIndex]}' : '');
		// F10 throws a test error, to check the game log and the launcher's error reports end to end.
		if(hxd.Key.isPressed(hxd.Key.F10)) throw "Test error (F10, devtools build)";
		if(hxd.Key.isPressed(hxd.Key.F3)) showDebug=!showDebug;
		if(!showDebug)
		#end
		{
			var here=roomHere();
			info.text=level.data.name.toUpperCase()+"\n"+(here==null?"":here.name);
		}
		var holding = rangeUI.range.equipped;
		spritePreview.hideToggle(!free || holding || walkthrough.active);
		if (free && !holding) spritePreview.update(view.width, dt);
		crosshair.visible = free && player.zoom == 1;
		hands.visible = free && !holding;
		// The hand sways with walking, Duke-style, and the drink sloshes (§5.6).
		hands.update(dt, view.width, player, settings.headBob / 100, holding);
		info.visible = free && !walkthrough.active;
		var atDesk=level.atDesk(player.x,player.y,player.yaw,player.feetZ), atTable=level.atTable(player.x,player.y,player.yaw,player.feetZ);
		var atPrivate=level.atPrivateTable(player.x,player.y,player.yaw,player.feetZ);
		var lift=liftAction(), station=stationHere(), rack=rangeUI.atRack(), atChess=level.chessAt(player.x,player.y,player.yaw,player.feetZ)!=null;
		var rope=level.ropeAt(player.x,player.y,player.yaw,player.feetZ);
		var prompt=!free ? ""
			: rack ? (holding ? 'Return the ${rangeUI.range.weapon.name}' : "Choose a weapon")
			: lift != null ? lift.label
			: atDesk ? (register.busy?"Signing the Guest Register...":"Check in with Mr. Quill - save your visit")
			: atTable ? "Sit down at the card table"
			: atPrivate ? (Level.MULTIPLAYER_OPEN ? "Take the empty chair - play with friends" : "Private Party - not open yet")
			: station != null ? (ui.CardTableUI.has(station.play) ? 'Play ${station.label}' : '${station.label} - not open yet')
			: atChess ? "Play garden chess"
			: guestHere() != null ? guestHere()
			: rope != null ? (level.closesParty(rope) ? "Roped off - playing with friends isn't open yet." : "Roped off - this way is closed.")
			: level.belowStairs(player.x,player.y,player.feetZ) ? "The upper floor is closed. Please use the side aisles." : "";
		entrance.update(view.width,dt,player.pad,prompt,free && (rack || lift != null || (atDesk && !register.busy) || atTable || atPrivate || station != null || atChess));
	}

	override function render(e:h3d.Engine) {
		if (!built) {
			e.clear(0xFF020308, 1);
			return;
		}
		// Everything is drawn into the frame at the render resolution; the screen only shows the frame.
		view.renderFrame(e, s3d);
		s2d.render(e);
		loading.drawn();
		#if devtools
		if (screenshotWanted) {
			screenshotWanted = false;
			saveScreenshot(e);
		}
		#end
	}

	#if devtools
	var screenshotWanted = false;

	/**
		F12 (devtools builds): saves the frame, at the render resolution, to
		%LOCALAPPDATA%\CrownAndCard\screenshots. Windows' own screen capture
		can come out black for this OpenGL window without vsync.
	**/
	function saveScreenshot(e:h3d.Engine):Void {
		try {
			var px = view.capture();
			var root = Sys.getEnv("LOCALAPPDATA");
			var dir = haxe.io.Path.join([root == null ? "." : root, "CrownAndCard", "screenshots"]);
			sys.FileSystem.createDirectory(dir);
			var path = haxe.io.Path.join([dir, "crown-and-card-" + DateTools.format(Date.now(), "%Y-%m-%d_%H-%M-%S") + ".png"]);
			sys.io.File.saveBytes(path, px.toPNG());
			core.GameLog.info("screenshot", "Saved " + path);
		} catch (err:Dynamic) {
			core.GameLog.error("screenshot", "Couldn't save a screenshot: " + Std.string(err));
		}
	}
	#end
}
