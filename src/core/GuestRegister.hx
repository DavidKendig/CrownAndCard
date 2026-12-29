// SPDX-License-Identifier: AGPL-3.0-or-later
package core;

typedef Checkpoint = {
	var version:Int;
	var checkIns:Int;
	var rooms:Array<String>;

	/** The purse and Pemberton's marker (§10.1, §10.3); absent on pages from before the tables opened. **/
	@:optional var sovereigns:Int;
	@:optional var marker:Int;
}

/** Explicit check-ins only. Launcher storage survives its random per-run web origin. */
class GuestRegister {
	public var checkpoint(default,null):Checkpoint = {version:1,checkIns:0,rooms:[]};
	public var ready(default,null) = false;
	public var busy(default,null) = false;
	/** The last page couldn't be read and this is the one saved before it (native builds). **/
	public var restored(default,null) = false;
	/** Why the register couldn't be opened, said again at the desk. **/
	var trouble:Null<String> = null;
	final endpoint:Null<String>;
	static inline var KEY = "crown-and-card.guest-register.v1";
	static inline var NOT_SAVED = "Check-in failed. Your previous saved page has been kept.";

	public function new(api:Null<String>) {
		endpoint = api != null && (StringTools.startsWith(api,"http://127.0.0.1:") || StringTools.startsWith(api,"http://localhost:"))
			? (StringTools.endsWith(api,"/") ? api : api+"/")+"save" : null;
	}

	public static function decode(raw:String):Checkpoint {
		var value:Dynamic = haxe.Json.parse(raw);
		if (value == null || value.version != 1 || !Std.isOfType(value.checkIns,Int) || value.checkIns < 0 || !Std.isOfType(value.rooms,Array))
			throw "Invalid Guest Register";
		for (room in (cast value.rooms:Array<Dynamic>)) if (!Std.isOfType(room,String)) throw "Invalid room";
		for (field in ["sovereigns","marker"]) {
			var amount:Dynamic = Reflect.field(value,field);
			if (amount != null && (!Std.isOfType(amount,Int) || amount < 0)) throw 'Invalid $field';
		}
		return cast value;
	}

	public function load(done:Null<String>->Void):Void {
		ready = restored = false;
		read((raw,error) -> {
			if (error == null) try { if (raw != null) checkpoint=decode(raw); ready=true; }
				catch (_:Dynamic) error="The Guest Register could not be read. Your saved page has been kept.";
			trouble=error;
			done(error);
		});
	}

	/** The saved purse, or a fresh invitation stake for a new member. **/
	public function wallet():Wallet {
		return new Wallet(checkpoint.sovereigns == null ? Wallet.STARTING_STAKE : checkpoint.sovereigns,
			checkpoint.marker == null ? 0 : checkpoint.marker);
	}

	public function checkIn(rooms:Array<String>,wallet:Wallet,done:Null<String>->Void):Void {
		if (!ready || busy) { done(trouble != null ? trouble : "The Guest Register is not ready."); return; }
		busy=true;
		var next:Checkpoint={version:1,checkIns:checkpoint.checkIns+1,rooms:rooms.copy(),sovereigns:wallet.sovereigns,marker:wallet.marker};
		write(haxe.Json.stringify(next), error -> {
			busy=false; if (error == null) checkpoint=next; done(error);
		});
	}

	function read(done:(Null<String>,Null<String>)->Void):Void {
		#if js
		if (endpoint != null) {
			js.Browser.window.fetch(endpoint).then(r -> {
				if (!r.ok) throw "load";
				return r.text();
			}).then(raw -> done(raw == "null" ? null : raw,null), _ -> done(null,"Cannot open the Guest Register. Please restart from the launcher."));
		} else {
			try { done(js.Browser.getLocalStorage().getItem(KEY),null); }
			catch (_:Dynamic) { done(null,"Browser storage is unavailable."); }
		}
		#else
		var raw:Null<String>=null, error:Null<String>=null;
		try {
			var path=savePath();
			var missing = !sys.FileSystem.exists(path);
			try raw=content(path) catch (_:Dynamic) error="Cannot read the Guest Register.";
			// A crash can leave only the backup. Never replace a newer version's page.
			if (missing || error != null || (raw != null && !readable(raw) && !newer(raw))) {
				var before=content(path+".bak");
				if (before != null && readable(before)) { raw=before; restored=true; error=null; }
				else if (before != null && missing) error="Cannot read the Guest Register backup.";
			}
		} catch (_:Dynamic) error="Cannot read the Guest Register.";
		done(raw,error);
		#end
	}

	function write(raw:String,done:Null<String>->Void):Void {
		#if js
		if (endpoint != null) {
			js.Browser.window.fetch(endpoint,{method:"POST",body:raw,headers:{"Content-Type":"application/json"}})
				.then(r -> done(r.ok ? null : NOT_SAVED), _ -> done(NOT_SAVED));
		} else {
			try { js.Browser.getLocalStorage().setItem(KEY,raw); done(null); }
			catch (_:Dynamic) { done("Check-in failed. Browser storage is unavailable."); }
		}
		#else
		try {
			var path=savePath(); sys.FileSystem.createDirectory(haxe.io.Path.directory(path));
			if (haxe.io.Bytes.ofString(raw).length > LocalJson.MAX_BYTES || !readable(raw)) throw "Invalid page";
			// Only a page that can be read is worth keeping: a spoiled one would take the good backup's place.
			var last=content(path);
			if (last != null && newer(last)) throw "Newer Guest Register";
			sys.io.File.saveContent(path+".tmp",raw);
			if (last != null && readable(last)) sys.io.File.copy(path,path+".bak");
			try { sys.FileSystem.rename(path+".tmp",path); }
			catch (_:Dynamic) {
				// Windows rename may refuse to replace a file. Keep the backup and copy the validated page.
				try { sys.io.File.copy(path+".tmp",path); }
				catch (e:Dynamic) { if(sys.FileSystem.exists(path+".bak")) sys.io.File.copy(path+".bak",path); throw e; }
				sys.FileSystem.deleteFile(path+".tmp");
			}
		} catch (_:Dynamic) { done("Check-in failed. Please check that saves are writable."); return; }
		done(null);
		#end
	}

	#if sys
	static function content(path:String):Null<String> return sys.FileSystem.exists(path) ? LocalJson.read(path) : null;

	static function readable(raw:String):Bool return try { decode(raw); true; } catch (_:Dynamic) false;

	static function newer(raw:String):Bool return try haxe.Json.parse(raw).version > 1 catch (_:Dynamic) false;

	static function savePath():String {
		var root=Sys.getEnv("LOCALAPPDATA");
		if (root==null) root=Sys.getEnv("HOME");
		if (root==null) root=".";
		return haxe.io.Path.join([root,"CrownAndCard","saves","guest-register.json"]);
	}
	#end
}
