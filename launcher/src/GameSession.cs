// SPDX-License-Identifier: AGPL-3.0-or-later
using System;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Threading;

namespace CrownAndCard.Launcher;

/**
	Starts the game with the player's settings as `--key=value` arguments, then
	watches its process until it ends. What it prints (the game's log,
	GameLog.hx) is recorded line by line.
**/
sealed class GameSession
{
	const int HangSeconds = 20;

	/** How long the game may take to end after saying it's leaving. **/
	const int QuitGraceSeconds = 8;

	public SessionRecorder Recorder { get; }

	/**
		Raised once, on any thread, with the final status. A game that can't run
		may be gone before anyone listens; who comes late is told right away.
	**/
	public event Action<string> Ended
	{
		add
		{
			lock (endedGate)
			{
				if (finalStatus == null)
				{
					endedHandlers += value;
					return;
				}
			}
			value(finalStatus);
		}
		remove
		{
			lock (endedGate)
				endedHandlers -= value;
		}
	}

	readonly object endedGate = new();
	Action<string>? endedHandlers;
	string? finalStatus;

	readonly LocalServer server;

	/** A map to play instead of the one chosen in the launcher (Haxen's play test). **/
	readonly string? mapOverride;
	readonly bool walkthrough;

	/** Kept for as long as the session, so that its end isn't missed. **/
	readonly Process process;
	int endedFlag;
	bool hangNoted;

	/** The exit code of a game that can't start on this PC (CANT_START in Main.hx). **/
	const int CantStart = 3;

	int? endCode;

	/** What to tell the player about a session that went wrong, with how it ended ("Crashed"). **/
	public string Problem(string status)
	{
		const string report = "A report was saved; see the Reports tab.";
		// Did it end before it was up and running, without being asked to?
		if (Recorder.QuitAt != null || (Recorder.Heartbeats > 0 && endCode != CantStart))
			return $"The last session ended with a problem ({status.ToLowerInvariant()}). {report}";
		return "The game couldn't start on this PC." + (Recorder.LastLogError is { } why ? "\n\n" + why : "")
			+ "\n\nUpdating the graphics driver often helps. " + report;
	}

	GameSession(GamePlan plan, LauncherSettings settings, LocalServer server, string? mapOverride, bool walkthrough)
	{
		this.server = server;
		this.mapOverride = mapOverride;
		this.walkthrough = walkthrough;
		// Start recording before the game starts, so its first reports aren't missed.
		Recorder = SessionRecorder.Begin(plan, settings);
		server.Posted += Recorder.OnPost;
		try
		{
			// Windows only lets a new window take the front when the app in front
			// (the launcher, just clicked) allows it. Without this the game window
			// can open behind everything, playing its music unseen. The game's
			// process doesn't exist yet, so the permission can't name it.
#if !MACOS
			AllowSetForegroundWindow(AnyProcess);
#endif
			process = StartGame(plan, settings);
		}
		catch
		{
			server.Posted -= Recorder.OnPost;
			Recorder.End(null, "failed to start");
			throw;
		}
		// Exited can fire before the async stdout/stderr readers deliver the final
		// exception or even the first startup error. The untimed WaitForExit also
		// waits for both readers, including a final line without a newline.
		new Thread(WaitForGame) { IsBackground = true, Name = "Game output" }.Start();
	}

	void WaitForGame()
	{
		int? code;
		try
		{
			process.WaitForExit();
			code = process.ExitCode;
		}
		catch (Exception e)
		{
			Recorder.Note("Could not read the game's exit code: " + e.Message, LogLevel.Warn);
			code = null;
		}
		finally
		{
			process.Dispose();
		}
		Finish(code, code == null ? "lost contact with game process" : "game process exited");
	}

	public static GameSession Start(GamePlan plan, LauncherSettings settings, LocalServer server, string? mapOverride = null, bool walkthrough = false) =>
		new(plan, settings, server, mapOverride, walkthrough);

#if !MACOS
	const int AnyProcess = -1; // ASFW_ANY

	[DllImport("user32.dll")]
	static extern bool AllowSetForegroundWindow(int processId);
#endif

	/** The settings' options, with the map swapped for a play test and the walkthrough switched on when asked. **/
	System.Collections.Generic.List<System.Collections.Generic.KeyValuePair<string, string>> Options(LauncherSettings s)
	{
		var options = s.GameOptions();
		if (mapOverride != null)
		{
			options.RemoveAll(kv => kv.Key == "map");
			options.Add(new("map", mapOverride));
		}
		if (walkthrough)
			options.Add(new("walk", "1"));
		return options;
	}

	Process StartGame(GamePlan plan, LauncherSettings s)
	{
		var options = Options(s).Select(kv => Quote($"--{kv.Key}={kv.Value}")).ToList();
		if (plan.DeveloperWindow)
			options.Add("--dev-windowed");
		options.Add(Quote("--telemetry=" + server.ApiUrl));
		if (plan.Bytecode != null)
			options.Insert(0, Quote(plan.Bytecode));
		var psi = new ProcessStartInfo(plan.Path, string.Join(" ", options))
		{
			UseShellExecute = false,
			// Beside game.hl, not hl.exe: a developer's hl.exe may be anywhere on PATH.
			WorkingDirectory = Path.GetDirectoryName(plan.Bytecode ?? plan.Path) ?? Paths.ExeDir,
			// The game's log (GameLog.hx) is UTF-8; the console code page would garble anything past ASCII.
			RedirectStandardOutput = true,
			RedirectStandardError = true,
			StandardOutputEncoding = System.Text.Encoding.UTF8,
			StandardErrorEncoding = System.Text.Encoding.UTF8,
			CreateNoWindow = true,
		};
#if MACOS
		// The game keeps its maps, saves, logs and screenshots in %LOCALAPPDATA%\CrownAndCard, the
		// launcher's folder on Windows. A Mac has no LOCALAPPDATA, so point it at the launcher's:
		// ~/Library/Application Support/CrownAndCard.
		psi.Environment["LOCALAPPDATA"] = Path.GetDirectoryName(Paths.DataDir);
#endif
		Recorder.SetLaunchCommand($"\"{psi.FileName}\" " + psi.Arguments.Replace(server.ApiUrl, "[local launcher]"));
		var p = Process.Start(psi) ?? throw new InvalidOperationException("The game didn't start");
		p.OutputDataReceived += (_, e) => Recorder.OnOutput(e.Data);
		p.ErrorDataReceived += (_, e) => Recorder.OnOutput(e.Data, stderr: true);
		p.BeginOutputReadLine();
		p.BeginErrorReadLine();
		return p;
	}

	/** Called about once a second on the UI thread: watches for hangs. **/
	public void Tick()
	{
		if (Recorder.Ended)
			return;
		var now = DateTime.Now;
		if (hangNoted)
			return;
		if (Recorder.QuitAt is { } quitAt && (now - quitAt).TotalSeconds > QuitGraceSeconds)
		{
			hangNoted = true;
			Recorder.Note("The game is taking longer than expected to close", LogLevel.Warn);
			return;
		}
		if (Recorder.Heartbeats > 0 && (now - Recorder.LastContact).TotalSeconds > HangSeconds)
		{
			hangNoted = true;
			Recorder.Note($"No heartbeat for {HangSeconds} s while the game is still running (possible hang)", LogLevel.Warn);
		}
	}

	/** The launcher is closing while the game still runs: record that, but leave the game alone. **/
	public void LauncherClosing() => Finish(null, "the launcher closed while the game was running");

	void Finish(int? exitCode, string reason)
	{
		if (Interlocked.Exchange(ref endedFlag, 1) == 1)
			return;
		server.Posted -= Recorder.OnPost;
		endCode = exitCode;
		var status = Recorder.End(exitCode, reason);
		Action<string>? handlers;
		lock (endedGate)
		{
			finalStatus = status;
			handlers = endedHandlers;
		}
		handlers?.Invoke(status);
	}

	static string Quote(string arg) => "\"" + arg.Replace("\"", "\\\"") + "\"";
}

