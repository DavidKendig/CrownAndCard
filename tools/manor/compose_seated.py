# SPDX-License-Identifier: AGPL-3.0-or-later
"""Builds the seated games' pieces that can't be part of a felt, from the paintings of their tables and machines.

    python tools/manor/compose_seated.py [name ...]

A felt stretches with the window, so what cards and chips have to line up with is a picture of its own. Each is
stored at two pixels to a unit of the 360-line layout grid, which the game shows one to one at 720 lines.

    chips/three-card-spots.png     the bet spots of Three Card Poker: Pair Plus, Ante and Play, 80 x 48 units each
    slots/poker-cabinet.png        the Video Poker machine, 424 x 273 units, with its glass, lamps and meters dark
    slots/hold-lamp.png            one of its hold lamps lit, 24 x 24 units, to lay over the dark one
"""
import sys

import numpy as np
from PIL import Image, ImageDraw

from art_tools import MASTERS, RES, adjust, load, nine_slice, on_palette, reduce, tile_mirrored
from compose_felts import PRINT_RAMPS, aged, snap, title

SCALE = 2
GOLD = (224, 164, 72)


def printed(im):
    """Print in the palette's gold and red, every pixel ink or clear."""
    a = np.asarray(im).astype(float)
    solid = a[..., 3] >= 128
    rgb = snap(a[..., :3], PRINT_RAMPS) * solid[..., None]
    return Image.fromarray(np.dstack([rgb, solid * 255]).astype(np.uint8), "RGBA")


def three_card_spots():
    w, h, big = 80 * SCALE, 48 * SCALE, 4
    out = Image.new("RGBA", (w * 3, h))
    words = [[(506, 414, 600, 450), (504, 450, 602, 485)], [(495, 536, 613, 571)], [(497, 600, 612, 636)]]
    for i, parts in enumerate(words):
        cell = Image.new("RGBA", (w * big, h * big))
        d = ImageDraw.Draw(cell)

        def ring(inset, thick):
            box = [v * big for v in (inset, inset, w - inset, h - inset)]
            (d.ellipse if i == 0 else d.rectangle)(box, outline=GOLD + (255,), width=round(thick * big))

        ring(1, 2.4)
        if i == 0:
            ring(6, 1.2)
        cell = reduce(cell, w, h)
        # The words stand high, so chips below don't cover them.
        cap = 13 if i == 0 else 17
        line = [title("table-three-card", box, cap) for box in parts]
        x, y = (w - sum(p.width for p in line) - 9 * (len(line) - 1)) // 2, 19 if i == 0 else 10
        for p in line:
            cell.alpha_composite(p, (x, y))
            x += p.width + 9
        out.paste(cell, (w * i, 0))
    return printed(aged(out, .84))


MACHINE = MASTERS / "furniture1" / "machine-poker.png"

# The machine's front in layout units, from its top left corner. ui.VideoPokerUI writes into the same places.
CABINET = (424, 273)
PILLAR = 27
CORNICE, FOOT = 5, 13
HEAD = (27, 5, 397, 30)
PAY_GLASS = (30, 31, 394, 149)
CARD_GLASS = (30, 150, 394, 238)
LAMPS = [61 + 68 * i for i in range(5)]
LAMP_Y, LAMP = 247, 24
METERS = [(30 + 92 * i, 256, 118 + 92 * i, 269) for i in range(4)]


def raised(im, box, height):
    """The gilding inside a box of the machine's painting, off its red enamel: RGBA, `height` pixels tall."""
    a = np.asarray(im.crop(box).convert("RGB")).astype(float)
    alpha = np.clip((a[..., 1] - 45) / 40, 0, 1)
    piece = Image.fromarray(np.dstack([a, alpha * 255]).round().astype(np.uint8), "RGBA")
    return reduce(piece, round(piece.width * height / piece.height), height)


def poker_cabinet():
    art = load(MACHINE)
    w, h = (v * SCALE for v in CABINET)
    # The red enamel, from a clear spot beside the crown, turned over and over.
    grain = np.asarray(tile_mirrored(reduce(art.crop((150, 1126, 230, 1176)), 54, 34))).astype(float)[..., :3]

    def ground(size, color=None):
        """Painted enamel to cover `size`, or the same paint in another color."""
        a = grain
        if color:
            light = a @ np.array([.3, .59, .11])
            a = (light / light.mean())[..., None] ** .5 * np.array(color, float)
        a = np.tile(a, (size[1] // a.shape[0] + 1, size[0] // a.shape[1] + 1, 1))[:size[1], :size[0]]
        return Image.fromarray(a.clip(0, 255).round().astype(np.uint8), "RGB").convert("RGBA")

    def framed(box, color=None, corner=26):
        """The painted brass frame of the machine's window, brought to size round plain ground."""
        x0, y0, x1, y1 = (v * SCALE for v in box)
        size = (x1 - x0, y1 - y0)
        frame = nine_slice(art.crop((91, 327, 711, 603)), *size, 44, corner)
        a = np.asarray(frame).copy()
        # The window's own green goes, between the scrolls in its corners too.
        inner = np.zeros(a.shape[:2], bool)
        inner[9:-9, 9:-9] = True
        brass = a[..., 0].astype(int) > a[..., 1].astype(int) + 14
        brass[corner:-corner] = brass[:, corner:-corner] = False
        a[..., 3] = np.where(inner & ~brass, 0, 255)
        under = ground(size, color)
        under.alpha_composite(Image.fromarray(a))
        out.paste(under, (x0, y0))

    out = ground((w, h))
    pillar, cornice, foot, top = PILLAR * SCALE, CORNICE * SCALE, FOOT * SCALE, HEAD[3] * SCALE
    # The pillars: a rosette, the gilt drop, the plain panel drawn out, and the moulding at the foot.
    side = Image.new("RGBA", (pillar, h - top - foot))
    y = 0
    for box, tall in (((14, 296, 96, 480), 122), ((14, 480, 96, 730), side.height - 176), ((14, 730, 96, 812), 54)):
        side.paste(reduce(art.crop(box), pillar, tall), (0, y))
        y += tall
    for x, piece in ((0, side), (w - pillar, side.transpose(Image.FLIP_LEFT_RIGHT))):
        out.paste(piece, (x, top))
        out.paste(reduce(art.crop((18, 6, 86, 86)), pillar, top - cornice), (x, cornice))
    # The mouldings along the top and the bottom.
    out.paste(reduce(art.crop((100, 281, 700, 304)), w, cornice), (0, 0))
    out.paste(reduce(art.crop((18, 1441, 782, 1502)), w, foot), (0, h - foot))
    framed(HEAD, corner=20)
    line = [raised(art, (74, 126, 172, 250), 32), raised(art, (182, 60, 624, 134), 29), raised(art, (182, 141, 630, 228), 29), raised(art, (630, 126, 726, 250), 32)]
    gaps = (30, 14, 30)
    x = (w - sum(p.width for p in line) - sum(gaps)) // 2
    for p, gap in zip(line, gaps + (0,)):
        out.alpha_composite(p, (x, (HEAD[1] + HEAD[3]) * SCALE // 2 - p.height // 2))
        x += p.width + gap
    framed(PAY_GLASS, (9, 11, 26))
    framed(CARD_GLASS, (4, 34, 20))
    dome = reduce(art.crop((133, 609, 204, 680)), 28, 28)
    for x in LAMPS:
        out.paste(dome, (x * SCALE - 14, LAMP_Y * SCALE - 14))
    d = ImageDraw.Draw(out)
    for box in METERS:
        d.rectangle([v * SCALE for v in box], fill=(8, 9, 18, 255), outline=(150, 100, 40, 255), width=2)
    return on_palette(out)


def hold_lamp():
    n = LAMP * SCALE
    y, x = np.mgrid[:n, :n] - (n - 1) / 2
    far = np.hypot(x, y)
    # Its light on the enamel round it, in every other pixel farther out, since the palette has no half-clear colors.
    halo = (far < 17) | ((far < 21) & ((x + y) % 2 < 1))
    out = Image.fromarray(np.where(halo[..., None], (208, 120, 40, 255), 0).astype(np.uint8), "RGBA")
    dome = adjust(reduce(load(MACHINE).crop((133, 609, 204, 680)), 28, 28), 1.7, .55, (1, .93, .62))
    a = np.asarray(dome).copy()
    y, x = np.mgrid[:28, :28] - 13.5
    a[..., 3] = np.where(np.hypot(x, y) < 13.5, 255, 0)
    out.alpha_composite(Image.fromarray(a), ((n - 28) // 2, (n - 28) // 2))
    return on_palette(out)


PIECES = {"chips/three-card-spots": three_card_spots, "slots/poker-cabinet": poker_cabinet, "slots/hold-lamp": hold_lamp}


def main(args):
    for name, draw in PIECES.items():
        if not args or name.split("/")[1] in args:
            draw().save(RES / (name + ".png"), optimize=True)
            print(name)


if __name__ == "__main__":
    main(sys.argv[1:])
