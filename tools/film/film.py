# SPDX-License-Identifier: AGPL-3.0-or-later
"""
Films the game along a script of shots (Film.hx says what a shot is), out of sight, frame by frame.

    python tools/film/film.py tools/film/drive.json video/Manor-Drive.mp4
    python tools/film/film.py tools/film/drive.json --stills folder    one picture from the middle of each shot
    python tools/film/film.py ... --only 2,3 --built bin/film.hl       just these shots; a build that's there already

Windows only, with ffmpeg on the PATH. The game runs on a desktop of its own that nobody sees, without sound and with a data
folder of its own: never near the player's saves. Several copies film a few shots each. The storm's sounds come from
res/audio/weather: the rain all through, and thunder after each strike in the script.
"""
import argparse
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(ROOT / "tests/game"))
from game_checks import out_of_sight  # noqa: E402

WEATHER = ROOT / "res/audio/weather"


def parts(shots, only, copies):
    """Shares the shots out in order, about as many seconds to each copy of the game."""
    total, share, groups, sofar = sum(shots[i]["seconds"] for i in only), [], [], 0.0
    for i in only:
        share.append(i)
        sofar += shots[i]["seconds"]
        if sofar >= total * (len(groups) + 1) / copies - .01:
            groups.append(share)
            share = []
    return groups + ([share] if share else [])


def film(a, folder: Path) -> int:
    shots = json.loads(a.script.read_text(encoding="utf-8"))
    only = [int(n) for n in a.only.split(",")] if a.only else list(range(len(shots)))
    env, games = dict(os.environ, ALSOFT_DRIVERS="null"), []
    for n, group in enumerate(parts(shots, only, a.copies)):
        data = folder / f"data{n}"
        data.mkdir()
        log = open(folder / f"part{n}.log", "w+", encoding="utf-8", errors="replace")
        out = a.stills if a.stills else folder / f"part{n}.mkv"
        command = [str(a.hl), str(a.built), "--dev-windowed=1", f"--renderHeight={a.lines}", "--showFps=0", f"--script={a.script}", f"--out={out}", f"--fps={a.fps}",
                   "--only=" + ",".join(map(str, group))]
        games.append((log, out, subprocess.Popen(command, cwd=a.built.parent, env=dict(env, LOCALAPPDATA=str(data)), stdin=subprocess.DEVNULL, stdout=log, stderr=log)))
    bad = 0
    for log, out, game in games:
        try:
            code = game.wait(900)
        except subprocess.TimeoutExpired:
            game.kill()
            code = "took too long"
        log.seek(0)
        said = log.read()
        print("\n".join(line for line in said.split("\n") if line.startswith(("SHOT", "FILM", "FRAME")) or "ERROR" in line or "Exception" in line))
        if code != 0:
            bad += 1
            print(f"FAILED ({code})\n{said[-3000:]}")
    if bad or a.stills:
        return bad
    (folder / "list.txt").write_text("".join(f"file '{out.as_posix()}'\n" for _, out, _ in games), encoding="utf-8")
    seconds = sum(shots[i]["seconds"] for i in only)
    inputs, mix, at = [], [], 0.0
    for i in only:
        for k, strike in enumerate(shots[i].get("strikes", [])):
            n = len(mix)
            inputs += ["-i", str(WEATHER / f"thunder-middle-{n % 3 + 1}.ogg")]
            when = int((at + strike[0] + .9) * 1000)
            mix.append(f"[{n + 2}:a]aresample=48000,adelay={when}|{when},volume=0.9[t{n}]")
        at += shots[i]["seconds"]
    graph = ";".join(["[1:a]aresample=48000,volume=0.55[r]"] + mix) + ";[r]" + "".join(f"[t{n}]" for n in range(len(mix))) \
        + f"amix=inputs={len(mix) + 1}:normalize=0,alimiter=limit=0.9,afade=t=in:d=0.6,afade=t=out:st={seconds - 1.2}:d=1.2[a]"
    joined = subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "concat", "-safe", "0", "-i", str(folder / "list.txt"), "-stream_loop", "-1", "-i", str(WEATHER / "rain-open.ogg"), *inputs,
                           "-filter_complex", graph, "-map", "0:v", "-map", "[a]", "-t", str(seconds), "-c:v", "libx264", "-preset", "slow", "-crf", str(a.crf), "-pix_fmt", "yuv420p",
                           "-movflags", "+faststart", "-c:a", "aac", "-b:a", "160k", str(a.video)], stdin=subprocess.DEVNULL, capture_output=True, text=True, errors="replace")
    print(joined.stderr.rstrip() or f"{a.video}: {seconds} s")
    return joined.returncode


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("script", type=Path)
    ap.add_argument("video", type=Path, nargs="?")
    ap.add_argument("--stills", type=Path)
    ap.add_argument("--only")
    ap.add_argument("--fps", type=int, default=60)
    ap.add_argument("--lines", type=int, default=720)
    ap.add_argument("--crf", type=int, default=30)
    ap.add_argument("--copies", type=int, default=3)
    ap.add_argument("--hl", type=Path, default=ROOT / "native/hl.exe")
    ap.add_argument("--built", type=Path)
    ap.add_argument("--inside", type=Path, help=argparse.SUPPRESS)
    a = ap.parse_args()
    if a.inside:
        with open(a.inside / "result.txt", "w", encoding="utf-8") as sys.stdout:
            sys.stderr = sys.stdout
            raise SystemExit(film(a, a.inside))
    if not a.video and not a.stills:
        raise SystemExit("Say where the video goes, or --stills and a folder")
    if a.built is None:
        a.built = ROOT / "bin/film.hl"
        a.built.parent.mkdir(exist_ok=True)
        subprocess.run("haxe tools/film/film.hxml", cwd=ROOT, shell=True, check=True)
    if a.stills:
        a.stills.mkdir(parents=True, exist_ok=True)
    again = [str(a.script.resolve())] + ([str(a.video.resolve())] if a.video else []) + (["--stills", str(a.stills.resolve())] if a.stills else []) + (["--only", a.only] if a.only else [])
    for name in ("fps", "lines", "crf", "copies"):
        again += ["--" + name, str(getattr(a, name))]
    with tempfile.TemporaryDirectory(prefix="crown-film-", ignore_cleanup_errors=True) as folder:
        failed = out_of_sight([sys.executable, str(Path(__file__).resolve()), *again, "--hl", str(a.hl.resolve()), "--built", str(a.built.resolve()), "--inside", folder])
        sys.stdout.reconfigure(encoding="utf-8")
        result = Path(folder) / "result.txt"
        print(result.read_text(encoding="utf-8").rstrip() if result.exists() else "The film didn't start")
    raise SystemExit(failed)
