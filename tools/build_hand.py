# SPDX-License-Identifier: AGPL-3.0-or-later
"""Turns the painted hand into the game's sprite, and measures the glass in it.

    python tools/build_hand.py

Reads art-source/player-hand/hand.png and writes res/sprites/player_hands_<lines>.png
at the size it has on screen at each render resolution (render.Resolution.CHOICES),
on the game's palette. Prints the numbers, in units of the 360-line layout grid, that
ui.PlayerHand needs to pour a drink into the painted bowl: they only change when
the painting or its size does. Needs Pillow and NumPy.
"""
import sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools" / "manor"))
from art_tools import crop, load, on_palette, reduce  # noqa: E402

RIM = 41  # half the glass's width on the 360-line grid: 9 cm, held 35 cm from the eye
LINES = (480, 720)  # the resolutions a player can choose


def runs(row):
    """Where the painted stretches of a row begin and end."""
    edges = np.flatnonzero(np.diff(np.concatenate([[0], row.astype(int), [0]])))
    return list(zip(edges[::2], edges[1::2]))


def main():
    im = load(ROOT / "art-source" / "player-hand" / "hand.png")
    solid = np.asarray(im)[..., 3] >= 128
    ys, xs = np.nonzero(solid)
    left, top = xs.min(), ys.min()
    # The rim: its widest row, then the middle of the front and back lines on the axis.
    rows = [runs(r) for r in solid]
    widest = min(range(top, top + 200), key=lambda y: rows[y][0][0])
    x0, x1 = rows[widest][0][0], rows[widest][-1][1]
    axis, half = (x0 + x1) / 2, (x1 - x0) / 2
    column = runs(solid[:, round(axis)])
    back, front, bottom = column[0], column[1], column[2]
    middle, tall = (sum(back) + sum(front)) / 4, (sum(front) - sum(back)) / 4
    k = RIM / half
    w, h = round((im.width - left) * k), round((im.height - top) * k)
    for lines in LINES:
        size = [int(n * lines / 360 + .5) for n in (w, h)]
        out = on_palette(reduce(crop(im, (left, top, im.width, im.height)), *size), ("skin", "rose", "flame"))
        out.save(ROOT / "res" / "sprites" / ("player_hands_%d.png" % lines), optimize=True)
    # The bowl's outline, row by row, in rim radii from the rim's middle: from where it parts from
    # the rim's front line down to the stem, and a little wider, to reach under the painted glass.
    sin = tall / half
    cos = (1 - sin * sin) ** .5
    sides = [(y, [r for r in rows[y] if r[1] - r[0] > 5]) for y in range(round(middle + .12 * half), bottom[0] - 2)]
    seen = np.array([((y + .5 - middle) / half, (r[-1][0] - r[0][1]) / 2 / half + .5 / RIM) for y, r in sides])
    lowest = (bottom[0] - middle) / half + .5 / RIM
    steps = np.linspace(0, 1, 241)

    def outline(shape):
        """How wide and how low the bowl looks from above, given its depth and its radii."""
        depth, radii = shape[0], np.concatenate([[0], shape[1:], [1]])
        r, down = np.interp(steps, np.linspace(0, 1, len(radii)), radii), (1 - steps) * depth * cos
        wide = r * r - ((seen[:, :1] - down) / sin) ** 2
        return np.concatenate([np.sqrt(wide.max(1).clip(1e-6)) - seen[:, 1], [(down + r * sin).max() - lowest] * 20,
                               np.diff(radii, 3) * .05])

    # Least squares, starting from half an egg.
    shape = np.concatenate([[lowest / cos * .95], np.sqrt(1 - (1 - np.linspace(0, 1, 9)[1:-1]) ** 2)])
    for _ in range(60):
        now = outline(shape)
        slope = np.stack([(outline(shape + e) - now) / 1e-4 for e in np.eye(len(shape)) * 1e-4], 1)
        shape = shape - .5 * np.linalg.lstsq(np.vstack([slope, np.eye(len(shape)) * .01]), np.concatenate([now, np.zeros(len(shape))]), rcond=None)[0]
    off = np.abs(outline(shape)[:len(seen)]) * RIM
    print("sprite %d x %d" % (w, h))
    print("rim middle %.1f, %.1f; half %d wide, %.1f tall" % ((axis - left) * k, (middle - top) * k, RIM, tall * k))
    print("bowl %.3f rim radii deep; radii from the bottom up: 0, %s, 1" % (shape[0], ", ".join("%.3f" % v for v in shape[1:])))
    print("the outline is off by %.1f pixels, at most %.1f" % (off.mean(), off.max()))

if __name__ == "__main__":
    main()
