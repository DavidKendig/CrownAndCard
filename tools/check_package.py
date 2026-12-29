# SPDX-License-Identifier: AGPL-3.0-or-later
"""Checks that a packaged game (dist/CrownAndCard) has everything it needs to run on another PC.

    python tools/check_package.py dist/CrownAndCard

launcher/build.ps1 -Package runs it before it makes the zip and the installer.
Only what comes with Windows 10 and 11 may be missing from the package:

- every file of the launcher, the game, Haxen and the licenses is there;
- the game is of the version in version.json (a forgotten rebuild ships an old game);
- every library the game loads is there, with every DLL those need in turn.
  A PC with developer tools hides a missing Visual C++ runtime, a player's doesn't;
- Haxen's page loads nothing the package lacks.
"""
import json
import os
import re
import struct
import sys

FILES = """CrownAndCardLauncher.exe CrownAndCardLauncher.exe.config cc_vorbis.dll music/menu-loop-dark.ogg version.json
LICENSE LICENSE-ASSETS web/haxen.html web/haxen.js native/hl.exe native/libhl.dll native/game.hl native/cc_entropy.hdll""".split()

# In System32 on many PCs, but put there by other programs' installers.
NOT_WINDOWS = re.compile(r"(msvcp|vcruntime|msvcr|concrt|vcomp|vccorlib|mfc)\d", re.I)


def native_libraries(path):
    """The .hdll libraries a HashLink bytecode file loads when it starts (HashLink's src/code.c)."""
    with open(path, "rb") as f:
        data = f.read()
    if data[:3] != b"HLB":
        sys.exit(f"{path} isn't HashLink bytecode.")
    version, at = data[3], 4

    def number():
        nonlocal at
        a = data[at]
        size = 1 if a < 0x80 else 2 if a < 0xC0 else 4
        value = int.from_bytes(data[at:at + size], "big") & {1: 0x7F, 2: 0x1FFF, 4: 0x1FFFFFFF}[size]
        at += size
        return value

    def skip(count):
        for _ in range(count):
            number()

    def block():
        nonlocal at
        size = struct.unpack_from("<I", data, at)[0]
        at += 4 + size
        return at - size

    def strings(count):
        start, out = block(), []
        for _ in range(count):
            size = number()
            out.append(data[start:start + size])
            start += size + 1
        return out

    debug = number() & 1
    ints, floats, texts, blobs = number(), number(), number(), number() if version >= 5 else 0
    types, globals_, natives, _functions = number(), number(), number(), number()
    skip((1 if version >= 4 else 0) + 1)
    at += 4 * ints + 8 * floats
    names = strings(texts)
    if version >= 5:
        block()
        skip(blobs)
    if debug:
        strings(number())
    for _ in range(types):
        kind = data[at]
        at += 1
        if kind in (10, 20):  # functions
            count = data[at]
            at += 1
            skip(count + 1)
        elif kind in (11, 21):  # classes
            skip(3)
            fields, methods, bindings = number(), number(), number()
            skip(2 * fields + 3 * methods + 2 * bindings)
        elif kind in (14, 17, 19, 22):  # wrapped types
            skip(1)
        elif kind == 15:  # structures
            skip(2 * number())
        elif kind == 18:  # enums
            skip(2)
            for _ in range(number()):
                skip(1)
                skip(number())
    skip(globals_)
    found = set()
    for _ in range(natives):
        library = names[number()].decode()
        skip(3)
        if library == "?cc_entropy" or not library.startswith("?"):  # Windows releases require the randomness bridge.
            found.add(library.lstrip("?"))
    return sorted(found - {"std"})  # std is libhl.dll itself


def imports(path):
    """The DLLs a Windows program or library needs to be loaded."""
    with open(path, "rb") as f:
        data = f.read()
    pe = struct.unpack_from("<I", data, 0x3C)[0]
    sections, optional = struct.unpack_from("<H", data, pe + 6)[0], struct.unpack_from("<H", data, pe + 20)[0]
    table = pe + 24 + optional
    rows = [struct.unpack_from("<IIII", data, table + 40 * i + 8) for i in range(sections)]

    def offset(address):
        return next(address - start + raw for size, start, stored, raw in rows if start <= address < start + max(size, stored))

    wide = struct.unpack_from("<H", data, pe + 24)[0] == 0x20B
    address = struct.unpack_from("<I", data, pe + 24 + (112 if wide else 96) + 8)[0]
    out = []
    while address:
        name = struct.unpack_from("<I", data, offset(address) + 12)[0]
        if name == 0:
            break
        start = offset(name)
        out.append(data[start:data.index(b"\0", start)].decode())
        address += 20
    return out


def main():
    root = sys.argv[1]
    problems = [f"{f} is missing." for f in FILES if not os.path.isfile(os.path.join(root, f))]
    for obsolete in ("web/index.html", "web/game.js", "web/game.js.map", "bin/dev/game.hl"):
        if os.path.exists(os.path.join(root, obsolete)):
            problems.append(f"{obsolete} should not ship.")
    if not problems:
        with open(os.path.join(root, "version.json"), encoding="utf-8") as f:
            version = json.load(f)["version"]
        with open(os.path.join(root, "native/game.hl"), "rb") as game:
            bytecode = game.read()
            if version.encode() not in bytecode:
                problems.append(f"native/game.hl isn't version {version}: build it again.")
            if b"dev-windowed" in bytecode or b"Test error (F10" in bytecode:
                problems.append("Developer tools in native/game.hl. Rebuild with haxe build-hl.hxml.")

        native = os.path.join(root, "native")
        there = {f.lower(): f for f in os.listdir(native)}
        windows = os.path.join(os.environ.get("SystemRoot", r"C:\Windows"), "System32")
        libraries = native_libraries(os.path.join(native, "game.hl"))
        todo, seen = [("game.hl", library + ".hdll") for library in libraries] + [("The launcher", "hl.exe")], set()
        while todo:
            user, name = todo.pop()
            if name.lower() in seen:
                continue
            seen.add(name.lower())
            if name.lower() in there:
                todo += [(name, needed) for needed in imports(os.path.join(native, there[name.lower()]))]
            elif NOT_WINDOWS.match(name) or not (name.lower().startswith("api-ms-win-") or os.path.isfile(os.path.join(windows, name))):
                problems.append(f"{user} needs {name}, which is neither in native\\ nor part of Windows.")
        for needed in imports(os.path.join(root, "cc_vorbis.dll")):
            if NOT_WINDOWS.match(needed):
                problems.append(f"cc_vorbis.dll needs {needed}, which isn't part of Windows.")

        with open(os.path.join(root, "web/haxen.html"), encoding="utf-8") as f:
            for link in re.findall(r"""<(?:script|link|img)\b[^>]*?(?:src|href)\s*=\s*["']([^"']+)""", f.read()):
                if not link.startswith("data:") and not os.path.isfile(os.path.join(root, "web", link)):
                    problems.append(f"web/haxen.html loads {link}, which isn't in the package.")
    if problems:
        sys.exit("The package isn't complete:\n  " + "\n  ".join(problems))
    count = sum(len(files) for _, _, files in os.walk(root))
    print(f"The package is complete: version {version}, {count} files, native libraries {', '.join(libraries)}.")


if __name__ == "__main__":
    main()
