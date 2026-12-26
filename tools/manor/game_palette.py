# SPDX-License-Identifier: AGPL-3.0-or-later
"""The game's 256 colors and shade table (src/render/Palette.hx), for art tools."""
import numpy as np

RAMPS = "stone wood dark_wood red gold felt skin navy ivory purple teal flame rose night olive hair".split()
KEYS = [(0x0e0d12, 0x6b6870, 0xe8e6ea), (0x1a0c06, 0x8a4a22, 0xf0c080), (0x0c0605, 0x4a2a1a, 0xb08060), (0x1a0306, 0x8c1a22, 0xf08080),
        (0x1e1204, 0xa87a1c, 0xfff0a0), (0x03140c, 0x1f6b3a, 0x9ee0a8), (0x2a140c, 0xb07a5a, 0xffe0c8), (0x05060f, 0x1e2448, 0x8a96d0),
        (0x2a2620, 0xb8b0a0, 0xfffcf0), (0x12061a, 0x5a2a78, 0xd8a8f0), (0x031214, 0x1a6a70, 0x90f0e8), (0x2a0a02, 0xe0701a, 0xfff4b0),
        (0x1e0810, 0xa04a68, 0xffc0d8), (0x02030a, 0x121c40, 0x5070c0), (0x0e1004, 0x5a6020, 0xd8e090), (0x080605, 0x3a2418, 0xa0785a)]
WEIGHTS = np.array([2.0, 4.0, 3.0])


def _rgb(c):
    return np.array([c >> 16 & 255, c >> 8 & 255, c & 255], float)


def _ramp(keys):
    out = []
    for step in range(16):
        t = step / 15
        a, b, k = (keys[0], keys[1], t * 2) if t < .5 else (keys[1], keys[2], (t - .5) * 2)
        out.append(np.floor(_rgb(a) * (1 - k) + _rgb(b) * k + .5))
    return out


COLORS = np.array([c for k in KEYS for c in _ramp(k)])


def index(ramp, step):
    return RAMPS.index(ramp) * 16 + step


def nearest(rgb, penalty=None):
    """The palette index closest to each color of an (n, 3) array; index 0 is never used (it means transparent)."""
    colors, inverse = np.unique(np.asarray(rgb, float).round().astype(int).reshape(-1, 3), axis=0, return_inverse=True)
    best = np.empty(len(colors), int)
    for i in range(0, len(colors), 4096):
        d = ((colors[i:i + 4096, None, :] - COLORS[None]) ** 2 * WEIGHTS).sum(-1)
        if penalty is not None:
            d = d + penalty
        d[:, 0] = np.inf
        best[i:i + 4096] = d.argmin(1)
    return best[inverse.reshape(-1)]


def shade_table():
    """(32, 256) palette indices: every color at every shade level."""
    out = []
    for s in range(32):
        f = 1 - s / 31
        cool = (1 - f) * .35
        c = COLORS * f * (1 - cool) + np.array([10, 8, 26]) * cool
        d = ((c[:, None, :] - COLORS[None]) ** 2 * WEIGHTS).sum(-1)
        out.append(d.argmin(1))
    return np.array(out)


SHADES = shade_table()
