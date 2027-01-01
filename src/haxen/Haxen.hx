// SPDX-License-Identifier: AGPL-3.0-or-later
package haxen;

import js.Browser;
import js.html.CanvasElement;
import js.html.CanvasRenderingContext2D;
import js.html.Element;
import js.html.InputElement;
import js.html.KeyboardEvent;
import js.html.MouseEvent;
import js.html.SelectElement;
import haxen.Pictures.Usual;
import world.Fixtures;
import world.GameTables;
import world.GridMap.Prop;
import world.GuestRounds;
import world.HouseWindows;
import world.Level;
import world.MapData;
import world.SecretRooms;

private enum Tool {
	Select;
	Brush;
	Rect;
	Fill;
	PropTool;
	PictureTool;
	GuestTool;
	LightTool;
	LampTool;
	FixtureTool;
	StartTool;
}

private enum Sel {
	SProp(i:Int);
	SPicture(i:Int);
	SFixture(i:Int);
	SGuest(i:Int);
	SLight(i:Int);
	SLamp(i:Int);
	SStart;
}

private enum Drag {
	Pan(sx:Float, sy:Float, vx:Float, vy:Float);
	Paint;
	CellRect(x0:Int, y0:Int, x1:Int, y1:Int);
	NewProp(x0:Float, y0:Float, x1:Float, y1:Float);
	Move(dx:Float, dy:Float);
	Corner(i:Int, cx:Int, cy:Int);
}

/** The map as it was before a change, for undo: the file's text, the floors' heights (one without rooms isn't in the text) and the storey in view. **/
private typedef Moment = {map:String, heights:Array<Float>, storey:Int};

/**
	Haxen: the Crown & Card map editor (§13.6). Opens the manor or a custom
	map, edits rooms, walls, props, pictures, fixtures, guests, lights and the
	start point on a top-down plan, checks the map with the game's own rules,
	and saves maps the game can play.

	A map can have any number of floors above and below the ground floor
	(`storeys` in the file). The plan shows one at a time (PageUp and PageDown
	move between them), and painting and placing work on that floor. Where it has
	no room, the plan shows what's there of other floors.
**/
class Haxen {
	static final TOOLS:Array<{tool:Tool, label:String, key:String, help:String}> = [
		{tool: Select, label: "Sel", key: "V", help: "Select: click to pick; drag to move; drag a prop's corner to resize. Alt+click picks a picture lying on a prop. Delete removes, Ctrl+D duplicates, arrows nudge."},
		{tool: Brush, label: "Brush", key: "B", help: "Brush: paint cells with the chosen room (or Wall). Right-drag or Space-drag pans."},
		{tool: Rect, label: "Rect", key: "R", help: "Rectangle: drag to fill a block of cells with the chosen room."},
		{tool: Fill, label: "Fill", key: "F", help: "Fill: click to repaint a connected area of the same room."},
		{tool: PropTool, label: "Prop", key: "P", help: "Prop: drag out a box (a table, a desk, a pillar). Set its height, shape and textures under Selection."},
		{tool: PictureTool, label: "Pic", key: "I", help: "Picture: pick one under Selection, then click a wall or a prop's side to hang it there, or the floor for a rug."},
		{tool: GuestTool, label: "Guest", key: "G", help: "Guest: click to place a character."},
		{tool: LightTool, label: "Light", key: "L", help: "Light: click to place a point light."},
		{tool: LampTool, label: "Lamp", key: "C", help: "Chandelier: click to place a candle chandelier sprite."},
		{tool: FixtureTool, label: "Fix", key: "X", help: "Fixture: pick a set piece below, then click to place its anchor."},
		{tool: StartTool, label: "Start", key: "S", help: "Start: click to move where the player begins."},
	];

	static final ROOM_COLORS = ["#8c3a44", "#2f7a4a", "#3a4a8a", "#a8842c", "#6a3a88", "#2a7a80", "#a85a78", "#6a7030", "#8a5a30", "#4a6aa0", "#9a4a2a", "#3a8a6a"];
	static inline var PICTURE_COLOR = "#ff8ccc";
	static final SNAPS = [0.0, 0.05, 0.1, 0.25, 0.5, 1.0];
	static inline var WALL = Plan.WALL;
	static inline var UNDO_LIMIT = 200;

	final doc = Browser.document;
	final canvas:CanvasElement;
	final ctx:CanvasRenderingContext2D;
	final store:HaxenStore;
	var map:MapFile;
	var savedAs:Null<String> = null;
	var dirty = false;
	final undoStack:Array<Moment> = [];
	final redoStack:Array<Moment> = [];
	var tool = Select;
	var paintKey = WALL;

	/** What a stroke really paints: the picked room, or its copy for the storey in view. Null until the stroke begins. **/
	var brush:Null<String> = null;

	/** The storey in view when a room that isn't painted anywhere yet was made, or its height was set. **/
	final madeOn = new Map<String, Int>();

	var fixtureType = "frontDesk";

	/** The game a new `gameTable` fixture is for. **/
	var fixtureGame = "blackjack";

	/** The picture a new one shows. **/
	var pictureArt = "portrait-1";

	/** The storey shown on the plan: 0 is `map.rows` (the ground floor), then `map.storeys` in order. **/
	var storey = 0;

	var sel:Null<Sel> = null;
	var zoom = 20.0;
	var viewX = 8.0;
	var viewY = 6.0;
	var snap = 0.1;
	var problems:Array<Problem> = [];
	var drag:Null<Drag> = null;

	/** The mouse button that began it, and that ends it. **/
	var dragButton = 0;
	var dragStart:Null<Moment> = null;

	/** The pictures on the prop being dragged: they go where it goes. **/
	var carried:Array<Int> = [];

	/** The prop just copied, until something else is picked, and its pictures: it may stand among others they'd fit as well. **/
	var copied:Null<{prop:Int, pictures:Array<Int>}> = null;

	/** Where the selection and the mouse were when a drag began, and whether it has gone far enough to be one. **/
	var grabbed = {x: 0., y: 0., mouseX: 0, mouseY: 0, moved: false};

	/** What a click that turns out not to be a drag picks instead: the next thing under the mouse. **/
	var nextPick:Null<Sel> = null;

	var spaceDown = false;
	var mouseX = 0.0;
	var mouseY = 0.0;
	var drawQueued = false;
	var checkTimer = -1;

	/** The game's own map, read when a picture's usual size is first needed. **/
	var manor:Null<MapFile> = null;

	/** Fit the view on the next draw (the canvas may not have a size yet). **/
	var fitPending = true;

	static function main() new Haxen();

	function new() {
		canvas = cast doc.getElementById("canvas");
		ctx = canvas.getContext2d();
		var params = new js.html.URLSearchParams(Browser.location.search);
		store = new HaxenStore(params.get("api"));
		map = MapData.blank("Untitled");
		buildTools();
		bindTop();
		bindCanvas();
		bindKeys();
		var snapSelect:SelectElement = cast doc.createElement("select");
		for (s in SNAPS) addOption(snapSelect, s == 0 ? "off" : Std.string(s) + " m", Std.string(s));
		snapSelect.value = Std.string(snap);
		snapSelect.onchange = _ -> snap = Std.parseFloat(snapSelect.value);
		var snapLabel = doc.getElementById("snaplabel");
		snapLabel.textContent = "Snap ";
		snapLabel.appendChild(snapSelect);
		Browser.window.addEventListener("resize", () -> invalidate());
		Browser.window.addEventListener("beforeunload", (e:js.html.Event) -> if (dirty) {
			e.preventDefault();
			Reflect.setField(e, "returnValue", "");
		});
		loaded(map, null);
		var open = params.get("open");
		if (open != null) openSaved(open) else showOpen();
	}

	// --- Document ---

	function loaded(m:MapFile, name:Null<String>):Void {
		// Refuse a broken grid before replacing the current document and its undo history.
		var width = m.rows[0].length;
		function fits(rows:Array<String>) return rows.length == m.rows.length && !Lambda.exists(rows, r -> r.length != width);
		if (!fits(m.rows) || (m.storeys != null && Lambda.exists(m.storeys, s -> !fits(s.rows))))
			throw "All rows and floors must fit the same grid";
		map = m;
		savedAs = name;
		dirty = false;
		Floors.edit(map);
		madeOn.clear();
		undoStack.resize(0);
		redoStack.resize(0);
		sel = null;
		paintKey = map.sectors.length > 0 ? map.sectors[0].key : WALL;
		storey = 0;
		fitPending = true;
		refreshAll();
	}

	/** Records the map before a change, for undo. **/
	function change(apply:Void->Void):Void {
		pushUndo(moment());
		apply();
		changed();
	}

	function moment():Moment return {map: MapData.stringify(map), heights: Floors.heights(map).copy(), storey: storey};

	function pushUndo(before:Moment):Void {
		undoStack.push(before);
		if (undoStack.length > UNDO_LIMIT) undoStack.shift();
		redoStack.resize(0);
	}

	function changed():Void {
		dirty = true;
		scheduleCheck();
		refreshDoc();
		refreshFloors();
		refreshRoomList();
		refreshMapPanel();
		invalidate();
	}

	function undo():Void {
		if (undoStack.length == 0) return;
		redoStack.push(moment());
		goTo(undoStack.pop());
	}

	function redo():Void {
		if (redoStack.length == 0) return;
		undoStack.push(moment());
		goTo(redoStack.pop());
	}

	function goTo(m:Moment):Void {
		var had = storeys();
		map = MapData.parse(m.map);
		Floors.edit(map, m.heights);
		madeOn.clear();
		// Floors came or went: the numbers may mean others now.
		if (storeys() != had) {
			storey = m.storey;
			sel = null;
		}
		if (!selectionValid()) sel = null;
		if (paintKey != WALL && !Lambda.exists(map.sectors, s -> s.key == paintKey)) paintKey = WALL;
		dirty = true;
		refreshAll();
	}

	function refreshAll():Void {
		refreshDoc();
		refreshFloors();
		refreshRooms();
		refreshMapPanel();
		refreshSelection();
		scheduleCheck();
		invalidate();
	}

	function refreshDoc():Void {
		doc.getElementById("docname").textContent = map.name + (savedAs == null ? "  (not saved)" : dirty ? "  ·  unsaved changes" : "  ·  saved in " + store.where);
		(cast doc.getElementById("undo") : js.html.ButtonElement).disabled = undoStack.length == 0;
		(cast doc.getElementById("redo") : js.html.ButtonElement).disabled = redoStack.length == 0;
		doc.title = (dirty ? "* " : "") + map.name + " · Haxen";
	}

	function message(text:String, bad = false):Void {
		var m = doc.getElementById("message");
		m.textContent = text;
		m.className = bad ? "bad" : "";
	}

	// --- Top bar ---

	function bindTop():Void {
		click("new", () -> {
			if (!discardOk()) return;
			loaded(MapData.blank("Untitled"), null);
			message("New map. Paint rooms, then save.");
		});
		click("open", showOpen);
		click("save", () -> save(null));
		click("saveas", () -> {
			var name = Browser.window.prompt("Save the map as:", map.name);
			if (name != null) save(StringTools.trim(name));
		});
		click("export", exportFile);
		click("import", () -> (cast doc.getElementById("file") : InputElement).click());
		var file:InputElement = cast doc.getElementById("file");
		file.onchange = _ -> {
			if (file.files.length == 0) return;
			if (file.files[0].size > core.LocalJson.MAX_BYTES) {
				file.value = "";
				message("The map file exceeds 2 MiB.", true);
				return;
			}
			var reader = new js.html.FileReader();
			reader.onerror = _ -> message("The map file could not be read.", true);
			reader.onload = _ -> {
				try {
					var m = MapData.parse(reader.result);
					if (!discardOk()) return;
					loaded(m, null);
					dirty = true;
					refreshDoc();
					message('Imported "${m.name}". Save it to keep it.');
				} catch (e:Dynamic) message('That file isn\'t a map: $e', true);
			};
			reader.readAsText(file.files[0]);
			// Emptied right away: the same file picked again is only news to an empty one.
			file.value = "";
		};
		click("undo", undo);
		click("redo", redo);
		click("fit", () -> {
			fit();
			invalidate();
		});
		click("play", playtest);
	}

	function click(id:String, f:Void->Void):Void doc.getElementById(id).onclick = _ -> f();

	function discardOk():Bool return !dirty || Browser.window.confirm("Discard the unsaved changes to this map?");

	function save(asName:Null<String>, ?then:Void->Void):Void {
		var name = asName != null ? asName : map.name;
		if (!MapData.validName(name) || MapData.BUILT_IN.indexOf(name.toLowerCase()) >= 0) {
			message('Map names are 1-40 letters, digits, spaces, dashes or underscores (and not the game\'s own "${MapData.BUILT_IN.join('" or "')}").', true);
			return;
		}
		store.list((names, error) -> {
			if (error != null) {
				message('Couldn\'t check for existing maps: $error.', true);
				return;
			}
			var exists = Lambda.exists(names, n -> n == name || (store.api != null && n.toLowerCase() == name.toLowerCase()));
			if (name != savedAs && exists && !Browser.window.confirm('A map called "$name" already exists. Replace it?')) return;
			if (map.name != name) change(() -> map.name = name);
			var text = fileText();
			store.save(name, text, error -> {
				if (error != null) {
					message('Couldn\'t save: $error.', true);
					return;
				}
				// The launcher takes a moment, and the map may have changed since.
				savedAs = name;
				dirty = fileText() != text;
				refreshDoc();
				refreshMapPanel();
				var errors = [for (p in problems) if (p.error) p].length;
				message('Saved "$name" in ${store.where}.' + (errors > 0 ? ' It has $errors problem${errors == 1 ? "" : "s"} to fix before it can be played.' : ""), errors > 0);
				if (then != null) then();
			});
		});
	}

	/** The map as a file. **/
	function fileText():String {
		Floors.record(map);
		return MapData.stringify(map);
	}

	function exportFile():Void {
		var blob = new js.html.Blob([fileText()], {type: "application/json"});
		var a:js.html.AnchorElement = cast doc.createElement("a");
		a.href = js.html.URL.createObjectURL(blob);
		a.download = map.name + ".json";
		a.click();
		message('Downloaded ${map.name}.json.');
	}

	function playtest():Void {
		problems = checked();
		refreshProblems();
		if (MapData.hasErrors(problems)) {
			message("Fix the problems listed on the right before play testing.", true);
			return;
		}
		save(null, () -> store.playtest(map.name, error -> message(error == null ? 'Starting the game on "${map.name}"...' : 'Couldn\'t start the game: $error.', error != null)));
	}

	// --- Open dialog ---

	function showOpen():Void {
		var dialog = doc.getElementById("dialog");
		dialog.innerHTML = "";
		var h = doc.createElement("h3");
		h.textContent = "OPEN A MAP";
		dialog.appendChild(h);
		item(dialog, "Dodriec Manor", "The game's own map. Opens a copy to change.", "Open a copy", () -> {
			if (!discardOk()) return;
			var m = MapData.parse(haxe.Resource.getString("manor"));
			m.name = "Dodriec Manor copy";
			loaded(m, null);
			dirty = true;
			refreshDoc();
			closeModal();
			message("Opened a copy of Dodriec Manor. Save it under a new name to keep your changes.");
		});
		item(dialog, "Blank map", "A single room inside four walls.", "New", () -> {
			if (!discardOk()) return;
			loaded(MapData.blank("Untitled"), null);
			closeModal();
		});
		var saved = doc.createElement("h3");
		saved.style.marginTop = "14px";
		saved.textContent = "SAVED IN " + store.where.toUpperCase();
		dialog.appendChild(saved);
		var list = doc.createDivElement();
		list.className = "hint";
		list.textContent = "Loading...";
		dialog.appendChild(list);
		store.list((names, error) -> {
			list.textContent = error != null ? 'Couldn\'t list maps: $error.' : names.length == 0 ? "No saved maps yet." : "";
			list.className = names.length == 0 ? "hint" : "";
			for (n in names) {
				var row = item(list, n, "", "Open", () -> {
					if (!discardOk()) return;
					openSaved(n);
				});
				var del = doc.createButtonElement();
				del.textContent = "Delete";
				del.onclick = _ -> if (Browser.window.confirm('Delete the map "$n"? This can\'t be undone.')) store.remove(n, e -> {
					if (e != null) message('Couldn\'t delete: $e.', true) else {
						row.remove();
						message('Deleted "$n".');
					}
				});
				row.appendChild(del);
			}
		});
		var close = doc.createButtonElement();
		close.textContent = "Close";
		close.style.marginTop = "12px";
		close.onclick = _ -> closeModal();
		dialog.appendChild(close);
		doc.getElementById("modal").className = "open";
	}

	function item(parent:Element, title:String, detail:String, action:String, f:Void->Void):Element {
		var row = doc.createDivElement();
		row.className = "map-item";
		var label = doc.createSpanElement();
		label.innerHTML = StringTools.htmlEscape(title) + (detail == "" ? "" : '<br><small style="color:var(--muted)">${StringTools.htmlEscape(detail)}</small>');
		row.appendChild(label);
		var b = doc.createButtonElement();
		b.textContent = action;
		b.onclick = _ -> f();
		row.appendChild(b);
		parent.appendChild(row);
		return row;
	}

	function closeModal():Void doc.getElementById("modal").className = "";

	function openSaved(name:String):Void {
		store.load(name, (text, error) -> {
			if (text == null) {
				message('Couldn\'t open "$name": $error.', true);
				return;
			}
			try {
				loaded(MapData.parse(text), name);
				closeModal();
				message('Opened "$name".');
			} catch (e:Dynamic) message('"$name" isn\'t a readable map: $e', true);
		});
	}

	// --- Tools ---

	function buildTools():Void {
		var box = doc.getElementById("tools");
		for (t in TOOLS) {
			var b = doc.createButtonElement();
			b.innerHTML = '${t.label}<br><small>${t.key}</small>';
			b.title = t.help;
			b.onclick = _ -> setTool(t.tool);
			b.id = "tool-" + t.key;
			box.appendChild(b);
		}
		setTool(Select);
	}

	function setTool(t:Tool):Void {
		tool = t;
		for (d in TOOLS) doc.getElementById("tool-" + d.key).className = d.tool == t ? "on" : "";
		for (d in TOOLS) if (d.tool == t) message(d.help);
		canvas.style.cursor = t == Select ? "default" : "crosshair";
		refreshSelection();
	}

	// --- Canvas input ---

	function bindCanvas():Void {
		canvas.oncontextmenu = e -> e.preventDefault();
		canvas.onmousedown = (e:MouseEvent) -> onDown(e);
		Browser.window.addEventListener("mousemove", (e:MouseEvent) -> onMove(e));
		Browser.window.addEventListener("mouseup", (e:MouseEvent) -> onUp(e));
		canvas.addEventListener("wheel", (e:js.html.WheelEvent) -> {
			e.preventDefault();
			var wx = worldX(e.offsetX), wy = worldY(e.offsetY);
			zoom = Math.max(3, Math.min(160, zoom * (e.deltaY < 0 ? 1.15 : 1 / 1.15)));
			// Keep the point under the cursor still.
			viewX = wx - (e.offsetX - canvas.clientWidth / 2) / zoom;
			viewY = wy + (e.offsetY - canvas.clientHeight / 2) / zoom;
			invalidate();
		}, {passive: false});
	}

	function onDown(e:MouseEvent):Void {
		if (drag != null) {
			// Another button can't take over: the stroke so far would stay without an undo step.
			if (e.button != dragButton) return;
			onUp(e); // it was let go where the page couldn't see it
		}
		dragButton = e.button;
		var x = worldX(e.offsetX), y = worldY(e.offsetY);
		if (e.button == 1 || e.button == 2 || spaceDown) {
			drag = Pan(e.clientX, e.clientY, viewX, viewY);
			return;
		}
		if (e.button != 0) return;
		dragStart = moment();
		brush = null;
		var cx = Math.floor(x), cy = Math.floor(y);
		switch tool {
			case Select:
				var corner = e.altKey ? null : cornerAt(e.offsetX, e.offsetY);
				if (corner != null) {
					drag = corner;
					return;
				}
				// A picked picture can be dragged though it lies on something else. Only a plain click there picks that, or the next picture.
				var under = underMouse(x, y, e.altKey), again = -1;
				if (sel != null && sel.match(SPicture(_))) for (i in 0...under.length) if (Type.enumEq(under[i], sel)) again = i;
				nextPick = again < 0 ? null : under[0].match(SPicture(_)) ? under[(again + 1) % under.length] : under[0];
				if (again < 0) {
					sel = under[0];
					refreshSelection();
				}
				if (sel != null) {
					var p = position(sel);
					carried = picturesOn(sel);
					grabbed = {x: p.x, y: p.y, mouseX: e.clientX, mouseY: e.clientY, moved: false};
					drag = Move(x - p.x, y - p.y);
				}
				invalidate();
			case Brush:
				drag = Paint;
				paintCell(cx, cy);
			case Rect:
				drag = CellRect(cx, cy, cx, cy);
			case Fill:
				flood(cx, cy);
				commitDrag();
			case PropTool:
				var sx = snapped(x), sy = snapped(y);
				drag = NewProp(sx, sy, sx, sy);
			case PictureTool:
				var d = Pictures.place(map, storey, pictureArt, usualPicture(pictureArt), x, y, snap);
				if (!showsPicture(d)) message("This floor has no room, wall or prop there to put it on.", true) else place(() -> {
					if (map.decals == null) map.decals = [];
					SPicture(map.decals.push(d) - 1);
				});
			case GuestTool:
				place(() -> {
					var g:GuestDef = {name: 'Guest ${map.guests.length + 1}', x: snapped(x), y: snapped(y), facing: 90, art: "masked_guest"};
					Floors.stand(g, floorHere(x, y));
					map.guests.push(g);
					SGuest(map.guests.length - 1);
				});
			case LightTool:
				place(() -> {
					map.lights.push({x: snapped(x), y: snapped(y), z: round(floorHere(x, y) + 3), radius: 7, power: 9});
					SLight(map.lights.length - 1);
				});
			case LampTool:
				place(() -> {
					map.chandeliers.push({x: snapped(x), y: snapped(y), z: round(floorHere(x, y) + 3), width: 1.5});
					SLamp(map.chandeliers.length - 1);
				});
			case FixtureTool if (fixtureType == "window"):
				// Windows go in the nearest outside wall.
				var level = try new Level(map) catch (_:Dynamic) null;
				var spot = level == null ? null : HouseWindows.nearest(level.map, x, y, 3, level.takes);
				if (storey > 0) message("Windows only go into the walls of the ground floor.", true);
				else if (level == null) message("Fix the problems listed on the right first.", true);
				else if (spot == null) message("There's no space near there: a window needs a free stretch of outside wall and a room at least 6 m high.", true);
				else place(() -> {
					map.fixtures.push({type: "window", x: spot.x, y: spot.y, facing: spot.facing});
					SFixture(map.fixtures.length - 1);
				});
			case FixtureTool:
				place(() -> {
					var f:FixtureDef = {type: fixtureType, x: snapped(x), y: snapped(y)};
					if (onMeters(fixtureType)) {
						f.x = Math.round(x);
						f.y = Math.round(y);
					}
					if (fixtureType == "frontDrive") toFrontDoors(f);
					if (fixtureType == "gameTable") f.game = fixtureGame;
					Floors.stand(f, Plan.footing(map, storey, fixtureType, x, y));
					map.fixtures.push(f);
					SFixture(map.fixtures.length - 1);
				});
			case StartTool:
				place(() -> {
					map.start.x = snapped(x);
					map.start.y = snapped(y);
					Floors.stand(map.start, floorHere(x, y));
					SStart;
				});
		}
	}

	function place(add:Void->Sel):Void {
		sel = add();
		commitDrag();
		refreshSelection();
		strayed();
	}

	/** Says where something went that the storey in view doesn't show, because the room there is another floor's. **/
	function strayed():Void {
		if (sel != null && !showsSel(sel)) message('This floor has no room there, so it\'s with the ${Floors.name(map, storeyOf(sel))}.');
	}

	function onMove(e:MouseEvent):Void {
		var rect = canvas.getBoundingClientRect();
		mouseX = e.clientX - rect.left;
		mouseY = e.clientY - rect.top;
		var x = worldX(mouseX), y = worldY(mouseY);
		updateStatus(x, y);
		switch drag {
			case null:
			case Pan(sx, sy, vx, vy):
				viewX = vx - (e.clientX - sx) / zoom;
				viewY = vy + (e.clientY - sy) / zoom;
			case Paint:
				paintCell(Math.floor(x), Math.floor(y));
			case CellRect(x0, y0, _, _):
				drag = CellRect(x0, y0, Math.floor(x), Math.floor(y));
			case NewProp(x0, y0, _, _):
				drag = NewProp(x0, y0, snapped(x), snapped(y));
			case Move(dx, dy):
				// A click with an unsteady hand isn't a drag.
				if (Math.abs(e.clientX - grabbed.mouseX) + Math.abs(e.clientY - grabbed.mouseY) > 3) grabbed.moved = true;
				if (sel == null || !grabbed.moved) return;
				// Pictures stand a hair off what they're on, so it's their steps that snap, not their place.
				if (sel.match(SPicture(_))) moveTo(sel, round(grabbed.x + snapped(x - dx - grabbed.x)), round(grabbed.y + snapped(y - dy - grabbed.y)));
				else moveTo(sel, snapped(x - dx), snapped(y - dy), carried);
			case Corner(i, cx, cy):
				var p = map.props[i];
				if (cx == 0) p.x0 = Math.min(snapped(x), p.x1 - .05) else p.x1 = Math.max(snapped(x), p.x0 + .05);
				if (cy == 0) p.y0 = Math.min(snapped(y), p.y1 - .05) else p.y1 = Math.max(snapped(y), p.y0 + .05);
				MapData.refit(p);
		}
		if (drag != null) invalidate();
	}

	function onUp(e:MouseEvent):Void {
		if (e.button != dragButton) return;
		switch drag {
			case null:
				return;
			case Pan(_, _, _, _):
				drag = null;
				return;
			case CellRect(x0, y0, x1, y1):
				for (cy in Std.int(Math.min(y0, y1))...Std.int(Math.max(y0, y1)) + 1)
					for (cx in Std.int(Math.min(x0, x1))...Std.int(Math.max(x0, x1)) + 1) stroke(cx, cy);
			case NewProp(x0, y0, x1, y1):
				var ax = Math.min(x0, x1), bx = Math.max(x0, x1), ay = Math.min(y0, y1), by = Math.max(y0, y1);
				if (bx - ax >= .05 && by - ay >= .05) {
					var floor = floorHere((ax + bx) / 2, (ay + by) / 2);
					map.props.push({x0: ax, y0: ay, x1: bx, y1: by, height: round(floor + .9), baseZ: floor, topTex: "tableWood", sideTex: "tableWood", solid: true});
					sel = SProp(map.props.length - 1);
					strayed();
				}
			case Move(_, _):
				if (grabbed.moved && sel != null) settle(sel, grabbed.x, grabbed.y) else if (nextPick != null) sel = nextPick;
			default:
		}
		drag = null;
		commitDrag();
		refreshSelection();
	}

	/** Ends a drag: records the pre-drag map for undo if anything changed. **/
	function commitDrag():Void {
		drag = null;
		if (dragStart != null && MapData.stringify(map) != dragStart.map) {
			pushUndo(dragStart);
			changed();
			refreshRooms();
		}
		dragStart = null;
		invalidate();
	}

	function bindKeys():Void {
		Browser.window.addEventListener("keydown", (e:KeyboardEvent) -> {
			var target:Element = cast e.target;
			var typing = target != null && (target.tagName == "INPUT" || target.tagName == "SELECT" || target.tagName == "TEXTAREA");
			var ctrl = e.ctrlKey || e.metaKey;
			if (ctrl && e.key.toLowerCase() == "s") {
				e.preventDefault();
				save(null);
				return;
			}
			if (typing) return;
			// A drag remembers what it moves, so nothing else can change until it ends.
			if (drag != null) {
				e.preventDefault();
				return;
			}
			// The map is out of reach behind the list of maps.
			if (e.key != "Escape" && doc.getElementById("modal").className == "open") {
				if (ctrl && ["z", "y", "o", "d"].indexOf(e.key.toLowerCase()) >= 0) e.preventDefault();
				return;
			}
			if (ctrl) {
				switch e.key.toLowerCase() {
					case "z": e.shiftKey ? redo() : undo();
					case "y": redo();
					case "o": showOpen();
					case "d": duplicate();
					default: return;
				}
				e.preventDefault();
				return;
			}
			if (e.key == " ") {
				spaceDown = true;
				e.preventDefault();
				return;
			}
			if (e.key == "Delete" || e.key == "Backspace") {
				deleteSelection();
				return;
			}
			if (e.key == "Escape") {
				sel = null;
				closeModal();
				refreshSelection();
				invalidate();
				return;
			}
			if (e.key == "Home") {
				fit();
				invalidate();
				return;
			}
			if (e.key == "PageUp" || e.key == "PageDown") {
				stepFloor(e.key == "PageUp" ? 1 : -1);
				e.preventDefault();
				return;
			}
			if (e.key == "+" || e.key == "=") zoomBy(1.25);
			if (e.key == "-") zoomBy(1 / 1.25);
			if (StringTools.startsWith(e.key, "Arrow") && sel != null) {
				var step = (snap > 0 ? snap : .05) * (e.shiftKey ? 10 : 1);
				if (metersPicked(sel)) step = Math.max(1, Math.round(step));
				var p = position(sel);
				var dx = e.key == "ArrowLeft" ? -step : e.key == "ArrowRight" ? step : 0;
				var dy = e.key == "ArrowDown" ? -step : e.key == "ArrowUp" ? step : 0;
				var s = sel;
				change(() -> {
					moveTo(s, round(p.x + dx), round(p.y + dy), picturesOn(s));
					settle(s, p.x, p.y);
				});
				refreshSelection();
				e.preventDefault();
				return;
			}
			for (t in TOOLS) if (e.key.toUpperCase() == t.key) setTool(t.tool);
		});
		Browser.window.addEventListener("keyup", (e:KeyboardEvent) -> if (e.key == " ") spaceDown = false);
		// The page isn't told when it's let go in another window.
		Browser.window.addEventListener("blur", () -> spaceDown = false);
	}

	function zoomBy(f:Float):Void {
		zoom = Math.max(3, Math.min(160, zoom * f));
		invalidate();
	}

	// --- Cells ---

	inline function width():Int return map.rows[0].length;

	inline function height():Int return map.rows.length;

	inline function storeys():Int return Plan.storeys(map);

	function cellKey(cx:Int, cy:Int):String return keyOn(storey, cx, cy);

	inline function keyOn(i:Int, cx:Int, cy:Int):String return Plan.key(map, i, cx, cy);

	/** Rewrites every storey's rows, so keys and sizes stay the same throughout the house. **/
	function eachPlan(f:Array<String>->Array<String>):Void {
		map.rows = f(map.rows);
		if (map.storeys != null) for (s in map.storeys) s.rows = f(s.rows);
	}

	/** The floor under a point on the storey in view. **/
	function floorHere(x:Float, y:Float):Float return Plan.floor(map, storey, x, y);

	/** Whether something at this height belongs to the storey in view. **/
	function shows(x:Float, y:Float, z:Float):Bool return Plan.shows(map, storey, x, y, z);

	function showsProp(p:Prop):Bool return Plan.showsProp(map, storey, p);

	function showsPicture(d:DecalDef):Bool return Pictures.shows(map, storey, d);

	function showsFixture(f:FixtureDef):Bool return Plan.showsFixture(map, storey, f);

	function showsGuest(g:GuestDef):Bool return Plan.showsGuest(map, storey, g);

	function setCell(cx:Int, cy:Int, key:String):Void {
		var r = height() - 1 - cy, rows = Plan.rows(map, storey), row = rows[r];
		if (row.charAt(cx) == key) return;
		rows[r] = row.substr(0, cx) + key + row.substr(cx + 1);
	}

	inline function onMap(cx:Int, cy:Int):Bool return cx >= 0 && cy >= 0 && cx < width() && cy < height();

	/** Paints one cell of a stroke with the picked room. **/
	function stroke(cx:Int, cy:Int):Void {
		if (!onMap(cx, cy) || cellKey(cx, cy) == paintKey) return;
		if (brush == null) dip();
		setCell(cx, cy, brush);
	}

	/** Works out what a stroke paints. Rooms have their own height, so one from another floor becomes a copy at this one's. **/
	function dip():Void {
		var room = roomOf(paintKey), was = room == null ? 0 : room.floorZ;
		brush = Floors.roomFor(map, paintKey, storey, madeOn.get(paintKey));
		if (brush != paintKey) {
			message('"${room.name}" is another floor\'s room. This floor uses a copy at its own height (key ${brush}).');
			paintKey = brush;
		} else if (room != null && room.floorZ != was) message('Moved "${room.name}" to this floor\'s height.');
	}

	function roomOf(key:String):Null<SectorDef> return Lambda.find(map.sectors, s -> s.key == key);

	function paintCell(cx:Int, cy:Int):Void {
		stroke(cx, cy);
		invalidate();
	}

	function flood(cx:Int, cy:Int):Void {
		var from = cellKey(cx, cy);
		if (from == paintKey || !onMap(cx, cy)) return;
		dip();
		if (from == brush) return;
		var stack = [[cx, cy]];
		while (stack.length > 0) {
			var c = stack.pop();
			if (!onMap(c[0], c[1]) || cellKey(c[0], c[1]) != from) continue;
			setCell(c[0], c[1], brush);
			stack.push([c[0] + 1, c[1]]);
			stack.push([c[0] - 1, c[1]]);
			stack.push([c[0], c[1] + 1]);
			stack.push([c[0], c[1] - 1]);
		}
	}

	// --- Selection ---

	function selectionValid():Bool {
		return switch sel {
			case null: true;
			case SProp(i): i < map.props.length;
			case SPicture(i): map.decals != null && i < map.decals.length;
			case SFixture(i): i < map.fixtures.length;
			case SGuest(i): i < map.guests.length;
			case SLight(i): i < map.lights.length;
			case SLamp(i): i < map.chandeliers.length;
			case SStart: true;
		}
	}

	function position(s:Sel):{x:Float, y:Float} {
		return switch s {
			case SProp(i): {x: map.props[i].x0, y: map.props[i].y0};
			case SPicture(i): {x: map.decals[i].x, y: map.decals[i].y};
			case SFixture(i): {x: map.fixtures[i].x, y: map.fixtures[i].y};
			case SGuest(i): {x: map.guests[i].x, y: map.guests[i].y};
			case SLight(i): {x: map.lights[i].x, y: map.lights[i].y};
			case SLamp(i): {x: map.chandeliers[i].x, y: map.chandeliers[i].y};
			case SStart: {x: map.start.x, y: map.start.y};
		}
	}

	/** The storey something is on. **/
	function storeyOf(s:Sel):Int {
		return switch s {
			case SProp(i): Plan.storeyOf(map, map.props[i]);
			case SPicture(i): Pictures.storeyOf(map, map.decals[i]);
			case SFixture(i): Plan.storeyOfFixture(map, map.fixtures[i]);
			case SGuest(i): Plan.storeyUnder(map, map.guests[i].x, map.guests[i].y, Floors.foot(map.guests[i]));
			case SLight(i): Plan.storeyAt(map, map.lights[i].x, map.lights[i].y, map.lights[i].z);
			case SLamp(i): Plan.storeyAt(map, map.chandeliers[i].x, map.chandeliers[i].y, map.chandeliers[i].z);
			case SStart: Plan.storeyUnder(map, map.start.x, map.start.y, Floors.foot(map.start));
		}
	}

	/** Whether the storey in view shows something: some things show on more than their own. **/
	function showsSel(s:Sel):Bool {
		return switch s {
			case SPicture(i): showsPicture(map.decals[i]);
			case SFixture(i): showsFixture(map.fixtures[i]);
			default: storeyOf(s) == storey;
		}
	}

	/** Takes something to the same place on another storey, as far over the floor as it is here. **/
	function moveToStorey(s:Sel, to:Int):Void {
		var t = Floors.nothing(), p = position(s), from = storeyOf(s);
		switch s {
			case SProp(i):
				var prop = map.props[i];
				t.props.push(prop);
				t.pictures = [for (j in picturesOn(s)) map.decals[j]];
				p = {x: (prop.x0 + prop.x1) / 2, y: (prop.y0 + prop.y1) / 2};
			case SPicture(i): t.pictures.push(map.decals[i]);
			case SFixture(i): t.fixtures.push(map.fixtures[i]);
			case SGuest(i): t.guests.push(map.guests[i]);
			case SLight(i): t.lights.push(map.lights[i]);
			case SLamp(i): t.chandeliers.push(map.chandeliers[i]);
			case SStart: t.start = true;
		}
		inline function floor(on:Int) return switch s {
			case SFixture(i): Plan.footing(map, on, map.fixtures[i].type, p.x, p.y);
			default: Plan.floor(map, on, p.x, p.y);
		}
		Floors.raise(map, t, floor(to) - floor(from));
		var now = storeyOf(s);
		message(now == to ? 'Moved to the ${Floors.name(map, to)}.' : 'The ${Floors.name(map, to)} has no room there, so it\'s with the ${Floors.name(map, now)}.');
		if (!showsSel(s)) sel = null;
	}

	/** The pictures that go where something goes: those on a prop. **/
	function picturesOn(s:Sel):Array<Int> {
		return switch s {
			case SProp(i): copied != null && copied.prop == i ? copied.pictures : Pictures.on(map, i);
			default: [];
		}
	}

	/**
		Ends a move from (x, y): lifts a flat picture that was moved over another, puts a window on whole meters, and
		keeps who stood on the floor there standing on it where it's higher or lower.
	**/
	function settle(s:Sel, x:Float, y:Float):Void switch s {
		case SPicture(i): Pictures.settle(map, map.decals[i]);
		case SFixture(i):
			var f = map.fixtures[i];
			if (onMeters(f.type)) {
				f.x = Math.round(f.x);
				f.y = Math.round(f.y);
			}
			if (f.type == "frontDrive") toFrontDoors(f);
			if (f.type != "window") Plan.restand(map, storey, f, x, y, f.type);
		case SGuest(i): Plan.restand(map, storey, map.guests[i], x, y);
		case SStart: Plan.restand(map, storey, map.start, x, y);
		default:
	}

	/** Windows and dumbwaiters fit the walls round them, so they go on whole meters. **/
	static inline function onMeters(type:String):Bool return type == "window" || type == "dumbwaiter";

	/** The front drive only goes with front doors, so it jumps to the nearest ones on the ground floor. **/
	function toFrontDoors(f:FixtureDef):Void {
		var best:Null<FixtureDef> = null, nearest = Math.POSITIVE_INFINITY;
		for (d in map.fixtures) if (d.type == "frontDoors" && (d.z == null || d.z == 0)) {
			var far = (d.x - f.x) * (d.x - f.x) + (d.y - f.y) * (d.y - f.y);
			if (far >= nearest) continue;
			nearest = far;
			best = d;
		}
		if (best == null) return;
		f.x = best.x;
		f.y = best.y;
	}

	function metersPicked(s:Sel):Bool return switch s {
		case SFixture(i): onMeters(map.fixtures[i].type);
		default: false;
	}

	/** Moves something, and the pictures `with` it by as much. **/
	function moveTo(s:Sel, x:Float, y:Float, ?with:Array<Int>):Void {
		var from = position(s);
		if (with != null) for (i in with) {
			var d = map.decals[i];
			d.x = round(d.x + x - from.x);
			d.y = round(d.y + y - from.y);
		}
		switch s {
			case SProp(i):
				var p = map.props[i], w = p.x1 - p.x0, h = p.y1 - p.y0;
				p.x0 = x;
				p.y0 = y;
				p.x1 = round(x + w);
				p.y1 = round(y + h);
			case SPicture(i):
				map.decals[i].x = x;
				map.decals[i].y = y;
			case SFixture(i):
				map.fixtures[i].x = x;
				map.fixtures[i].y = y;
			case SGuest(i):
				var g = map.guests[i];
				if (g.walkTo != null) g.walkTo = {x: round(g.walkTo.x + x - g.x), y: round(g.walkTo.y + y - g.y)};
				if (g.stops != null) for (s in g.stops) {
					s.x = round(s.x + x - g.x);
					s.y = round(s.y + y - g.y);
				}
				g.x = x;
				g.y = y;
			case SLight(i):
				map.lights[i].x = x;
				map.lights[i].y = y;
			case SLamp(i):
				map.chandeliers[i].x = x;
				map.chandeliers[i].y = y;
			case SStart:
				map.start.x = x;
				map.start.y = y;
		}
	}

	function hitTest(x:Float, y:Float):Null<Sel> {
		var r = Math.max(.35, 8 / zoom);
		inline function near(px:Float, py:Float) return (px - x) * (px - x) + (py - y) * (py - y) <= r * r;
		if (near(map.start.x, map.start.y) && Plan.showsStart(map, storey)) return SStart;
		var i = map.guests.length;
		while (i-- > 0) if (near(map.guests[i].x, map.guests[i].y) && showsGuest(map.guests[i])) return SGuest(i);
		i = map.chandeliers.length;
		while (i-- > 0) if (near(map.chandeliers[i].x, map.chandeliers[i].y) && shows(map.chandeliers[i].x, map.chandeliers[i].y, map.chandeliers[i].z)) return SLamp(i);
		i = map.lights.length;
		while (i-- > 0) if (near(map.lights[i].x, map.lights[i].y) && shows(map.lights[i].x, map.lights[i].y, map.lights[i].z)) return SLight(i);
		i = map.fixtures.length;
		while (i-- > 0) {
			var f = map.fixtures[i], o = Plan.outline(f);
			if (o != null && showsFixture(f) && x >= o.x0 && x <= o.x1 && y >= o.y0 && y <= o.y1) return SFixture(i);
		}
		var best = -1, bestArea = Math.POSITIVE_INFINITY;
		for (j in 0...map.props.length) {
			// Of two as big, the one already picked: a copy can land right on another prop, or in a wall.
			var p = map.props[j], picked = sel != null && Type.enumEq(sel, SProp(j));
			if (x >= p.x0 && x <= p.x1 && y >= p.y0 && y <= p.y1 && (picked || showsProp(p))) {
				var area = (p.x1 - p.x0) * (p.y1 - p.y0) - (picked ? .001 : 0);
				if (area < bestArea) {
					bestArea = area;
					best = j;
				}
			}
		}
		return best >= 0 ? SProp(best) : null;
	}

	/** The pictures under the mouse, the easiest to miss first: those on walls, then the smallest on the floor. **/
	function picturesAt(x:Float, y:Float):Array<Int> {
		if (map.decals == null) return [];
		var near = 7 / zoom;
		var found = [for (i in 0...map.decals.length) if (Pictures.distance(map.decals[i], x, y) <= near && showsPicture(map.decals[i])) i];
		function order(i:Int):Float {
			var d = map.decals[i];
			return d.flat == true ? 1000 + Math.abs(d.w * d.h) : Pictures.distance(d, x, y);
		}
		found.sort((a, b) -> Reflect.compare(order(a), order(b)));
		return found;
	}

	/** Everything a click could mean, first choice first. Pictures come after what they lie on, unless they're asked for. **/
	function underMouse(x:Float, y:Float, onlyPictures:Bool):Array<Sel> {
		var out = [for (i in picturesAt(x, y)) SPicture(i)], other = onlyPictures ? null : hitTest(x, y);
		if (other != null) out.unshift(other);
		return out;
	}

	/** How the manor uses a picture. What this map does with it may have been set by hand. **/
	function usualPicture(art:String):Usual {
		if (manor == null) manor = MapData.parse(haxe.Resource.getString("manor"));
		return Pictures.usual(manor, art);
	}

	/** A resize handle of the selected prop under the mouse. **/
	function cornerAt(sx:Float, sy:Float):Null<Drag> {
		switch sel {
			case SProp(i):
				var p = map.props[i];
				for (cx in 0...2) for (cy in 0...2) {
					// How far in from the corner. At most a quarter of the prop, so there's room to drag a small one.
					var inX = cx == 0 ? sx - screenX(p.x0) : screenX(p.x1) - sx, inY = cy == 0 ? screenY(p.y0) - sy : sy - screenY(p.y1);
					if (inX >= -6 && inY >= -6 && inX <= Math.min(6, (p.x1 - p.x0) * zoom / 4) && inY <= Math.min(6, (p.y1 - p.y0) * zoom / 4)) return Corner(i, cx, cy);
				}
			default:
		}
		return null;
	}

	function deleteSelection():Void {
		var s = sel;
		if (s == null || s == SStart) return;
		var gone = switch s {
			case SPicture(i): [i];
			default: picturesOn(s);
		}
		change(() -> {
			var i = gone.length;
			while (i-- > 0) map.decals.splice(gone[i], 1);
			if (map.decals != null && map.decals.length == 0) Reflect.deleteField(map, "decals");
			switch s {
				case SProp(i): map.props.splice(i, 1);
				case SFixture(i): map.fixtures.splice(i, 1);
				case SGuest(i): map.guests.splice(i, 1);
				case SLight(i): map.lights.splice(i, 1);
				case SLamp(i): map.chandeliers.splice(i, 1);
				default:
			}
		});
		if (s.match(SProp(_)) && gone.length > 0) message('Deleted the prop and the ${plural(gone.length, "picture")} on it.');
		sel = null;
		refreshSelection();
	}

	function duplicate():Void {
		var s = sel;
		if (s == null) return;
		change(() -> {
			var off = 1.0;
			switch s {
				case SProp(i):
					var pictures = Pictures.copyProp(map, i, picturesOn(s));
					copied = {prop: map.props.length - 1, pictures: pictures};
					sel = SProp(copied.prop);
				case SPicture(i):
					sel = SPicture(Pictures.copy(map, i));
				case SFixture(i):
					var f:FixtureDef = Reflect.copy(map.fixtures[i]);
					// A window's copy goes farther along the same wall.
					if (f.type != "window") f.x += off else if (GameTables.turns(HouseWindows.facing(f)) & 1 == 1) f.y += 3 else f.x += 3;
					map.fixtures.push(f);
					sel = SFixture(map.fixtures.length - 1);
				case SGuest(i):
					var g:GuestDef = Reflect.copy(map.guests[i]);
					g.x += off;
					g.walkTo = g.walkTo == null ? null : {x: g.walkTo.x + off, y: g.walkTo.y};
					if (g.stops != null) g.stops = [for (s in g.stops) {
						var stop:StopDef = Reflect.copy(s);
						stop.x += off;
						stop;
					}];
					map.guests.push(g);
					sel = SGuest(map.guests.length - 1);
				case SLight(i):
					var l:LightDef = Reflect.copy(map.lights[i]);
					l.x += off;
					map.lights.push(l);
					sel = SLight(map.lights.length - 1);
				case SLamp(i):
					var c:ChandelierDef = Reflect.copy(map.chandeliers[i]);
					c.x += off;
					map.chandeliers.push(c);
					sel = SLamp(map.chandeliers.length - 1);
				case SStart:
			}
		});
		refreshSelection();
	}

	// --- Side panel: selection ---

	function refreshSelection():Void {
		var box = doc.getElementById("selection");
		box.innerHTML = "";
		if (!selectionValid()) sel = null;
		if (copied != null && (sel == null || !Type.enumEq(sel, SProp(copied.prop)))) copied = null;
		switch sel {
			case null:
				if (tool == FixtureTool) {
					var s:SelectElement = cast doc.createElement("select");
					for (k in Fixtures.KINDS) addOption(s, k.label, k.type);
					s.value = fixtureType;
					s.onchange = _ -> {
						fixtureType = s.value;
						refreshSelection();
					};
					row(box, "Place", s);
					if (fixtureType == "gameTable") {
						var g:SelectElement = cast doc.createElement("select");
						for (t in GameTables.ALL) addOption(g, t.label, t.game);
						g.value = fixtureGame;
						g.onchange = _ -> fixtureGame = g.value;
						row(box, "Game", g);
					}
					hint(box, Fixtures.get(fixtureType).description);
				} else if (tool == PictureTool) {
					artPick(box, pictureArt, v -> pictureArt = v);
					hint(box, "Click a wall or the side of a prop to hang it there. Rugs, table tops and other floor pictures lie where you click. Esc brings you back here for another.");
				} else hint(box, "Nothing selected. Use the Select tool (V) to pick something on the plan.");
			case SProp(i):
				var p = map.props[i], shape = Lambda.find(MapData.KINDS, k -> k.kind == (p.kind == null ? "" : p.kind));
				hint(box, "Prop: a box, or a shape that fills one.");
				var kinds = [for (k in MapData.KINDS) k.kind], shapes = [for (k in MapData.KINDS) k.label];
				if (shape == null) {
					kinds.push(p.kind);
					shapes.push(p.kind + " (draws as a box)");
				}
				pick(box, "Shape", kinds, p.kind == null ? "" : p.kind, v -> {
					if (v == "") Reflect.deleteField(p, "kind") else p.kind = v;
					MapData.refit(p);
				}, shapes);
				if (shape != null && shape.kind != "") hint(box, shape.note);
				num(box, "West x", p.x0, v -> {
					p.x0 = v;
					MapData.refit(p);
				});
				num(box, "South y", p.y0, v -> p.y0 = v);
				num(box, "East x", p.x1, v -> {
					p.x1 = v;
					MapData.refit(p);
				});
				num(box, "North y", p.y1, v -> p.y1 = v);
				num(box, "Base (m)", p.baseZ == null ? 0 : p.baseZ, v -> p.baseZ = v);
				num(box, "Top (m)", p.height, v -> p.height = v);
				floorPick(box, sel);
				surface(box, shape == null || shape.top == null ? "Top texture" : shape.top, p.topTex, v -> p.topTex = v);
				surface(box, shape == null || shape.side == null ? "Side texture" : shape.side, p.sideTex, v -> p.sideTex = v);
				check(box, "Solid", p.solid != false, v -> p.solid = v);
				check(box, "Walk on top", p.walkable == true, v -> p.walkable = v);
				check(box, "Invisible", p.hidden == true, v -> p.hidden = v);
				var on = picturesOn(sel);
				if (on.length > 0) {
					var list:SelectElement = cast doc.createElement("select");
					addOption(list, plural(on.length, "picture") + "...", "");
					for (j in on) addOption(list, map.decals[j].art, Std.string(j));
					list.onchange = _ -> {
						sel = SPicture(Std.parseInt(list.value));
						refreshSelection();
						invalidate();
					};
					row(box, "On it", list);
					hint(box, "Pictures on a prop move, copy and delete with it. Resizing the prop leaves them where they are.");
				}
			case SPicture(i):
				var d = map.decals[i];
				hint(box, d.flat == true ? "Picture lying flat: a rug, a table top, markings." : "Picture on a wall or on the side of a prop.");
				artPick(box, d.art, v -> change(() -> {
					Pictures.swap(map, storey, d, v, usualPicture(d.art), usualPicture(v), snap);
					pictureArt = v;
				}));
				num(box, d.flat == true ? "Center x" : "Middle x", d.x, v -> d.x = v);
				num(box, d.flat == true ? "Center y" : "Middle y", d.y, v -> d.y = v);
				num(box, d.flat == true ? "Height (m)" : "Bottom (m)", d.z, v -> d.z = v);
				num(box, "Width (m)", d.w, v -> d.w = v);
				num(box, d.flat == true ? "Length (m)" : "Tall (m)", d.h, v -> d.h = v);
				num(box, "Facing (°)", d.facing, v -> d.facing = v, 15);
				floorPick(box, sel);
				check(box, "Lies flat", d.flat == true, v -> if (v) d.flat = true else Reflect.deleteField(d, "flat"));
				hint(box, "Facing: 0° east, 90° north, 180° west, 270° south. " + (d.flat == true ? "It's the way the picture's top points." : "It's the way the picture looks."));
				hint(box, "A negative width mirrors the picture. Keep it 0.01 m or more off what it's on, or the two will flicker.");
			case SFixture(i):
				var f = map.fixtures[i];
				var k = Fixtures.get(f.type);
				pick(box, "Fixture", [for (kk in Fixtures.KINDS) kk.type], f.type, v -> {
					f.type = v;
					if (v == "gameTable") {
						if (GameTables.get(f.game) == null) f.game = fixtureGame;
					} else {
						Reflect.deleteField(f, "game");
						if (v != "window") Reflect.deleteField(f, "facing");
					}
				}, [for (kk in Fixtures.KINDS) kk.label]);
				if (f.type == "gameTable") {
					pick(box, "Game", [for (t in GameTables.ALL) t.game], f.game, v -> f.game = v, [for (t in GameTables.ALL) t.label]);
					pick(box, "Guests' side", ["270", "0", "90", "180"], Std.string((GameTables.turns(f.facing) * 90 + 270) % 360),
						v -> f.facing = Std.parseFloat(v), ["South", "East", "North", "West"]);
				}
				if (f.type == "window") pick(box, "Room is to the", ["90", "0", "270", "180"], Std.string((GameTables.turns(f.facing) * 90 + 270) % 360),
					v -> f.facing = Std.parseFloat(v), ["North", "East", "South", "West"]);
				num(box, "Anchor x", f.x, v -> f.x = v);
				num(box, "Anchor y", f.y, v -> f.y = v);
				if (f.type != "window") {
					num(box, "Height (m)", Floors.foot(f), v -> Floors.stand(f, v));
					floorPick(box, sel);
				}
				if (k != null) hint(box, k.description);
			case SGuest(i):
				var g = map.guests[i];
				text(box, "Name", g.name, v -> g.name = v);
				pick(box, "Art", MapData.ARTS, g.art, v -> g.art = v);
				num(box, "x", g.x, v -> g.x = v);
				num(box, "y", g.y, v -> g.y = v);
				num(box, "Height (m)", Floors.foot(g), v -> Floors.stand(g, v));
				floorPick(box, sel);
				num(box, "Facing (°)", g.facing, v -> g.facing = v, 15);
				check(box, "Turns", g.turns == true, v -> {
					g.turns = v ? true : null;
					if (v) g.spins = null;
				});
				check(box, "Turns slowly", g.spins == true, v -> {
					g.spins = v ? true : null;
					if (v) g.turns = null;
				});
				check(box, "Walks", g.walkTo != null, v -> g.walkTo = v ? {x: g.x, y: g.y + 3} : null);
				if (g.walkTo != null) {
					num(box, "Walk to x", g.walkTo.x, v -> g.walkTo.x = v);
					num(box, "Walk to y", g.walkTo.y, v -> g.walkTo.y = v);
				}
				if (MapData.ROUNDS.indexOf(g.art) >= 0 || g.stops != null) rounds(box, g);
				hint(box, "Facing: 0° east, 90° north, 180° west, -90° south.");
				hint(box, "Turns: faces the player wherever they walk. Turns slowly: spins in place. Neither: always faces the way it's placed.");
			case SLight(i):
				var l = map.lights[i];
				num(box, "x", l.x, v -> l.x = v);
				num(box, "y", l.y, v -> l.y = v);
				num(box, "Height (m)", l.z, v -> l.z = v);
				num(box, "Radius (m)", l.radius, v -> l.radius = v, .5);
				num(box, "Power", l.power, v -> l.power = v, .5);
				floorPick(box, sel);
			case SLamp(i):
				var c = map.chandeliers[i];
				num(box, "x", c.x, v -> c.x = v);
				num(box, "y", c.y, v -> c.y = v);
				num(box, "Height (m)", c.z, v -> c.z = v);
				num(box, "Width (m)", c.width, v -> c.width = v);
				floorPick(box, sel);
				hint(box, "A decorative candle chandelier. Add a Light near it to light the room.");
			case SStart:
				hint(box, "Where the player begins.");
				num(box, "x", map.start.x, v -> map.start.x = v);
				num(box, "y", map.start.y, v -> map.start.y = v);
				num(box, "Height (m)", Floors.foot(map.start), v -> Floors.stand(map.start, v));
				num(box, "Facing (°)", map.start.facing, v -> map.start.facing = v, 15);
				floorPick(box, sel);
		}
	}

	function row(box:Element, label:String, input:Element):Void {
		var r = doc.createDivElement();
		r.className = "row";
		var l = doc.createLabelElement();
		l.textContent = label;
		r.appendChild(l);
		r.appendChild(input);
		box.appendChild(r);
	}

	/** The places a guest goes to, one after another. **/
	function rounds(box:Element, g:GuestDef):Void {
		check(box, "Goes on rounds", g.stops != null, v -> {
			if (v) {
				g.stops = [{x: g.x, y: g.y, facing: g.facing, seconds: 8}, {x: g.x, y: round(g.y + 3), facing: g.facing, seconds: 8}];
				g.walkTo = null;
				g.turns = null;
				g.spins = null;
			} else Reflect.deleteField(g, "stops");
		});
		if (g.stops == null) return;
		for (i => s in g.stops) {
			num(box, 'Stop ${i + 1} x', s.x, v -> s.x = v);
			num(box, "y", s.y, v -> s.y = v);
			num(box, "Facing (°)", s.facing, v -> s.facing = v, 15);
			num(box, "Stays (s)", s.seconds, v -> s.seconds = Math.max(0, v), 1);
			check(box, "Sits on a chair", s.sits == true, v -> if (v) s.sits = true else Reflect.deleteField(s, "sits"));
			if (g.stops.length > 1) action(box, 'Remove stop ${i + 1}', () -> g.stops.remove(s));
		}
		action(box, "Add a stop", () -> {
			var last = g.stops[g.stops.length - 1];
			g.stops.push({x: round(last.x + 2), y: last.y, facing: last.facing, seconds: 8});
		});
		hint(box, "They go from stop to stop in straight lines, over and over, and greet the player who comes near. A stop with a chair brings its own chair.");
	}

	/** A button that changes what's selected. **/
	function action(box:Element, label:String, go:Void->Void):Void {
		var b = doc.createButtonElement();
		b.textContent = label;
		b.onclick = _ -> {
			change(go);
			refreshSelection();
		};
		row(box, "", b);
	}

	function hint(box:Element, text:String):Void {
		var d = doc.createDivElement();
		d.className = "hint";
		d.textContent = text;
		box.appendChild(d);
	}

	function num(box:Element, label:String, value:Float, set:Float->Void, step = 0.05):Void number(box, label, value, v -> change(() -> set(v)), step);

	/** A number to type. `go` makes its own undo step. **/
	function number(box:Element, label:String, value:Float, go:Float->Void, step:Float):Void {
		var input = doc.createInputElement();
		input.type = "number";
		input.step = Std.string(step);
		input.value = Std.string(round(value));
		input.onchange = _ -> {
			var v = Std.parseFloat(input.value);
			if (!Math.isNaN(v)) go(v);
		};
		row(box, label, input);
	}

	function text(box:Element, label:String, value:String, set:String->Void):Void {
		var input = doc.createInputElement();
		input.type = "text";
		input.value = value;
		input.onchange = _ -> change(() -> set(input.value));
		row(box, label, input);
	}

	function check(box:Element, label:String, value:Bool, set:Bool->Void):Void {
		var input = doc.createInputElement();
		input.type = "checkbox";
		input.checked = value;
		input.onchange = _ -> {
			change(() -> set(input.checked));
			refreshSelection();
		};
		row(box, label, input);
	}

	function pick(box:Element, label:String, values:Array<String>, value:String, set:String->Void, ?labels:Array<String>):Void {
		var s:SelectElement = cast doc.createElement("select");
		for (i in 0...values.length) addOption(s, labels == null ? values[i] : labels[i], values[i]);
		if (values.indexOf(value) < 0) addOption(s, value + " (unknown)", value);
		s.value = value;
		s.onchange = _ -> {
			change(() -> set(s.value));
			refreshSelection();
		};
		row(box, label, s);
	}

	/** A pick from the surfaces the game draws. Only the walls of a room can be `open`. **/
	function surface(box:Element, label:String, value:String, set:String->Void, walls = false):Void {
		var values = [for (t in MapData.TEXTURES) if (MapData.OLD_TEXTURES.indexOf(t) < 0 && (walls || t != MapData.OPEN)) t];
		var labels = values.copy();
		// One that isn't offered still shows on a map that has it.
		if (values.indexOf(value) < 0 && MapData.TEXTURES.indexOf(value) >= 0) {
			values.push(value);
			labels.push(value + (value == MapData.OPEN ? " (only for walls)" : " (old name)"));
		}
		pick(box, label, values, value, set, labels);
	}

	/** A pick from the pictures the game has and the ones this map names. **/
	function artPick(box:Element, value:String, set:String->Void):Void {
		var s:SelectElement = cast doc.createElement("select"), names = Pictures.names(map);
		if (names.indexOf(value) < 0) names.push(value);
		for (n in names) addOption(s, n + (Pictures.exists(n) ? "" : " (not in the game)"), n);
		s.value = value;
		s.onchange = _ -> {
			set(s.value);
			refreshSelection();
		};
		row(box, "Picture", s);
	}

	static function plural(n:Int, thing:String):String return n + " " + thing + (n == 1 ? "" : "s");

	function addOption(s:SelectElement, label:String, value:String):Void {
		var o:js.html.OptionElement = cast doc.createElement("option");
		o.textContent = label;
		o.value = value;
		s.appendChild(o);
	}

	// --- Side panel: floors ---

	function showStorey(i:Int):Void {
		if (i != storey) sel = null;
		storey = i;
		refreshFloors();
		refreshRooms();
		refreshSelection();
		refreshProblems();
		updateStatus(worldX(mouseX), worldY(mouseY));
		invalidate();
	}

	/** Moves to the next floor up (1) or down (-1), if there is one. **/
	function stepFloor(way:Int):Void {
		var to = Floors.next(map, storey, way);
		if (to < 0) {
			message(way > 0 ? "This is the top floor. Add a floor above to build higher." : "This is the lowest floor. Add a floor below to dig deeper.");
			return;
		}
		showStorey(to);
		message('${Floors.name(map, storey)}.');
	}

	static function elevation(z:Float):String return (z > 0 ? "+" : z < 0 ? "−" : "") + Math.abs(round(z)) + " m";

	function refreshFloors():Void {
		var box = doc.getElementById("floors"), heights = Floors.heights(map);
		box.innerHTML = "";
		for (i in Floors.order(map)) {
			var r = doc.createDivElement();
			r.className = "room" + (i == storey ? " on" : "");
			r.innerHTML = '<span class="key">${Floors.number(map, i)}</span><span class="name">${StringTools.htmlEscape(Floors.name(map, i))}</span><small>${elevation(heights[i])}</small>';
			r.title = "Edit this floor (PageUp and PageDown move between floors)";
			r.onclick = _ -> showStorey(i);
			box.appendChild(r);
		}
		var buttons = doc.createDivElement();
		buttons.className = "row";
		for (b in [{label: "+ Floor above", f: () -> addFloor(true)}, {label: "+ Floor below", f: () -> addFloor(false)}, {label: "Delete floor", f: deleteFloor}]) {
			var e = doc.createButtonElement();
			e.textContent = b.label;
			e.onclick = _ -> b.f();
			if (b.label == "Delete floor") e.disabled = storey == 0;
			buttons.appendChild(e);
		}
		box.appendChild(buttons);
		if (storey > 0) {
			var s = map.storeys[storey - 1];
			text(box, "Name", s.name, v -> if (StringTools.trim(v) != "") s.name = StringTools.trim(v));
			number(box, "Elevation (m)", heights[storey], moveFloor, .1);
		}
		hint(box, storey == 0
			? "Floors stack over the same grid, as many as you like above and below, and share the room list. New ones start empty."
			: "A new elevation moves this floor's rooms and everything on it. Where the floor has no room it's wall, or open to a taller room of another floor (hatched).");
	}

	/** Adds a floor above the top one or below the lowest and switches to it. **/
	function addFloor(above:Bool):Void {
		var at = 0;
		change(() -> at = Floors.add(map, above));
		showStorey(at);
		message('Added ${Floors.name(map, at)} at ${elevation(Floors.height(map, at))}. Paint its rooms. Where it has none, taller rooms below stay open up to it.');
	}

	/** Deletes the floor in view and everything on it. **/
	function deleteFloor():Void {
		if (storey == 0) return;
		var gone = storey, name = Floors.name(map, gone), n = Floors.count(Floors.things(map, gone));
		if (!Browser.window.confirm('Delete $name' + (n > 0 ? ' and the ${plural(n, "thing")} on it' : "") + "? Its rooms stay in the room list. This can be undone.")) return;
		var next = Floors.next(map, gone, Floors.order(map).indexOf(gone) < Floors.order(map).indexOf(0) ? -1 : 1);
		change(() -> {
			Floors.remove(map, gone);
			madeOn.clear();
			sel = null;
			// The next one toward the ground floor.
			storey = next > gone ? next - 1 : next;
		});
		showStorey(storey);
		message('Deleted $name.');
	}

	function moveFloor(to:Float):Void {
		change(() -> Floors.move(map, storey, to));
		refreshRooms();
		refreshSelection();
		message('${Floors.name(map, storey)} is at ${elevation(Floors.height(map, storey))} now, with everything on it.');
	}

	/** A "Floor" choice for something placed, to move it to another floor. **/
	function floorPick(box:Element, s:Sel):Void {
		if (storeys() == 1) return;
		var all = Floors.order(map);
		pick(box, "Floor", [for (i in all) Std.string(i)], Std.string(storeyOf(s)), v -> moveToStorey(s, Std.parseInt(v)), [for (i in all) Floors.name(map, i)]);
		if (storey > 0) hint(box, "Heights are measured from the ground floor.");
	}

	// --- Side panel: rooms ---

	function roomColor(key:String):String {
		if (key == WALL) return "#2a2420";
		for (i in 0...map.sectors.length) if (map.sectors[i].key == key) return ROOM_COLORS[i % ROOM_COLORS.length];
		return "#ff00ff";
	}

	function refreshRooms():Void {
		refreshRoomList();
		refreshRoomEditor();
		click("addroom", addRoom);
		click("delroom", deleteRoom);
	}

	function refreshRoomList():Void {
		var box = doc.getElementById("rooms"), uses = Floors.uses(map);
		box.innerHTML = "";
		var entries = [{key: WALL, name: storey == 0 ? "Wall (solid)" : "No room (wall, or open)"}].concat([for (s in map.sectors) {key: s.key, name: s.name}]);
		for (e in entries) {
			// Rooms of other floors say which.
			var on = uses.get(e.key), away = storeys() > 1 && e.key != WALL && (on == null || on.indexOf(storey) < 0);
			var r = doc.createDivElement();
			r.className = "room" + (e.key == paintKey ? " on" : "") + (away ? " away" : "");
			r.innerHTML = '<span class="swatch" style="background:${roomColor(e.key)}"></span><span class="key">${StringTools.htmlEscape(e.key)}</span><span class="name">${StringTools.htmlEscape(e.name)}</span>'
				+ (away ? '<small>${on == null ? "not used" : StringTools.htmlEscape(floorNames(on))}</small>' : "");
			r.onclick = _ -> {
				paintKey = e.key;
				if (tool != Brush && tool != Rect && tool != Fill) setTool(Brush);
				refreshRooms();
			};
			box.appendChild(r);
		}
	}

	function floorNames(on:Array<Int>):String return [for (i in Floors.order(map)) if (on.indexOf(i) >= 0) Floors.name(map, i)].join(", ");

	function refreshRoomEditor():Void {
		var box = doc.getElementById("roomedit");
		box.innerHTML = "";
		var room = roomOf(paintKey);
		if (room == null) return;
		var others = Floors.uses(map).get(room.key), here = false;
		others = others == null ? [] : others;
		if (others.indexOf(storey) >= 0) {
			here = true;
			others = others.filter(i -> i != storey);
		}
		// Changes the room for the floor in view. One it shares with other floors becomes its own first.
		function set(how:SectorDef->Void) {
			var mine = Floors.own(map, room.key, storey);
			how(mine);
			if (mine == room) return;
			paintKey = mine.key;
			message('This floor has its own "${mine.name}" now (key ${mine.key}). The one on ${floorNames(others)} stays as it was.');
			Browser.window.setTimeout(refreshRooms, 0);
		}
		text(box, "Key", room.key, v -> renameKey(room, v));
		var secret = secretOf(room.key);
		text(box, "Name", room.name, v -> {
			set(s -> s.name = v);
			if (secret != null) secret.name = v;
		});
		if (secret != null) {
			pick(box, "What's in it", [for (t in SecretRooms.TYPES) t.id], secret.type, v -> secret.type = v, [for (t in SecretRooms.TYPES) t.label]);
			num(box, "Its wall, x from", secret.wall.x0, v -> secret.wall.x0 = Math.round(v), 1);
			num(box, "x to", secret.wall.x1, v -> secret.wall.x1 = Math.round(v), 1);
			num(box, "y from", secret.wall.y0, v -> secret.wall.y0 = Math.round(v), 1);
			num(box, "y to", secret.wall.y1, v -> secret.wall.y1 = Math.round(v), 1);
			hint(box, "A secret room. What's in it brings its own surfaces, lights and furniture, so the surfaces and the shade below don't show in the game. Its wall is glass or solid: see the map panel.");
		}
		num(box, "Floor (m)", room.floorZ, v -> set(s -> {
			s.floorZ = v;
			if (!here && others.length == 0) madeOn.set(s.key, storey);
		}), .1);
		num(box, "Ceiling (m)", room.ceilZ, v -> set(s -> s.ceilZ = v), .1);
		surface(box, "Floor", room.floorTex, v -> set(s -> s.floorTex = v));
		surface(box, "Ceiling", room.ceilTex, v -> set(s -> s.ceilTex = v));
		surface(box, "Walls", room.wallTex, v -> set(s -> s.wallTex = v), true);
		surface(box, "Upper walls", room.upperTex, v -> set(s -> s.upperTex = v), true);
		num(box, "Shade (0-31)", room.shade, v -> set(s -> s.shade = Math.max(0, Math.min(31, v))), 1);
		hint(box, "Shade darkens the whole room: 0 is brightest. Walls above 3 m use the upper texture. Heights are measured from the ground floor.");
		if (others.length > 0) hint(box, here ? 'Also on ${floorNames(others)}. Changing it here gives this floor a room of its own.'
			: 'On ${floorNames(others)}. Painting with it here makes a copy at this floor\'s height.');
	}

	/** What makes a room a secret one, or null for the others. **/
	function secretOf(key:String):Null<SecretRoomDef>
		return map.secretRooms == null ? null : Lambda.find(map.secretRooms, s -> s.key == key);

	function renameKey(room:SectorDef, v:String):Void {
		if (v.length != 1 || v == WALL) {
			message("A room's key is a single character other than #.", true);
			return;
		}
		for (s in map.sectors) if (s != room && s.key == v) {
			message('Another room already uses "$v".', true);
			return;
		}
		var old = room.key;
		eachPlan(rows -> [for (r in rows) r.split(old).join(v)]);
		if (madeOn.exists(old)) madeOn.set(v, madeOn.get(old));
		madeOn.remove(old);
		var secret = secretOf(old);
		if (secret != null) secret.key = v;
		room.key = v;
		paintKey = v;
		refreshRooms();
	}

	/** Adds a room at the height of the floor in view. **/
	function addRoom():Void {
		var k = Floors.freeKey(map), z = Floors.height(map, storey);
		change(() -> map.sectors.push({key: k, name: 'Room ${map.sectors.length + 1}', floorZ: z, ceilZ: round(z + 3.5), floorTex: "parquet", ceilTex: "coffer",
			wallTex: "damask", upperTex: "damaskUpper", shade: 8}));
		madeOn.set(k, storey);
		paintKey = k;
		setTool(Brush);
		refreshRooms();
	}

	function deleteRoom():Void {
		var idx = -1;
		for (i in 0...map.sectors.length) if (map.sectors[i].key == paintKey) idx = i;
		if (idx < 0) return;
		var s = map.sectors[idx];
		if (!Browser.window.confirm('Delete the room "${s.name}"? Its cells become wall' + (storeys() > 1 ? ", on every floor." : "."))) return;
		change(() -> {
			eachPlan(rows -> [for (r in rows) r.split(s.key).join(WALL)]);
			map.sectors.splice(idx, 1);
			if (map.secretRooms != null) map.secretRooms = map.secretRooms.filter(r -> r.key != s.key);
		});
		paintKey = WALL;
		refreshRooms();
	}

	// --- Side panel: map ---

	function refreshMapPanel():Void {
		var box = doc.getElementById("mapedit");
		box.innerHTML = "";
		text(box, "Name", map.name, v -> map.name = StringTools.trim(v));
		if (map.secretRooms != null && map.secretRooms.length > 0) {
			pick(box, "Secret walls", [SecretRooms.CLEAR, SecretRooms.SOLID], map.secretWalls == null ? SecretRooms.SOLID : map.secretWalls, v -> map.secretWalls = v,
				["Glass, for testing", "Solid, for players"]);
			hint(box, "Glass shows the secret rooms and lets anyone walk in through it. Solid hides them.");
		}
		var w = doc.createInputElement(), h = doc.createInputElement();
		for (i in [w, h]) {
			i.type = "number";
			i.min = "3";
			i.max = Std.string(MapData.MAX_SIZE);
		}
		w.value = Std.string(width());
		h.value = Std.string(height());
		var size = doc.createDivElement();
		size.className = "row";
		var l = doc.createLabelElement();
		l.textContent = "Size (m)";
		size.appendChild(l);
		size.appendChild(w);
		size.appendChild(doc.createTextNode("×"));
		size.appendChild(h);
		var b = doc.createButtonElement();
		b.textContent = "Resize";
		b.onclick = _ -> resize(Std.parseInt(w.value), Std.parseInt(h.value));
		size.appendChild(b);
		box.appendChild(size);
		hint(box, "The map grows and shrinks at its north and east edges, on every floor, so nothing already placed moves.");
		hint(box, '${plural(storeys(), "floor")} · ${map.sectors.length} rooms · ${map.props.length} props · ${map.decals == null ? 0 : map.decals.length} pictures · ${map.fixtures.length} fixtures · ${map.guests.length} guests · ${map.lights.length} lights');
	}

	function resize(w:Null<Int>, h:Null<Int>):Void {
		if (w == null || h == null || w < 3 || h < 3 || w > MapData.MAX_SIZE || h > MapData.MAX_SIZE) {
			message('Sizes run from 3 to ${MapData.MAX_SIZE} m.', true);
			return;
		}
		var lost = false;
		for (i in 0...storeys()) for (cy in 0...height()) for (c in 0...width())
			if ((c >= w || cy >= h) && keyOn(i, c, cy) != WALL) lost = true;
		if (lost && !Browser.window.confirm("Shrinking cuts off painted rooms along the north or east edge. Continue?")) return;
		// Rows are listed north first; keep the south rows so y coordinates don't change.
		change(() -> eachPlan(old -> [for (i in 0...h) {
			var cy = h - 1 - i;
			var src = cy < old.length ? old[old.length - 1 - cy] : "";
			src.length >= w ? src.substr(0, w) : src + StringTools.rpad("", WALL, w - src.length);
		}]));
		refreshMapPanel();
	}

	// --- Problems ---

	function checked():Array<Problem>
		return try MapData.check(map, Pictures.FILES) catch (e:Dynamic) [{error: true, message: 'The map can\'t be built: $e'}];

	function scheduleCheck():Void {
		if (checkTimer >= 0) Browser.window.clearTimeout(checkTimer);
		checkTimer = Browser.window.setTimeout(() -> {
			checkTimer = -1;
			problems = checked();
			refreshProblems();
			invalidate();
		}, 250);
	}

	function refreshProblems():Void {
		var box = doc.getElementById("problems");
		box.innerHTML = "";
		if (problems.length == 0) {
			var ok = doc.createDivElement();
			ok.className = "hint";
			ok.style.color = "var(--good)";
			ok.textContent = "No problems. This map can be played.";
			box.appendChild(ok);
			return;
		}
		for (p in problems) {
			var d = doc.createDivElement();
			d.className = "problem" + (p.error ? "" : " warn");
			var on = storeyOfProblem(p);
			d.textContent = (p.error ? "" : "Warning: ") + p.message + (on != storey ? '  (${Floors.name(map, on)})' : "");
			if (p.x != null) {
				d.title = "Show on the plan";
				d.onclick = _ -> {
					showStorey(on);
					viewX = p.x;
					viewY = p.y;
					zoom = Math.max(zoom, 24);
					invalidate();
				};
			}
			box.appendChild(d);
		}
	}

	/** The floor a problem is on. One without a place counts as here. **/
	function storeyOfProblem(p:Problem):Int {
		if (p.x == null) return storey;
		if (p.storey != null) return p.storey < storeys() ? p.storey : 0;
		if (storeys() == 1) return 0;
		// The check only knows floors by their rooms. What stands in a wall is on the floor the plan shows it on.
		var all = [SStart].concat([for (i in 0...map.guests.length) SGuest(i)]).concat([for (i in 0...map.fixtures.length) SFixture(i)])
			.concat([for (i in 0...map.props.length) SProp(i)]);
		var on = [for (s in all) if (position(s).x == p.x && position(s).y == p.y) storeyOf(s)];
		return on.length == 0 || on.indexOf(0) >= 0 ? 0 : on[0];
	}

	// --- View ---

	inline function screenX(x:Float):Float return (x - viewX) * zoom + canvas.clientWidth / 2;

	inline function screenY(y:Float):Float return (viewY - y) * zoom + canvas.clientHeight / 2;

	inline function worldX(sx:Float):Float return (sx - canvas.clientWidth / 2) / zoom + viewX;

	inline function worldY(sy:Float):Float return viewY - (sy - canvas.clientHeight / 2) / zoom;

	function snapped(v:Float):Float return Plan.snapped(v, snap);

	static inline function round(v:Float):Float return Plan.round(v);

	function fit():Void {
		var cw = Math.max(200, canvas.clientWidth), ch = Math.max(200, canvas.clientHeight);
		viewX = width() / 2;
		viewY = height() / 2;
		zoom = Math.max(3, Math.min(60, Math.min(cw / (width() + 2), ch / (height() + 2))));
	}

	function updateStatus(x:Float, y:Float):Void {
		var cx = Math.floor(x), cy = Math.floor(y);
		var key = cellKey(cx, cy);
		var room = roomOf(key), through = opening(cx, cy, Floors.height(map, storey));
		var place = room != null ? room.name : key != WALL ? "?" : through == null ? "wall" : 'open to ${through.name}';
		doc.getElementById("cursor").textContent = '${Floors.name(map, storey)}  ·  x ${Math.round(x * 100) / 100}  y ${Math.round(y * 100) / 100}  ·  cell ${cx}, ${cy}  ·  $place';
		doc.getElementById("zoom").textContent = '${Math.round(zoom)} px/m';
	}

	/** The room of another floor that fills a cell where the storey in view has none: a hall that rises past it, or a stairwell. **/
	function opening(cx:Int, cy:Int, floor:Float):Null<SectorDef> {
		if (storeys() == 1 || cellKey(cx, cy) != WALL) return null;
		var on = Plan.holding(map, cx + .5, cy + .5, floor + .3);
		return on < 0 ? null : Plan.room(map, on, cx + .5, cy + .5);
	}

	/** The floor to line the one in view up with: the next one down, or up from the lowest. **/
	function guide():Int {
		var below = Floors.next(map, storey, -1);
		return below < 0 ? Floors.next(map, storey, 1) : below;
	}

	function invalidate():Void {
		if (drawQueued) return;
		drawQueued = true;
		Browser.window.requestAnimationFrame(_ -> {
			drawQueued = false;
			draw();
		});
	}

	function draw():Void {
		var dpr = Browser.window.devicePixelRatio;
		var cw = canvas.clientWidth, ch = canvas.clientHeight;
		if (fitPending && cw > 0 && ch > 0) {
			fitPending = false;
			fit();
		}
		if (canvas.width != Std.int(cw * dpr) || canvas.height != Std.int(ch * dpr)) {
			canvas.width = Std.int(cw * dpr);
			canvas.height = Std.int(ch * dpr);
		}
		ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
		ctx.fillStyle = "#0a0d18";
		ctx.fillRect(0, 0, cw, ch);

		// Cells. The next floor shows faintly, to line this one up with.
		var guide = guide(), floor = Floors.height(map, storey);
		var x0 = Std.int(Math.max(0, Math.floor(worldX(0)))), x1 = Std.int(Math.min(width() - 1, Math.floor(worldX(cw))));
		var y0 = Std.int(Math.max(0, Math.floor(worldY(ch)))), y1 = Std.int(Math.min(height() - 1, Math.floor(worldY(0))));
		for (cy in y0...y1 + 1) for (cx in x0...x1 + 1) {
			var key = cellKey(cx, cy), through = opening(cx, cy, floor);
			var sx = Math.floor(screenX(cx)), sy = Math.floor(screenY(cy + 1)), size = Math.ceil(zoom) + 1;
			ctx.fillStyle = through != null ? "#0e1830" : key == WALL && guide >= 0 && keyOn(guide, cx, cy) != WALL ? "#3a322c" : roomColor(key);
			ctx.fillRect(sx, sy, size, size);
			if (through == null) continue;
			// Open to another floor's room: show it through, dimmed and hatched.
			ctx.globalAlpha = .38;
			ctx.fillStyle = roomColor(through.key);
			ctx.fillRect(sx, sy, size, size);
			ctx.globalAlpha = 1;
			if (zoom < 7) continue;
			ctx.strokeStyle = "rgba(160,190,255,.22)";
			ctx.lineWidth = 1;
			line(sx, sy + size, sx + size, sy);
		}
		if (guide >= 0 && zoom >= 5) {
			ctx.strokeStyle = "rgba(160,190,255,.28)";
			ctx.lineWidth = 1;
			ctx.setLineDash([3, 3]);
			for (cy in y0...y1 + 1) for (cx in x0...x1 + 1) {
				var k = keyOn(guide, cx, cy);
				if (k != keyOn(guide, cx + 1, cy)) line(screenX(cx + 1), screenY(cy), screenX(cx + 1), screenY(cy + 1));
				if (k != keyOn(guide, cx, cy + 1)) line(screenX(cx), screenY(cy + 1), screenX(cx + 1), screenY(cy + 1));
			}
			ctx.setLineDash([]);
		}
		// Room edges and the grid.
		if (zoom >= 7) {
			ctx.lineWidth = 1;
			for (cx in x0...x1 + 2) {
				ctx.strokeStyle = cx % 5 == 0 ? "rgba(255,255,255,.12)" : "rgba(255,255,255,.05)";
				line(screenX(cx), screenY(y0), screenX(cx), screenY(y1 + 1));
			}
			for (cy in y0...y1 + 2) {
				ctx.strokeStyle = cy % 5 == 0 ? "rgba(255,255,255,.12)" : "rgba(255,255,255,.05)";
				line(screenX(x0), screenY(cy), screenX(x1 + 1), screenY(cy));
			}
		}
		ctx.strokeStyle = "rgba(244,219,165,.55)";
		ctx.lineWidth = 1.5;
		for (cy in y0...y1 + 1) for (cx in x0...x1 + 1) {
			var k = cellKey(cx, cy);
			if (k != cellKey(cx + 1, cy)) line(screenX(cx + 1), screenY(cy), screenX(cx + 1), screenY(cy + 1));
			if (k != cellKey(cx, cy + 1)) line(screenX(cx), screenY(cy + 1), screenX(cx + 1), screenY(cy + 1));
		}
		// The secret rooms' walls.
		if (map.secretRooms != null) for (s in map.secretRooms) if (MapData.secretStorey(map, s) == storey) {
			ctx.strokeStyle = "rgba(120,200,255,.9)";
			ctx.lineWidth = 3;
			ctx.strokeRect(screenX(s.wall.x0), screenY(s.wall.y1), (s.wall.x1 - s.wall.x0) * zoom, (s.wall.y1 - s.wall.y0) * zoom);
		}
		// Room names at each room's middle.
		if (zoom >= 8) {
			ctx.font = "12px Segoe UI, sans-serif";
			ctx.textAlign = "center";
			for (s in map.sectors) {
				var sx = 0.0, sy = 0.0, n = 0;
				var rows = Plan.rows(map, storey);
				for (r in 0...height()) for (c in 0...width()) if (rows[r].charAt(c) == s.key) {
					sx += c + .5;
					sy += height() - r - .5;
					n++;
				}
				if (n == 0) continue;
				ctx.fillStyle = "rgba(239,230,210,.45)";
				ctx.fillText(s.name, screenX(sx / n), screenY(sy / n));
			}
		}

		// Props.
		for (i in 0...map.props.length) {
			var p = map.props[i];
			if (!showsProp(p)) continue;
			var rx = screenX(p.x0), ry = screenY(p.y1), rw = (p.x1 - p.x0) * zoom, rh = (p.y1 - p.y0) * zoom;
			ctx.fillStyle = SurfaceColors.css(p.topTex, p.hidden == true ? .12 : p.solid == false ? .45 : .8);
			ctx.fillRect(rx, ry, rw, rh);
			ctx.strokeStyle = p.walkable == true ? "#c8e0ff" : "rgba(0,0,0,.6)";
			ctx.lineWidth = 1;
			ctx.setLineDash(p.hidden == true ? [3, 3] : []);
			ctx.strokeRect(rx + .5, ry + .5, rw, rh);
			ctx.setLineDash([]);
		}
		// Pictures.
		if (map.decals != null) for (d in map.decals) if (showsPicture(d)) {
			// A dark edge keeps them clear of pale props.
			ctx.lineWidth = zoom >= 12 ? 4 : 2;
			picture(d, "rgba(0,0,0,.5)");
			ctx.lineWidth = zoom >= 12 ? 2 : 1;
			picture(d, PICTURE_COLOR);
		}
		// Fixtures.
		for (f in map.fixtures) {
			var o = Plan.outline(f);
			if (o == null || !showsFixture(f)) continue;
			ctx.strokeStyle = "#f4dba5";
			ctx.fillStyle = "rgba(200,163,94,.18)";
			ctx.lineWidth = 1.5;
			ctx.setLineDash([5, 3]);
			if (o.round) {
				ctx.beginPath();
				ctx.arc(screenX(f.x), screenY(f.y), (o.x1 - f.x) * zoom, 0, Math.PI * 2);
				ctx.fill();
				ctx.stroke();
			} else {
				ctx.fillRect(screenX(o.x0), screenY(o.y1), (o.x1 - o.x0) * zoom, (o.y1 - o.y0) * zoom);
				ctx.strokeRect(screenX(o.x0), screenY(o.y1), (o.x1 - o.x0) * zoom, (o.y1 - o.y0) * zoom);
			}
			ctx.setLineDash([]);
			dot(f.x, f.y, 3, "#f4dba5");
			if (zoom >= 6) label(o.label, f.x, o.round ? f.y : (o.y0 + o.y1) / 2, "#f4dba5");
		}
		// Lights, chandeliers, guests, start.
		for (l in map.lights) if (shows(l.x, l.y, l.z)) {
			ctx.strokeStyle = "rgba(255,220,120,.25)";
			ctx.setLineDash([2, 4]);
			ctx.beginPath();
			ctx.arc(screenX(l.x), screenY(l.y), l.radius * zoom, 0, Math.PI * 2);
			ctx.stroke();
			ctx.setLineDash([]);
			dot(l.x, l.y, 5, "#ffe08a");
		}
		for (c in map.chandeliers) if (shows(c.x, c.y, c.z)) {
			ctx.fillStyle = "#e8c070";
			ctx.save();
			ctx.translate(screenX(c.x), screenY(c.y));
			ctx.rotate(Math.PI / 4);
			ctx.fillRect(-5, -5, 10, 10);
			ctx.restore();
		}
		for (g in map.guests) if (showsGuest(g)) {
			if (g.walkTo != null) {
				ctx.strokeStyle = "rgba(168,224,160,.6)";
				ctx.setLineDash([4, 3]);
				line(screenX(g.x), screenY(g.y), screenX(g.walkTo.x), screenY(g.walkTo.y));
				ctx.setLineDash([]);
			}
			if (g.stops != null) {
				ctx.strokeStyle = "rgba(168,224,160,.6)";
				ctx.setLineDash([4, 3]);
				for (i => s in g.stops) {
					var from = GuestRounds.spot(s), to = GuestRounds.spot(g.stops[(i + 1) % g.stops.length]);
					line(screenX(from.x), screenY(from.y), screenX(to.x), screenY(to.y));
					if (s.sits == true) ctx.strokeRect(screenX(s.x) - .3 * zoom, screenY(s.y) - .3 * zoom, .6 * zoom, .6 * zoom);
				}
				ctx.setLineDash([]);
			}
			arrow(g.x, g.y, g.facing, g.art == "hooded_keeper" ? "#b0a0e0" : "#a8e0a0");
			if (zoom >= 26) label(g.name, g.x, g.y - .55, "rgba(239,230,210,.8)");
		}
		if (Plan.showsStart(map, storey)) arrow(map.start.x, map.start.y, map.start.facing, "#f4dba5", true);

		// Problems with a place.
		for (p in problems) if (p.x != null && storeyOfProblem(p) == storey) {
			ctx.strokeStyle = p.error ? "#f09080" : "#e8c070";
			ctx.lineWidth = 2;
			var sx = screenX(p.x), sy = screenY(p.y);
			line(sx - 6, sy - 6, sx + 6, sy + 6);
			line(sx - 6, sy + 6, sx + 6, sy - 6);
		}

		// Selection.
		if (sel != null && selectionValid()) {
			ctx.strokeStyle = "#ffffff";
			ctx.lineWidth = 1.5;
			switch sel {
				case SProp(i):
					var p = map.props[i];
					ctx.strokeRect(screenX(p.x0) - 2, screenY(p.y1) - 2, (p.x1 - p.x0) * zoom + 4, (p.y1 - p.y0) * zoom + 4);
					ctx.fillStyle = "#ffffff";
					for (cx in [p.x0, p.x1]) for (cy in [p.y0, p.y1]) ctx.fillRect(screenX(cx) - 4, screenY(cy) - 4, 8, 8);
				case SPicture(i):
					ctx.lineWidth = 3;
					picture(map.decals[i], "#ffffff", true);
				case SFixture(i):
					var o = Plan.outline(map.fixtures[i]);
					if (o != null) ctx.strokeRect(screenX(o.x0) - 3, screenY(o.y1) - 3, (o.x1 - o.x0) * zoom + 6, (o.y1 - o.y0) * zoom + 6);
				default:
					var p = position(sel);
					ctx.beginPath();
					ctx.arc(screenX(p.x), screenY(p.y), 11, 0, Math.PI * 2);
					ctx.stroke();
			}
		}

		// Drag previews.
		switch drag {
			case CellRect(ax, ay, bx, by):
				ctx.strokeStyle = "#ffffff";
				ctx.setLineDash([4, 3]);
				var lx = Math.min(ax, bx), hx = Math.max(ax, bx) + 1, ly = Math.min(ay, by), hy = Math.max(ay, by) + 1;
				ctx.strokeRect(screenX(lx), screenY(hy), (hx - lx) * zoom, (hy - ly) * zoom);
				ctx.setLineDash([]);
			case NewProp(ax, ay, bx, by):
				ctx.strokeStyle = "#ffffff";
				ctx.setLineDash([4, 3]);
				ctx.strokeRect(screenX(Math.min(ax, bx)), screenY(Math.max(ay, by)), Math.abs(bx - ax) * zoom, Math.abs(by - ay) * zoom);
				ctx.setLineDash([]);
			default:
		}
		// North marker.
		ctx.fillStyle = "rgba(239,230,210,.6)";
		ctx.font = "11px Segoe UI, sans-serif";
		ctx.textAlign = "left";
		ctx.fillText("N ↑   " + Floors.name(map, storey) + (storey == 0 ? "" : '  ·  ${elevation(Floors.height(map, storey))}'), 10, 18);
	}

	function line(ax:Float, ay:Float, bx:Float, by:Float):Void {
		ctx.beginPath();
		ctx.moveTo(ax, ay);
		ctx.lineTo(bx, by);
		ctx.stroke();
	}

	/** A wall picture as a line with a tick on the side it faces, or a floor picture as its outline (with a tick to its top once picked). **/
	function picture(d:DecalDef, color:String, picked = false):Void {
		ctx.strokeStyle = color;
		var c = Pictures.corners(d), n = Pictures.direction(d);
		if (d.flat == true) {
			ctx.beginPath();
			for (i in 0...4) if (i == 0) ctx.moveTo(screenX(c[i].x), screenY(c[i].y)) else ctx.lineTo(screenX(c[i].x), screenY(c[i].y));
			ctx.closePath();
			ctx.stroke();
		} else line(screenX(c[0].x), screenY(c[0].y), screenX(c[1].x), screenY(c[1].y));
		if (d.flat == true && !picked) return;
		var from = d.flat == true ? Math.abs(d.h) / 2 : 0, sx = screenX(d.x + n.x * from), sy = screenY(d.y + n.y * from);
		var long = picked ? 10 : Math.min(7, .35 * zoom);
		line(sx, sy, sx + n.x * long, sy - n.y * long);
	}

	function dot(x:Float, y:Float, r:Float, color:String):Void {
		ctx.fillStyle = color;
		ctx.beginPath();
		ctx.arc(screenX(x), screenY(y), r, 0, Math.PI * 2);
		ctx.fill();
	}

	function label(text:String, x:Float, y:Float, color:String):Void {
		ctx.font = "11px Segoe UI, sans-serif";
		ctx.textAlign = "center";
		ctx.fillStyle = "rgba(0,0,0,.7)";
		ctx.fillText(text, screenX(x) + 1, screenY(y) + 4);
		ctx.fillStyle = color;
		ctx.fillText(text, screenX(x), screenY(y) + 3);
	}

	/** A body circle with a facing pointer; the start point is drawn as a bold arrow. **/
	function arrow(x:Float, y:Float, facingDeg:Float, color:String, bold = false):Void {
		var a = facingDeg * Math.PI / 180;
		var sx = screenX(x), sy = screenY(y);
		var r = Math.max(5, .25 * zoom);
		ctx.fillStyle = color;
		ctx.strokeStyle = "rgba(0,0,0,.7)";
		ctx.lineWidth = 1;
		ctx.beginPath();
		if (bold) {
			var len = Math.max(12, .6 * zoom);
			ctx.moveTo(sx + Math.cos(a) * len, sy - Math.sin(a) * len);
			ctx.lineTo(sx + Math.cos(a + 2.5) * len * .6, sy - Math.sin(a + 2.5) * len * .6);
			ctx.lineTo(sx + Math.cos(a - 2.5) * len * .6, sy - Math.sin(a - 2.5) * len * .6);
			ctx.closePath();
		} else ctx.arc(sx, sy, r, 0, Math.PI * 2);
		ctx.fill();
		ctx.stroke();
		if (!bold) {
			ctx.strokeStyle = color;
			ctx.lineWidth = 2;
			line(sx, sy, sx + Math.cos(a) * r * 1.9, sy - Math.sin(a) * r * 1.9);
		}
	}
}
