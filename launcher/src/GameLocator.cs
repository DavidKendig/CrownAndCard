// SPDX-License-Identifier: AGPL-3.0-or-later
using System;
using System.Collections.Generic;
using System.IO;
#if !MACOS
using Microsoft.Win32;
#endif

namespace CrownAndCard.Launcher;

/** The game as it was found: its own program, or HashLink with the game's bytecode. **/
sealed class GamePlan
{
	/** The program to start. **/
	public string Path = "";

	/** HashLink bytecode file, when running through hl.exe. **/
	public string? Bytecode;
	public bool DeveloperWindow;

	public string Describe() => Bytecode ?? Path;
}

/** Finds the game and Haxen next to the launcher (or in the folder set in Settings), and a browser to show Haxen in. **/
static class GameLocator
{
#if !MACOS
	/** Explicit opt-in only. Never substitute the packaged game when the developer build is missing. **/
	public static GamePlan? FindDeveloper(string root)
	{
		var hl = Path.Combine(root, "native", "hl.exe");
		var game = Path.Combine(root, "bin", "dev", "game.hl");
		return File.Exists(hl) && File.Exists(game) ? new GamePlan { Path = hl, Bytecode = game, DeveloperWindow = true } : null;
	}
#endif
	/**
		The game: CrownAndCard.exe, or HashLink bytecode (game.hl) with hl.exe
		beside it, in the folder or its native\ subfolder; a developer's hl.exe on
		PATH also runs a bare native\game.hl. Null when there's none.
	**/
	public static GamePlan? Find(string overridePath)
	{
		foreach (var dir in CandidateDirs(overridePath))
			if (FindIn(dir) is { } plan)
				return plan;
		return null;
	}

	static GamePlan? FindIn(string dir)
	{
#if MACOS
		// The HL/C build for Apple Silicon (tools/build_mac.sh): native/mac/game, with libhl beside it.
		foreach (var d in new[] { Path.Combine(dir, "native", "mac"), Path.Combine(dir, "mac") })
		{
			var game = Path.Combine(d, "game");
			if (File.Exists(game) && File.Exists(Path.Combine(d, "libhl.dylib")))
				return new GamePlan { Path = Path.GetFullPath(game) };
		}
		return null;
#else
		var exe = Path.Combine(dir, "CrownAndCard.exe");
		if (File.Exists(exe))
			return new GamePlan { Path = exe };
		foreach (var d in new[] { dir, Path.Combine(dir, "native") })
		{
			var bytecode = Path.Combine(d, "game.hl");
			if (!File.Exists(bytecode))
				continue;
			var hl = Path.Combine(d, "hl.exe");
			if (!File.Exists(hl))
				hl = OnPath("hl.exe") ?? "";
			if (hl.Length > 0)
				return new GamePlan { Path = Path.GetFullPath(hl), Bytecode = Path.GetFullPath(bytecode) };
		}
		return null;
#endif
	}

	static string? OnPath(string exe)
	{
		foreach (var dir in (Environment.GetEnvironmentVariable("PATH") ?? "").Split(Path.PathSeparator))
		{
			try
			{
				var folder = dir.Trim().Trim('"');
				// Require a full Windows drive or UNC root. Relative PATH entries
				// would let the working directory choose the runtime.
				if ((Path.GetPathRoot(folder)?.Length ?? 0) < 3) continue;
				var path = Path.Combine(folder, exe);
				if (File.Exists(path))
					return path;
			}
			catch (Exception e) when (e is ArgumentException or PathTooLongException or NotSupportedException)
			{
				// A malformed PATH entry.
			}
		}
		return null;
	}

	/** The web folder holding Haxen, the map editor. **/
	public static string? FindHaxen(string overridePath)
	{
		foreach (var dir in CandidateDirs(overridePath))
			foreach (var web in new[] { Path.Combine(dir, "web"), dir })
				if (File.Exists(Path.Combine(web, "haxen.html")) && File.Exists(Path.Combine(web, "haxen.js")))
					return Path.GetFullPath(web);
		return null;
	}

	/** Never search unrelated parent directories for programs or editor scripts. **/
	internal static IEnumerable<string> CandidateDirs(string overridePath)
	{
		if (!string.IsNullOrWhiteSpace(overridePath) && Directory.Exists(overridePath))
		{
			yield return Path.GetFullPath(overridePath);
			yield break;
		}
#if MACOS
		// A packaged app keeps the game in Contents/Resources/game. A development
		// bundle built by launcher/mac/build.sh sits directly in the source tree.
		var resources = Path.GetFullPath(Path.Combine(Paths.ExeDir, "..", "Resources", "game"));
		if (Directory.Exists(resources))
		{
			yield return resources;
			yield break;
		}
		var repo = Path.GetFullPath(Path.Combine(Paths.ExeDir, "..", "..", ".."));
		if (File.Exists(Path.Combine(repo, "launcher", "mac", "build.sh")) && File.Exists(Path.Combine(repo, "src", "Main.hx")))
			yield return repo;
#endif
		yield return Paths.ExeDir;
		yield return Path.Combine(Paths.ExeDir, "game");
	}

	/**
		Chrome if it's installed, otherwise Edge (on every Windows 10/11 PC), to
		show Haxen in a window of its own.
	**/
	public static string? FindBrowser() => FindChrome() ?? FindEdge();

#if MACOS
	static string? FindChrome() => FindMacApp("Google Chrome");

	static string? FindEdge() => FindMacApp("Microsoft Edge");

	/** The executable inside /Applications/<name>.app (or ~/Applications). **/
	static string? FindMacApp(string name)
	{
		foreach (var apps in new[] { "/Applications", Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), "Applications") })
		{
			var path = Path.Combine(apps, name + ".app", "Contents", "MacOS", name);
			if (File.Exists(path))
				return path;
		}
		return null;
	}
#else

	static string? FindChrome() =>
		AppPath("chrome.exe") ?? FirstExisting(@"Google\Chrome\Application\chrome.exe",
			Environment.SpecialFolder.ProgramFiles, Environment.SpecialFolder.ProgramFilesX86, Environment.SpecialFolder.LocalApplicationData);

	static string? FindEdge() =>
		AppPath("msedge.exe") ?? FirstExisting(@"Microsoft\Edge\Application\msedge.exe",
			Environment.SpecialFolder.ProgramFilesX86, Environment.SpecialFolder.ProgramFiles);

	static string? FirstExisting(string relative, params Environment.SpecialFolder[] roots)
	{
		foreach (var root in roots)
		{
			var path = Path.Combine(Environment.GetFolderPath(root), relative);
			if (File.Exists(path))
				return path;
		}
		return null;
	}

	static string? AppPath(string exe)
	{
		foreach (var hive in new[] { Registry.CurrentUser, Registry.LocalMachine })
		{
			using var key = hive.OpenSubKey($@"SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths\{exe}");
			if (key?.GetValue("") is string path && File.Exists(path))
				return path;
		}
		return null;
	}
#endif
}
