// SPDX-License-Identifier: AGPL-3.0-or-later
package core;

/**
	Reads the options the launcher passes in: `--key=value` command-line
	arguments (see Settings and Telemetry for the keys).
**/
class LaunchOptions {
	public static function read():Map<String, String> {
		var out = new Map<String, String>();
		for (arg in Sys.args()) {
			if (!StringTools.startsWith(arg, "--"))
				continue;
			var eq = arg.indexOf("=");
			if (eq < 0)
				out.set(arg.substr(2), "1");
			else
				out.set(arg.substr(2, eq - 2), arg.substr(eq + 1));
		}
		return out;
	}
}
