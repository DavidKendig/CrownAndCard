// SPDX-License-Identifier: AGPL-3.0-or-later
package core;

import world.MapData;

/**
	Finds the map to play (§13.6): the built-in manor, or a custom map made in
	Haxen, which the launcher keeps in %LOCALAPPDATA%\CrownAndCard\maps.
**/
class MapSource {
	public static function builtIn(name = "manor"):MapFile {
		var map = MapData.parse(hxd.Res.load('maps/$name.json').toText());
		if (name == "manor") world.ManorGuests.assign(map.guests, rng.ChaChaRng.fromEntropy());
		return map;
	}

	/** Loads `name` (empty = the manor), then calls `done` once with the map and a notice if it fell back. **/
	public static function load(name:Null<String>, done:(MapFile, Null<String>) -> Void):Void {
		if (name == null || name == "") name = "manor";
		if (MapData.BUILT_IN.indexOf(name) >= 0) {
			done(builtIn(name), null);
			return;
		}
		function fallback(why:String) done(builtIn(), 'Couldn\'t open the map "$name": $why Playing Dodriec Manor instead.');
		function accept(text:String) {
			var map = try MapData.parse(text) catch (e:Dynamic) {
				fallback(Std.string(e) + ".");
				return;
			}
			var problems = try MapData.check(map) catch (e:Dynamic) [{error: true, message: "it can't be built (" + Std.string(e) + ")."}];
			for (p in problems) if (p.error) {
				fallback(p.message);
				return;
			}
			done(map, null);
		}
		#if sys
		if (!MapData.validName(name)) {
			fallback("it isn't a valid map name.");
			return;
		}
		var root = Sys.getEnv("LOCALAPPDATA");
		var path = haxe.io.Path.join([root == null ? "." : root, "CrownAndCard", "maps", name + ".json"]);
		var text = try LocalJson.read(path) catch (_:Dynamic) {
			fallback("the file is missing, unreadable or too large.");
			return;
		}
		// Keep the callback outside the read catch: a failure building the world
		// must never start a second build on top of the first.
		accept(text);
		#else
		fallback("custom maps aren't supported on this platform.");
		#end
	}
}
