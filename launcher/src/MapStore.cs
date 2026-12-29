// SPDX-License-Identifier: AGPL-3.0-or-later
using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text;
using System.Text.RegularExpressions;

namespace CrownAndCard.Launcher;

/**
	Custom maps made in Haxen, one JSON file each in %LOCALAPPDATA%\CrownAndCard\maps
	(GAME_DESIGN.md §13.6). The file name is the map's name, so names are kept
	to letters, digits, spaces, dashes and underscores.
**/
sealed class MapStore
{
	/** Room for a few manors: Haxen saves Dodriec Manor as about 520 KB. **/
	public const int MaxBytes = LocalText.MaxJsonBytes;
	static readonly Regex NamePattern = new("^[A-Za-z0-9 _-]{1,40}$");
	static readonly Regex DeviceName = new("^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])$", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant);

	readonly string dir;
	readonly object gate = new();

	public MapStore(string dir) { this.dir = dir; }

	public string Folder => dir;

	/** Names of the maps built into the game (world.MapData.BUILT_IN), which custom maps can't use. **/
	static readonly string[] BuiltIn = ["manor"];

	/** A name a custom map can have. **/
	public static bool ValidName(string? name) =>
		name != null && NamePattern.IsMatch(name) && name.Trim() == name && !DeviceName.IsMatch(name)
		&& !BuiltIn.Contains(name, StringComparer.OrdinalIgnoreCase);

	public bool Exists(string name) => ValidName(name) && File.Exists(PathFor(name));

	public List<string> List()
	{
		lock (gate)
		{
			string[] files;
			try { files = Directory.GetFiles(dir, "*.json"); }
			catch (DirectoryNotFoundException) when (!File.Exists(dir)) { return []; }
			// Only a missing directory represents an empty collection. Report other
			// failures so Haxen won't treat an existing map as a new one.
			return files
				.Select(Path.GetFileNameWithoutExtension)
				.Where(ValidName)
				.OrderBy(n => n, StringComparer.OrdinalIgnoreCase)
				.ToList();
		}
	}

	public string? Read(string name)
	{
		if (!ValidName(name)) return null;
		lock (gate)
		{
			var path = PathFor(name);
			if (!File.Exists(path)) return null;
			return LocalText.ReadJson(path);
		}
	}

	/** Saves a map file. Throws ArgumentException for a bad name or anything that isn't a map. **/
	public void Write(string name, string json)
	{
		if (!ValidName(name)) throw new ArgumentException("Invalid map name");
		if (Encoding.UTF8.GetByteCount(json) > MaxBytes) throw new ArgumentException("Map is too large");
		if (Json.Obj(Json.Parse(json)) is not { } map || Json.Str(map, "format") != "crown-and-card-map"
			|| Json.Get(map, "rows") is not object[] rows || rows.Length is 0 or > 128
			|| rows[0] is not string first || first.Length is 0 or > 128 || rows.Any(r => r is not string row || row.Length != first.Length))
			throw new ArgumentException("Not a Crown & Card map");
		lock (gate)
		{
			Directory.CreateDirectory(dir);
			var path = PathFor(name);
			File.WriteAllText(path + ".tmp", json, new UTF8Encoding(false));
			if (File.Exists(path)) File.Replace(path + ".tmp", path, null);
			else File.Move(path + ".tmp", path);
		}
	}

	public bool Delete(string name)
	{
		if (!ValidName(name)) return false;
		lock (gate)
		{
			var path = PathFor(name);
			if (!File.Exists(path)) return false;
			File.Delete(path);
			return true;
		}
	}

	string PathFor(string name) => Path.Combine(dir, name + ".json");
}
