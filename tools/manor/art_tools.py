# SPDX-License-Identifier: AGPL-3.0-or-later
"""Reduces painted masters to the pixels the game shows (used by import_art.py and compose_tables.py).

The game draws nearest pixels without mipmaps, so a big master would shimmer:
every picture is averaged down to its real size in the room first, then put
exactly on the game's palette, steering clear of colors that change hue in the
dark (bright golds turn olive there).
"""
import pathlib

import numpy as np
from PIL import Image

from game_palette import COLORS, RAMPS, index, nearest

ROOT = pathlib.Path(__file__).resolve().parents[2]
RES = ROOT / "res"
MASTERS = ROOT / "art-source" / "manor"
OUT = RES / "manor"


def penalties(avoid=()):
    p = np.zeros(256)
    for step in range(9, 16):
        p[index("gold", step)] = 150 + 300 * (step - 9)
        # Flame is the other bright yellow, but reads as orange.
        p[index("flame", step)] = 700
    for step in range(16):
        p[index("olive", step)] = 900
    for ramp in avoid:
        for step in range(16):
            p[index(ramp, step)] = 6000
    return p


def load(path):
    """An RGBA picture; `path` is a file under res/, or `group/name` for a master."""
    p = pathlib.Path(path)
    if not p.is_absolute():
        p = RES / path if (RES / path).exists() else MASTERS / (path if str(path).endswith(".png") else path + ".png")
    return Image.open(p).convert("RGBA")


def crop(im, box):
    """Crops to (left, top, right, bottom): fractions of the picture when all are 1 or less, else pixels."""
    if max(box) <= 1:
        box = (box[0] * im.width, box[1] * im.height, box[2] * im.width, box[3] * im.height)
    return im.crop(tuple(int(round(v)) for v in box))


def reduce(im, w, h, wrap=(False, False)):
    """Averages a picture to w x h pixels. `wrap` keeps the joins across and down true on repeating art."""
    im = im.convert("RGBA")
    a = np.asarray(im).astype(float)
    # Clear pixels carry no color into their neighbors.
    a[..., :3] *= a[..., 3:] / 255
    px, py = (int(im.width / 4) if wrap[0] else 0), (int(im.height / 4) if wrap[1] else 0)
    a = np.pad(a, ((py, py), (px, px), (0, 0)), mode="wrap")
    out = np.stack([np.asarray(Image.fromarray(a[..., c].astype(np.float32), mode="F").resize(
        (w, h), Image.LANCZOS, box=(px, py, px + im.width, py + im.height))) for c in range(4)], -1)
    alpha = np.clip(out[..., 3], 0, 255)
    rgb = out[..., :3] / np.maximum(alpha, 1)[..., None] * 255
    return Image.fromarray(np.dstack([np.clip(rgb, 0, 255), alpha]).round().astype(np.uint8), "RGBA")


def adjust(im, gain=1.0, gamma=1.0, tint=None):
    """Brightens or tints a picture: `tint` multiplies red, green and blue."""
    a = np.asarray(im.convert("RGBA")).astype(float)
    rgb = 255 * (a[..., :3] / 255) ** gamma * gain
    if tint:
        rgb = rgb * np.array(tint)
    return Image.fromarray(np.dstack([np.clip(rgb, 0, 255), a[..., 3]]).round().astype(np.uint8), "RGBA")


def on_palette(im, avoid=()):
    """The picture in the game's own colors, fully opaque or fully clear at each pixel."""
    a = np.asarray(im.convert("RGBA"))
    ids = nearest(a[..., :3].reshape(-1, 3), penalties(avoid)).reshape(a.shape[:2])
    solid = a[..., 3] >= 128
    rgb = COLORS[ids].astype(np.uint8) * solid[..., None]
    return Image.fromarray(np.dstack([rgb, np.where(solid, 255, 0).astype(np.uint8)]), "RGBA")


def save(im, name):
    """Writes res/manor/<name>.png, without an alpha channel if nothing is clear."""
    if np.asarray(im)[..., 3].min() == 255:
        im = im.convert("RGB")
    path = OUT / (name + ".png")
    im.save(path, optimize=True)
    return path


def tile_mirrored(im):
    """Makes any patch repeat both ways by reflecting it (for grain and cloth, not for motifs)."""
    a = np.asarray(im)
    a = np.concatenate([a, a[:, ::-1]], 1)
    return Image.fromarray(np.concatenate([a, a[::-1]], 0))


def nine_slice(im, w, h, corner, target_corner):
    """Resizes a framed picture to w x h with its corners kept: `corner` px in the source become `target_corner` px."""
    out = Image.new("RGBA", (w, h))
    sx, sy = (0, corner, im.width - corner, im.width), (0, corner, im.height - corner, im.height)
    tx, ty = (0, target_corner, w - target_corner, w), (0, target_corner, h - target_corner, h)
    for i in range(3):
        for j in range(3):
            piece = im.crop((sx[i], sy[j], sx[i + 1], sy[j + 1]))
            out.paste(reduce(piece, tx[i + 1] - tx[i], ty[j + 1] - ty[j]), (tx[i], ty[j]))
    return out
