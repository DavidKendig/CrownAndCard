// SPDX-License-Identifier: AGPL-3.0-or-later
package ui;

import utest.Assert;

/** The painted tables under the seated games. Screens can't open without a window, so this reads their code. **/
class TabletopTest extends utest.Test {
	#if sys
	static inline final UI = "src/ui/";
	static inline final ART = "res/tabletops/";

	/** The tabletops one screen asks for: its own `TableSurface`, or the name it hands to `CardGameScreen`. **/
	static function tabletops(screen:String):Array<String> {
		var found = [], quoted = ~/"([a-z0-9-]+)"/g;
		for (line in sys.io.File.getContent(UI + screen + ".hx").split("\n")) {
			if (line.indexOf("new TableSurface(") < 0 && line.indexOf("super(parent, faces,") < 0) continue;
			quoted.map(line, r -> {
				found.push(r.matched(1));
				r.matched(0);
			});
		}
		return found;
	}

	/** The screens the card table's menu opens. **/
	static function seated():Array<String> {
		var found = [];
		~/new (\w+)\(gameLayer/g.map(sys.io.File.getContent(UI + "CardTableUI.hx"), r -> {
			if (found.indexOf(r.matched(1)) < 0) found.push(r.matched(1));
			r.matched(0);
		});
		return found;
	}

	function testEveryGameHasItsOwnPaintedTable() {
		var screens = seated(), owner = new Map<String, String>();
		Assert.isTrue(screens.length > 15, 'only found ${screens.length} games');
		for (screen in screens) {
			// Blackjack's felt carries its betting layout, so it lies with the materials.
			if (screen == "BlackjackTableUI") continue;
			var names = tabletops(screen);
			Assert.isTrue(names.length > 0, '$screen has no painted table');
			for (name in names) {
				Assert.isFalse(owner.exists(name), '$screen borrows the $name table from ${owner.get(name)}');
				owner.set(name, screen);
			}
		}
		// The salon's cocktail tables stand in the world; nobody sits down at one.
		owner.set("salon-round", "world.SalonArt");
		// And no picture is left without a use.
		for (file in sys.FileSystem.readDirectory(ART)) if (StringTools.endsWith(file, ".png"))
			Assert.isTrue(owner.exists(file.substr(0, file.length - 4)), 'no game uses $file');
	}

	/** Every table and machine in the manor opens a game that's been written, and every game has a table. **/
	function testEveryStationCanBePlayed() {
		var source = sys.io.File.getContent(UI + "CardTableUI.hx"), games = [], seats = [];
		function quoted(what:EReg, into:Array<String>) what.map(source, r -> {
			into.push(r.matched(1));
			r.matched(0);
		});
		quoted(~/{name: "([^"]+)"/g, games);
		quoted(~/case "([^"]+)":\s+(?:screen\(|var )/g, seats);
		games.remove("Stand up");
		for (s in world.GameTables.ALL) Assert.isTrue(games.indexOf(s.play) >= 0, '${s.label} opens ${s.play}, which is not in the menu');
		for (g in games) {
			Assert.isTrue(seats.indexOf(g) >= 0, '$g has no screen');
			Assert.isTrue(Lambda.exists(world.GameTables.ALL, s -> s.play == g), '$g has no table');
		}
	}

	/** Pictures are drawn a grid unit to a pixel (ui.TableSurface), so any other size would blur or drop rows. **/
	function testTabletopsFillTheScreen() {
		for (screen in seated().concat(["NetPokerUI"])) for (name in tabletops(screen)) {
			var path = ART + name + ".png";
			if (!sys.FileSystem.exists(path)) {
				Assert.fail('$screen has no picture $path');
				continue;
			}
			// A PNG's size stands at bytes 16 to 23, high byte first.
			var file = sys.io.File.read(path);
			file.bigEndian = true;
			file.seek(16, SeekBegin);
			Assert.equals(640, file.readInt32(), '$name is not 640 wide');
			Assert.equals(360, file.readInt32(), '$name is not 360 high');
			file.close();
		}
	}
	#else
	function testNothingToReadHere() Assert.pass();
	#end
}
