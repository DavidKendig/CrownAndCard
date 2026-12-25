# SPDX-License-Identifier: AGPL-3.0-or-later
"""Build the storm's rain and thunder in res/audio/weather from public-domain field recordings.

    python tools/build_weather.py [--sources DIR] [name ...]

Needs ffmpeg and ffprobe on the PATH. Downloads each recording once into DIR
(default: a crown-weather folder in the system's temporary files), checks it
against the SHA-256 below, then cuts, filters, levels and encodes it. Name
sounds to build only those. Sources and credits: res/audio/weather/README.md.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
import hashlib
from pathlib import Path
import re
import subprocess
import tempfile
import urllib.request

OUT = Path(__file__).resolve().parent.parent / "res/audio/weather"
RATE = 48000

# Every recording is CC0 1.0 on its own page. Key: (download, SHA-256).
SOURCES = {
    "870824": ("https://cdn.freesound.org/previews/870/870824_18412227-hq.ogg",
        "706646734db16efc0a96f05d50126971d72bfbd882964313de4699c5c957c90d"),
    "881551": ("https://cdn.freesound.org/previews/881/881551_5999784-hq.ogg",
        "857644733c835c3cd559f84e4b5f3d8d4142e399b75f727fe5c30a7d0c8665c4"),
    "616530": ("https://cdn.freesound.org/previews/616/616530_97550-hq.ogg",
        "2a8c409b3d0a5696b33efd714ea6de0543026ae9998e971cde41b550f70166e7"),
    "660701": ("https://cdn.freesound.org/previews/660/660701_11519060-hq.ogg",
        "7d1847a037989aae3fd306faffd69fb2bc43842f9876885f8e08d0c350938a13"),
    "734236": ("https://cdn.freesound.org/previews/734/734236_2391840-hq.ogg",
        "7d1fe6d604fd71290ee9f00a5893237472d8e8170a9f0ffbf108601466734721"),
    "428603": ("https://cdn.freesound.org/previews/428/428603_522747-hq.ogg",
        "44a289d769e1fa757343773810ff8bbb494cf63934dd22ae37354b504359f4eb"),
    "844420": ("https://cdn.freesound.org/previews/844/844420_14079354-hq.ogg",
        "ecfbd0afd70af939d934be4ebb9de732e171082b85233751361f07b076668c23"),
    "717909": ("https://cdn.freesound.org/previews/717/717909_97550-hq.ogg",
        "c72a8992139beac55bb102a469cfec0211a4084996d8b9803fa565b5ee557029"),
    "693300": ("https://cdn.freesound.org/previews/693/693300_9617223-hq.ogg",
        "8f87c075687551bf040292c8aa616dff7d71d07b7c38b825a0754053da69bc7b"),
    "476739": ("https://cdn.freesound.org/previews/476/476739_10180177-hq.ogg",
        "d35369ab1d79ddd7ef33f7ec442075f09124682ccbaef712e9c03f474dc69578"),
    "616980": ("https://cdn.freesound.org/previews/616/616980_97550-hq.ogg",
        "87bcd9394b898a7aa1d37bca589d88319ae3a1d0f7ef0287e849c409e6891ca8"),
    "bsb2718": ("https://bigsoundbank.com/UPLOAD/flac/2718.flac",
        "687a2ed723f767c4c959328f5f8acb441b137671eeeb17760da0b467196f6234"),
    "717890": ("https://cdn.freesound.org/previews/717/717890_97550-hq.ogg",
        "12d5740cc499801bfd9cdc25be0812391e3e67a0895a4186cb348442c7470751"),
    "bsb3181": ("https://bigsoundbank.com/UPLOAD/flac/3181.flac",
        "1660a7d8a08cc216e02814636db5d978ad62cc5adb8b945f8aa70fcb4a277029"),
    "bsb3184": ("https://bigsoundbank.com/UPLOAD/flac/3184.flac",
        "ace02a648033062f971bfd0691573dc68242ecbb2ac5860b3515c32653109aad"),
}

# A rain bed is 60 seconds, which the game crossfades into the next pass.
# Each layer: source, start, level against the first layer in dB, filters.
RAIN_SECONDS = 60
RAIN_LUFS = -22
RAIN = {
    # Rain on leaves and wet ground, with a wider, softer take on garden plants under it.
    "rain-open": [
        ("870824", 20, 0, ["highpass=f=60", "highshelf=f=7000:g=-2"]),
        ("881551", 35, -8, ["highpass=f=150", "pan=stereo|c0=.8*c0+.2*c1|c1=.2*c0+.8*c1"]),
    ],
    # Rain on a skylight from below, with a greenhouse roof under it.
    "rain-glass": [
        ("616530", 14, 0, ["highpass=f=85", "lowpass=f=10000"]),
        ("660701", 186, -5, ["highpass=f=85", "lowpass=f=10000"]),
    ],
    # A room with skylights, dulled as if by walls, with a loft's drumming under it.
    "rain-indoors": [
        ("734236", 199, 0, ["highpass=f=75", "lowpass=f=3200"]),
        ("428603", 72, -12, ["highpass=f=80", "lowpass=f=3200"]),
    ],
}

# Thunder: source, start, seconds, fade-in, fade-out, filters, and where the treble
# goes, as (from second, over seconds, down to Hz), which hides hiss and drips in the tail.
# Levels are the loudest 0.4 seconds in LUFS, so the clips of a kind are equally loud.
THUNDER_LUFS = {"near": -10, "middle": -13, "far": -16}
THUNDER = {
    # Near clips begin right at the crack, because the game starts them when the sound arrives.
    "thunder-near-1": ("844420", 5.325, 22, .002, 7, ["highpass=f=28"], (4, 5, 3000)),
    "thunder-near-2": ("717909", 3.795, 16.5, .002, 5, ["highpass=f=28"], (3, 4, 2500)),
    "thunder-near-3": ("693300", 63.655, 18, .002, 6, ["highpass=f=28"], (4, 5, 3000)),
    "thunder-middle-1": ("476739", 6.2, 18, .1, 6, ["highpass=f=30", "lowpass=f=6000"], (4, 4, 2500)),
    "thunder-middle-2": ("616980", 2.6, 21, .2, 7, ["highpass=f=30", "lowpass=f=6000"], (6, 4, 2000)),
    "thunder-middle-3": ("bsb2718", .25, 20, .05, 6, ["highpass=f=30", "lowpass=f=6000"], (4, 4, 2500)),
    "thunder-far-1": ("717890", 2.5, 22, .5, 8, ["highpass=f=30", "lowpass=f=2000"], (4, 4, 1200)),
    "thunder-far-2": ("bsb3181", .25, 28, .3, 9, ["highpass=f=30", "lowpass=f=2000"], (4, 4, 1200)),
    "thunder-far-3": ("bsb3184", 10, 22, .8, 8, ["highpass=f=30", "lowpass=f=2000"], (4, 4, 1200)),
}


def ffmpeg(*args):
    return subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-nostdin", *map(str, args)],
                          check=True, capture_output=True, text=True, errors="replace").stderr


def source(name, folder):
    url, digest = SOURCES[name]
    path = folder / (name + Path(url).suffix)
    if not path.exists():
        print("  downloading", url)
        request = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
        with urllib.request.urlopen(request, timeout=120) as reply:
            path.write_bytes(reply.read())
    if hashlib.sha256(path.read_bytes()).hexdigest() != digest:
        raise SystemExit(f"{path} is not the recording this was built from. Delete it to download it again.")
    return path


def loudness(path):
    """Integrated loudness in LUFS, and true peak in dB."""
    log = ffmpeg("-i", path, "-af", "ebur128=peak=true", "-f", "null", "-")
    return tuple(float(re.findall(p + r":\s+(-?[\d.]+)", log)[-1]) for p in ("I", "Peak"))


def loudest(path):
    """Loudness of the loudest 0.4 seconds, in LUFS."""
    return max(map(float, re.findall(r" M:\s*(-?[\d.]+)", ffmpeg("-i", path, "-af", "ebur128", "-f", "null", "-"))))


def cut(recording, start, seconds, filters, out):
    """Cuts a stretch as 32-bit float stereo, so nothing clips until the levels are set."""
    chain = ",".join(["aformat=sample_fmts=fltp:channel_layouts=stereo", f"aresample={RATE}", *filters])
    # The extra second lets the filters settle before the cut begins.
    lead = min(1, start)
    chain += f",atrim=start={lead}:duration={seconds},asetpts=PTS-STARTPTS"
    ffmpeg("-y", "-ss", start - lead, "-t", seconds + lead + 1, "-i", recording, "-af", chain, "-c:a", "pcm_f32le", out)


def encode(wav, name, filters):
    ffmpeg("-y", "-i", wav, "-af", ",".join(filters), "-map_metadata", -1, "-bitexact", "-ar", RATE,
           "-c:a", "libvorbis", "-q:a", 5, OUT / (name + ".ogg"))


def rain(name, layers, folder, work):
    wavs = []
    for i, (recording, start, level, filters) in enumerate(layers):
        wavs.append(work / f"{name}-{i}.wav")
        cut(source(recording, folder), start, RAIN_SECONDS, filters, wavs[-1])
    gains = [RAIN_LUFS - loudness(w)[0] + layer[2] for w, layer in zip(wavs, layers)]
    mixed = work / f"{name}.wav"
    inputs = [a for w in wavs for a in ("-i", w)]
    graph = ";".join(f"[{i}]volume={g:.2f}dB[l{i}]" for i, g in enumerate(gains))
    graph += ";" + "".join(f"[l{i}]" for i in range(len(wavs))) + f"amix={len(wavs)}:normalize=0"
    ffmpeg("-y", *inputs, "-filter_complex", graph, "-c:a", "pcm_f32le", mixed)
    # A lone drop that jumps out would give away the repeat, so the limiter holds it down.
    encode(mixed, name, [f"volume={RAIN_LUFS - loudness(mixed)[0]:.2f}dB", "alimiter=limit=.45:level=0:attack=2:release=60"])


def thunder(name, recording, start, seconds, fade_in, fade_out, filters, soften, folder, work):
    wav, soft = work / f"{name}.wav", work / f"{name}-soft.wav"
    cut(source(recording, folder), start, seconds, filters, wav)
    at, over, hz = soften
    graph = (f"asplit[a][b];[a]afade=t=out:st={at}:d={over}[full];"
             f"[b]lowpass=f={hz},afade=t=in:st={at}:d={over}[dull];[full][dull]amix=2:normalize=0,"
             f"afade=t=in:d={fade_in},afade=t=out:st={seconds - fade_out}:d={fade_out}")
    ffmpeg("-y", "-i", wav, "-filter_complex", graph, "-c:a", "pcm_f32le", soft)
    # The limiter shaves the crack's tallest spikes, which leaves room for the boom. Its slow release keeps the bass clean.
    level = THUNDER_LUFS[name.split("-")[1]] - loudest(soft)
    encode(soft, name, [f"volume={level:.2f}dB", "alimiter=limit=.84:level=0:attack=4:release=250"])


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("names", nargs="*", metavar="name", help="sounds to build (default: all)")
    parser.add_argument("--sources", type=Path, default=Path(tempfile.gettempdir()) / "crown-weather", metavar="DIR")
    args = parser.parse_args()
    unknown = set(args.names) - set(RAIN) - set(THUNDER)
    if unknown:
        parser.error("no such sound: " + ", ".join(sorted(unknown)))
    args.sources.mkdir(parents=True, exist_ok=True)
    OUT.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as work, ThreadPoolExecutor(4) as pool:
        def build(name):
            if name in RAIN:
                rain(name, RAIN[name], args.sources, Path(work))
            else:
                thunder(name, *THUNDER[name], args.sources, Path(work))
            built = OUT / (name + ".ogg")
            level, peak = loudness(built)
            return f"{name}: {level} LUFS, loudest {loudest(built)}, peak {peak} dB, {built.stat().st_size // 1024} KB"

        for line in pool.map(build, args.names or [*RAIN, *THUNDER]):
            print(line)


if __name__ == "__main__":
    main()
