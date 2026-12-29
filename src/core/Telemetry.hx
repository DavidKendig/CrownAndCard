// SPDX-License-Identifier: AGPL-3.0-or-later
package core;

import haxe.Json;

/**
	Error tracking (§13.12): sends state heartbeats and error events to the
	launcher, which records them per session.

	- Only active when the launcher passes a `telemetry` URL.
	- Only ever talks to this computer: URLs that aren't 127.0.0.1 or
	  localhost are refused. Nothing is uploaded anywhere.
**/
class Telemetry {
	public static final BUILD = Version.CURRENT;
	static inline var HEARTBEAT_SECONDS = 5.0;

	/** Returns the current game state for heartbeats and error reports. **/
	public var stateProvider:Void->Dynamic = () -> null;

	public final enabled:Bool;

	final endpoint:String;
	var sinceBeat = HEARTBEAT_SECONDS;
	var uptime = 0.0;

	public function new(url:Null<String>) {
		endpoint = LocalHttp.parse(url) != null ? (StringTools.endsWith(url, "/") ? url : url + "/") : "";
		enabled = endpoint != "";
		if (url != null && !enabled)
			trace('Telemetry disabled: "$url" is not a local address');
	}

	/** Sends the start event (settings plus platform details) and hooks error reporting. **/
	public function start(settings:Settings):Void {
		if (!enabled)
			return;
		installErrorHooks();
		event("start", "Game started", null, {settings: settings.toReport(), platform: platform()});
	}

	public function update(dt:Float):Void {
		if (!enabled)
			return;
		uptime += dt;
		sinceBeat += dt;
		if (sinceBeat >= HEARTBEAT_SECONDS) {
			sinceBeat = 0;
			post("state", snapshot());
		}
	}

	public function event(kind:String, message:String, ?stack:String, ?extra:Dynamic):Void {
		if (!enabled)
			return;
		post("event", {
			kind: kind,
			message: message,
			stack: stack,
			extra: extra,
			time: Date.now().toString(),
			uptimeSec: Math.round(uptime),
			state: safeState(),
		}, kind == "quit");
	}

	function snapshot():Dynamic {
		return {
			build: BUILD,
			time: Date.now().toString(),
			uptimeSec: Math.round(uptime),
			state: safeState(),
		};
	}

	/** Never let a broken state provider take down error reporting. **/
	function safeState():Dynamic {
		try {
			return stateProvider();
		} catch (e:Dynamic) {
			return {stateError: Std.string(e)};
		}
	}

	function post(path:String, data:Dynamic, finalMessage = false):Void {
		var body = Json.stringify(data);
		var url = endpoint + path;
		// Posted from a worker thread, so a slow launcher never stalls a frame;
		// the last word waits, so it lands before the process exits.
		if (finalMessage) LocalHttp.requestNow("POST", url, body);
		else LocalHttp.request("POST", url, body);
	}

	function installErrorHooks():Void {
		// Errors the game logs, and uncaught ones (GameLog traps them).
		GameLog.onError = (message, stack) -> event("error", message, stack);
	}

	static function platform():Dynamic {
		var engine = h3d.Engine.getCurrent();
		var window = hxd.Window.getInstance();
		return {
			target: "native (HashLink)",
			system: Sys.systemName(),
			gpu: engine == null ? "unknown" : engine.driver.getDriverName(true),
			window: '${window.width}x${window.height}',
		};
	}
}
