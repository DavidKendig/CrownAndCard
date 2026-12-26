# SPDX-License-Identifier: AGPL-3.0-or-later
"""Builds the Target Range's other shots from the rifle's, res/audio/range-shot.ogg.

    python tools/build_range_shots.py

Each one is the same recording at another speed, with its own weight, length and brightness, and the clack of its
action. Needs NumPy, SciPy and SoundFile.
"""
from pathlib import Path

import numpy as np
import soundfile
from scipy import signal

AUDIO = Path(__file__).resolve().parent.parent / "res/audio"
RATE = 48000


def band(x, low, high):
    return signal.sosfilt(signal.butter(2, (low, high), "band", fs=RATE, output="sos"), x, axis=0)


def shot(rifle, speed, long, thump, bright, clack, level):
    """speed above 1 is smaller and shorter. long is the seconds until the tail is 60 dB down.

    thump is (volume, from Hz, to Hz), bright a gain above 2 kHz, clack (seconds, volume, Hz), and level the first
    60 ms against the rifle's, in decibels."""
    x = signal.resample_poly(rifle, 1000, round(1000 * speed), axis=0)
    x = x[:round(long * RATE)]
    t = np.arange(len(x))[:, None] / RATE
    x = x * 10 ** (-1.2 * t / long)
    x = x + (bright - 1) * band(x, 2000, 14000)
    volume, high, low = thump
    fall = low + (high - low) * np.exp(-t / .03)
    x = x + volume * np.sin(2 * np.pi * np.cumsum(fall, axis=0) / RATE) * np.exp(-t / .045) * np.minimum(1, t / .002)
    at, volume, pitch = clack
    rng = np.random.default_rng(60)
    late = np.maximum(0, t - at)
    x = x + (t > at) * volume * band(rng.normal(0, 1, x.shape), pitch * .7, pitch * 1.5) * np.exp(-late / .008)
    x = x * np.minimum(1, (long - t) / .03).clip(0)
    x = np.tanh(x / np.abs(x).max() * 1.4)
    n = round(.06 * RATE)
    x *= np.sqrt((rifle[:n] ** 2).mean() / (x[:n] ** 2).mean()) * 10 ** (level / 20)
    return x * min(1, .92 / np.abs(x).max())


def main():
    rifle, rate = soundfile.read(AUDIO / "range-shot.ogg", always_2d=True)
    assert rate == RATE
    for name, sound in dict(
            m60=shot(rifle, .74, .62, (.20, 130, 52), 1., (.058, .05, 1500), 4),
            m9=shot(rifle, 1.18, .50, (.09, 190, 90), 1.25, (.040, .035, 3200), 0),
            p90=shot(rifle, 1.42, .30, (.05, 240, 130), 1.35, (.030, .03, 2600), -2)).items():
        path = AUDIO / f"range-{name}.ogg"
        # In pieces: libsndfile's Vorbis encoder overflows its stack on one long write.
        with soundfile.SoundFile(path, "w", RATE, 2, format="OGG", subtype="VORBIS", compression_level=.4) as f:
            for i in range(0, len(sound), 4096):
                f.write(sound[i:i + 4096])
        print(path.name, f"{len(sound) / RATE:.2f} s", path.stat().st_size)


if __name__ == "__main__":
    main()
