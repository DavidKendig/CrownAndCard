// SPDX-License-Identifier: AGPL-3.0-or-later
using System;
using System.IO;
using System.Text;

namespace CrownAndCard.Launcher;

/** Keep corrupt data files and very long game sessions out of the launcher's working set. **/
static class LocalText
{
	public const int MaxJsonBytes = 2 * 1024 * 1024;
	const int MaxLogBytes = 4 * 1024 * 1024;
	public const int MaxLogLines = 50000;
	public const string Omitted = "Earlier lines omitted. The full log is in the session folder.";

	public static string ReadJson(string path)
	{
		using var file = File.OpenRead(path);
		if (file.Length > MaxJsonBytes) throw new InvalidDataException("JSON file exceeds 2 MiB");
		using var reader = new StreamReader(file, new UTF8Encoding(false, true));
		return reader.ReadToEnd();
	}

	/** Snapshot the tail, even if the recorder is still appending. Never decode a partial first line. **/
	public static string[] ReadLog(string path, out bool truncated)
	{
		using var file = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete);
		long length = file.Length;
		int take = (int)Math.Min(length, MaxLogBytes + 1);
		file.Position = length - take;
		using var reader = new BinaryReader(file);
		var bytes = reader.ReadBytes(take);
		truncated = length > MaxLogBytes;
		int start = 0;
		if (truncated)
		{
			int newline = Array.IndexOf(bytes, (byte)'\n');
			if (newline < 0) return [];
			start = newline + 1;
		}
		// Count backwards, ignoring the optional final newline. Bound the number
		// of strings before splitting even if the file is all very short lines.
		for (int i = bytes.Length - 2, lines = 1; i >= start; i--)
			if (bytes[i] == '\n' && ++lines > MaxLogLines)
			{
				start = i + 1;
				truncated = true;
				break;
			}
		return Encoding.UTF8.GetString(bytes, start, bytes.Length - start).TrimStart('\uFEFF')
			.Replace("\r\n", "\n").Split(['\n'], StringSplitOptions.RemoveEmptyEntries);
	}
}
