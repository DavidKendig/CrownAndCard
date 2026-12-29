// SPDX-License-Identifier: AGPL-3.0-or-later
using System;
using System.Diagnostics;
using System.IO;

namespace CrownAndCard.Launcher;

/**
	Opens Haxen, the map editor, which is a web page: served by the launcher's
	LocalServer and shown as a Chrome/Edge app window with its own data folder,
	apart from the player's own browser windows. Haxen saves maps and asks for
	play tests through the launcher's local API.
**/
static class HaxenWindow
{
	public static void Open(LocalServer server, string webDir)
	{
		server.WebRoot = webDir;
		var url = $"{server.BaseUrl}haxen.html?api={Uri.EscapeDataString(server.ApiUrl)}";
		var browser = GameLocator.FindBrowser();
		if (browser == null)
		{
			Process.Start(new ProcessStartInfo(url) { UseShellExecute = true });
			return;
		}
		var profile = Paths.HaxenProfileDir(browser);
		Directory.CreateDirectory(profile);
		var args = string.Join(" ",
			$"--app=\"{url}\"",
			$"--user-data-dir=\"{profile}\"",
			"--guest",
			"--window-size=1440,900",
			"--no-first-run",
			"--no-default-browser-check",
			"--disable-background-mode");
		Log.Write("Opening Haxen");
		Process.Start(new ProcessStartInfo(browser, args) { UseShellExecute = false });
	}
}
