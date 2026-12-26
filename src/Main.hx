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
	var hands:ui.PlayerHand;
	var rangeUI:ui.RangeUI;
	var crosshair:h2d.Bitmap;
	var info:h2d.Text;
	var time = 0.0;
	var spritePreview:art.SpritePreview;
	var map:world.GridMap;

	/** The map being played, with its fixtures' interactions (§13.6). Null until it has loaded. **/
	var level:Null<Level>;

	var entrance:ui.EntranceUI;
	var register:core.GuestRegister;

	/** The Card Room table's game menu and seated games (§4.3). **/
	var table:ui.CardTableUI;
	/** The Private Party table, where multiplayer starts (§13.13). **/
	var privateTable:ui.PrivateTableUI;

	/** The controller as the launcher reads it (XInput), and the browser's own when it has one. **/
	var bridge:core.PadBridge;
	var browserPad:hxd.Pad = hxd.Pad.createDummy();
	var browserPadActivity = -1.0;

	/** Walking the building to judge its size (§4.8). **/
	var walkthrough:ui.WalkthroughUI;

	/** The map's lights when they're baked in rather than drawn by the shader. **/
	var lightField:Null<world.LightField>;

	var lifts:Array<world.LiftArt> = [];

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
	#end

	/** Graphics and audio options passed in by the launcher. **/
	var settings:Settings;

	/** Heartbeats and error reports to the launcher (§13.12). **/
	var telemetry:Telemetry;

	static function main() {
		new Main();
	}

	override function init() {
		var options = LaunchOptions.read();
		settings = Settings.fromOptions(options);
		telemetry = new Telemetry(options.get("telemetry"));

		hxd.Res.initEmbed();
		core.MapSource.load(options.get("map"), options.get("telemetry"), (data, notice) -> {
			buildWorld(options, data);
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
		if (baked) lightField = new world.LightField(map, data.lights);
		var textures = new WorldTextures(palette, lightField != null);
		var glow = lightField == null ? null : lightField.reduce;
		var mesh = new WorldMesh(textures, shadeLut, VISIBILITY, glow), decals = new DecalArt(map, palette, shadeLut, glow);
		WorldBuilder.build(map, mesh);
		for (ch in data.chandeliers) if (glow != null) {
			// Tall rooms hang theirs on a rod.
			var room = map.roomAt(ch.x, ch.y, ch.z), hook = ch.z + ch.width * .74;
			if (room == null || room.ceilZ < hook + .1) continue;
			mesh.enter(map, room);
			mesh.box("brass", "brass", ch.x - .02, ch.y - .02, hook, ch.x + .02, ch.y + .02, room.ceilZ, 6);
		}
		var fixtureArt = world.FixtureArt.build(level, palette, shadeLut, s3d, mesh, decals, VISIBILITY);
		var shaders = mesh.finish(s3d).concat(decals.finish(s3d)).concat(fixtureArt.shaders);
		fountainWater = fixtureArt.water;
		fountainAnimations = fixtureArt.animations;
		for (l in level.lifts) {
			var lift = new world.LiftArt(l, textures, shadeLut, s3d);
			shaders = shaders.concat(lift.shaders);
			lifts.push(lift);
		}

		var plantTextures=[for(name in ["palm","fern"])
			FoyerArt.surface("sprites/conservatory-"+name+".png",palette,192,name=="palm"?288:192,0,1,true).toIndexTexture(true,false)];
		for(p in map.plants) {
			var plant=new BuildSprite(plantTextures[p.palm?0:1],shadeLut,1,p.palm?2.4:1.65,p.palm?3.6:1.65,s3d);
			plant.setPosition(p.x,p.y,p.z); sprites.push(plant);
		}

		// Cache by character identity; keep authored colors (no implicit brown swap).
		var characterSheets = [for (name in SpriteArt.CHARACTERS) name => SpriteArt.characterSheet(name, palette)];
		var texturesByCharacter = new Map<String, h3d.mat.Texture>();
		function character(art:String, x:Float, y:Float, z:Null<Float>, facing:Float):BuildSprite {
			if (!texturesByCharacter.exists(art)) {
				var sheet = characterSheets.exists(art) ? characterSheets.get(art) : SpriteArt.sheet(art, palette);
				texturesByCharacter.set(art, sheet.toIndexTexture(true, false));
			}
			var s = new BuildSprite(texturesByCharacter.get(art), shadeLut, BuildSprite.DRAWN_ANGLES,
				SpriteArt.frameWidth(art) / SpriteArt.density(art), SpriteArt.frameHeight(art) / SpriteArt.density(art),
				s3d, SpriteArt.animationRows(art));
			s.setPosition(x, y, z == null ? 0 : z);
			s.facing = facing * Math.PI / 180;
			s.strides = SpriteArt.walks(art);
			sprites.push(s);
			return s;
		}
		final poses:Array<world.GuestRounds.Pose> = [Standing, Walking, Seated];
		for (g in data.guests) {
			if (!SpriteArt.known(g.art)) continue;
			if (g.stops != null && world.MapData.ROUNDS.indexOf(g.art) >= 0) {
				rounds.push({
					name: g.name,
					path: new world.GuestRounds(g, SpriteArt.stride(SpriteArt.sheetFor(g.art, Walking)), SpriteArt.WALK_STEPS),
					z: g.z == null ? 0. : g.z,
					sprites: [for (pose in poses) character(SpriteArt.sheetFor(g.art, pose), g.x, g.y, g.z, g.facing)],
					chairs: [for (i => stop in g.stops) if (stop.sits == true) i => character("party_chair", stop.x, stop.y, g.z, stop.facing)],
				});
				continue;
			}
			var s = character(g.art, g.x, g.y, g.z, g.facing);
			if (g.art != "party_chair" && !SpriteArt.STATUES.exists(g.art)) crowd.push(s);
			if (StringTools.startsWith(g.art, "security_")) securityGuards.push(s);
			if (g.turns == true && g.walkTo == null)
				turners.push(s);
			if (g.spins == true)
				spinners.push(s);
			if (g.walkTo != null)
				walkers.push({sprite: s, path: new world.GuestWalkPath(g.x, g.y, g.walkTo.x, g.walkTo.y, SpriteArt.stride(g.art)), z: g.z == null ? 0. : g.z});
		}

		var chandeliers:Array<BuildSprite> = [];
		var chandelierTex = SpriteArt.chandelier(palette).toIndexTexture(true, false);
		for (ch in data.chandeliers) {
			var chandelier = new BuildSprite(chandelierTex, shadeLut, 1, ch.width, ch.width * .75, s3d);
			chandelier.setPosition(ch.x, ch.y, ch.z);
			sprites.push(chandelier);
			chandeliers.push(chandelier);
		}

		for (s in sprites)
			shaders.push(s.shader);
		if(map.windows.length>0) {
			storm=new world.FoyerStorm(map,level.frontX(),textures,shadeLut,s3d,settings,palette);
			for(sh in storm.frames) shaders.push(sh);
			storm.lightWorld(shaders,lightField!=null);
		}
		for (sh in shaders) {
			sh.visibility = VISIBILITY;
			sh.setLights(lightField == null ? data.lights : []);
		}
		for (s in sprites) shadeSprite(s, lightField == null && s.isStill);
		for (c in chandeliers) c.shader.shadeOffset = -8; // candlelit: nearly full bright
		if (lightField != null) {
			// Set pieces with meshes of their own take the light of the spot they stand on.
			for (p in fixtureArt.placed) for (sh in p.shaders) {
				setRoom(sh, p.room);
				if (p.room != null) sh.shadeOffset = Math.max(-3, p.room.shade - 6 - lightField.reduce(p.x, p.y, p.z));
			}
			for (sh in fountainWater) setRoom(sh, map.sectorAtWorld(data.start.x, data.start.y));
			for (l in lifts) for (sh in l.shaders) {
				setRoom(sh, map.sectorAtWorld(l.lift.x, l.lift.y));
				sh.shadeOffset = 2;
			}
			if (storm != null) for (sh in storm.frames) setRoom(sh, map.sectorAtWorld(data.start.x, data.start.y));
		}

		var cam = s3d.camera;
		// World is right-handed with Z up: facing north (+Y), east (+X) is on the right.
		cam.rightHanded = true;
		cam.fovY = settings.verticalFov(); // horizontal FOV measured at 16:9 (§5.5)
		cam.zNear = 0.05;
		cam.zFar = Math.max(120, map.width * 1.6 + map.height);
		if (storm != null) cam.zFar = Math.max(cam.zFar, storm.skyDistance);

		player = new PlayerController(map, data.start.x, data.start.y, level.startYaw);
		player.bobAmount = settings.headBob / 100;
		player.perspectiveLook = settings.lookStyle == Perspective;
		#if devtools
		// Named inspection views for repeatable visual checks; absent in release builds.
		switch(options.get("foyerView")) {
			case "conservatory": player.x=34; player.y=8; player.yaw=.8; player.pitch=.15;
			case "gallery": player.x=34; player.y=17; player.yaw=-Math.PI/2; player.pitch=-.3;
			case "glassroof": player.x=36; player.y=10; player.yaw=.3; player.pitch=1.1;
			case "doors": player.x=13; player.y=2.1; player.yaw=-Math.PI/2;
			case "windows": player.x=13; player.y=9; player.yaw=-Math.PI/2; player.pitch=.2;
			case "fountain": player.x=10; player.y=7.9; player.yaw=.80; player.pitch=-.10;
			case "pillars": player.x=7; player.y=6; player.yaw=2.5; player.pitch=.35;
			case "ceiling": player.x=9; player.y=10; player.yaw=.4; player.pitch=.95;
			case "courtyard": player.x=9; player.y=2.6; player.yaw=-Math.PI/2; player.pitch=.1;
			case "stairs": player.x=13; player.y=13.25; player.yaw=Math.PI/2;
			case "aisle": player.x=7.5; player.y=11.5; player.yaw=.35;
			case "rotunda": player.x=13; player.y=24; player.yaw=Math.PI/2;
			case "blackjack": player.x=13; player.y=34.8; player.yaw=Math.PI/2; player.pitch=-.38;
			case "roulette": player.x=10; player.y=34.65; player.yaw=Math.PI/2; player.pitch=-.38;
			case "party": player.x=26; player.y=20.5; player.yaw=0; player.pitch=-.05;
			case "partyinside": player.x=36; player.y=21.5; player.yaw=Math.PI/2; player.pitch=.06;
			case "partytable": player.x=32; player.y=23; player.yaw=.65; player.pitch=-.25;
			default:
		}
		player.feetZ=map.floorAt(player.x,player.y);
		#end

		#if hl
		var window = hxd.Window.getInstance();
		window.resize(settings.windowWidth, settings.windowHeight);
		window.displayMode = settings.fullscreen ? Borderless : Windowed;
		#end

		view = new LowResView(s2d);
		view.integerScaling = settings.scaling == Integer;
		view.resize(s2d.width, s2d.height);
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
		register = new core.GuestRegister(options.get("telemetry"));
		// Outcome streams fork from one master key per visit (§7.3). Saving it in the register comes later.
		table = new ui.CardTableUI(view.hud, palette, wallet, rng.ChaChaRng.fromEntropy());
		// Multiplayer starts at the Private Party table (§13.13).
		privateTable = new ui.PrivateTableUI(view.hud, palette, options.get("telemetry"));
		walkthrough = new ui.WalkthroughUI(view.hud, level, player);
		if (options.get("walk") == "1") walkthrough.start();
		register.load(error -> {
			if(error!=null) entrance.notify(error,8);
			else {
				var saved = register.wallet();
				wallet.sovereigns = saved.sovereigns;
				wallet.marker = saved.marker;
				for(room in register.checkpoint.rooms) if(visited.indexOf(room)<0) visited.push(room);
				if (walkthrough.active) entrance.notify("Walkthrough: look around freely. Tab opens the floor plan.", 6);
				else if (data.name != "Dodriec Manor") entrance.notify('Welcome to ${data.name}.');
				else entrance.notify(register.checkpoint.checkIns>0?"Welcome back. Your Guest Register page has been restored.":"Welcome to Dodriec Manor. Check in with the hooded keeper.");
			}
		});

		// Controllers: use the first one to connect; fall back to keyboard and mouse if it goes away.
		InputMode.listen();
		bridge = new core.PadBridge(options.get("telemetry"));
		hxd.Pad.wait(p -> {
			browserPad = p;
			InputMode.usingPad = true;
			p.onDisconnect = () -> if (browserPad == p) browserPad = hxd.Pad.createDummy();
		});

		FoyerArt.release();

		telemetry.stateProvider = gameState;
		telemetry.start(settings);

		#if (js && devtools)
		// Dev-only console hooks: crownDebug.teleport(x, y, yawDegrees, pitchDegrees), crownDebug.state()
		js.Syntax.code("window.crownDebug = {0}", {
			teleport: (x:Float, y:Float, yawDeg:Float, pitchDeg:Float, ?z:Float) -> {
				player.place(x, y, z);
				player.yaw = yawDeg * Math.PI / 180;
				player.pitch = pitchDeg * Math.PI / 180;
			},
			state: () -> {x: player.x, y: player.y, z: player.feetZ, walk: walkthrough.status(), seat: table.status, yawDeg: player.yaw * 180 / Math.PI, pitchDeg: player.pitch * 180 / Math.PI,
				pad: {connected: player.pad.connected, x: player.pad.xAxis, y: player.pad.yAxis, bridge: bridge.pad.connected}},
			padPrompts: (on:Bool) -> InputMode.forcePad = on,
			range: () -> {rack: rangeUI.atRack(), open: rangeUI.open, equipped: rangeUI.range.equipped, weapon: rangeUI.range.equipped ? rangeUI.range.weapon.name : null, ready: rangeUI.ready, ammo: rangeUI.range.ammo,
				score: rangeUI.range.score, result: rangeUI.range.result, zoom: player.zoom, drink: hands.visible},
			// The drink in the player's hand: pours in (or, below 0, takes out) part of a full glass. Returns how full it is, how it leans and what it stands at.
			drink: (?part:Float) -> {
				if (part != null) if (part < 0) hands.drink.sip(-part) else hands.drink.fill(part);
				return {full: hands.drink.fullness(), right: hands.drink.tiltX, away: hands.drink.tiltY, level: hands.drink.level / hands.drink.depth};
			},
			// Where the strolling guests are, which way they face and which step of the walk shows.
			walkers: () -> [for (w in walkers) {x: w.path.x, y: w.path.y, z: w.z, facing: w.path.facing * 180 / Math.PI, step: w.path.phase}],
			// The guests on their rounds: where they are, their pose (0 standing, 1 walking, 2 seated), the row of its sheet, and the stop they're at. `skip` lets that many seconds go by for them first.
			rounds: (skip = 0.) -> [for (r in rounds) {
				for (_ in 0...Math.round(skip * 20)) r.path.update(.05, 0, 0, false);
				{name: r.name, x: r.path.x, y: r.path.y, facing: r.path.facing * 180 / Math.PI, pose: r.path.pose, row: r.path.row, stop: r.path.stop, greeted: r.path.greeted};
			}],
			// A strike on demand: kind 0-3 (near, middle, crawler, sheet), direction in degrees, and an age in seconds to freeze it at.
			strike: (kind:world.Lightning.StrikeKind, azimuthDeg:Float, ?age:Float) -> if (storm != null) storm.summon(kind, azimuthDeg * Math.PI / 180, age),
		});
		#end
	}

	/**
		Mouse look: drag with the left button, or press M to capture the mouse
		(pointer lock) where the platform allows it. Esc releases it.
	**/
	function updateMouseLook():Void {
		var window = hxd.Window.getInstance();
		if (hxd.Key.isPressed(hxd.Key.M))
			window.mouseMode = window.mouseMode == Absolute ? Relative(e -> { if (!entrance.open) player.look(e.relX, e.relY); }, true) : Absolute;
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

	/**
		The launcher's XInput stream whenever it's there; the browser's gamepad
		without the launcher, or while it's the only one being touched (a pad
		XInput can't see). They're usually the same controller. A browser pad
		that always looks touched (a stuck axis on Steam's virtual device) mustn't
		outvote the launcher's, so the stream only yields while it sits idle.
		A dummy when there's neither.
	**/
	function choosePad():Void {
		bridge.update();
		var now = haxe.Timer.stamp();
		if (core.PadBridge.active(browserPad)) browserPadActivity = now;
		var bridgeIdle = bridge.lastActivity < 0 || now - bridge.lastActivity > 1;
		var browserBusy = browserPadActivity >= 0 && now - browserPadActivity < .25;
		var useBridge = bridge.pad.connected && !(browserPad.connected && browserBusy && bridgeIdle);
		var pad = useBridge ? bridge.pad : browserPad;
		if (pad != player.pad) player.pad = pad;
	}

	/**
		Windowed play shows a 16:9 frame; fullscreen fills the screen (§5.2).
		Alt+Enter toggles fullscreen; F11 (the browser's own) and the launcher's
		Fullscreen setting are detected too.
	**/
	function updateFullscreen():Void {
		var toggle = hxd.Key.isDown(hxd.Key.ALT) && hxd.Key.isPressed(hxd.Key.ENTER);
		#if js
		var doc:Dynamic = js.Browser.document;
		var win = js.Browser.window;
		if (toggle) {
			if (doc.fullscreenElement != null) doc.exitFullscreen();
			else if (doc.documentElement.requestFullscreen != null) doc.documentElement.requestFullscreen();
		}
		var full = doc.fullscreenElement != null || (win.innerWidth >= win.screen.width - 2 && win.innerHeight >= win.screen.height - 2);
		#else
		var window = hxd.Window.getInstance();
		if (toggle) window.displayMode = window.displayMode == Windowed ? Borderless : Windowed;
		var full = window.displayMode != Windowed;
		#end
		if (full != view.fillScreen) {
			view.fillScreen = full;
			view.resize(s2d.width, s2d.height);
		}
	}

	var lastMouseX = 0.0;
	var lastMouseY = 0.0;
	var firstDragFrame = true;

	function checkIn():Void {
		if(entrance.open || !level.atDesk(player.x,player.y,player.yaw) || register.busy) return;
		entrance.notify("Signing the Guest Register...");
		register.checkIn(visited,wallet,error -> entrance.notify(error==null?'Check-in saved with ${wallet.sovereigns} Sovereigns. Fortune favors the bold.':error,6));
	}

	/** E / A (or a click on the prompt): whatever the player is standing at. **/
	function interact():Void {
		if (entrance.open || table.open || privateTable.open || rangeUI.open || walkthrough.planOpen) return;
		var lift = liftAction();
		if (rangeUI.atRack()) rangeUI.interact();
		else if (lift != null) lift.go();
		else if (level.atDesk(player.x,player.y,player.yaw)) checkIn();
		else if (level.atTable(player.x,player.y,player.yaw)) {
			hxd.Window.getInstance().mouseMode=Absolute;
			table.show();
		} else if (level.atPrivateTable(player.x,player.y,player.yaw)) {
			hxd.Window.getInstance().mouseMode=Absolute;
			privateTable.show();
		} else {
			var station = stationHere();
			if (station == null) return;
			if (ui.CardTableUI.has(station.play)) {
				hxd.Window.getInstance().mouseMode=Absolute;
				table.showGame(station.play);
			} else entrance.notify('${station.label} is set out, but nobody deals it yet.', 4);
		}
	}

	/** The game table in front of the player, if they're on the floor with it. **/
	function stationHere():Null<world.GameTables.Station>
		return Math.abs(player.feetZ) < .5 ? level.stationAt(player.x, player.y, player.yaw) : null;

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

	/** What E does at a lift: ride it from the platform, step onto it from a landing, or call it there. **/
	function liftAction():Null<{label:String, go:Void->Void}> {
		for (l in level.lifts) {
			if (l.moving) continue;
			if (l.carries(player.x, player.y, player.feetZ))
				return {label: l.z > l.bottom ? "Ride the lift down" : "Ride the lift up", go: l.ride};
			var floor = l.callableFrom(player.x, player.y, player.feetZ);
			if (floor != null) return floor != l.z ? {label: "Call the lift", go: () -> l.send(floor)}
				: {label: "Step into the lift", go: () -> player.place(l.x, l.y, l.z + world.Lift.THICKNESS)};
		}
		return null;
	}

	/** Moves the lifts, carrying the player along. **/
	function updateLifts(dt:Float):Void {
		for (l in level.lifts) {
			var riding = !player.ghost && l.carries(player.x, player.y, player.feetZ);
			l.update(dt);
			if (riding) player.feetZ = l.z + world.Lift.THICKNESS;
		}
		for (l in lifts) l.update(dt);
	}

	/** The room at the player's feet. **/
	inline function roomHere():Null<world.GridMap.Sector> return map.roomAt(player.x, player.y, player.feetZ);

	function quitGame():Void {
		if(storm!=null) storm.stop();
		hxd.Window.getInstance().mouseMode=Absolute;
		telemetry.event("quit","Left through the manor's front doors");
		hands.visible=crosshair.visible=info.visible=false;
		#if js
		js.Browser.document.title="Crown & Card — Visit ended";
		js.Browser.window.close();
		#elseif sys
		Sys.exit(0);
		#end
	}

	/** What the launcher records with every heartbeat and error report. **/
	function gameState():Dynamic {
		if (level == null) return {room: "loading the map"};
		var sector = roomHere();
		return {
			map: level.data.name,
			room: sector == null ? "outside the map" : sector.name,
			x: Math.round(player.x * 100) / 100,
			y: Math.round(player.y * 100) / 100,
			yawDeg: ((Math.round(player.yaw * 180 / Math.PI) % 360) + 360) % 360,
			pitchDeg: Math.round(player.pitch * 180 / Math.PI),
			fps: Math.round(hxd.Timer.fps()),
			view: '${view.width}x${LowResView.HEIGHT} at ${Math.round(view.scale * 100) / 100}x',
			table: privateTable != null && privateTable.open ? privateTable.status : table == null ? "" : table.status,
			mode: walkthrough == null ? "" : walkthrough.status(),
			sovereigns: wallet.sovereigns,
			controller: controllerState(),
		};
	}

	/** Which controller drives the player and what its left stick reads, for the launcher's session records. **/
	function controllerState():String {
		if (bridge == null) return "starting";
		var p = player.pad;
		var source = !p.connected ? "none" : p == bridge.pad ? "launcher" : 'browser (${browserPad.name})';
		var others = [];
		if (bridge.pad.connected && p != bridge.pad) others.push("launcher");
		if (browserPad.connected && p != browserPad) others.push('browser (${browserPad.name})');
		var stick = p.connected ? ' stick ${Math.round(p.xAxis * 100) / 100},${Math.round(p.yAxis * 100) / 100}' : "";
		return source + stick + (others.length > 0 ? '; also ${others.join(", ")}' : "");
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
		if (level == null) return;
		updateFullscreen();
		dt=Math.min(dt,.1);
		if (entrance.departed) { entrance.update(view.width,dt,player.pad,""); return; }
		time += dt;
		telemetry.update(dt);
		choosePad();
		InputMode.update(player.pad);
		var seated = table.open || privateTable.open || rangeUI.open;
		if (!entrance.open && !seated && hxd.Key.isPressed(hxd.Key.F4)) {
			if (walkthrough.active) walkthrough.stop();
			else walkthrough.start();
		}
		walkthrough.update(view.width, dt, player.pad, !entrance.open && !seated);
		if (table.open) table.update(view.width,dt,player.pad);
		if (privateTable.open) privateTable.update(view.width,dt,player.pad);
		rangeUI.updateMenu();
		if (!entrance.open) updateLifts(dt);
		if (!entrance.open && !seated && !walkthrough.planOpen) {
			updateMouseLook();
			player.update(dt);
			var room=roomHere();
			if(room!=null && visited.indexOf(room.name)<0) visited.push(room.name);
			if (!level.atDoor(player.x,player.y)) {
				if(level.awayFromDoors(player.x,player.y)) doorArmed=true;
			} else if(doorArmed) {
				doorArmed=false; entrance.show(); hxd.Window.getInstance().mouseMode=Absolute;
			}
			if(!entrance.open && (hxd.Key.isPressed(hxd.Key.E) || (player.pad.connected && player.pad.isPressed(player.pad.config.A))))
				interact();
		}
		rangeUI.update(dt, view.width, !entrance.open && !seated && !walkthrough.planOpen, roomHere());
		player.applyTo(s3d.camera, rangeUI.recoil(), rangeUI.drift());
		if(storm!=null) storm.update(dt,player.x,player.y,player.feetZ,player.yaw);
		if(!entrance.open) {
			waterTime+=dt;
			for(sh in fountainWater) {
				sh.waterTime=waterTime;
				if(sh.waterSurface) sh.uvOffset.set(waterTime*.012,-waterTime*.008);
			}
			for(animate in fountainAnimations) animate(waterTime);
		}
		if(!entrance.open) for (s in spinners)
			s.facing = time * 0.7;
		if(!entrance.open) for (s in turners) {
			// Swing round toward the player at up to 3 rad/s, the short way.
			var d = Math.atan2(player.y - s.mesh.y, player.x - s.mesh.x) - s.facing;
			d -= Math.PI * 2 * Math.round(d / (Math.PI * 2));
			var step = dt * 3;
			s.facing += d > step ? step : d < -step ? -step : d;
		}
		if(!entrance.open) for (walker in walkers) {
			walker.path.update(dt, map);
			walker.sprite.setPosition(walker.path.x, walker.path.y, walker.z);
			walker.sprite.facing = walker.path.facing;
			walker.sprite.animationFrame = walker.path.phase;
			shadeSprite(walker.sprite);
		}
		if(!entrance.open) for (i in 0...securityGuards.length) {
			// Offset the radio checks so the sentries do not move in unison.
			securityGuards[i].animationFrame = (time + i * 5) % 13 >= 10.5 ? 1 : 0;
		}
		for (s in crowd) s.shown = walkthrough.crowd;
		for (r in rounds) {
			if (!entrance.open) r.path.update(dt, player.x, player.y, roomHere() == map.roomAt(r.path.x, r.path.y, r.z));
			for (pose => s in r.sprites) {
				s.shown = walkthrough.crowd && pose == cast r.path.pose;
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
			s.update(player.x, player.y, player.yaw);

		crosshair.x = Std.int(view.width / 2) - 1;
		crosshair.y = Std.int(LowResView.HEIGHT / 2) - 1;

		var spinner = spinners.length > 0 ? spinners[0] : null;
		var angleNames = ["front", "front 3/4", "side", "back 3/4", "back", "back 3/4 (mirrored)", "side (mirrored)", "front 3/4 (mirrored)"];
		info.text = 'CROWN & CARD  ${Version.CURRENT}  render spike  ${view.width}x${LowResView.HEIGHT}\n'
			+ (player.pad.connected
				? 'Controller: left stick move  |  right stick look  |  LB run  |  R3 re-center\n'
				: 'WASD move  |  arrows turn  |  drag or M to look  |  PgUp/PgDn look up/down  |  Shift run\n')
			+ (settings.showFps ? 'FPS ${Math.round(hxd.Timer.fps())}  |  ' : '') + 'F2 sprite preview'
			+ (spinner != null ? '   spinning guest angle: ${angleNames[spinner.angleIndex]}' : '');
		#if devtools
		if(hxd.Key.isPressed(hxd.Key.F3)) showDebug=!showDebug;
		if(!showDebug)
		#end
		{
			var here=roomHere();
			info.text=level.data.name.toUpperCase()+"\n"+(here==null?"":here.name);
		}
		var holding = rangeUI.range.equipped, free = !entrance.open && !seated && !rangeUI.open && !walkthrough.planOpen;
		spritePreview.hideToggle(!free || holding || walkthrough.active);
		if (free && !holding) spritePreview.update(view.width, dt);
		crosshair.visible = free && player.zoom == 1;
		hands.visible = free && !holding;
		// The hand sways with walking, Duke-style, and the drink sloshes (§5.6).
		hands.update(dt, view.width, player, settings.headBob / 100, holding);
		info.visible=!entrance.open && !seated && !walkthrough.active;
		var atDesk=level.atDesk(player.x,player.y,player.yaw), atTable=level.atTable(player.x,player.y,player.yaw);
		var atPrivate=level.atPrivateTable(player.x,player.y,player.yaw);
		var lift=liftAction(), station=stationHere(), busy=seated || rangeUI.open || walkthrough.planOpen, rack=rangeUI.atRack();
		var prompt=busy ? ""
			: rack ? (holding ? 'Return the ${rangeUI.range.weapon.name}' : "Choose a weapon")
			: lift != null ? lift.label
			: atDesk ? (register.busy?"Signing the Guest Register...":"Check in with Mr. Quill - save your visit")
			: atTable ? "Sit down at the card table"
			: atPrivate ? "Take the empty chair - play with friends"
			: station != null ? (ui.CardTableUI.has(station.play) ? 'Play ${station.label}' : '${station.label} - not open yet')
			: guestHere() != null ? guestHere()
			: level.belowStairs(player.x,player.y) ? "The upper floor is closed. Please use the side aisles." : "";
		entrance.update(view.width,dt,player.pad,prompt,!busy && (rack || lift != null || (atDesk && !register.busy) || atTable || atPrivate || station != null));
	}

	override function render(e:h3d.Engine) {
		if (level == null) {
			e.clear(0xFF020308, 1);
			return;
		}
		if(!entrance.departed) view.renderWorld(e, s3d);
		s2d.render(e);
	}
}
