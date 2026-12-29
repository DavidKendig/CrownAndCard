// SPDX-License-Identifier: AGPL-3.0-or-later
package core;
import utest.Assert;
class GuestRegisterTest extends utest.Test {
	function testVersionedPageRoundTrip() {
		var page=GuestRegister.decode('{"version":1,"checkIns":3,"rooms":["Entrance Hall","Rotunda"]}');
		Assert.equals(3,page.checkIns); Assert.equals("Rotunda",page.rooms[1]);
		Assert.same(page,GuestRegister.decode(haxe.Json.stringify(page)));
	}
	function testPurseIsOptionalAndRoundTrips() {
		var old=GuestRegister.decode('{"version":1,"checkIns":1,"rooms":[]}');
		Assert.isNull(old.sovereigns);
		var page=GuestRegister.decode('{"version":1,"checkIns":2,"rooms":[],"sovereigns":1185,"marker":500}');
		Assert.equals(1185,page.sovereigns); Assert.equals(500,page.marker);
	}
	function testRejectsCorruptOrFuturePages() {
		for(raw in ['null','{}','{"version":2,"checkIns":0,"rooms":[]}','{"version":1,"checkIns":-1,"rooms":[]}',
			'{"version":1,"checkIns":1,"rooms":[2]}','not json','{"version":1,"checkIns":1,"rooms":[],"sovereigns":-5}',
			'{"version":1,"checkIns":1,"rooms":[],"marker":"lots"}'])
			Assert.raises(()->GuestRegister.decode(raw));
	}

	#if sys
	/** Runs `test` with the native build's saves in a folder of their own. **/
	static function withSaves(test:(page:String)->Void) {
		var home=Sys.getEnv("LOCALAPPDATA"), root=haxe.io.Path.join([Sys.getCwd(),"bin","test-saves"]), folder=root+"/CrownAndCard/saves", page=folder+"/guest-register.json";
		function clean() for (end in ["",".bak",".tmp"]) if (sys.FileSystem.exists(page+end)) sys.FileSystem.deleteFile(page+end);
		sys.FileSystem.createDirectory(folder);
		clean();
		Sys.putEnv("LOCALAPPDATA",root);
		// Never near the player's own.
		if (Sys.getEnv("LOCALAPPDATA")!=root) Assert.fail("The saves folder didn't change");
		else test(page);
		if (home!=null) Sys.putEnv("LOCALAPPDATA",home);
		clean();
		for (d in [folder,root+"/CrownAndCard",root]) sys.FileSystem.deleteDirectory(d);
	}

	static function open():{register:GuestRegister, error:Null<String>, calls:Int} {
		var out={register:new GuestRegister(null),error:null,calls:0};
		out.register.load(e->{out.error=e; out.calls++;});
		return out;
	}

	/** The page before it is opened instead, and stays until a good one has taken the spoiled one's place. **/
	function testASpoiledPageFallsBackToTheOneBefore() {
		withSaves(page->{
			var first=open();
			Assert.isNull(first.error);
			for (stake in [1200,1500]) first.register.checkIn(["Library"],new Wallet(stake),e->Assert.isNull(e));
			for (spoiled in ["","null",'{"version":1,"checkIns":2,"roo']) {
				sys.io.File.saveContent(page,spoiled);
				var again=open();
				Assert.isNull(again.error);
				Assert.isTrue(again.register.restored);
				Assert.equals(1200,again.register.wallet().sovereigns);
			}
			var back=open();
			back.register.checkIn(["Library"],new Wallet(1300),e->Assert.isNull(e));
			Assert.equals(1200,GuestRegister.decode(sys.io.File.getContent(page+".bak")).sovereigns);
			Assert.equals(1300,open().register.wallet().sovereigns);
			Assert.isFalse(open().register.restored);
		});
	}

	function testMissingPageAndExcessiveInput() {
		withSaves(page -> {
			var backup = '{"version":1,"checkIns":3,"rooms":["Library"],"sovereigns":1200}';
			sys.io.File.saveContent(page+".bak",backup);
			var at = open();
			Assert.isTrue(at.register.restored);
			Assert.equals(1200,at.register.wallet().sovereigns);
			for (bad in [haxe.io.Bytes.ofString(StringTools.lpad("", "[", 65)), haxe.io.Bytes.ofString(backup + String.fromCharCode(0)), haxe.io.Bytes.alloc(LocalJson.MAX_BYTES + 1)]) {
				sys.io.File.saveBytes(page,bad);
				Assert.raises(() -> LocalJson.read(page));
				Assert.isTrue(open().register.restored);
				Assert.equals(backup,sys.io.File.getContent(page+".bak"));
			}
			var room = 'A "room" ' + StringTools.lpad("", "[", 100);
			sys.io.File.saveContent(page,haxe.Json.stringify({version:1,checkIns:5,rooms:[room]}));
			Assert.equals(room,open().register.checkpoint.rooms[0]);
		});
	}

	/** Nothing is saved over what can't be read, and the desk says why. **/
	function testAPageThatCantBeReadIsKept() {
		withSaves(page->for (kept in ['{"version":2,"checkIns":9,"rooms":[]}',"spoiled"]) {
			sys.io.File.saveContent(page,kept);
			// A newer version's page isn't spoiled, whatever the backup holds.
			if (kept!="spoiled") sys.io.File.saveContent(page+".bak",'{"version":1,"checkIns":1,"rooms":[]}') else sys.FileSystem.deleteFile(page+".bak");
			var at=open(), said="";
			Assert.notNull(at.error);
			Assert.equals(1,at.calls);
			at.register.checkIn([],new Wallet(),e->said=e);
			Assert.equals(at.error,said);
			Assert.equals(kept,sys.io.File.getContent(page));
		});
	}
	#end
}
