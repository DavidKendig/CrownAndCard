# SPDX-License-Identifier: AGPL-3.0-or-later
"""Turns the painted walks into the game's walking sprites, at the standing figures' size.

    python tools/build_walk.py

Reads art-source/characters/<who>/walk-<view>.png: eight steps of a walk in 384 x 512
cells, the figure 430 pixels tall with its hips 192 pixels across and its soles on
line 474. Writes res/sprites/<sheet>.png, five views across and eight steps down, in
the game's colors, and <sheet>_2x.png at twice that size for finer textures
(render.Resolution.textureScale). All eight steps of a view are reduced by the same amount about the
same point, so nobody grows, shrinks or shifts mid-step. Each view takes its width
and its colors from the standing figure seen from the same side, and wears that
figure's own head: a face is so few pixels that eight painted ones flicker. Prints how
well the sizes agree.
Needs Pillow and NumPy.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools" / "manor"))
from game_palette import COLORS, RAMPS, nearest  # noqa: E402

WALKERS = {
    "gentleman": ("male_guest_walk", "masked_guest"),
    "lady": ("female_guest_walk", "female_guest"),
}
VIEWS = ("front", "front-three-quarter", "side", "back-three-quarter", "back")
STEPS = 8
CELL_W, CELL_H, HIPS, SOLES, TALL = 384, 512, 192, 474, 430
SIZES = ((1, ""), (2, "_2x"))  # how many times the game's texel size, and what the file's name ends in
SHARES = 1 / 200  # a palette ramp the standing figure uses less than this is kept out of the walk
GREENS = np.isin(np.arange(256) // 16, [RAMPS.index(r) for r in ('felt', 'teal', 'olive')])


def size(times):
    """Sets how big the figures are drawn."""
    global W, H, STANDING, SCALE, HEAD
    W, H = 72 * times, 120 * times  # one frame of the sheet: art.SpriteArt.frameWidth and frameHeight
    STANDING = 112 * times - 2  # how tall art.SpriteArt draws the standing figures
    SCALE = STANDING / TALL
    HEAD = 15 * times  # rows from the top of the hair to the chin


def lum(rgb):
    return rgb @ (.3, .59, .11)


def ramp(v, low, high):
    """0 below `low`, 1 above `high`."""
    return ((v - low) / (high - low)).clip(0, 1)


def parts(rgb):
    """How much each color belongs to the cloth, the skin and the pale linen, from 0 to 1."""
    r, g, b = rgb.T
    light, most, least = lum(rgb), rgb.max(1), rgb.min(1)
    strong = (most - least) / most.clip(1)
    cool = ramp(np.maximum(b, g) - r, -8, 2)
    cloth = cool * ramp(150 - light, 0, 40) * ramp(strong, .12, .22)
    skin = ramp(r - g, 18, 34) * ramp(g - b, 2, 12) * ramp(strong, .25, .35) * ramp(light, 50, 75)
    linen = ramp(light, 125, 150) * ramp(.38 - strong, 0, .08)
    return {"cloth": cloth, "skin": skin, "linen": linen}


def match(walk, stand):
    """Moves each part of a walk to the standing figure's average color and contrast."""
    out, here, there = walk.copy(), parts(walk), parts(stand)
    for name in here:
        a, b = here[name], there[name]
        if a.sum() < 200 or b.sum() < 200:
            continue
        def spread(rgb, w):
            mean = (rgb * w[:, None]).sum(0) / w.sum()
            return mean, np.sqrt(((rgb - mean) ** 2 * w[:, None]).sum(0) / w.sum())
        (m0, s0), (m1, s1) = spread(walk, a), spread(stand, b)
        out += a[:, None] * ((walk - m0) * (s1 / s0).clip(.8, 1.25) + m1 - walk)
    return out.clip(0, 255)


def standing(art):
    """The five figures of a standing sheet, each cut to its outline."""
    im = np.asarray(Image.open(ROOT / "res" / "sprites" / (art + ".png")).convert("RGBA"))
    figures = []
    for i in range(5):
        cell = im[:, i * im.shape[1] // 5:(i + 1) * im.shape[1] // 5]
        ys, xs = np.nonzero(cell[..., 3] >= 128)
        figures.append(cell[ys.min():ys.max() + 1, xs.min():xs.max() + 1])
    return figures


def heads(figures, art):
    """The standing heads exactly as art.SpriteArt draws them, and where the middle of each is."""
    scale = min(min((48 * W // 72 - 2) / f.shape[1], STANDING / f.shape[0]) for f in figures)
    for v, f in enumerate(figures):
        h, w = (max(1, int(n * scale + .5)) for n in f.shape[:2])
        small = f[((np.arange(h) + .5) * f.shape[0] / h).astype(int)][:HEAD, ((np.arange(w) + .5) * f.shape[1] / w).astype(int)]
        if v == 3 and art == "female_guest":
            small = small[:, ::-1]  # painted facing the other way; art.SpriteArt turns it round too
        on = small[..., 3] >= 128
        head = np.zeros((HEAD, W, 4), np.uint8)
        head[:, :w][on, :3] = COLORS[nearest(small[on, :3])]
        head[:, :w][on, 3] = 255
        yield head, np.nonzero(on)[1].mean() + .5


def clean(cell):
    """Takes the green screen's glow off the outline."""
    a = cell.astype(float)
    solid = a[..., 3] >= 128
    deep = solid.copy()
    for _ in range(7):
        deep &= np.roll(deep, 1, 0) & np.roll(deep, -1, 0) & np.roll(deep, 1, 1) & np.roll(deep, -1, 1)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    # Gold is redder than this, and the gown bluer.
    glow = solid & ~deep & (g > r * .93) & (g > b * 1.18) & (lum(a[..., :3]) > 45)
    a[..., 1] = np.where(glow, (r + b) / 2, g)
    a[..., 1] = np.where(glow, np.minimum(a[..., 1], r * .93), a[..., 1])
    a[..., 2] = np.where(glow, np.maximum(b, r * .82), b)
    return a


def snap(rgb, strange):
    """The game's nearest colors. Pale paint stays off the greens, or the shadows on ivory gloves turn lime."""
    pale = (lum(rgb) > 45) & (rgb.max(1) - rgb.min(1) < .5 * rgb.max(1))
    out = COLORS[nearest(rgb, strange)]
    if pale.any():
        out[pale] = COLORS[nearest(rgb[pale], strange + 900 * GREENS)]
    return out


def widths(solid):
    """How wide the head, the shoulders, the upper arms and the chest are, for a figure STANDING tall."""
    rows = np.flatnonzero(solid.any(1))
    top, tall = rows[0], rows[-1] + 1 - rows[0]
    across = np.array([np.ptp(np.flatnonzero(row)) + 1 for row in solid[top:top + tall // 3]])
    bands = [across[round(tall * a):round(tall * b)].mean() for a, b in ((.165, .19), (.2, .23), (.27, .3))]
    return np.array([across[:tall // 8].max()] + bands) * STANDING / tall


def main():
    for times, ending in SIZES:
        size(times)
        build(ending)


def build(ending):
    for who, (sheet, art) in WALKERS.items():
        out = np.zeros((STEPS * H, 5 * W, 4), np.uint8)
        figures = standing(art)
        for v, (view, (head, own)) in enumerate(zip(VIEWS, heads(figures, art))):
            im = np.asarray(Image.open(ROOT / "art-source" / "characters" / who / ("walk-%s.png" % view)).convert("RGBA"))
            cells = [clean(im[i // 4 * CELL_H:(i // 4 + 1) * CELL_H, i % 4 * CELL_W:(i % 4 + 1) * CELL_W]) for i in range(STEPS)]
            figure = figures[v]
            model = figure[figure[..., 3] >= 128][:, :3].astype(float)
            painted = np.concatenate([c[c[..., 3] >= 128][:, :3] for c in cells])
            matched = match(painted, model)
            # Colors the standing figure hardly uses would sparkle in the walk.
            used = np.bincount(nearest(model) // 16, minlength=16) / len(model)
            strange = np.where(np.repeat(used < SHARES, 16), 900., 0.)
            # Some views were painted a few percent narrow.
            stood = widths(figure[..., 3] >= 128)
            walked = np.mean([widths(c[..., 3] >= 128) for c in cells], 0)
            wider = (stood / walked).mean().clip(1, 1.08)
            # Nearest pixels, as art.SpriteArt draws the standing figures.
            xs = np.floor(HIPS + (np.arange(W) + .5 - W / 2) / SCALE / wider).astype(int)
            ys = np.floor(SOLES + 1 - (H - 1 - np.arange(H) - .5) / SCALE).astype(int)
            start, tall = 0, []
            for i, c in enumerate(cells):
                solid = c[..., 3] >= 128
                n = solid.sum()
                rgb = c[..., :3].copy()
                rgb[solid] = matched[start:start + n]
                start += n
                inside = (ys >= 0) & (ys < CELL_H)
                small = np.zeros((H, W, 4))
                small[inside] = np.dstack([rgb, solid * 255.])[ys[inside]][:, xs]
                on = small[..., 3] > 0
                small[on, :3] = snap(small[on, :3], strange)
                rows = np.flatnonzero(solid.any(1))
                # The standing head goes where the painted one was, down to the chin.
                middle = np.nonzero(solid[rows[0]:rows[0] + round(HEAD / SCALE)])[1].mean() + .5
                at, top = round(W / 2 + (middle - HIPS) * SCALE * wider - own), np.flatnonzero(on.any(1))[0]
                small[:top + HEAD] = 0
                small[top:top + HEAD] = np.roll(head, at, 1)
                out[i * H:(i + 1) * H, v * W:(v + 1) * W] = small.round()
                tall.append((rows[-1] + 1 - rows[0]) * SCALE)
            print("%-10s %-20s height %5.1f to %5.1f (standing %d), widened %.3f; head, shoulders, arms, chest %s (standing %s)" % (
                who, view, min(tall), max(tall), STANDING, wider, np.round(walked * wider, 1), np.round(stood, 1)))
        edge = out[..., 3].reshape(STEPS, H, 5, W)
        assert not (edge[:, (0, -1)].any() or edge[..., (0, -1)].any()), "a figure reaches the edge of its frame"
        Image.fromarray(out, "RGBA").save(ROOT / "res" / "sprites" / (sheet + ending + ".png"), optimize=True)


if __name__ == "__main__":
    main()
