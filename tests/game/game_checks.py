# SPDX-License-Identifier: AGPL-3.0-or-later
"""
Builds the game with its checks (GameChecks.hx) and runs them: keys, mouse, controllers, the menus and the screen, which the
unit tests can't reach.

    python tests/game/game_checks.py                       builds, then every check
    python tests/game/game_checks.py --built bin/x.hl      runs a build that's there already
    python tests/game/game_checks.py --hl C:/hashlink/hl.exe
    python tests/game/game_checks.py --reports             also test F10 in the launcher after launcher/build.ps1 -Verify

Windows only. The game always fills the screen, so it runs on a desktop of its own that nobody sees, without sound, and with a
data folder of its own: never near the player's saves.
"""
import argparse
import ctypes
import json
import os
import shutil
import subprocess
import sys
import tempfile
import time
from ctypes import wintypes
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
LONGEST = 120  # seconds a game may take

# Several games at a time, each with a world of its own.
RUNS = [
    # What an older launcher still asks for changes nothing.
    {"checks": "screen,menu,start,mouse,pads,rack,plan,tap", "options": ["--fullscreen=0", "--windowWidth=800", "--windowHeight=600", "--scaling=integer"]},
    {"checks": "storm,chess,door,drive"},
    {"checks": "sitting"},
    {"checks": "prompts,mapFiles", "map": "rope"},
    {"checks": "rooms,door", "map": "first"},
    {"checks": "console", "options": ["--dev-windowed"]},
    {"trouble": "An error while the world is built ends the game and says why, instead of leaving a black screen"},
]


def maps(folder: Path):
    folder.mkdir(parents=True)
    house = json.loads((ROOT / "res/maps/manor.json").read_text(encoding="utf-8"))
    house["fixtures"].append({"type": "velvetRope", "x": 53, "y": 12})
    (folder / "rope.json").write_text(json.dumps(house), encoding="utf-8")
    (folder / "unreadable.json").mkdir()
    (folder / "broken.json").write_text('{"format":"crown-and-card-map","version":3,"rows":[]}', encoding="utf-8")
    (folder / "oversize.json").write_bytes(b" " * (2 * 1024 * 1024 + 1))
    shutil.copy(ROOT / "tests/maps/first-manor-0.26.005.json", folder / "first.json")


def play(hl: Path, built: Path, data: Path, reports: bool) -> int:
    """Runs the games, on whichever desktop this is on, and prints how each check went. Returns how many failed."""
    maps(data / "CrownAndCard" / "maps")
    env = dict(os.environ, LOCALAPPDATA=str(data), ALSOFT_DRIVERS="null")
    games = []
    for i, run in enumerate(RUNS):
        out = open(data / f"game{i}.log", "w+", encoding="utf-8", errors="replace")
        # The address is there so that an error isn't shown in a message box. Nobody listens at it.
        command = [str(hl), str(built), "--renderHeight=480", "--telemetry=http://127.0.0.1:9/", "--checks=" + run.get("checks", ""),
                   *run.get("options", []), *(["--map=" + run["map"]] if "map" in run else []), *(["--trouble=1"] if "trouble" in run else [])]
        games.append((run, out, subprocess.Popen(command, cwd=built.parent, env=env, stdin=subprocess.DEVNULL, stdout=out, stderr=out)))
    end, bad = time.time() + LONGEST, 0
    for run, out, game in games:
        try:
            code = game.wait(max(1, end - time.time()))
        except subprocess.TimeoutExpired:
            game.kill()
            game.wait()
            code = "none: it took too long"
        out.seek(0)
        said = out.read()
        out.close()
        if "trouble" in run:
            fine = code == 3 and "no room for a texture" in said
            print(("ok   " if fine else "FAIL ") + "trouble" + ("" if fine else f": {run['trouble']}. Exit code {code}\n{said[-2000:]}"))
            bad += not fine
            continue
        done = said.split("CHECK ")[1:]
        for line in done:
            fine = line.startswith("ok ")
            print("ok   " + line.split()[1] if fine else "FAIL " + line[len("FAILED "):].split("\n\n")[0].rstrip()[:1500])
            bad += not fine
        missing = len(run["checks"].split(",")) - len(done)
        errors = [line for line in said.split("\n") if " ERROR " in line]
        if missing or errors or (code != 0 and not any(line.startswith("FAILED ") for line in done)):
            bad += 1
            print(f"FAIL {run['checks']}: {missing} without a result, exit code {code}\n" + ("\n".join(errors) or said[-2000:]))
    if not list((data / "CrownAndCard/screenshots").glob("*.png")):
        print("FAIL no developer screenshot from F12")
        bad += 1
    if reports:
        verifier = ROOT / "launcher/bin/verify/VerifyLocalApi.exe"
        if not verifier.is_file():
            raise SystemExit("Build the verifier with launcher/build.ps1 -Verify first")
        result = subprocess.run([verifier, "--native-reports", hl, built], env=env, stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT, timeout=150, text=True, errors="replace")
        print(result.stdout.rstrip())
        bad += result.returncode != 0
    print("GAME CHECKS", "OK" if not bad else f"{bad} failed")
    return bad


def out_of_sight(command) -> int:
    """Runs `command` on a desktop of its own and returns its exit code. What it starts stays there too."""
    class Startup(ctypes.Structure):
        _fields_ = [("size", wintypes.DWORD), ("reserved", wintypes.LPWSTR), ("desktop", wintypes.LPWSTR), ("title", wintypes.LPWSTR), ("numbers", wintypes.DWORD * 8),
                    ("show", wintypes.WORD), ("more", wintypes.WORD), ("reserved2", ctypes.c_void_p), ("handles", wintypes.HANDLE * 3)]

    class Process(ctypes.Structure):
        _fields_ = [("process", wintypes.HANDLE), ("thread", wintypes.HANDLE), ("pid", wintypes.DWORD), ("tid", wintypes.DWORD)]

    user, kernel = ctypes.WinDLL("user32", use_last_error=True), ctypes.WinDLL("kernel32", use_last_error=True)
    user.CreateDesktopW.restype = wintypes.HANDLE
    name = f"CrownChecks{os.getpid()}"
    if not user.CreateDesktopW(name, None, None, 0, 0x10000000, None):
        raise ctypes.WinError(ctypes.get_last_error())
    start, made, code = Startup(), Process(), wintypes.DWORD()
    start.size, start.desktop = ctypes.sizeof(start), name
    line = ctypes.create_unicode_buffer(subprocess.list2cmdline(command))
    if not kernel.CreateProcessW(None, line, None, None, False, 0x08000000, None, None, ctypes.byref(start), ctypes.byref(made)):
        raise ctypes.WinError(ctypes.get_last_error())
    kernel.WaitForSingleObject(made.process, 0xFFFFFFFF)
    kernel.GetExitCodeProcess(made.process, ctypes.byref(code))
    return code.value


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--hl", type=Path, default=ROOT / "native/hl.exe", help="HashLink (tools/fetch_hashlink.ps1 puts it in native)")
    ap.add_argument("--built", type=Path)
    ap.add_argument("--reports", action="store_true")
    ap.add_argument("--inside", type=Path, help=argparse.SUPPRESS)
    a = ap.parse_args()
    if a.inside:
        with open(a.inside / "result.txt", "w", encoding="utf-8") as sys.stdout:
            raise SystemExit(min(play(a.hl, a.built, a.inside, a.reports), 100))
    if a.built is None:
        a.built = ROOT / "bin/game-checks.hl"
        a.built.parent.mkdir(exist_ok=True)
        subprocess.run("haxe tests-game.hxml", cwd=ROOT, shell=True, check=True)
    if not a.hl.exists():
        raise SystemExit(f"{a.hl} is missing; run tools/fetch_hashlink.ps1")
    with tempfile.TemporaryDirectory(prefix="crown-checks-", ignore_cleanup_errors=True) as data:
        failed = out_of_sight([sys.executable, str(Path(__file__).resolve()), "--hl", str(a.hl.resolve()), "--built", str(a.built.resolve()),
                               "--inside", data, *(["--reports"] if a.reports else [])])
        sys.stdout.reconfigure(encoding="utf-8")
        result = Path(data) / "result.txt"
        print(result.read_text(encoding="utf-8").rstrip() if result.exists() else "The checks didn't start")
    raise SystemExit(failed)
