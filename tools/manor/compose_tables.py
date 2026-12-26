# SPDX-License-Identifier: AGPL-3.0-or-later
"""Lays out the manor's card, tile and parlour tables from the game's painted art.

    python tools/manor/compose_tables.py [name ...]

Every top is a hand in progress: the painted felts of res/tabletops as the cloth,
the painted deck and mahjong set on it, dealt as the game's own rules deal them
(the script counts every card and tile). A table has the color its game has once
you sit down, so run this after compose_felts.py. Writes res/manor/table-<game>.png at 160
pixels per meter, and the conservatory's chessboard at 64.

Everything lying on a table is laid out eight times larger and averaged down, so
cards can be fanned; cards that lie straight keep their exact pixels.
"""
import math
import sys

import numpy as np
from PIL import Image

from art_tools import adjust, load, on_palette, reduce, save

PPM = 160
SS = 8

# Cards are 0.075 x 0.106 m, a little over life size, so their ranks can be read.
CARD_W, CARD_H = 12, 17

# Mahjong tiles are 0.025 x 0.0375 m.
TILE_W, TILE_H = 4, 6

INK = {"c": (20, 32, 44), "s": (20, 32, 44), "d": (160, 30, 46), "h": (160, 30, 46)}
CREAM, CARD_EDGE = (244, 234, 213), (150, 124, 84)

# The game's own card letters and pips (src/ui/PixelGlyphs.hx), and pips small enough to stand beside a court card's letter.
GLYPHS = {
    "2": ".###. #...# ....# ...#. ..#.. .#... #####", "3": "##### ...#. ..#.. ...#. ....# #...# .###.",
    "4": "...#. ..##. .#.#. #..#. ##### ...#. ...#.", "5": "##### #.... ####. ....# ....# #...# .###.",
    "6": "..##. .#... #.... ####. #...# #...# .###.", "7": "##### ....# ...#. ..#.. .#... .#... .#...",
    "8": ".###. #...# #...# .###. #...# #...# .###.", "9": ".###. #...# #...# .#### ....# ...#. .##..",
    "T": ".#..###.. ##.#...#. .#.#...#. .#.#...#. .#.#...#. .#.#...#. ###.###..", "J": "..### ...#. ...#. ...#. ...#. #..#. .##..",
    "Q": ".###. #...# #...# #...# #.#.# #..#. .##.#", "K": "#...# #..#. #.#.. ##... #.#.. #..#. #...#",
    "A": ".###. #...# #...# ##### #...# #...# #...#",
}
PIPS = {
    "c": "..###.. ..###.. ##.#.## ####### ##.#.## ...#... ..###..", "d": "...#... ..###.. .#####. ####### .#####. ..###.. ...#...",
    "h": ".##.##. ####### ####### .#####. ..###.. ...#... .......", "s": "...#... ..###.. .#####. ####### ##.#.## ...#... ..###..",
}
SMALL_PIPS = {"c": "..#.. .###. ..#.. ##### ##.## ..#..", "d": "..#.. .###. ##### .###. ..#..", "h": ".#.#. ##### ##### .###. ..#..", "s": "..#.. .###. ##### ##.## ..#.."}


# --- The things on the tables --------------------------------------------------------


def stamp(a, glyph, x, y, color):
    for j, row in enumerate(glyph.split()):
        for i, ch in enumerate(row):
            if ch == "#":
                a[y + j, x + i, :3] = color


def grow(a):
    """A sprite drawn at the table's own pixels, for the layout sheet."""
    return Image.fromarray(np.asarray(a, np.uint8).repeat(SS, 0).repeat(SS, 1), "RGBA")


_faces = {}


def face(code):
    """A face-up card such as "Qs": the game's pixel letters, with the painted portrait on court cards."""
    if code not in _faces:
        a = np.zeros((CARD_H, CARD_W, 4))
        a[...] = (*CARD_EDGE, 255)
        a[1:-1, 1:-1, :3] = CREAM
        rank, suit = code
        if rank in "JQK":
            portrait = adjust(load(f"cards/faces/{code}.png").crop((56, 36, 144, 132)), 1.5, .85)
            a[8:16, 1:11, :3] = np.asarray(reduce(portrait, 10, 8))[..., :3]
            stamp(a, SMALL_PIPS[suit], 6, 2, INK[suit])
        else:
            stamp(a, PIPS[suit], 3, 9, INK[suit])
        stamp(a, GLYPHS[rank], 1, 1, INK[suit])
        for y, x in ((0, 0), (0, -1), (-1, 0), (-1, -1)):
            a[y, x, 3] = 0
        _faces[code] = grow(a)
    return _faces[code]


def back():
    """The painted card back inside a narrow ivory edge, which keeps fanned cards apart on dark cloth."""
    if "back" not in _faces:
        art = np.asarray(load("cards/back.png").convert("RGB")).astype(float)
        # Its fine gold lines would average to brown at this size, so most of the gold gives way to the navy around it,
        # and what's left of the pattern is made bolder.
        gold = np.clip((art[..., 0] - art[..., 2] - 12) / 40, 0, 1) * np.clip((art[..., 1] / np.maximum(art[..., 0], 1) - .45) / .2, 0, 1)
        art += (np.array([22, 30, 66.]) - art) * (.5 * gold)[..., None]
        small = np.asarray(reduce(Image.fromarray(art.astype(np.uint8)), CARD_W - 2, CARD_H - 2))[..., :3].astype(float)
        a = np.zeros((CARD_H, CARD_W, 4))
        a[...] = (222, 210, 182, 255)
        a[1:-1, 1:-1, :3] = np.clip(small.mean((0, 1)) + 2.4 * (small - small.mean((0, 1))), 0, 255)
        for y, x in ((0, 0), (0, -1), (-1, 0), (-1, -1)):
            a[y, x, 3] = 0
        _faces["back"] = grow(a)
    return _faces["back"]


def tile(name="back"):
    """A mahjong tile lying flat: its painted enamel, or its jade back."""
    key = "tile " + name
    if key not in _faces:
        im = load(f"mahjong/{name}.png" if name == "back" else f"mahjong/faces/{name}.png")
        w, h = TILE_W * SS, TILE_H * SS
        # Ranks are far too small to read here, so only the painted mark is kept, a little larger than life.
        mark = reduce(im.crop((14, 12, 130, 172)), w - SS, h - SS)
        if name == "back":
            # The bamboo's gold covers half the jade and would average to olive: most of it gives way, as on the cards.
            m = np.asarray(mark).astype(float).copy()
            gold = np.clip((m[..., 0] - .75 * m[..., 1]) / 40, 0, 1)
            m[..., :3] += (np.array([22, 92, 54.]) - m[..., :3]) * (.65 * gold)[..., None]
            mark = Image.fromarray(m.astype(np.uint8), "RGBA")
        a = np.zeros((h, w, 4))
        a[...] = (24, 74, 46, 255) if name != "back" else (12, 40, 26, 255)
        a[:-SS, :-SS] = np.asarray(adjust(mark, 1.35 if name == "back" else 1.0))
        a[..., 3] = 255
        _faces[key] = Image.fromarray(a.astype(np.uint8), "RGBA")
    return _faces[key]


def standing_tile():
    """A tile of a player's hand, stood on edge with its back to the table: seen from above, ivory behind jade."""
    a = np.zeros((4, TILE_W, 4))
    a[...] = (238, 228, 204, 255)
    a[0] = (24, 84, 50, 255)
    a[1] = (36, 116, 70, 255)
    a[:, -1, :3] *= .62
    return grow(a)


def die(value, size=7):
    """An ivory die."""
    a = np.zeros((size, size, 4))
    a[...] = (240, 230, 208, 255)
    a[-1, :, :3] = a[:, -1, :3] = (176, 158, 120)
    lo, mid, hi = 1, size // 2, size - 2
    pips = {1: [(mid, mid)], 2: [(lo, lo), (hi, hi)], 3: [(lo, lo), (mid, mid), (hi, hi)], 4: [(lo, lo), (lo, hi), (hi, lo), (hi, hi)]}
    pips[5] = pips[4] + [(mid, mid)]
    pips[6] = pips[4] + [(mid, lo), (mid, hi)]
    for y, x in pips[value]:
        a[y, x, :3] = (30, 24, 34)
    for y, x in ((0, 0), (0, -1), (-1, 0), (-1, -1)):
        a[y, x, 3] = 0
    return grow(a)


def stick():
    """A riichi stick for 1,000 points: ivory with one red dot."""
    a = np.zeros((2, 14, 4))
    a[...] = (244, 236, 216, 255)
    a[1, :, :3] = (190, 176, 144)
    a[:, 6:8, :3] = (176, 28, 36)
    return grow(a)


def cup(radius):
    """A leather dice cup stood mouth down, from above: brass foot ring, stitched side, wide rim."""
    n = int(radius * 2 * SS)
    y, x = np.mgrid[:n, :n]
    dx, dy = (x + .5) / SS - radius, (y + .5) / SS - radius
    r, light = np.hypot(dx, dy) / radius, .5 - .5 * (dx + dy) / np.maximum(np.hypot(dx, dy) * 1.415, 1e-6)
    a = np.zeros((n, n, 4))
    leather = np.array([126, 66, 34.])
    a[..., :3] = leather * (.55 + .75 * light)[..., None]
    a[r > .88, :3] = (leather * (.45 + .4 * light)[..., None])[r > .88]
    a[r < .66, :3] = np.array([170, 124, 44.]) * (.6 + .6 * light)[r < .66][:, None]
    a[r < .57, :3] = (leather * 1.12 * (.95 - .25 * light)[..., None])[r < .57]
    a[r < .2, :3] = (92, 46, 24)
    a[..., 3] = np.where(r <= 1, 255, 0)
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")


def cup_on_its_side(w, h):
    """The same cup tipped over, its open mouth to the right."""
    W, H = w * SS, h * SS
    y, x = np.mgrid[:H, :W]
    u, v = (x + .5) / W, ((y + .5) / H - .5) * 2
    a = np.zeros((H, W, 4))
    body = (np.abs(v) <= .74 + .26 * u) & (u < .86)
    leather = np.array([126, 66, 34.])
    lit = 1.25 - .75 * np.abs(v / (.74 + .26 * u) + .35)
    a[..., :3] = leather * lit[..., None]
    band = (u > .08) & (u < .17)
    a[band, :3] = (np.array([176, 130, 48.]) * lit[..., None])[band]
    a[..., 3] = np.where(body, 255, 0)
    mouth = ((u - .86) / .14) ** 2 + v ** 2
    a[mouth <= 1] = (156, 88, 46, 255)
    a[((u - .86) / .10) ** 2 + (v / .84) ** 2 <= 1] = (34, 16, 10, 255)
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA")


class Top:
    """A table's cloth with things laid on it. Places are in pixels from the table's middle, x east and y south."""

    def __init__(self, cloth):
        self.cloth = cloth
        self.size = cloth.width
        self.sheet = Image.new("RGBA", (self.size * SS, self.size * SS))

    def put(self, sprite, x, y, angle=0.0, shadow=.5):
        """Lays a sprite with its middle at (x, y), turned clockwise by `angle` degrees."""
        quarter = round(angle / 90)
        if abs(angle - quarter * 90) < 1e-6:
            sprite = sprite if quarter % 4 == 0 else sprite.transpose((None, Image.ROTATE_270, Image.ROTATE_180, Image.ROTATE_90)[quarter % 4])
            # Straight cards sit on whole pixels, so they stay sharp.
            left, top = round(self.size / 2 + x - sprite.width / SS / 2 + 1e-6) * SS, round(self.size / 2 + y - sprite.height / SS / 2 + 1e-6) * SS
        else:
            sprite = sprite.rotate(-angle, Image.BICUBIC, expand=True)
            left, top = round((self.size / 2 + x) * SS - sprite.width / 2), round((self.size / 2 + y) * SS - sprite.height / 2)
        if shadow:
            dark = Image.new("RGBA", sprite.size, (4, 3, 8, 0))
            dark.putalpha(sprite.getchannel("A").point(lambda v: int(v * shadow)))
            self.sheet.alpha_composite(dark, (left + SS // 2, top + SS))
        self.sheet.alpha_composite(sprite, (left, top))

    def fan(self, sprites, seat, out, spread, radius=60.0):
        """
        Cards fanned before a seat (0 south, then clockwise as seen from above: west, north, east), the middle one's
        center `out` from the table's middle and the ends `spread` degrees either side of it.
        """
        for i, sprite in enumerate(sprites):
            a = math.radians(0 if len(sprites) == 1 else spread * (2 * i / (len(sprites) - 1) - 1))
            x, y = radius * math.sin(a), out + radius * (1 - math.cos(a))
            t = math.radians(90 * seat)
            self.put(sprite, x * math.cos(t) - y * math.sin(t), x * math.sin(t) + y * math.cos(t), math.degrees(a) + 90 * seat, .4)

    def stack(self, sprite, x, y, deep):
        """A squared pile: a few cards' edges show at its foot."""
        for i in range(deep):
            self.put(sprite, x, y - i // 2, 0, .5 if i == 0 else .25)

    def finish(self):
        s = np.asarray(self.sheet).astype(float)
        s[..., :3] *= s[..., 3:] / 255
        s = s.reshape(self.size, SS, self.size, SS, 4).mean((1, 3))
        a = np.asarray(self.cloth).astype(float).copy()
        a[..., :3] = a[..., :3] * (1 - s[..., 3:] / 255) + s[..., :3]
        a[..., 3] = np.maximum(a[..., 3], np.where(s[..., 3] > 127, 255, 0))
        return on_palette(Image.fromarray(a.round().astype(np.uint8), "RGBA"))


# --- Cloths --------------------------------------------------------------------------


def felt_color(name):
    """The mean color of a painted cloth, away from its ornaments."""
    return np.asarray(load(f"tabletops/{name}.png").convert("RGB")).astype(float)[120:240, 200:440].reshape(-1, 3).mean(0)


def dye(im, was, to, inside=None, nap=1.0):
    """Gives cloth of color `was` the color `to`, leaving wood, brass and leather alone. `inside` limits it to a mask, `nap` deepens its weave."""
    a = np.asarray(im.convert("RGBA")).astype(float)
    k = (a[..., :3] @ was) / (was @ was)
    off = np.linalg.norm(a[..., :3] - k[..., None] * was, axis=-1)
    if inside is None:
        # Highlights on the frame can share the cloth's hue, but not its darkness.
        cloth = np.clip(1.6 - off / (.22 * np.linalg.norm(a[..., :3], axis=-1) + 5), 0, 1) * np.clip(3.5 - k, 0, 1)
    else:
        cloth = inside
    a[..., :3] = a[..., :3] * (1 - cloth[..., None]) + np.clip((1 + (k - 1) * nap)[..., None] * to, 0, 255) * cloth[..., None]
    return Image.fromarray(a.round().clip(0, 255).astype(np.uint8), "RGBA")


def square_cloth(name, size, color=None, frame=None, rail=20):
    """
    A painted 640 x 360 cloth made square by taking out two strips of its width, so its rail, its corners and the
    ornaments halfway along each side all keep their shape. The joins are blended. A new `color` stops at the `rail`.
    """
    im = frame if frame is not None else load(f"tabletops/{name}.png")
    if color is not None:
        inner = (rail, rail, im.width - rail, im.height - rail)
        im.paste(dye(im.crop(inner), felt_color(name), color), inner)
    a = np.asarray(im).astype(float)
    h, w = a.shape[:2]
    middle, soft = 110, 12
    end = (h - middle) // 2
    out, weight = np.zeros((h, h, 4)), np.zeros(h)
    rows = slice(rail + 40, h - rail - 40)
    for x, start, width in ((0, 0, end), (end, (w - middle) // 2, middle), (h - end, w - end, end)):
        lo, hi = max(0, x - soft), min(h, x + width + soft)
        piece = a[:, start + lo - x:start + hi - x].copy()
        if width == end:
            # The cloth is lighter toward its middle: bring that light in here too, so the joins don't show.
            join, there = (start + end, (w - middle) // 2) if x == 0 else (start, (w + middle) // 2)
            gain = a[rows, there - soft:there + soft, :3].mean() / a[rows, join - soft:join + soft, :3].mean() - 1
            along, down = np.arange(lo, hi), np.arange(h)
            along = np.clip((np.minimum(along, h - 1 - along) - rail) / (end - rail), 0, 1)
            down = np.clip((np.minimum(down, h - 1 - down) - rail) / 40, 0, 1)
            piece[..., :3] *= 1 + gain * (along ** 2 * down[:, None])[..., None]
        ramp = np.array([min(1, (p - lo + .5) / (2 * soft) if lo else 1, (hi - p - .5) / (2 * soft) if hi < h else 1) for p in range(lo, hi)])
        out[:, lo:hi] += piece * ramp[None, :, None]
        weight[lo:hi] += ramp
    out /= weight[None, :, None]
    out[..., 3] = 255
    return reduce(Image.fromarray(out.round().clip(0, 255).astype(np.uint8), "RGBA"), size, size)


def heart_frame():
    """The four-suit cloth with a heart in every corner, upright from the south."""
    im = load("tabletops/holdem.png")
    w, h = im.width, im.height
    quarter = im.crop((w // 2, 0, w, h // 2))
    low = quarter.transpose(Image.FLIP_TOP_BOTTOM)
    # Only the filigree is turned over, not the heart in it.
    x0, y0, x1, y1 = 274, 27, 296, 49
    low.paste(quarter.crop((x0, y0, x1, y1)), (x0, h // 2 - y1))
    for y, piece in ((0, quarter), (h // 2, low)):
        im.paste(piece, (w // 2, y))
        im.paste(piece.transpose(Image.FLIP_LEFT_RIGHT), (0, y))
    return im


# The war cloth is a plum so dark that the palette turns it gray.
PLUM = np.array([50, 21, 52.])

# The Durak cloth, a little greener than it is, or the palette would speckle it with brown.
OLIVE = np.array([48, 60, 20.])

# The round top's cloth reaches this far from its middle, as a part of the picture's width.
FELT_RADIUS = .41


def round_cloth(size, color):
    """The painted round top (art-source/manor/tables) at `size` pixels, its felt dyed."""
    im = load("tables/round-top")
    box = im.getchannel("A").point(lambda v: 255 if v > 127 else 0).getbbox()
    # Centered exactly, whatever margin the painting has: the disc fills 97% of the picture.
    side = max(box[2] - box[0], box[3] - box[1]) / .97
    cx, cy = (box[0] + box[2]) / 2, (box[1] + box[3]) / 2
    im = im.transform((1024, 1024), Image.AFFINE, (side / 1024, 0, cx - side / 2, 0, side / 1024, cy - side / 2), Image.BICUBIC)
    a = np.asarray(im).astype(float)
    y, x = np.mgrid[:1024, :1024]
    r = np.hypot(x - 511.5, y - 511.5) / 1024
    was = a[r < .3][:, :3].mean(0)
    # Cloth is what's green inside the inlay, so the dye stops at the brass wherever the brush put it.
    k = a[..., :3] @ was / (was @ was)
    off = np.linalg.norm(a[..., :3] - k[..., None] * was, axis=-1)
    felt = np.where(r < .36, 1., np.clip(1.8 - off / (.25 * np.linalg.norm(a[..., :3], axis=-1) + 4), 0, 1) * (r < FELT_RADIUS + .015))
    return reduce(dye(im, was, color, felt, 2.5), size, size)


def ornament(name, corner, brass, scale, box=70, inset=19, low_inset=26):
    """One of a painted cloth's corner ornaments, cut out of its felt: `brass` says how far a color is from the cloth."""
    im = load(f"tabletops/{name}.png")
    right, low = corner in (1, 2), corner in (2, 3)
    x0, y0 = (im.width - inset - box if right else inset), (im.height - low_inset - box if low else inset)
    a = np.asarray(im.crop((x0, y0, x0 + box, y0 + box))).astype(float).copy()
    a[..., 3] = 255 * np.clip(brass(a[..., 0], a[..., 1], a[..., 2]), 0, 1)
    # A little brighter than on the cloth it comes from, and only the corner's own half: beyond it may be other lines.
    a[..., :3] = np.clip(a[..., :3] * 1.25, 0, 255)
    y, x = np.mgrid[:box, :box]
    a[(box - 1 - x if right else x) + (box - 1 - y if low else y) > box * 1.02, 3] = 0
    return Image.fromarray(a.astype(np.uint8), "RGBA").resize((round(box * scale) * SS,) * 2, Image.LANCZOS)


def medallion(name, x, y, radius, scale):
    """A round boss cut out of a painted cloth."""
    im = load(f"tabletops/{name}.png").crop((x - radius, y - radius, x + radius, y + radius))
    a = np.asarray(im).copy()
    v, u = np.mgrid[:2 * radius, :2 * radius]
    a[..., 3] = np.where(np.hypot(u - radius + .5, v - radius + .5) <= radius, 255, 0)
    return Image.fromarray(a, "RGBA").resize((round(2 * radius * scale) * SS,) * 2, Image.LANCZOS)


def ornaments(top, name, brass, reach, scale=.45, **cut):
    """A cloth's four corner ornaments, inlaid between the seats of a round table, their corners `reach` from its middle."""
    for corner, (sx, sy) in enumerate(((-1, -1), (1, -1), (1, 1), (-1, 1))):
        o = ornament(name, corner, brass, scale, **cut)
        d = reach / math.sqrt(2) - o.width / SS / 2
        top.put(o, sx * d, sy * d, 0, 0)


# --- What must add up ----------------------------------------------------------------

RANKS = "23456789TJQKA"


def check(shown, hidden, decks=1, lowest="2"):
    """The cards face up are all different, and with the hidden ones make up the whole pack."""
    pack = [r + s for r in RANKS[RANKS.index(lowest):] for s in "cdhs"]
    for c in shown:
        assert c in pack and shown.count(c) <= decks, f"{c} is dealt twice"
    assert len(shown) + hidden == len(pack) * decks, f"{len(shown)} cards up and {hidden} down"


def follow(plays):
    """A trick's cards are all of the suit that was led."""
    assert len({card[1] for card in plays}) == 1, plays


# --- Square card tables, 1.3 m -------------------------------------------------------

CARD_TABLE = round(1.3 * PPM)


def trick(top, plays):
    """Cards of a trick, each laid from its own seat: `plays` starts with the seat on the player's left, who led."""
    for code, (dx, dy, turn) in zip(plays, ((-17, 1, 90), (-1, -16, 180), (17, -1, 270), (1, 16, 0))):
        top.put(face(code), dx, dy, turn)


def deal(top, counts, spread=1.75):
    """Hands face down before the seats, clockwise from the player's: `spread` is half the turn from card to card."""
    for seat, n in enumerate(counts):
        if n:
            top.fan([back()] * n, seat, 74, spread * (n - 1))


def euchre():
    top = Top(square_cloth("war", CARD_TABLE, color=felt_color("euchre") * 1.5))
    deal(top, (5, 5, 5, 5), 3.2)
    # The kitty waits for the bidding, its top card turned up.
    for dx, dy, turn in ((-6, 2, -7), (-5, -1, 5), (-5, 0, 0)):
        top.put(back(), dx, dy, turn)
    top.put(face("Jh"), 5, 1)
    # Nine to ace only: 24 cards.
    check(["Jh"], 4 * 5 + 3, lowest="9")
    return top


def hearts():
    top = Top(square_cloth("holdem", CARD_TABLE, color=felt_color("hearts") * 1.3, frame=heart_frame()))
    # The first trick, opened with the two of clubs as it must be. The player's card is still to come.
    plays = ["2c", "Kc", "9c"]
    follow(plays)
    deal(top, (13, 12, 12, 12))
    trick(top, plays)
    check(plays, 3 * 12 + 13)
    return top


def spades():
    top = Top(square_cloth("spades", CARD_TABLE))
    plays = ["Qd", "4d", "Ad"]
    follow(plays)
    deal(top, (13, 12, 12, 12))
    trick(top, plays)
    check(plays, 3 * 12 + 13)
    return top


def bridge():
    top = Top(square_cloth("holdem", CARD_TABLE))
    # The player's partner opposite is dummy, trumps on the player's left. The first trick needs only the player's card.
    dummy = ["Ks", "Ts", "7s", "3s", "Ah", "7h", "Jc", "8c", "5c", "Ad", "Qd", "9d"]
    plays = ["Qh", "4h", "8h"]
    follow(plays)
    deal(top, (13, 12, 0, 12))
    for i, suit in enumerate("shcd"):
        for j, code in enumerate(c for c in dummy if c[1] == suit):
            top.put(face(code), (i - 1.5) * 15, -77 + j * 8)
    trick(top, plays)
    check(dummy + plays, 13 + 12 + 12)
    return top


def score_pad(top, x, y, turn):
    """The score of a two-handed game: a ruled pad and a pencil."""
    a = np.zeros((20, 15, 4))
    a[...] = (240, 232, 210, 255)
    a[:2, :, :3] = (112, 28, 34)
    a[4::3, 1:-1, :3] = (196, 184, 156)
    a[3:, 7, :3] = (176, 92, 88)
    for j, (left, right) in enumerate(((3, 2), (4, 3), (2, 4), (3, 0))):
        a[5 + j * 3, 2:2 + left, :3] = a[5 + j * 3, 9:9 + right, :3] = (54, 52, 74)
    top.put(grow(a), x, y, turn)
    p = np.zeros((16, 2, 4))
    p[...] = (186, 130, 42, 255)
    p[:, 1, :3] = (128, 80, 28)
    p[:2, :, :3], p[-2:, :, :3], p[-1, 1, 3] = (150, 40, 46), (214, 176, 128), 0
    top.put(grow(p), x + 11 * math.cos(math.radians(turn)), y + 11 * math.sin(math.radians(turn)) + 1, turn + 16)


def canasta():
    top = Top(square_cloth("solitaire", CARD_TABLE, color=felt_color("go-fish") * 1.1))
    # Two players, two packs, deuces wild. The player has a meld of sevens down.
    meld = ["7s", "7h", "7c", "7d", "7h", "2s"]
    discards = ["9h", "Kc", "Td"]
    deal(top, (11, 0, 11, 0), 1.8)
    top.stack(back(), -10, -6, deep=8)
    for code, (dx, dy, turn) in zip(discards, ((9, -7, -7), (11, -5, 5), (10, -6, 0))):
        top.put(face(code), dx, dy, turn)
    for i, code in enumerate(meld):
        top.put(face(code), (i - 2.5) * 8, 40)
    score_pad(top, 68, -4, 82)
    check(meld + discards, 2 * 11 + 73, decks=2)
    return top


def gin_rummy():
    top = Top(square_cloth("draw", CARD_TABLE, color=felt_color("gin-rummy") * 1.3))
    discards = ["Qc", "3d", "5h"]
    deal(top, (10, 0, 10, 0), 1.9)
    top.stack(back(), -10, 0, deep=6)
    for code, (dx, dy, turn) in zip(discards, ((11, -1, 8), (9, 1, -6), (10, 0, 0))):
        top.put(face(code), dx, dy, turn)
    score_pad(top, -68, 2, -8)
    check(discards, 2 * 10 + 29)
    return top


# --- Round parlour tables ------------------------------------------------------------


def parlour(size, color):
    # The turned top under the picture is a little smaller than the station (world.PropArt.roundTable).
    return Top(round_cloth(round((size - .05) * PPM), color))


# How far a color is from the cloth and toward brass, for cutting ornaments out of each cloth.


def on_teal(r, g, b): return (r - .8 * b - 18) / 30


def on_red(r, g, b): return (g - 26) / 26


def on_green(r, g, b): return (r + .25 * (r - b) - 1.02 * g - 8) / 26


def go_fish():
    top = parlour(1.4, felt_color("go-fish") * 1.15)
    ornaments(top, "go-fish", on_teal, 86)
    rng = np.random.default_rng(11)
    book = ["8c", "8d", "8h", "8s"]
    # The ocean, dealt from the middle outward so no card hides under all the rest.
    for i in range(25):
        r, t = 27 * math.sqrt((i + .5) / 25), i * 2.39996 + .4
        top.put(back(), r * math.cos(t), r * math.sin(t) - 5, rng.uniform(0, 180))
    for seat, n in enumerate((5, 7, 6, 5)):
        top.fan([back()] * n, seat, 68, 6 * (n - 1) / 1.4, 34)
    for i, code in enumerate(book):
        top.put(face(code), -12 + i * 8, 43)
    check(book, 25 + 5 + 7 + 6 + 5)
    return top


def heap(top, cards, rng):
    """A pile that everyone throws onto; the last two cards lie so both can be read."""
    for i, code in enumerate(cards[:-2]):
        t = i * 2.4 + rng.uniform(-.4, .4)
        top.put(face(code), 11 * math.cos(t), 11 * math.sin(t), rng.uniform(-80, 80), .35)
    top.put(face(cards[-2]), -5, -3)
    top.put(face(cards[-1]), 4, 3)


def seat_stacks(top, deep, out=62):
    """A face-down pile before every seat, none quite straight."""
    for seat, (n, turn) in enumerate(zip(deep, (4, -7, 5, -3))):
        t = math.radians(90 * seat)
        for i in range(n):
            # Every pile shows its south side, the one the player looks at.
            top.put(back(), -out * math.sin(t), out * math.cos(t) - i * .5, 90 * seat + turn, .5 if i == 0 else .2)


def slapjack():
    top = parlour(1.4, felt_color("slapjack") * 1.1)
    ornaments(top, "slapjack", on_red, 86, .55, box=46, inset=22, low_inset=22)
    cards = ["4c", "Td", "7s", "2h", "9c", "Kd", "6h", "3s", "5d", "Jc"]
    heap(top, cards, np.random.default_rng(5))
    seat_stacks(top, (7, 5, 8, 4))
    check(cards, 42)
    return top


def rat_screw():
    top = parlour(1.4, PLUM * .85)
    # Sunray fans instead of crowns, so it isn't taken for the War table beside it.
    ornaments(top, "draw", on_red, 86, .55, box=44, inset=17, low_inset=19)
    # A pair on top of the pile: anyone may slap it.
    cards = ["3c", "Th", "6s", "2d", "7c", "4d", "Ts", "5s", "9h", "9s"]
    heap(top, cards, np.random.default_rng(8))
    seat_stacks(top, (4, 8, 5, 7))
    check(cards, 42)
    return top


def war():
    top = parlour(1.4, PLUM * 1.1)
    crown = medallion("war", 20, 173, 18, .9)
    for x in (-66, 66):
        top.put(crown, x, 0, 0, 0)
    for y, turn in ((60, 3), (-60, 182)):
        for i in range(8):
            top.put(back(), 0, y - i * .5, turn, .5 if i == 0 else .2)
    plays = ["Ks", "9d"]
    top.put(face(plays[0]), -1, 14, 0)
    top.put(face(plays[1]), 1, -14, 180)
    check(plays, 25 + 25)
    return top


def durak():
    top = parlour(1.4, OLIVE)
    ornaments(top, "holdem", on_green, 92, .52, box=53, inset=26, low_inset=36)
    for seat in (0, 2):
        top.fan([back()] * 6, seat, 66, 22, 38)
    # Trump lies across under the talon; the attack is covered by a higher card of its own suit.
    top.put(face("8s"), -42, 1, 90)
    top.stack(back(), -51, 0, deep=7)
    top.put(face("9h"), 8, -3)
    top.put(face("Qh"), 13, 3, 11)
    # Bouts already beaten off are thrown aside.
    for dx, dy, turn in ((0, 0, 24), (3, 2, -38), (-2, -1, 71), (1, -2, 8), (-1, 2, -17), (2, 0, 47)):
        top.put(back(), 52 + dx, dy, turn, .35)
    check(["8s", "9h", "Qh"], 2 * 6 + 15 + 6, lowest="6")
    return top


def solitaire():
    top = parlour(1.2, felt_color("solitaire") * 1.1)
    ornaments(top, "solitaire", on_green, 82, .36, box=66, inset=20, low_inset=24)
    # A few moves into a deal: (cards face down, cards face up) for each column.
    columns = [(0, ["Kc", "Qh"]), (1, ["6d"]), (2, ["Js", "Td"]), (2, ["5s"]), (4, ["9h", "8c"]), (5, ["3d"]), (6, ["Qs"])]
    homes, waste = [["Ah", "2h"], ["As"]], ["7h", "4d"]
    for i, (down, up) in enumerate(columns):
        # Built down in alternating colors.
        assert down <= i and all(RANKS.index(a[0]) == RANKS.index(b[0]) + 1 and (a[1] in "dh") != (b[1] in "dh") for a, b in zip(up, up[1:]))
        x, y = (i - 3) * 14, -9
        for _ in range(down):
            top.put(back(), x, y)
            y += 3
        for code in up:
            top.put(face(code), x, y)
            y += 8
    top.stack(back(), -42, -32, deep=4)
    top.put(face(waste[0]), -28, -32)
    top.put(face(waste[1]), -26, -32)
    empty = np.zeros((CARD_H, CARD_W, 4))
    empty[[0, -1]] = empty[:, [0, -1]] = (150, 112, 48, 255)
    empty[0, 0] = empty[0, -1] = empty[-1, 0] = empty[-1, -1] = 0
    for i in range(4):
        top.put(face(homes[i][-1]) if i < len(homes) else grow(empty), i * 14, -32, 0, .5 if i < len(homes) else 0)
    up = [c for _, u in columns for c in u] + sum(homes, []) + waste
    down = sum(d for d, _ in columns)
    stock = 52 - down - len(up)
    assert stock + len(waste) <= 24
    check(up, down + stock)
    return top


def liars_dice():
    top = parlour(1.6, felt_color("spades") * 1.4)
    ornaments(top, "holdem", on_green, 103, .55, box=53, inset=26, low_inset=36)
    # The faces a bid can name, inlaid round the middle.
    ring = np.zeros((90 * SS, 90 * SS, 4))
    y, x = np.mgrid[:90 * SS, :90 * SS]
    r = np.hypot(x + .5 - 45 * SS, y + .5 - 45 * SS) / SS
    for at in (42, 22):
        ring[np.abs(r - at) < .8] = (150, 108, 48, 255)
    top.put(Image.fromarray(ring.astype(np.uint8), "RGBA"), 0, 0, 0, 0)
    for v in range(1, 7):
        t = math.radians(v * 60 - 120)
        top.put(die(v), 32 * math.cos(t), 32 * math.sin(t), 0, 0)
    for x, y in ((-70, 0), (0, -70), (70, 0)):
        top.put(cup(11), x, y, 0, .6)
    # The player has just looked: five dice, and the cup beside them.
    top.put(cup_on_its_side(24, 21), -20, 72, -14, .6)
    for v, dx, dy, turn in ((3, 5, 63, 0), (6, 15, 68, 90), (3, 6, 75, 90), (1, 25, 62, 0), (5, 19, 79, 0)):
        top.put(die(v), dx, dy, turn)
    return top


# --- Mahjong tables, 1.1 m -----------------------------------------------------------

TILE_TABLE = round(1.1 * PPM)


def around(x, y, seat):
    """A place given from the player's own seat, moved to another: 1 on the left, 2 opposite, 3 on the right."""
    return ((x, y), (-y, x), (-x, -y), (y, -x))[seat]


def wall_places(long):
    """Where each stack of the four walls stands, clockwise from the player's right-hand end: (x, y, turn)."""
    edge = (long * TILE_W + TILE_H) / 2
    return [(*around(edge - TILE_H - (i + .5) * TILE_W, edge - TILE_H / 2, seat), 90 * seat) for seat in range(4) for i in range(long)]


def rivers(top, rows, riichi=()):
    """Discards in rows of six before each seat, lined up from the middle. `riichi` seats turned their last one sideways."""
    for seat, tiles in enumerate(rows):
        for i, name in enumerate(tiles):
            turned = seat in riichi and i == len(tiles) - 1
            x, y = (i % 6 - 2.5) * TILE_W, 15 + i // 6 * TILE_H
            top.put(tile(name), *around(x + (1 if turned else 0), y + (1 if turned else 0), seat), 90 * seat + (90 if turned else 0), .25)


def tile_hands(top, out=66):
    """Thirteen tiles stood up before every seat."""
    for seat in range(4):
        for i in range(13):
            top.put(standing_tile(), *around((i - 6) * TILE_W, out, seat), 90 * seat, .5)


def count_tiles(walls, faces, total, hidden=52):
    assert 2 * walls + len(faces) + hidden == total, f"{2 * walls + len(faces) + hidden} tiles of {total}"
    assert all(faces.count(f) <= 4 for f in faces)


def mahjong():
    top = Top(square_cloth("mahjong", TILE_TABLE))
    rows = (["north", "dots-1", "bamboo-9", "white"], ["west", "characters-1", "dots-9", "bamboo-2"],
            ["red", "characters-9", "north", "dots-8"], ["bamboo-1", "west", "characters-2", "dots-2"])
    rivers(top, rows)
    # Four walls of 18 stacks two high; 35 stacks have been dealt, drawn and replaced from the break opposite.
    places = wall_places(18)
    left = range(7, 7 + 72 - 35)
    for i in left:
        top.put(tile(), *places[i], .45)
    tile_hands(top)
    flowers = ["plum", "autumn"]
    for i, name in enumerate(flowers):
        top.put(tile(name), 16 + i * TILE_W, 55, 0, .3)
    top.put(die(3, 5), -4, -2)
    top.put(die(5, 5), 4, 3)
    count_tiles(len(left), sum(rows, []) + flowers, 144)
    return top


def riichi():
    top = Top(square_cloth("mahjong", TILE_TABLE, color=felt_color("spades") * 1.6, rail=24))
    rows = (["west", "characters-9", "dots-1", "bamboo-4"], ["north", "bamboo-1", "green", "characters-8"],
            ["white", "dots-9", "west", "characters-1"], ["bamboo-9", "south", "north", "dots-2"])
    rivers(top, rows, (0, 2))
    # Four walls of 17 stacks. The break comes after five stacks of the player's own wall: the dead wall is the seven
    # stacks before it, drawn a little apart, and 34 have gone from behind it.
    places = wall_places(17)
    dead, left = [4, 3, 2, 1, 0, 67, 66], range(5 + 34, 66)
    for i in left:
        top.put(tile(), *places[i], .45)
    for n, i in enumerate(dead):
        x, y, turn = places[i]
        # The third stack's top tile is the dora indicator.
        top.put(tile("dots-5") if n == 2 else tile(), x, y + (2 if i > 60 else 0), turn, .45)
    tile_hands(top)
    for y in (9, -9):
        top.put(stick(), 0, y, 0 if y > 0 else 180, .4)
    count_tiles(len(left) + len(dead), sum(rows, []), 136)
    return top


# --- The conservatory's chessboard, 7 m ----------------------------------------------


def chessboard():
    """Eight squares of 0.75 m each way in a 0.5 m border, a1 dark at the lower left."""
    ppm, rng = 64, np.random.default_rng(20)
    square, border = round(.75 * ppm), round(.5 * ppm)
    n = 8 * square + 2 * border
    floor = load("materials/manor-floor.png")
    half = floor.width // 2
    # The plain marble inside the floor's brass joints: ivory upper left, navy upper right.
    slabs = [floor.crop((half * i + 26, 26, half * (i + 1) - 26, half - 26)) for i in range(2)]

    def marble(dark, w, h, cut=300):
        slab, k = slabs[dark], cut / 48
        cw, ch = min(slab.width, round(w * k)), min(slab.height, round(h * k))
        x, y = int(rng.integers(0, slab.width - cw + 1)), int(rng.integers(0, slab.height - ch + 1))
        im = slab.crop((x, y, x + cw, y + ch))
        if rng.integers(2):
            im = im.transpose(Image.FLIP_LEFT_RIGHT)
        if rng.integers(2):
            im = im.transpose(Image.FLIP_TOP_BOTTOM)
        return reduce(im, w, h)

    out = Image.new("RGBA", (n, n))
    # The border is laid from slabs as long as two squares, with an ivory block at each corner.
    for i in range(4):
        for side in range(4):
            slab = marble(1, 2 * square, border)
            out.paste(slab.rotate(90 * side, expand=True), {0: (border + i * 2 * square, 0), 1: (0, border + i * 2 * square),
                                                             2: (border + i * 2 * square, n - border), 3: (n - border, border + i * 2 * square)}[side])
    for x in (0, n - border):
        for y in (0, n - border):
            out.paste(marble(0, border, border), (x, y))
    a = np.asarray(out).astype(float).copy()
    for row in range(8):
        for file in range(8):
            # Row 0 is rank 8, so a1 is row 7, file 0.
            dark = (row + file) % 2
            s = np.asarray(marble(dark, square, square)).astype(float).copy()
            # A hairline joint, so neighbors read as separate slabs.
            s[-1, :, :3] *= .7
            s[:, -1, :3] *= .7
            y, x = border + row * square, border + file * square
            a[y:y + square, x:x + square] = s
    brass, dim = (176, 130, 50), (104, 72, 26)
    for at, color in ((border - 3, dim), (border - 2, brass), (border - 1, dim), (1, dim), (2, brass)):
        far = n - 1 - at
        a[at, at:far + 1, :3] = a[far, at:far + 1, :3] = a[at:far + 1, at, :3] = a[at:far + 1, far, :3] = color
    a[..., 3] = 255
    # The ivory's warm veins would turn pink on the skin and flame colors.
    return on_palette(Image.fromarray(a.round().clip(0, 255).astype(np.uint8), "RGBA"), ("skin", "flame", "rose", "wood"))


TABLES = {
    "euchre": euchre, "hearts": hearts, "spades": spades, "bridge": bridge, "canasta": canasta, "gin-rummy": gin_rummy,
    "mahjong": mahjong, "riichi": riichi, "liars-dice": liars_dice, "go-fish": go_fish, "slapjack": slapjack, "war": war,
    "rat-screw": rat_screw, "durak": durak, "solitaire": solitaire,
}


def main(args):
    for name, draw in TABLES.items():
        if not args or name in args:
            save(draw().finish(), "table-" + name)
    if not args or "chessboard" in args:
        save(chessboard(), "chessboard")


if __name__ == "__main__":
    main(sys.argv[1:])
