# SPDX-License-Identifier: AGPL-3.0-or-later
"""Turns the paintings of Claude Van Darn into his three sprite sheets.

    python tools/build_legionnaire.py

Reads art-source/characters/legionnaire/{stand,walk,seat}-<view>.png: eight frames in
384 x 512 cells, on a transparent background. In every cell the figure is 430 pixels
tall without his kepi, stands on line 474, and has the middle of the hips (or of the
chair) 192 pixels from the left edge. Writes res/sprites/legionnaire.png,
legionnaire_walk.png and legionnaire_seated.png: five views across and eight rows
down, in the game's colors (art.SpriteArt, world.GuestRounds). Each also gets a sheet
twice that size, <name>_2x.png, for finer textures (render.Resolution.textureScale). The seated sheet has
the manor's own chair in it (res/sprites/party_chair.png), pixel for pixel as the game
draws the empty one, so nothing jumps when he sits down or gets up.
Needs Pillow and NumPy.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools" / "manor"))
from game_palette import COLORS, nearest  # noqa: E402

ART = ROOT / "art-source" / "characters" / "legionnaire"
SPRITES = ROOT / "res" / "sprites"
VIEWS = ("front", "front-three-quarter", "side", "back-three-quarter", "back")
CELL_W, CELL_H, MIDDLE, SOLES, TALL = 384, 512, 192, 474, 430
SIZES = ((1, ""), (2, "_2x"))  # how many times the game's texel size, and what the file's name ends in
BREATH = None  # a row that is the one before it, breathing in

# Each sheet: its painting, texels a meter, frame size, the painted cell in each row, and how far
# below the top of the cell the body starts to lift when he breathes in.
SHEETS = {
    "legionnaire": ("stand", 64, 80, 128, (0, BREATH, 1, 2, 3, 4, 5, 6), 215),
    "legionnaire_walk": ("walk", 64, 80, 128, tuple(range(8)), 0),
    "legionnaire_seated": ("seat", 128, 168, 224, (2, BREATH, 0, 1, 4, 5, 6, 7), 300),
}


def standing(times):
    """How tall art.SpriteArt draws a standing guest, at 64 texels a meter times `times`."""
    return 112 * times - 2


def reduce(cell, scale, w, h):
    """One painted figure at the game's size, in the game's colors, by nearest pixels."""
    xs = np.floor(MIDDLE + (np.arange(w) + .5 - w / 2) / scale).astype(int)
    ys = np.floor(SOLES + 1 - (h - 1 - np.arange(h) - .5) / scale).astype(int)
    out = np.zeros((h, w, 4), np.uint8)
    across, down = (xs >= 0) & (xs < CELL_W), (ys >= 0) & (ys < CELL_H)
    out[np.ix_(down, across)] = cell[np.ix_(ys[down], xs[across])]
    on = out[..., 3] >= 128
    out[~on] = 0
    out[on, :3] = COLORS[nearest(out[on, :3])]
    out[on, 3] = 255
    return out


def breathe(frame, line, scale, h, up):
    """The same frame with everything above a painted line a hair higher."""
    row = round(h - 1 - (SOLES + 1 - line) * scale)
    out = frame.copy()
    out[:row - up] = frame[up:row]
    out[row - up:row] = frame[row]
    return out


def chair(times):
    """The five views of the empty chair exactly as art.SpriteArt imports them: 96 x 144, at 128 texels a meter, times `times`."""
    w, h = 96 * times, 144 * times
    im = np.asarray(Image.open(SPRITES / "party_chair.png").convert("RGBA"))
    cells = []
    for i in range(5):
        cell = im[:, i * im.shape[1] // 5:(i + 1) * im.shape[1] // 5]
        ys, xs = np.nonzero(cell[..., 3] >= 128)
        cells.append(cell[ys.min():ys.max() + 1, xs.min():xs.max() + 1])
    scale = min(min((w - 2) / c.shape[1], (h - 2) / c.shape[0]) for c in cells)
    out = []
    for i, c in enumerate(cells):
        ch, cw = (max(1, int(n * scale + .5)) for n in c.shape[:2])
        small = c[((np.arange(ch) + .5) * c.shape[0] / ch).astype(int)][:, ((np.arange(cw) + .5) * c.shape[1] / cw).astype(int)].copy()
        on = small[..., 3] >= 128
        small[~on] = 0
        small[on, :3] = COLORS[nearest(small[on, :3])]
        small[on, 3] = 255
        frame = np.zeros((h, w, 4), np.uint8)
        frame[h - 1 - ch:h - 1, (w - cw) // 2:(w - cw) // 2 + cw] = small
        # Its rear three-quarter view was painted facing the other way.
        out.append(frame[:, ::-1] if i == 3 else frame)
    return out


def over(top, under):
    return np.where(top[..., 3:] > 0, top, under)


def main():
    for times, ending in SIZES:
        build(times, ending)


def build(times, ending):
    chairs = chair(times)
    for name, (painting, density, w, h, rows, line) in SHEETS.items():
        w, h, scale = w * times, h * times, standing(times) / TALL * density / 64
        sheet = np.zeros((len(rows) * h, 5 * w, 4), np.uint8)
        for v, view in enumerate(VIEWS):
            im = np.asarray(Image.open(ART / ("%s-%s.png" % (painting, view))).convert("RGBA"))
            seat = np.zeros((h, w, 4), np.uint8)
            if painting == "seat":
                ch, cw = chairs[v].shape[:2]
                seat[h - ch:, (w - cw) // 2:(w - cw) // 2 + cw] = chairs[v]
            figure = None
            for r, cell in enumerate(rows):
                if cell is BREATH:
                    figure = breathe(figure, line, scale, h, density // 64 * times)
                else:
                    x, y = cell % 4 * CELL_W, cell // 4 * CELL_H
                    figure = reduce(im[y:y + CELL_H, x:x + CELL_W], scale, w, h)
                # From the front and the side he covers the chair; from behind its back covers him.
                frame = over(seat, figure) if v > 2 else over(figure, seat)
                assert not (frame[(0, -1), :, 3].any() or frame[:, (0, -1), 3].any()), "%s, %s, row %d reaches the edge of its frame" % (name, view, r)
                sheet[r * h:(r + 1) * h, v * w:(v + 1) * w] = frame
        Image.fromarray(sheet, "RGBA").save(SPRITES / (name + ending + ".png"), optimize=True)
        print("%-20s %d x %d, frames %d x %d" % (name + ending, sheet.shape[1], sheet.shape[0], w, h))


if __name__ == "__main__":
    main()
