# SPDX-License-Identifier: AGPL-3.0-or-later
"""Composes the first, painted M16A4 poses beside this script. The game now uses tools/weapons. Needs Pillow and NumPy."""
import sys
from io import BytesIO
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools" / "manor"))
from art_tools import on_palette  # noqa: E402


def pose(offset):
    out = Image.new("RGBA", (384, 220))
    for name in ("arm", "rifle", "optic", "thumb"):
        layer = Image.open(Path(__file__).resolve().parent / (name + ".png"))
        out.alpha_composite(layer, offset if name in ("arm", "thumb") else (0, 0))
    return out.crop((36, 0, 384, 202))


def lit(ready):
    """A split second of warm reflected light on the sight, steel and glove."""
    rgba = np.asarray(ready).astype(float)
    rgb = rgba[:, :, :3]
    y, x = np.indices(rgba.shape[:2])
    reach = np.exp(-np.hypot(x - 110, y - 21) / 63)
    surface = np.clip(rgb.mean(axis=2) / 90, .08, 1.25)
    rgb += (reach * surface)[:, :, None] * [245, 138, 43]
    return on_palette(Image.fromarray(np.clip(rgba, 0, 255).astype(np.uint8)))


def save(image, suffix):
    path = Path(__file__).resolve().parent / ("m16a4" + suffix + ".png")
    out = BytesIO()
    image.save(out, "PNG", optimize=True)
    if not path.exists() or path.read_bytes() != out.getvalue():
        path.write_bytes(out.getvalue())


if __name__ == "__main__":
    ready = pose((0, 0))
    save(ready, "")
    save(lit(ready), "_fire")
    save(pose((58, 75)), "_reload")
