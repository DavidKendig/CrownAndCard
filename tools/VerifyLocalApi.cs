// SPDX-License-Identifier: AGPL-3.0-or-later
using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Net;
using System.Threading;
using CrownAndCard.Launcher;

/** Checks how the launcher finds the game, and its local API: custom maps (Haxen), settings and multiplayer. */
static class VerifyLocalApi
{
	static void Main(string[] args)
	{
		if (args.Any(a => a.StartsWith("--telemetry=")))
		{
			// Stand in for a game that died before sending any telemetry.
			for (var i = 0; i < 100; i++) Console.WriteLine("loading " + i);
			Console.WriteLine("12:30:00.111 ERROR [uncaught] Out of texture memory");
			Console.Write("    at last frame");
			Console.Error.Write("Fatal error at shutdown");
			Environment.Exit(3);
			return;
		}
		Paths.Ensure();
		if (args[0] == "--native-reports")
		{
			VerifyReports(new GamePlan { Path = args[1], Bytecode = args[2], DeveloperWindow = true }, true);
			return;
		}
		var root = Path.Combine(Path.GetFullPath(args[0]), "run-" + Guid.NewGuid().ToString("N"));
		VerifyLocator(root);
		VerifyInstaller();
		VerifyMaps(root);
		VerifyLogLimits(root);
		VerifyReports(new GamePlan { Path = System.Reflection.Assembly.GetExecutingAssembly().Location }, false);
	}

	static void VerifyLogLimits(string root)
	{
		var dir = Directory.CreateDirectory(Path.Combine(root, "long-session")).FullName;
		var log = Path.Combine(dir, "session.log");
		var info = Path.Combine(dir, "session.json");
		try
		{
			using (var file = File.Create(info)) file.SetLength(LocalText.MaxJsonBytes + 1);
			using (var file = File.Create(log)) file.SetLength(5 * 1024 * 1024);
			File.AppendAllText(log, "discard partial line\n12:34:56.789 ERROR [game] Recent error\n    final frame");
			var report = SessionRecorder.BuildReport(dir);
			var saved = GameLogParser.Load(dir);
			if (!report.Contains("exceeds 2 MiB") || !report.Contains(LocalText.Omitted) || report.Contains("partial line")
				|| !report.Contains("Recent error") || !report.Contains("final frame") || saved.Count != 3
				|| saved[1].Level != LogLevel.Error || !saved[2].Continuation)
				throw new Exception("Oversized files lost the recent error or exposed partial data");
			File.WriteAllText(log, "old\n" + string.Concat(Enumerable.Repeat("line\n", LocalText.MaxLogLines)));
			var lines = LocalText.ReadLog(log, out var trimmed);
			if (!trimmed || lines.Length != LocalText.MaxLogLines || lines[0] == "old")
				throw new Exception("Many short lines exceeded the saved log limit");
			var malformed = "\u0661\u0662:30:00.111 INFO [game] malformed timestamp";
			if (new GameLogParser().Parse(malformed, false, DateTime.Now).Message != malformed)
				throw new Exception("Invalid log timestamp treated as a game log entry");
			Console.WriteLine("Reports: oversized metadata, long logs, recent stack frames and malformed timestamps PASS");
		}
		finally
		{
			File.Delete(info);
			File.Delete(log);
			Directory.Delete(dir);
		}
	}

	/** Exercise the updater with in-memory data only. Never fetch or launch an installer. **/
	static void VerifyInstaller()
	{
		var bytes = System.Text.Encoding.ASCII.GetBytes("test content");
		using var sha = System.Security.Cryptography.SHA256.Create();
		var release = new ReleaseInfo
		{
			Version = "0.26.100", SetupName = "CrownAndCard-Setup-0.26.100.exe",
			SetupUrl = $"https://github.com/{Updater.Repo}/releases/download/v0.26.100/CrownAndCard-Setup-0.26.100.exe",
			SetupSize = bytes.Length, Sha256 = BitConverter.ToString(sha.ComputeHash(bytes)).Replace("-", "").ToLowerInvariant()
		};
		void Rejected(Action act)
		{
			try { act(); }
			catch (InvalidDataException) { return; }
			throw new Exception("Unsafe update was accepted");
		}
		Updater.ValidateInstaller(release);
		using var stream = new MemoryStream();
		Updater.CopyInstallerAsync(new MemoryStream(bytes), stream, bytes.Length).GetAwaiter().GetResult();
		stream.Position = 0;
		Updater.VerifyInstaller(stream, release);
		Rejected(() => Updater.CopyInstallerAsync(new MemoryStream(bytes), Stream.Null, bytes.Length - 1).GetAwaiter().GetResult());
		Rejected(() => Updater.CopyInstallerAsync(new MemoryStream(bytes), Stream.Null, bytes.Length + 1).GetAwaiter().GetResult());
		bytes[0] ^= 1;
		Rejected(() => Updater.VerifyInstaller(new MemoryStream(bytes), release));
		var name = release.SetupName;
		release.SetupName = "../" + name;
		Rejected(() => Updater.ValidateInstaller(release));
		release.SetupName = name;
		release.SetupUrl = release.SetupUrl.Replace(Updater.Repo, "another/project");
		Rejected(() => Updater.ValidateInstaller(release));
		Console.WriteLine("Installer: release identity, size limits and digest verification PASS");
	}

	/** Use the same launch, capture, list, details and saved-log paths as PLAY and Reports. **/
	static void VerifyReports(GamePlan plan, bool realGame)
	{
		using var server = new LocalServer(new MapStore(Paths.MapsDir));
		using var done = new ManualResetEventSlim();
		var game = GameSession.Start(plan, new LauncherSettings(), server);
		game.Ended += _ => done.Set();
		if (!done.Wait(TimeSpan.FromSeconds(120))) throw new Exception("Session didn't end");
		var dir = game.Recorder.Dir;
		var row = SessionRecorder.ListAll().Single(s => s.Dir == dir);
		var report = SessionRecorder.BuildReport(dir);
		var saved = GameLogParser.Load(dir);
		if (report.Contains(server.ApiUrl)) throw new Exception("Private local API address in Reports");
		if (saved.Last().Source != LogSource.Launcher || !saved.Last().Message.Contains("Session ended"))
			throw new Exception("The session closed before the last lines arrived");
		if (realGame)
		{
			if (row.Status != "errors" || row.Errors != 1 || row.LastRoom.Length == 0 || game.Recorder.Heartbeats == 0
				|| !report.Contains("Test error (F10") || !report.Contains("windowed") || !report.Contains("Session ended")
				|| !saved.Any(e => e.Level == LogLevel.Error && e.Continuation)
				|| !File.ReadAllText(Path.Combine(dir, "events.jsonl")).Contains("Test error (F10"))
				throw new Exception("Missing or duplicate native error, state or stack in Reports:\n" + report);
			Console.WriteLine("Native game: F10, stack, local event, heartbeat, one error in Reports PASS");
		}
		else
		{
			if (row.Status != "crashed" || row.Errors != 2 || !report.Contains("Out of texture memory")
				|| !report.Contains("at last frame") || !report.Contains("Fatal error at shutdown") || !report.Contains("exit code 3"))
				throw new Exception("Lost output at process exit:\n" + report);
			Console.WriteLine("Crash: final stdout and stderr without newlines, stack, exit code and Reports PASS");
		}
	}

	/** The game is the native one or none: pages of an older version's web build in the folder don't count. **/
	static void VerifyLocator(string root)
	{
		string Put(string file)
		{
			var path = Path.Combine(root, file);
			Directory.CreateDirectory(Path.GetDirectoryName(path)!);
			File.WriteAllText(path, "test " + file);
			return path;
		}
		Put(@"web\index.html");
		Put(@"web\game.js");
		if (!GameLocator.CandidateDirs("").SequenceEqual(new[] { Paths.ExeDir, Path.Combine(Paths.ExeDir, "game") }))
			throw new Exception("Automatic game discovery escaped the installation directory");
		if (GameLocator.Find(root) != null) throw new Exception("Took the old web build for the game");
		var haxen = Put(@"web\haxen.html");
		if (GameLocator.FindHaxen(root) != null) throw new Exception("Incomplete Haxen installation accepted");
		Put(@"web\haxen.js");
		if (GameLocator.FindHaxen(root) != Path.GetDirectoryName(haxen)) throw new Exception("Haxen not found");
		var game = Put(@"native\game.hl");
		var hl = Put(@"native\hl.exe");
		if (GameLocator.Find(root) is not { } plan || plan.Path != hl || plan.Bytecode != game || plan.Describe() != game) throw new Exception("The game not found");
		if (GameLocator.FindDeveloper(root) != null) throw new Exception("Player build used as a developer build");
		var dev = Put(@"bin\dev\game.hl");
		if (GameLocator.FindDeveloper(root) is not { DeveloperWindow: true } test || test.Bytecode != dev || GameLocator.Find(root)?.Bytecode != game)
			throw new Exception("Developer and player builds mixed up");
		Console.WriteLine("Finding the game: the native game and Haxen, not an old web build PASS");

		using var server = new LocalServer(new MapStore(Path.Combine(root, "maps")));
		using var client = new WebClient();
		if (Status(() => client.DownloadString(server.BaseUrl + "haxen.html")) != 404) throw new Exception("Served a page before Haxen was opened");
		server.WebRoot = Path.GetDirectoryName(haxen);
		if (client.DownloadString(server.BaseUrl + "haxen.html") != File.ReadAllText(haxen)) throw new Exception("Haxen's page not served");
		foreach (var gone in new[] { "", "index.html", "game.js", "api/pad", "api/save", "nothing.html" })
			if (Status(() => client.DownloadString(server.BaseUrl + gone)) != 404) throw new Exception("Still answered: " + gone);
		if (Status(() => client.DownloadString(server.BaseUrl + "x%2F..%2F..%2Fnative%2Fgame.hl")) != 403) throw new Exception("Served a file outside Haxen's folder");
		if (Status(() => client.DownloadString("http://127.0.0.1:" + server.Port + "/haxen.html")) != 404) throw new Exception("Served a page without the token");
		Console.WriteLine("Haxen's page: served once opened, with the token, nothing outside its folder PASS");
	}

	static int Status(Action call)
	{
		try { call(); return 200; }
		catch (WebException e) { return (int)((HttpWebResponse)e.Response!).StatusCode; }
	}

	static void VerifyMaps(string root)
	{
		var maps = new MapStore(Path.Combine(root, "maps"));
		if (maps.List().Count != 0) throw new Exception("Expected a fresh maps folder");
		File.WriteAllText(maps.Folder, "folder unavailable");
		try
		{
			maps.List();
			throw new Exception("An unreadable map list looked empty");
		}
		catch (IOException) { }
		finally { File.Delete(maps.Folder); }
		const string good = "{\"format\":\"crown-and-card-map\",\"version\":1,\"name\":\"Test Map\",\"rows\":[\"###\",\"#a#\",\"###\"]}";
		maps.Write("Test Map", good);
		if (maps.Read("Test Map") != good || !maps.List().Contains("Test Map")) throw new Exception("Map store round trip failed");
		// Every map format a Haxen has saved: floors from 0.26.005, storeys from 0.26.012, and the one after them.
		foreach (var file in new[] { "\"version\":2,\"rows\":[\"#a#\"],\"floors\":[{\"level\":-1,\"name\":\"Cellar\",\"elevation\":-3.6,\"rows\":[\"#a.\"]}]",
			"\"version\":2,\"rows\":[\"#a#\"],\"storeys\":[{\"name\":\"Upstairs\",\"rows\":[\"##a\"]}]", "\"version\":3,\"rows\":[\"#a#\"],\"storeys\":[{\"name\":\"Upstairs\",\"rows\":[\"##a\"]}]" })
		{
			var map = "{\"format\":\"crown-and-card-map\"," + file + "}";
			maps.Write("Formats", map);
			if (maps.Read("Formats") != map) throw new Exception("Map changed on saving: " + map);
		}
		maps.Delete("Formats");
		foreach (var bad in new[] { "manor", "Manor", "../x", "a/b", "", " lead", "x:y", "aux", "CON", "lpt9", "Com1", "nul" })
			if (MapStore.ValidName(bad)) throw new Exception("Accepted bad map name: " + bad);
		foreach (var notMap in new[] { "not json", "{}", "{\"format\":\"other\",\"rows\":[]}" })
		{
			bool rejected = false;
			try { maps.Write("Junk", notMap); } catch (ArgumentException) { rejected = true; }
			if (!rejected || maps.Read("Junk") != null) throw new Exception("Accepted something that isn't a map");
		}
		Console.WriteLine("Map store: round trip, every map format, name rules and rejecting non-maps PASS");

		using var server = new LocalServer(maps);
		using var client = new WebClient();
		string? requested = null;
		server.PlaytestRequested = name => { requested = name; return null; };
		var api = server.ApiUrl;
		if (!client.DownloadString(api + "/maps").Contains("Test Map")) throw new Exception("Map list missing");
		client.Headers[HttpRequestHeader.ContentType] = "application/json";
		client.UploadString(api + "/maps/Other%20Map", "PUT", good.Replace("Test Map", "Other Map"));
		if (maps.Read("Other Map") == null || !client.DownloadString(api + "/maps/Other%20Map").Contains("Other Map")) throw new Exception("PUT/GET failed");
		if (Status(() => client.UploadString(api + "/maps/Bad", "PUT", "{}")) != 400) throw new Exception("PUT of a non-map not rejected");
		if (Status(() => client.UploadString(api + "/maps/Test%20Map", "PUT", good.Replace("#a#", "#"))) != 400 || maps.Read("Test Map") != good)
			throw new Exception("A partial grid replaced an existing map");
		if (Status(() => client.UploadString(api + "/maps/Other%20Map", "PUT", good.Replace("Test Map", "Other Map") + new string(' ', 1500000))) != 200) throw new Exception("A map three times the manor's size not saved");
		if (Status(() => client.UploadString(api + "/maps/Other%20Map", "PUT", good + new string(' ', MapStore.MaxBytes))) != 413) throw new Exception("A map over the limit not refused");
		if (Status(() => client.UploadString(api + "/maps/manor", "PUT", good)) != 400) throw new Exception("Reserved name not rejected");
		if (Status(() => client.UploadString(api + "/maps/Other%20Map", "DELETE", "")) != 200 || maps.Read("Other Map") != null) throw new Exception("DELETE failed");
		if (Status(() => client.DownloadString(api + "/maps/Other%20Map")) != 404) throw new Exception("Deleted map still served");
		if (Status(() => client.DownloadString("http://127.0.0.1:" + server.Port + "/api/maps")) != 404) throw new Exception("Maps served without the token");
		File.WriteAllBytes(Path.Combine(maps.Folder, "Oversize.json"), new byte[MapStore.MaxBytes + 1]);
		if (Status(() => client.DownloadString(api + "/maps/Oversize")) != 413) throw new Exception("Oversized disk map not refused");
		Console.WriteLine("Maps API: list, save, load, delete, validation and token isolation PASS");

		if (Status(() => client.UploadString(api + "/playtest?map=Test%20Map", "POST", "")) != 200 || requested != "Test Map") throw new Exception("Play test not requested");
		server.PlaytestRequested = _ => "busy";
		if (Status(() => client.UploadString(api + "/playtest?map=Test%20Map", "POST", "")) != 409) throw new Exception("Busy launcher not reported");
		if (Status(() => client.UploadString(api + "/playtest?map=Nope", "POST", "")) != 404) throw new Exception("Missing map not reported");
		Console.WriteLine("Play test API: starts the named map, reports a running game and missing maps PASS");

		// Settings changed in the game menu (§11.4) reach the launcher in the game's key names.
		Dictionary<string, object>? posted = null;
		server.SettingsPosted = d => posted = d;
		client.Headers[HttpRequestHeader.ContentType] = "application/json";
		if (Status(() => client.UploadString(api + "/settings", "POST", "{\"fov\":\"100\",\"showFps\":\"0\",\"mouseSensitivity\":\"900\"}")) != 200 || posted == null)
			throw new Exception("Game settings not delivered");
		var applied = new LauncherSettings();
		applied.ReadGameOptions(posted);
		applied.Clamp();
		if (applied.Fov != 100 || applied.ShowFps || applied.MouseSensitivity != 300 || applied.HeadBob != 100)
			throw new Exception("Game settings not applied (or not clamped)");
		// Settings of an older launcher: what they lack keeps its default, what they have stays, and the window's size is gone.
		var older = new LauncherSettings();
		older.ReadGameOptions(Json.Parse("{\"fullscreen\":\"0\",\"windowWidth\":\"1600\",\"windowHeight\":\"900\",\"scaling\":\"fit\",\"gameWindow\":\"browser\",\"fov\":\"80\",\"showFps\":\"0\"}"));
		older.Clamp();
		if (older.Fov != 80 || older.ShowFps || older.RenderHeight != 480 || older.MouseSensitivity != 100)
			throw new Exception("Settings of an older launcher misread");
		foreach (var gone in new[] { "fullscreen", "windowWidth", "windowHeight", "scaling", "gameWindow" })
			if (older.ToReport().ContainsKey(gone)) throw new Exception("Still passed on to the game: " + gone);
		client.Headers[HttpRequestHeader.ContentType] = "application/json";
		if (Status(() => client.UploadString(api + "/settings", "POST", "not json")) != 400) throw new Exception("Bad settings body not refused");
		if (Status(() => client.DownloadString(api + "/settings")) != 405) throw new Exception("GET of settings not refused");
		Console.WriteLine("Game settings API: menu changes reach the launcher, clamped; older settings kept; bad bodies refused PASS");

		VerifyNet(maps);
	}

	/** Multiplayer (§13.13): join codes, the host/guest handshake, and relaying through each launcher's local API. **/
	static void VerifyNet(MapStore maps)
	{
		var address = IPAddress.Parse("192.168.1.23");
		var code = JoinCode.Encode(address, 47724, 0xDEADBEEF);
		if (code.Length != 19 || code[4] != '-') throw new Exception("Join code shape: " + code);
		if (!JoinCode.TryDecode(code.ToLowerInvariant().Replace("-", " "), out var ep, out var key) || !ep.Address.Equals(address) || ep.Port != 47724 || key != 0xDEADBEEF)
			throw new Exception("Join code round trip failed");
		foreach (var bad in new[] { "", "ABCD", code + "0", code.Replace(code[0], 'U') })
			if (JoinCode.TryDecode(bad, out _, out _)) throw new Exception("Accepted a bad join code: " + bad);
		Console.WriteLine("Join codes: round trip, forgiving input, bad codes refused PASS");

		using var host = NetSession.Host("Ada", "test-build", 0, IPAddress.Loopback);
		if (!JoinCode.TryDecode(host.JoinCode, out var hostEp, out var hostKey)) throw new Exception("Host code unreadable");
		Expect(() => NetSession.Join(JoinCode.Encode(IPAddress.Loopback, hostEp.Port, hostKey + 1), "Mallory", "test-build"), "isn't for this table");
		Expect(() => NetSession.Join(host.JoinCode!, "Old", "other-build"), "same version");
		using var bea = NetSession.Join(host.JoinCode!, "Bea", "test-build");
		using var cy = NetSession.Join(host.JoinCode!, "Bea", "test-build");
		WaitFor(() => host.Peers.Count == 3, "roster");
		if (bea.You != 1 || cy.You != 2 || host.Peers[2].Name != "Bea 2") throw new Exception("Ids or names wrong");
		Console.WriteLine("Sessions: key and build checks, ids, unique names PASS");

		using var hostServer = new LocalServer(maps) { Net = host };
		using var beaServer = new LocalServer(maps) { Net = bea };
		using var cyServer = new LocalServer(maps) { Net = cy };
		using var hostEvents = new EventReader(hostServer);
		using var beaEvents = new EventReader(beaServer);
		using var cyEvents = new EventReader(cyServer);
		hostEvents.WaitFor("\"type\":\"roster\"");
		beaEvents.WaitFor("\"you\":1");
		using var client = new WebClient();
		client.Headers[HttpRequestHeader.ContentType] = "application/json";
		client.UploadString(hostServer.ApiUrl + "/net/send", "POST", "{\"to\":1,\"body\":{\"t\":\"view\",\"n\":7}}");
		beaEvents.WaitFor("\"from\":0,\"body\":{\"t\":\"view\",\"n\":7}");
		// A guest can only reach the host, and can't pass itself off as anyone else.
		client.Headers[HttpRequestHeader.ContentType] = "application/json";
		client.UploadString(beaServer.ApiUrl + "/net/send", "POST", "{\"to\":2,\"from\":0,\"body\":{\"t\":\"act\",\"a\":\"fold\"}}");
		hostEvents.WaitFor("\"from\":1,\"body\":{\"t\":\"act\"");
		System.Threading.Thread.Sleep(300);
		if (cyEvents.Text.Contains("\"act\"")) throw new Exception("A guest's message reached another guest");
		if (cyEvents.Text.Contains("\"n\":7")) throw new Exception("A message for one guest reached another");
		client.Headers[HttpRequestHeader.ContentType] = "application/json";
		if (Status(() => client.UploadString(hostServer.ApiUrl + "/net/send", "POST", "not json")) != 400) throw new Exception("Bad send not refused");
		Console.WriteLine("Relay: host to one guest, guest to host only, sender stamped PASS");

		cy.Dispose();
		WaitFor(() => host.Peers.Count == 2, "leave");
		hostEvents.WaitFor("\"peers\":[{\"id\":0,\"name\":\"Ada\"},{\"id\":1,\"name\":\"Bea\"}]");
		host.Dispose();
		beaEvents.WaitFor("\"type\":\"closed\"");
		using (var late = bea.Subscribe())
		{
			if (!late.Lines.TryTake(out var end, 1000) || !end.Contains("\"type\":\"closed\"") || !late.Lines.IsCompleted)
				throw new Exception("Event stream stayed open after disconnect");
		}
		Console.WriteLine("Leaving: roster updates, and guests hear when the host ends the session PASS");

		using (var table = NetSession.Host("Ada", "test-build", 0, IPAddress.Loopback))
		{
			var players = new NetSession[NetSession.MaxPlayers - 1];
			try
			{
				System.Threading.Tasks.Parallel.For(0, players.Length, i => players[i] = NetSession.Join(table.JoinCode!, "Guest", "test-build"));
				WaitFor(() => players.All(p => p.Peers.Count == NetSession.MaxPlayers), "simultaneous joins");
				if (players.Select(p => p.You).Distinct().Count() != players.Length || players.Any(p => p.You <= 0))
					throw new Exception("Guest joined without a valid id");
				Expect(() => NetSession.Join(table.JoinCode!, "Extra", "test-build"), "table is full");
			}
			finally { foreach (var player in players) player?.Dispose(); }
		}
		Console.WriteLine("Simultaneous joins: valid welcome, distinct ids, full roster and player limit PASS");

		// The game starts sessions itself, from the Private Party table, through the local API.
		using var a = new LocalServer(maps) { StartHost = _ => NetSession.Host("Ada", "test-build", 0, IPAddress.Loopback) };
		using var b = new LocalServer(maps) { StartJoin = c => NetSession.Join(c, "Bea", "test-build") };
		using var web = new WebClient();
		if (!web.DownloadString(a.ApiUrl + "/net/state").Contains("\"state\":\"none\"")) throw new Exception("State before hosting");
		if (Status(() => Post(web, a.ApiUrl + "/net/host", "{\"address\":\"not an address\"}")) != 400) throw new Exception("Bad address not refused");
		if (Status(() => Post(web, a.ApiUrl + "/net/host", "not json")) != 400 || a.Net != null) throw new Exception("Bad request started a host");
		VerifyRequests(a);
		var hosted = Json.Obj(Json.Parse(Post(web, a.ApiUrl + "/net/host", "{}")));
		var joinCode = Json.Str(hosted, "code");
		if (Json.Str(hosted, "state") != "hosting" || string.IsNullOrEmpty(joinCode)) throw new Exception("Hosting didn't report a code");
		if (Status(() => Post(web, a.ApiUrl + "/net/host", "{}")) != 409) throw new Exception("Second session not refused");
		if (Status(() => Post(web, b.ApiUrl + "/net/join", "{\"code\":\"nonsense\"}")) != 400) throw new Exception("Bad code not refused");
		var joined = Post(web, b.ApiUrl + "/net/join", "{\"code\":\"" + joinCode + "\"}");
		if (!joined.Contains("\"state\":\"joined\"") || !joined.Contains("\"you\":1")) throw new Exception("Join through the API failed: " + joined);
		WaitFor(() => web.DownloadString(a.ApiUrl + "/net/state").Contains("\"name\":\"Bea\""), "the host to see the guest");
		Post(web, b.ApiUrl + "/net/leave", "");
		if (b.Net != null || !web.DownloadString(b.ApiUrl + "/net/state").Contains("\"state\":\"none\"")) throw new Exception("Leave didn't end the session");
		WaitFor(() => !web.DownloadString(a.ApiUrl + "/net/state").Contains("\"name\":\"Bea\""), "the host to see the guest leave");
		Post(web, a.ApiUrl + "/net/leave", "");
		NetSession? lateHost = null;
		a.StartHost = _ =>
		{
			a.EndMultiplayer(); // the game exited before startup completed
			return lateHost = NetSession.Host("Ada", "test-build", 0, IPAddress.Loopback);
		};
		if (Status(() => Post(web, a.ApiUrl + "/net/host", "{}")) != 409 || a.Net != null || lateHost?.Ended == null)
			throw new Exception("A multiplayer session outlived its game");
		Console.WriteLine("Session control API: host, join, state, leave, and refusals PASS");
	}

	/** Rejected or interrupted requests never reach the game or the launcher controls. **/
	static void VerifyRequests(LocalServer server)
	{
		bool posted = false;
		server.Posted += (_, _) => posted = true;
		void Refused(string headers, int status = 400)
		{
			using var tcp = new System.Net.Sockets.TcpClient("127.0.0.1", server.Port) { ReceiveTimeout = 3000 };
			var stream = tcp.GetStream();
			var request = System.Text.Encoding.ASCII.GetBytes($"POST {server.BasePath}api/state HTTP/1.1{Crlf}Host: 127.0.0.1:{server.Port}{Crlf}{headers}{Crlf}{Crlf}{{}}");
			stream.Write(request, 0, request.Length);
			tcp.Client.Shutdown(System.Net.Sockets.SocketShutdown.Send);
			using var reader = new StreamReader(stream);
			if (reader.ReadLine()?.StartsWith($"HTTP/1.1 {status} ") != true || posted)
				throw new Exception("Failed to refuse request with " + headers);
		}
		Refused("Content-Length: 3");
		Refused("Content-Length: 65537", 413);
		Refused("Content-Length: invalid");
		Refused($"Content-Length: 2{Crlf}Content-Length: 2");
		Refused($"Content-Length: 2{Crlf}Transfer-Encoding: chunked");
		Refused($"Content-Length: 2{Crlf}Origin: https://example.invalid", 403);
		Console.WriteLine("Local API: incomplete, ambiguous and cross-origin requests refused PASS");
	}

	static string Post(WebClient web, string url, string body)
	{
		web.Headers[HttpRequestHeader.ContentType] = "application/json";
		return web.UploadString(url, "POST", body);
	}

	static void Expect(Action call, string reasonPart)
	{
		try { call(); }
		catch (IOException e) when (e.Message.Contains(reasonPart)) { return; }
		throw new Exception("Expected a refusal mentioning: " + reasonPart);
	}

	static void WaitFor(Func<bool> done, string what)
	{
		for (int i = 0; i < 100 && !done(); i++) System.Threading.Thread.Sleep(50);
		if (!done()) throw new Exception("Timed out waiting for " + what);
	}

	/** Reads a local server's `api/net/events` stream in the background. **/
	sealed class EventReader : IDisposable
	{
		readonly System.Net.Sockets.TcpClient tcp;
		readonly System.Text.StringBuilder text = new();
		public string Text { get { lock (text) return text.ToString(); } }

		public EventReader(LocalServer server)
		{
			tcp = new System.Net.Sockets.TcpClient("127.0.0.1", server.Port);
			var net = tcp.GetStream();
			var request = System.Text.Encoding.ASCII.GetBytes($"GET {server.BasePath}api/net/events HTTP/1.1{Crlf}Host: 127.0.0.1:{server.Port}{Crlf}{Crlf}");
			net.Write(request, 0, request.Length);
			new System.Threading.Thread(() =>
			{
				var buffer = new byte[8192];
				try
				{
					int n;
					while ((n = net.Read(buffer, 0, buffer.Length)) > 0)
						lock (text) text.Append(System.Text.Encoding.UTF8.GetString(buffer, 0, n));
				}
				catch { }
			}) { IsBackground = true }.Start();
		}

		public void WaitFor(string fragment)
		{
			for (int i = 0; i < 100 && !Text.Contains(fragment); i++) System.Threading.Thread.Sleep(50);
			if (!Text.Contains(fragment)) throw new Exception("Never saw " + fragment + " in: " + Text);
		}

		public void Dispose() => tcp.Close();
	}

	static readonly string Crlf = "" + (char)13 + (char)10;
}
