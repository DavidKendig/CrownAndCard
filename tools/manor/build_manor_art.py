# SPDX-License-Identifier: AGPL-3.0-or-later
"""Draws the new manor's surfaces and pictures into res/manor/ (64 texels per meter).

    python tools/manor/build_manor_art.py

Everything is drawn here from shapes and noise, except the portraits, the
marble relief and the slot machine, which reuse the game's own character and
cabinet art. The game snaps every pixel to its palette when it loads them.
"""
import math
import pathlib

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageOps

ROOT = pathlib.Path(__file__).resolve().parents[2]
RES = ROOT / "res"
OUT = RES / "manor"
OUT.mkdir(exist_ok=True)
SS = 4  # supersampling for drawn shapes
rng = np.random.default_rng(1926)

CREAM, CREAM_HI, CREAM_LO = (206, 200, 170), (238, 234, 208), (150, 146, 118)
SAGE, GREEN, INK = (150, 160, 128), (30, 62, 50), (20, 24, 26)
GOLD, GOLD_HI, GOLD_LO = (176, 132, 44), (240, 212, 120), (96, 66, 18)
WOOD, WOOD_HI, WOOD_LO = (92, 52, 30), (140, 86, 50), (44, 24, 14)
IVORY = (232, 226, 206)


def font(px, bold=True):
    return ImageFont.truetype("C:/Windows/Fonts/georgia%s.ttf" % ("b" if bold else ""), px)


def noise(w, h, cells, octaves=3):
    """Smooth noise in 0..1 that tiles."""
    out, total, amp = np.zeros((h, w)), 0, 1.0
    for o in range(octaves):
        n = cells * 2 ** o
        grid = rng.random((n, n))
        ys, xs = np.linspace(0, n, h, endpoint=False), np.linspace(0, n, w, endpoint=False)
        y0, x0 = ys.astype(int), xs.astype(int)
        fy, fx = (ys - y0)[:, None], (xs - x0)[None, :]
        fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
        y1, x1 = (y0 + 1) % n, (x0 + 1) % n
        out += amp * ((grid[y0][:, x0] * (1 - fx) + grid[y0][:, x1] * fx) * (1 - fy) + (grid[y1][:, x0] * (1 - fx) + grid[y1][:, x1] * fx) * fy)
        total += amp
        amp /= 2
    return out / total


def flat(w, h, color, grain=6):
    a = np.ones((h, w, 3)) * np.array(color, float)
    return a + (rng.random((h, w, 1)) - .5) * grain * 2


def marble(w, h, base, vein, cells=2, strength=1.0):
    n, m = noise(w, h, cells, 4), noise(w, h, cells * 2, 3)
    lines = np.clip(1 - np.abs(n - .5) * 14, 0, 1) * (m > .42)
    a = np.array(base, float) + ((m - .5) * 34)[..., None]
    a = a * (1 - lines[..., None] * .75 * strength) + np.array(vein, float) * lines[..., None] * .75 * strength
    return a + (rng.random((h, w, 1)) - .5) * 6


def img(a):
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGB")


def save(im, name):
    im.save(OUT / (name + ".png"), optimize=True)


def bevel(d, box, hi, lo, t=1, sunk=False):
    """A raised (or sunk) edge around a box."""
    if sunk:
        hi, lo = lo, hi
    x0, y0, x1, y1 = box
    for i in range(t):
        d.line([(x0 + i, y1 - i), (x0 + i, y0 + i), (x1 - i, y0 + i)], fill=hi)
        d.line([(x1 - i, y0 + i), (x1 - i, y1 - i), (x0 + i, y1 - i)], fill=lo)


def shade_rows(d, w, y, colors):
    for i, c in enumerate(colors):
        d.line([(0, y + i), (w, y + i)], fill=c)


def paste_over(a, im):
    base = img(a)
    base.paste(im, (0, 0), im)
    return base


# --- The hall's cream panelling --------------------------------------------------

def cream_wall():
    w = h = 192
    a = flat(w, h, CREAM, 5) + ((noise(w, h, 3) - .5) * 14)[..., None]
    im = img(a)
    d = ImageDraw.Draw(im)
    # A tall panel per 1.5 m, a rail, then a green marble dado.
    for x in (0, 96):
        box = (x + 12, 12, x + 83, 122)
        d.rectangle(box, outline=CREAM_LO)
        bevel(d, box, CREAM_LO, CREAM_HI, 2)
        inner = (x + 17, 17, x + 78, 117)
        bevel(d, inner, CREAM_HI, CREAM_LO, 1)
        for cx, cy in ((x + 17, 17), (x + 78, 17), (x + 17, 117), (x + 78, 117)):
            d.ellipse((cx - 3, cy - 3, cx + 3, cy + 3), fill=CREAM_HI, outline=CREAM_LO)
        d.line([(x, 0), (x, 131)], fill=CREAM_LO)
        d.line([(x + 1, 0), (x + 1, 131)], fill=CREAM_HI)
    dado = img(marble(w, 60, (38, 66, 54), (150, 170, 140), 3))
    im.paste(dado, (0, 132))
    d = ImageDraw.Draw(im)
    shade_rows(d, w, 128, [CREAM_LO, CREAM_HI, (222, 216, 188), CREAM, CREAM_LO, (110, 106, 84)])
    shade_rows(d, w, 180, [CREAM_HI, CREAM, CREAM, CREAM, CREAM, CREAM, CREAM_LO, CREAM_LO, (120, 116, 94), (120, 116, 94), (90, 86, 70), (70, 66, 54)])
    for x in (0, 96):
        bevel(d, (x + 10, 140, x + 85, 174), (70, 104, 86), (16, 32, 26), 1)
    save(im, "cream-wall")
    # Above 3 m: long panels with a swag, tiling every 3 m.
    im = img(flat(w, h, CREAM, 5) + ((noise(w, h, 3) - .5) * 14)[..., None])
    d = ImageDraw.Draw(im)
    for x in (0, 96):
        box = (x + 12, 14, x + 83, 178)
        bevel(d, box, CREAM_LO, CREAM_HI, 2)
        bevel(d, (x + 17, 19, x + 78, 173), CREAM_HI, CREAM_LO, 1)
        for i in range(3):
            d.arc((x + 26, 26 + i, x + 69, 52 + i), 0, 180, fill=(CREAM_LO, SAGE, CREAM_HI)[i])
        d.ellipse((x + 43, 28, x + 52, 37), fill=SAGE, outline=CREAM_LO)
        d.line([(x, 0), (x, h)], fill=CREAM_LO)
        d.line([(x + 1, 0), (x + 1, h)], fill=CREAM_HI)
    shade_rows(d, w, 0, [CREAM_HI, (222, 216, 188), CREAM, CREAM_LO, (120, 116, 94)])
    save(im, "cream-upper")


def cream_floor():
    # Interlaced squares of cream and green marble with black insets (2 x 2 m).
    n = 128 * SS
    mask = Image.new("L", (n, n), 0)
    d = ImageDraw.Draw(mask)
    s = SS
    d.rectangle((0, 0, n, n), fill=0)
    half = 32 * s
    for cx in (0, 64 * s, 128 * s):
        for cy in (0, 64 * s, 128 * s):
            dark = ((cx + cy) // (64 * s)) % 2
            r = half - 3 * s if not dark else half - 10 * s
            d.polygon([(cx, cy - r), (cx + r, cy), (cx, cy + r), (cx - r, cy)], fill=2 if dark else 1)
            q = 6 * s
            d.rectangle((cx - q, cy - q, cx + q, cy + q), fill=3)
    for c in (0, 64 * s, 128 * s):
        d.line([(c, 0), (c, n)], fill=3, width=2 * s)
        d.line([(0, c), (n, c)], fill=3, width=2 * s)
    m = np.array(mask.resize((128, 128), Image.NEAREST))
    layers = [marble(128, 128, (196, 192, 164), (150, 146, 116)), marble(128, 128, (222, 218, 194), (170, 164, 134)),
              marble(128, 128, (44, 78, 62), (120, 146, 118)), marble(128, 128, (30, 32, 34), (90, 92, 88))]
    a = np.zeros((128, 128, 3))
    for i, l in enumerate(layers):
        a[m == i] = l[m == i]
    save(img(a), "cream-floor")


def cream_coffer():
    im = img(flat(128, 128, (196, 190, 160), 4))
    d = ImageDraw.Draw(im)
    for i, c in enumerate([CREAM_HI, (214, 208, 180), CREAM_LO, (120, 116, 92), (176, 170, 140), (206, 200, 172), CREAM_LO, (110, 106, 84)]):
        k = 10 + i * 2
        d.rectangle((k, k, 127 - k, 127 - k), outline=c, width=2)
    d.rectangle((28, 28, 99, 99), fill=(170, 172, 142))
    for r, c in ((22, CREAM_LO), (20, CREAM_HI), (13, CREAM_LO), (11, (212, 206, 176)), (4, GOLD)):
        d.ellipse((64 - r, 64 - r, 64 + r, 64 + r), fill=c)
    for i in range(8):
        t = i * math.pi / 4
        d.line([(64 + 6 * math.cos(t), 64 + 6 * math.sin(t)), (64 + 18 * math.cos(t), 64 + 18 * math.sin(t))], fill=CREAM_LO, width=2)
    save(im, "cream-coffer")


def green_marble():
    save(img(marble(128, 128, (28, 50, 44), (122, 150, 126), 3)), "green-marble")


# --- Other rooms --------------------------------------------------------------------

def books():
    w, h = 128, 192
    im = img(flat(w, h, (38, 22, 14), 4))
    d = ImageDraw.Draw(im)
    covers = [(112, 30, 34), (40, 66, 52), (34, 44, 84), (120, 78, 36), (70, 34, 28), (150, 128, 88), (58, 34, 70), (24, 28, 34), (88, 92, 50)]
    for shelf in range(5):
        top, bottom = 6 + shelf * 37, 6 + shelf * 37 + 30
        d.rectangle((4, top, w - 5, bottom), fill=(20, 12, 8))
        x = 5
        while x < w - 9:
            bw = int(rng.integers(3, 8))
            if rng.random() < .06:  # a gap
                x += bw
                continue
            bh = int(rng.integers(19, 29))
            c = np.array(covers[int(rng.integers(len(covers)))]) * (.75 + rng.random() * .45)
            c = tuple(int(min(255, v)) for v in c)
            x1 = min(x + bw - 1, w - 6)
            d.rectangle((x, bottom - bh, x1, bottom), fill=c)
            d.line([(x, bottom - bh), (x, bottom)], fill=tuple(min(255, int(v * 1.35)) for v in c))
            d.line([(x1, bottom - bh), (x1, bottom)], fill=tuple(int(v * .55) for v in c))
            if bw > 3 and rng.random() < .7:
                for yy in (bottom - bh + 3, bottom - 5):
                    d.line([(x + 1, yy), (x1 - 1, yy)], fill=GOLD)
            x += bw
        shade_rows(d, w, bottom + 1, [WOOD_HI, WOOD, WOOD, WOOD_LO, (24, 14, 8), (16, 10, 6)])
    for x in (0, 124):
        d.rectangle((x, 0, x + 3, h), fill=WOOD)
        d.line([(x, 0), (x, h)], fill=WOOD_HI)
        d.line([(x + 3, 0), (x + 3, h)], fill=WOOD_LO)
    shade_rows(d, w, 0, [GOLD, WOOD_HI, WOOD, WOOD, WOOD_LO, WOOD_LO])
    save(im, "books")


def tile_wall():
    im = img(flat(64, 192, (206, 208, 200), 4))
    d = ImageDraw.Draw(im)
    for row, y in enumerate(range(0, 192, 8)):
        d.line([(0, y), (64, y)], fill=(140, 146, 140))
        for x in range(-8 if row % 2 else 0, 64, 16):
            d.line([(x, y), (x, y + 7)], fill=(140, 146, 140))
            d.line([(x + 1, y + 1), (x + 14, y + 1)], fill=(232, 234, 226))
    d.rectangle((0, 64, 64, 71), fill=(36, 70, 56))
    d.line([(0, 64), (64, 64)], fill=(80, 120, 98))
    d.rectangle((0, 180, 64, 192), fill=(30, 40, 40))
    save(im, "tile-wall")
    im = img(flat(64, 64, (210, 208, 198), 5))
    d = ImageDraw.Draw(im)
    for y in range(0, 64, 16):
        for x in range(0, 64, 16):
            d.rectangle((x, y, x + 15, y + 15), outline=(150, 148, 138))
            d.polygon([(x, y - 5), (x + 5, y), (x, y + 5), (x - 5, y)], fill=(34, 40, 44))
            d.polygon([(x + 16, y + 11), (x + 21, y + 16), (x + 16, y + 21), (x + 11, y + 16)], fill=(34, 40, 44))
    d.polygon([(0, 0), (5, 0), (0, 5)], fill=(34, 40, 44))
    save(im, "tile-floor")


def planks():
    def boards(h, y1):
        a = flat(128, h, (84, 46, 26), 5)
        grain = noise(128, h, 4, 4)
        a *= (.78 + .5 * grain)[..., None]
        for i in range(8):
            a[:, i * 16:(i + 1) * 16] *= .86 + .28 * rng.random()
            a[:, i * 16] = (30, 16, 10)
            a[:, i * 16 + 1] *= 1.3
        return img(a)
    im = boards(192, 192)
    d = ImageDraw.Draw(im)
    shade_rows(d, 128, 0, [WOOD_LO, GOLD, GOLD_HI, GOLD, WOOD_HI, WOOD, WOOD_LO, WOOD_LO])
    shade_rows(d, 128, 120, [WOOD_LO, WOOD_HI, (170, 110, 66), WOOD_HI, WOOD, WOOD, WOOD_LO, (20, 12, 8)])
    for x in (0, 64):
        d.rectangle((x + 8, 136, x + 55, 178), fill=(70, 38, 22))
        bevel(d, (x + 8, 136, x + 55, 178), WOOD_LO, WOOD_HI, 2)
    d.rectangle((0, 184, 128, 192), fill=(28, 16, 10))
    save(im, "planks")
    save(boards(192, 192), "planks-upper")


def brick():
    a = flat(128, 192, (72, 50, 42), 8)
    for row in range(16):
        y = row * 12
        for i in range(-1, 5):
            x = i * 32 + (16 if row % 2 else 0)
            tone = .75 + rng.random() * .6
            x0, x1 = max(0, x), min(128, x + 31)
            if x1 > x0:
                a[y:y + 11, x0:x1] *= tone
                a[y:y + 1, x0:x1] *= 1.3
                a[y + 10:y + 11, x0:x1] *= .6
        a[y + 11] = (34, 28, 28)
        for i in range(-1, 5):
            x = i * 32 + (16 if row % 2 else 0) + 31
            if 0 <= x < 128:
                a[y:y + 12, x] = (34, 28, 28)
    a[182:] = (40, 26, 18)
    save(img(a), "brick")


def facade():
    a = flat(128, 192, (128, 126, 116), 7) + ((noise(128, 192, 4, 4) - .5) * 40)[..., None]
    im = img(a)
    d = ImageDraw.Draw(im)
    for row in range(8):
        y = row * 24
        for i in range(-1, 3):
            x = i * 64 + (32 if row % 2 else 0)
            bevel(d, (x + 1, y + 1, x + 62, y + 22), (172, 168, 154), (76, 74, 70), 1)
            d.rectangle((x, y, x + 63, y + 23), outline=(60, 58, 56))
    save(im, "facade")


def plaster():
    im = img(flat(128, 192, (168, 158, 134), 4) + ((noise(128, 192, 3, 4) - .5) * 26)[..., None])
    d = ImageDraw.Draw(im)
    shade_rows(d, 128, 176, [(196, 186, 160), (140, 130, 108)] + [(150, 140, 116)] * 10 + [(110, 102, 84)] * 4)
    save(im, "plaster")


def casino_carpet():
    n = 256
    im = Image.new("RGB", (n * SS, n * SS), (70, 12, 20))
    d = ImageDraw.Draw(im)
    s = SS

    def star(cx, cy, r, color, points=8, inner=.5):
        pts = []
        for i in range(points * 2):
            t = i * math.pi / points
            rr = r if i % 2 == 0 else r * inner
            pts.append((cx + rr * math.cos(t), cy + rr * math.sin(t)))
        d.polygon(pts, fill=color)

    for cx in (0, 128, 256):
        for cy in (0, 128, 256):
            for r, c in ((62, GOLD_LO), (59, (18, 26, 58)), (46, GOLD), (44, (92, 16, 26))):
                d.ellipse(((cx - r) * s, (cy - r) * s, (cx + r) * s, (cy + r) * s), fill=c)
            star(cx * s, cy * s, 40 * s, GOLD, 8, .46)
            star(cx * s, cy * s, 34 * s, (24, 34, 74), 8, .5)
            d.ellipse(((cx - 9) * s, (cy - 9) * s, (cx + 9) * s, (cy + 9) * s), fill=GOLD_HI)
            d.ellipse(((cx - 6) * s, (cy - 6) * s, (cx + 6) * s, (cy + 6) * s), fill=(110, 20, 30))
    for cx in (64, 192):
        for cy in (64, 192):
            star(cx * s, cy * s, 26 * s, GOLD_LO, 4, .4)
            star(cx * s, cy * s, 21 * s, (150, 34, 40), 4, .4)
            d.ellipse(((cx - 4) * s, (cy - 4) * s, (cx + 4) * s, (cy + 4) * s), fill=GOLD_HI)
    a = np.array(im.resize((n, n), Image.LANCZOS), float) * (.92 + rng.random((n, n, 1)) * .16)
    save(img(a), "casino-carpet")


def lawn():
    a = flat(128, 128, (44, 88, 40), 15) + ((noise(128, 128, 8, 3) - .5) * 40)[..., None] * np.array([.8, 1, .6])
    a[:, :64] *= 1.16  # mowing stripes
    for _ in range(500):
        x, y = rng.integers(128), rng.integers(126)
        a[y:y + 2, x] = (86, 136, 66) if rng.random() < .6 else (24, 56, 26)
    save(img(a), "lawn")


def sand():
    save(img(flat(64, 64, (150, 124, 82), 13) + ((noise(64, 64, 4, 3) - .5) * 30)[..., None]), "sand")


# --- Pictures -----------------------------------------------------------------------------

def canvas(w, h, color=(0, 0, 0, 0)):
    im = Image.new("RGBA", (w * SS, h * SS), color)
    return im, ImageDraw.Draw(im)


def shrink(im, w, h):
    small = im.resize((w, h), Image.LANCZOS)
    a = np.array(small)
    a[..., 3] = np.where(a[..., 3] >= 128, 255, 0)
    return Image.fromarray(a, "RGBA")


def P(*pts):
    return [(x * SS, y * SS) for x, y in pts]


def E(cx, cy, r, ry=None):
    ry = r if ry is None else ry
    return [(cx - r) * SS, (cy - ry) * SS, (cx + r) * SS, (cy + ry) * SS]


def rotated(im, angle):
    return im.rotate(angle, Image.BICUBIC)


def blade(length, width, size):
    """An upright sword on a transparent square."""
    im, d = canvas(size, size)
    c = size / 2
    top, guard = c - length / 2, c + length * .28
    d.polygon(P((c, top), (c + width, top + 10), (c + width, guard), (c, guard)), fill=(120, 124, 128))
    d.polygon(P((c, top), (c - width, top + 10), (c - width, guard), (c, guard)), fill=(214, 218, 220))
    d.rounded_rectangle([(c - 13) * SS, guard * SS, (c + 13) * SS, (guard + 5) * SS], 2 * SS, fill=GOLD)
    d.rectangle([(c - 2.4) * SS, (guard + 5) * SS, (c + 2.4) * SS, (guard + 20) * SS], fill=(70, 30, 22))
    d.ellipse(E(c, guard + 23, 4.5), fill=GOLD_HI)
    return im


def spear(length, size, axe=False):
    im, d = canvas(size, size)
    c = size / 2
    d.rectangle([(c - 1.6) * SS, (c - length / 2 + 12) * SS, (c + 1.6) * SS, (c + length / 2) * SS], fill=(98, 60, 34))
    t = c - length / 2
    if axe:
        d.pieslice(E(c + 3, t + 24, 17), 300, 60, fill=(170, 174, 178))
        d.pieslice(E(c - 3, t + 24, 12), 130, 230, fill=(120, 124, 130))
    d.polygon(P((c, t - 6), (c + 5, t + 9), (c, t + 17)), fill=(130, 134, 138))
    d.polygon(P((c, t - 6), (c - 5, t + 9), (c, t + 17)), fill=(222, 224, 226))
    return im


def weapons():
    n = 160
    im, _ = canvas(n, n)
    for angle in (45, -45):
        im.alpha_composite(rotated(blade(146, 5, n), angle))
    d = ImageDraw.Draw(im)
    for r, c in ((38, GOLD_LO), (36, GOLD), (32, GOLD_LO), (30, (102, 24, 30))):
        d.ellipse(E(80, 80, r), fill=c)
    d.pieslice(E(80, 80, 30), 0, 90, fill=(30, 58, 48))
    d.pieslice(E(80, 80, 30), 180, 270, fill=(30, 58, 48))
    for i in range(12):
        t = i * math.pi / 6
        d.ellipse(E(80 + 34 * math.cos(t), 80 + 34 * math.sin(t), 1.8), fill=GOLD_HI)
    d.polygon(P((66, 90), (63, 70), (72, 78), (80, 64), (88, 78), (97, 70), (94, 90)), fill=GOLD_HI)
    d.rectangle([66 * SS, 91 * SS, 94 * SS, 95 * SS], fill=GOLD)
    save(shrink(im, n, n), "weapons-shield")
    im, _ = canvas(n, n)
    for angle, axe in ((32, False), (-32, False), (16, True), (-16, True), (0, False)):
        im.alpha_composite(rotated(spear(150, n, axe), angle))
    d = ImageDraw.Draw(im)
    d.pieslice(E(80, 108, 25, 27), 0, 180, fill=GOLD_LO)
    d.polygon(P((55, 108), (55, 86), (80, 92), (105, 86), (105, 108)), fill=GOLD_LO)
    d.pieslice(E(80, 107, 22, 24), 0, 180, fill=(30, 58, 48))
    d.polygon(P((58, 108), (58, 90), (80, 96), (102, 90), (102, 108)), fill=(30, 58, 48))
    d.polygon(P((78, 94), (82, 94), (82, 130), (78, 130)), fill=GOLD)
    d.polygon(P((60, 104), (100, 104), (100, 109), (60, 109)), fill=GOLD)
    save(shrink(im, n, n), "weapons-spears")


def medallion():
    n = 960
    m = Image.new("L", (n * 2, n * 2), 0)
    d = ImageDraw.Draw(m)
    c, k = n, 2

    def ring(r0, v):
        d.ellipse((c - r0 * k, c - r0 * k, c + r0 * k, c + r0 * k), fill=v)

    def star(r, inner, points, v, turn=0.0):
        pts = []
        for i in range(points * 2):
            t = i * math.pi / points + turn
            rr = (r if i % 2 == 0 else inner) * k
            pts.append((c + rr * math.cos(t), c + rr * math.sin(t)))
        d.polygon(pts, fill=v)

    ring(478, 4), ring(470, 2), ring(446, 4), ring(440, 1)
    for i in range(48):   # a guilloche border of lozenges
        t = i * math.pi / 24
        x, y = c + 455 * k * math.cos(t), c + 455 * k * math.sin(t)
        d.ellipse((x - 9 * k, y - 9 * k, x + 9 * k, y + 9 * k), fill=1 if i % 2 else 4)
    star(436, 250, 16, 2), star(424, 262, 16, 3, math.pi / 16)
    ring(300, 4), ring(294, 1)
    star(290, 180, 8, 2), star(276, 188, 8, 3, math.pi / 8)
    star(250, 150, 8, 1)
    ring(176, 4), ring(170, 2), ring(142, 4), ring(136, 1)
    m = np.array(m.resize((n, n), Image.NEAREST))
    layers = {1: marble(n, n, (222, 218, 194), (170, 164, 134), 10), 2: marble(n, n, (40, 74, 58), (118, 146, 118), 10),
              3: marble(n, n, (28, 30, 34), (84, 88, 86), 10), 4: flat(n, n, (170, 130, 50), 10)}
    a = np.zeros((n, n, 4))
    for v, l in layers.items():
        a[m == v, :3] = l[m == v]
    a[..., 3] = np.where(m > 0, 255, 0)
    Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGBA").save(OUT / "medallion.png", optimize=True)


def sprite_cell(name, col, cols=5):
    im = Image.open(RES / "sprites" / (name + ".png")).convert("RGBA")
    w = im.width // cols
    cell = im.crop((col * w, 0, (col + 1) * w, im.height))
    return cell.crop(cell.getbbox())


def relief():
    """A marble frieze of the Order at play: the game's own guests, carved."""
    w, h = 244, 256
    height = Image.new("L", (w * 2, h * 2), 60)
    for name, col, x, size, tone in (("hooded_keeper", 0, 244, 430, 120), ("masked_guest", 1, 96, 400, 150), ("female_guest", 1, 392, 396, 150),
                                     ("female_guest_seated", 1, 150, 300, 200), ("male_guest_seated", 1, 340, 304, 200)):
        s = sprite_cell(name, col)
        if x > 300:
            s = ImageOps.mirror(s)
        s = s.resize((int(s.width * size / s.height), size), Image.LANCZOS)
        lum = np.array(s.convert("L"), float)
        a = np.array(s)[..., 3] > 128
        body = Image.fromarray(np.clip(tone + (lum - 90) * .35, 0, 255).astype(np.uint8))
        height.paste(body, (x - s.width // 2, h * 2 - 14 - size), Image.fromarray((a * 255).astype(np.uint8)))
    z = np.array(height.filter(ImageFilter.GaussianBlur(1.6)).resize((w, h), Image.LANCZOS), float)
    gy, gx = np.gradient(z)
    light = 176 - gx * 3.2 - gy * 3.2 + (z - 120) * .16
    a = np.stack([light * 1.02, light, light * .88], -1) + (rng.random((h, w, 1)) - .5) * 8
    im = img(a)
    d = ImageDraw.Draw(im)
    for i, c in enumerate([CREAM_HI, CREAM, CREAM_LO, CREAM, (120, 116, 92), (90, 88, 70)]):
        d.rectangle((i, i, w - 1 - i, h - 1 - i), outline=c)
    save(im, "relief")


def gilt_frame(im, w, h, t=9):
    out = Image.new("RGB", (w, h), GOLD_LO)
    d = ImageDraw.Draw(out)
    for i in range(t):
        c = [GOLD_LO, GOLD, GOLD_HI, GOLD, GOLD_LO, GOLD, GOLD_HI, GOLD_LO, INK][i * 9 // t]
        d.rectangle((i, i, w - 1 - i, h - 1 - i), outline=c)
    for x, y in ((t // 2, t // 2), (w - 1 - t // 2, t // 2), (t // 2, h - 1 - t // 2), (w - 1 - t // 2, h - 1 - t // 2)):
        d.ellipse((x - 5, y - 5, x + 5, y + 5), fill=GOLD_HI, outline=GOLD_LO)
    out.paste(im.resize((w - 2 * t, h - 2 * t), Image.LANCZOS), (t, t))
    return out


def portraits():
    for i, (name, col, tint) in enumerate((("masked_guest", 1, (52, 30, 26)), ("female_guest", 1, (28, 40, 44)), ("hooded_keeper", 0, (34, 26, 40)),
                                           ("male_staff", 1, (40, 36, 22)), ("player", 1, (24, 30, 48)))):
        s = sprite_cell(name, col)
        head = s.crop((0, 0, s.width, int(s.height * .36)))
        W, H = 312, 440
        bg = np.array(flat(W, H, tint, 5)) + ((noise(W, H, 3, 4) - .5) * 40)[..., None]
        yy, xx = np.mgrid[0:H, 0:W]
        bg *= np.clip(1.5 - np.hypot((xx - W / 2) / W, (yy - H * .4) / H) * 1.7, .3, 1.5)[..., None]
        im = img(bg)
        k = max(W * .92 / head.width, H * .8 / head.height)
        head = head.resize((int(head.width * k), int(head.height * k)), Image.LANCZOS)
        im.paste(head, ((W - head.width) // 2, H - head.height), head)
        save(gilt_frame(im, 96, 128), "portrait-%d" % (i + 1))


def door():
    im = img(flat(64, 190, (78, 42, 24), 5) * (.8 + .4 * noise(64, 190, 3, 4))[..., None])
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, 63, 189), outline=WOOD_LO, width=2)
    for y0, y1 in ((8, 62), (70, 104), (112, 180)):
        d.rectangle((9, y0, 54, y1), fill=(62, 32, 19))
        bevel(d, (9, y0, 54, y1), WOOD_LO, WOOD_HI, 2)
        bevel(d, (15, y0 + 6, 48, y1 - 6), WOOD_HI, WOOD_LO, 1)
    d.ellipse((54, 98, 61, 105), fill=GOLD_HI, outline=GOLD_LO)
    d.polygon([(26, 40), (24, 28), (28, 33), (32, 25), (36, 33), (40, 28), (38, 40)], fill=GOLD)
    save(im, "door")


def windows():
    # Clerestory light above the landing.
    im, d = canvas(96, 128)
    d.rounded_rectangle([0, 0, 96 * SS, 190 * SS], 46 * SS, fill=CREAM_LO)
    d.rounded_rectangle([5 * SS, 5 * SS, 91 * SS, 180 * SS], 42 * SS, fill=(244, 240, 214))
    for x in (32, 62):
        d.rectangle([x * SS, 0, (x + 3) * SS, 128 * SS], fill=GREEN)
    for y in (42, 84):
        d.rectangle([0, y * SS, 96 * SS, (y + 3) * SS], fill=GREEN)
    d.rectangle([0, 123 * SS, 96 * SS, 128 * SS], fill=CREAM_LO)
    save(shrink(im, 96, 128), "skylight")
    # A curtained window onto the night garden.
    w, h = 116, 232
    im, d = canvas(w, h)
    d.rectangle([0, 0, w * SS, h * SS], fill=WOOD_LO)
    d.rectangle([5 * SS, 5 * SS, (w - 5) * SS, (h - 5) * SS], fill=WOOD_HI)
    d.rectangle([8 * SS, 8 * SS, (w - 8) * SS, (h - 8) * SS], fill=(16, 24, 52))
    for i in range(46):
        x, y = rng.integers(10, w - 10), rng.integers(10, h - 24)
        d.line(P((x, y), (x - 2, y + 9)), fill=(70, 84, 130), width=SS)
    for x in (w // 2 - 1, w // 4, 3 * w // 4):
        d.rectangle([x * SS, 8 * SS, (x + 2) * SS, (h - 8) * SS], fill=(120, 80, 48))
    for y in (60, 116, 172):
        d.rectangle([8 * SS, y * SS, (w - 8) * SS, (y + 2) * SS], fill=(120, 80, 48))
    for side in (0, 1):
        for i in range(26):
            edge = 30 - 14 * math.sin(min(1, i / 17) * math.pi / 2) if i < 18 else 16 + (i - 18) * .9
            for f in range(4):
                x0, x1 = f * edge / 4, (f + 1) * edge / 4
                if side:
                    x0, x1 = w - x1, w - x0
                tone = (.65, 1, 1.25, .8)[f]
                d.rectangle([x0 * SS, i * h / 26 * SS, x1 * SS, (i + 1) * h / 26 * SS], fill=tuple(int(v * tone) for v in (104, 22, 30)))
    d.rectangle([0, 0, w * SS, 15 * SS], fill=(120, 26, 34))
    d.rectangle([0, 14 * SS, w * SS, 17 * SS], fill=GOLD)
    save(shrink(im, w, h), "window")


def curtain():
    w, h = 396, 294
    x = np.arange(w)
    fold = .62 + .38 * np.sin(x / 7.0) + .16 * np.sin(x / 2.6)
    a = np.ones((h, w, 3)) * np.array((118, 20, 30)) * fold[None, :, None]
    a *= np.linspace(1.1, .75, h)[:, None, None]
    im = img(a + (rng.random((h, w, 1)) - .5) * 8)
    d = ImageDraw.Draw(im)
    for i in range(6):
        d.pieslice((i * 66, -26, i * 66 + 66, 44), 0, 180, fill=(92, 14, 24), outline=GOLD)
    d.rectangle((0, 0, w, 7), fill=GOLD)
    d.rectangle((0, h - 9, w, h - 4), fill=GOLD)
    save(im, "curtain")


def backbar():
    w, h = 218, 160
    im = img(flat(w, h, (52, 28, 18), 5))
    d = ImageDraw.Draw(im)
    d.rectangle((44, 10, 174, 150), fill=(74, 88, 96))
    for i in range(6):  # mirror glints
        d.line([(60 + i * 20, 150), (110 + i * 20, 10)], fill=(104, 120, 128), width=3)
    glass = [(46, 92, 62), (110, 62, 24), (150, 120, 50), (92, 26, 30), (60, 78, 104), (168, 160, 140)]
    for y in (52, 100, 150):
        shade_rows(d, w, y, [(150, 98, 56), WOOD_HI, WOOD, WOOD_LO])
        x = 5
        while x < w - 9:
            c = glass[int(rng.integers(len(glass)))]
            bh, bw = int(rng.integers(20, 33)), int(rng.integers(6, 10))
            d.rectangle((x, y - bh + 9, x + bw - 1, y - 1), fill=c)
            d.rectangle((x + bw // 2 - 1, y - bh, x + bw // 2, y - bh + 9), fill=c)
            d.line([(x + 1, y - bh + 10), (x + 1, y - 2)], fill=tuple(min(255, v + 80) for v in c))
            if rng.random() < .7:
                d.rectangle((x + 1, y - 12, x + bw - 2, y - 7), fill=(214, 200, 160))
            x += bw + int(rng.integers(1, 5))
    for x in (0, 40, 174, 213):
        d.rectangle((x, 0, x + 4, h), fill=WOOD)
        d.line([(x, 0), (x, h)], fill=WOOD_HI)
    shade_rows(d, w, 0, [GOLD, GOLD_HI, GOLD, WOOD_HI, WOOD, WOOD, WOOD_LO, WOOD_LO])
    save(im, "backbar")


def mirror_and_keys():
    w, h = 154, 70
    a = np.ones((h, w, 3)) * np.array((120, 140, 146)) * np.linspace(1.25, .8, h)[:, None, None]
    yy, xx = np.mgrid[0:h, 0:w]
    a[((xx + yy) % 60) < 9] *= 1.18
    im = img(a)
    d = ImageDraw.Draw(im)
    for i, c in enumerate((GOLD_LO, GOLD, GOLD_HI, GOLD_LO)):
        d.rectangle((i, i, w - 1 - i, h - 1 - i), outline=c)
    save(im, "mirror")
    w, h = 166, 90
    im = img(flat(w, h, (70, 40, 24), 5))
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, w - 1, h - 1), outline=GOLD_LO, width=3)
    for y in range(4):
        for x in range(13):
            px, py = 12 + x * 12, 10 + y * 20
            d.rectangle((px - 2, py, px + 2, py + 1), fill=GOLD_LO)
            if rng.random() < .8:
                d.ellipse((px - 2, py + 2, px + 2, py + 6), outline=GOLD_HI)
                d.line([(px, py + 6), (px, py + 13)], fill=GOLD)
                d.line([(px, py + 13), (px + 2, py + 13)], fill=GOLD)
    save(im, "keyboard")


def garden_gate():
    w, h = 256, 186
    im, d = canvas(w, h)
    iron, hi = (34, 40, 46), (74, 84, 92)
    for i in range(33):
        x = i * 8
        t = abs(x - 128) / 128
        top = 16 + 34 * t * t
        d.rectangle([(x - 1) * SS, top * SS, (x + 1.2) * SS, h * SS], fill=iron)
        d.polygon(P((x, top - 9), (x + 3, top), (x - 3, top)), fill=GOLD)
    for y in (62, 118, 176):
        d.rectangle([0, y * SS, w * SS, (y + 3) * SS], fill=hi)
    d.rectangle([125 * SS, 10 * SS, 131 * SS, h * SS], fill=hi)
    for cx in (64, 192):
        d.ellipse(E(cx, 90, 24), outline=hi, width=3 * SS)
        d.polygon(P((cx - 13, 98), (cx - 16, 80), (cx - 7, 88), (cx, 75), (cx + 7, 88), (cx + 16, 80), (cx + 13, 98)), fill=GOLD)
    save(shrink(im, w, h), "garden-gate")


def courts():
    # Croquet boundary, corner arcs and halfway mark.
    w, h = 496, 336
    im, d = canvas(w, h)
    white = (226, 230, 216, 255)
    d.rectangle([2 * SS, 2 * SS, (w - 3) * SS, (h - 3) * SS], outline=white, width=3 * SS)
    for cx in (3, w - 3):
        for cy in (3, h - 3):
            d.arc(E(cx, cy, 32), 0, 360, fill=white, width=2 * SS)
    save(shrink(im, w, h), "lawn-lines")
    # Chessboard: 8 x 0.75 m squares in a stone border.
    n = 448
    light, dark = marble(n, n, (214, 210, 190), (160, 156, 132), 8), marble(n, n, (36, 50, 46), (104, 124, 110), 8)
    a = marble(n, n, (92, 92, 84), (60, 60, 56), 8)
    for r in range(8):
        for c in range(8):
            y0, x0 = 32 + r * 48, 32 + c * 48
            src = light if (r + c) % 2 == 0 else dark
            a[y0:y0 + 48, x0:x0 + 48] = src[y0:y0 + 48, x0:x0 + 48]
    im = img(a)
    ImageDraw.Draw(im).rectangle((29, 29, 418, 418), outline=GOLD, width=3)
    save(im, "chessboard")
    # Shuffleboard: a triangle at each end with its scores.
    w, h = 768, 118
    im = img(marble(w, h, (58, 74, 78), (36, 46, 52), 5, .5))
    d = ImageDraw.Draw(im)
    line = (222, 216, 190)
    d.rectangle((2, 2, w - 3, h - 3), outline=line, width=2)
    for flip in (False, True):
        def q(x, y):
            return (w - 1 - x, h - 1 - y) if flip else (x, y)
        tip, base = 190, 72
        d.line([q(tip, h // 2), q(base, 8), q(base, h - 9), q(tip, h // 2)], fill=line, width=2)
        for x in (152, 112):
            half = (tip - x) / (tip - base) * (h // 2 - 8)
            d.line([q(x, h / 2 - half), q(x, h / 2 + half)], fill=line, width=2)
        d.line([q(base, h // 2), q(112, h // 2)], fill=line, width=2)
        d.line([q(112, h // 2), q(152, h // 2)], fill=line, width=2)
        d.line([q(40, 8), q(40, h - 9)], fill=line, width=2)
        for text, x, y in (("10", 163, 59), ("8", 130, 45), ("8", 130, 73), ("7", 91, 36), ("7", 91, 82), ("-10", 56, 59)):
            t = Image.new("RGBA", (40, 40), (0, 0, 0, 0))
            ImageDraw.Draw(t).text((20, 20), text, font=font(15), fill=line, anchor="mm")
            t = t.rotate(90 if flip else -90)
            px, py = q(x, y)
            im.paste(t, (int(px) - 20, int(py) - 20), t)
    save(im, "shuffleboard")


def signs():
    names = ("BALLROOM CASINO", "CASHIER", "CONSERVATORY", "DINING HALL", "ENTRANCE HALL", "GARDEN PAVILION", "KITCHEN", "LIBRARY", "LIBRARY GALLERY",
             "MEN", "PRIVATE PARTY", "SALOON", "SECURITY", "SPARE ROOM", "TARGET RANGE", "WOMEN")
    for name in names:
        w, h = 218, 44
        im = img(flat(w, h, (26, 24, 30), 3))
        d = ImageDraw.Draw(im)
        for i, c in enumerate((GOLD_LO, GOLD, GOLD_HI, GOLD_LO)):
            d.rectangle((i, i, w - 1 - i, h - 1 - i), outline=c)
        size = 25
        while d.textlength(name, font=font(size)) > w - 22:
            size -= 1
        d.text((w / 2, h / 2 - 1), name, font=font(size), fill=GOLD_HI, anchor="mm")
        save(im, "sign-" + name.lower().replace(" ", "-"))


def target():
    n = 96
    im, d = canvas(n, n)
    for r, c in ((47, (60, 38, 22)), (44, (228, 222, 200)), (35, (24, 26, 30)), (26, (40, 74, 120)), (17, (150, 30, 34)), (8, GOLD_HI)):
        d.ellipse(E(48, 48, r), fill=c)
    d.line(P((48, 41), (48, 55)), fill=(20, 20, 20), width=SS)
    d.line(P((41, 48), (55, 48)), fill=(20, 20, 20), width=SS)
    save(shrink(im, n, n), "target")


# --- Table tops -------------------------------------------------------------------------------

def felt_top(w, h, color, border=10):
    im = img(flat(w, h, WOOD, 5) * (.8 + .4 * noise(w, h, 4, 3))[..., None])
    cloth = img(flat(w - 2 * border, h - 2 * border, color, 5))
    im.paste(cloth, (border, border))
    d = ImageDraw.Draw(im)
    bevel(d, (0, 0, w - 1, h - 1), WOOD_HI, WOOD_LO, 2)
    d.rectangle((border - 2, border - 2, w - border + 1, h - border + 1), outline=GOLD, width=2)
    return im, d


def tables():
    FELT, INKG, CREAMY = (22, 86, 54), GOLD_HI, (232, 226, 200)
    # Baccarat (and chemin de fer): seven places around banker, player and tie.
    w, h = 538, 205
    im, d = felt_top(w, h, FELT)
    d.rectangle((w // 2 - 70, 22, w // 2 + 70, 58), outline=CREAMY, width=2)
    for x in (w // 2 - 62, w // 2 - 28, w // 2 + 6, w // 2 + 40):
        d.rectangle((x, 25, x + 21, 55), outline=GOLD)
    d.text((w / 2, 80), "TIE  PAYS 8 TO 1", font=font(15), fill=INKG, anchor="mm")
    for y, text, c in ((104, "BANKER", (206, 62, 60)), (134, "PLAYER", (120, 160, 220))):
        d.arc((36, y - 74, w - 36, y + 20), 14, 166, fill=c, width=2)
        d.text((w / 2, y), text, font=font(20), fill=c, anchor="mm")
    for i in range(7):
        x = 48 + i * (w - 96) / 6
        y = 178 - abs(i - 3) * 9
        d.ellipse((x - 11, y - 11, x + 11, y + 11), outline=INKG, width=2)
        d.text((x, y), str(i + 1), font=font(13), fill=CREAMY, anchor="mm")
    save(im, "table-baccarat")
    # Three card poker.
    w, h = 308, 154
    im, d = felt_top(w, h, (28, 44, 96))
    d.text((w / 2, 30), "THREE CARD POKER", font=font(17), fill=INKG, anchor="mm")
    d.text((w / 2, 48), "PAIR PLUS  ·  ANTE  ·  PLAY", font=font(9), fill=CREAMY, anchor="mm")
    for i in range(4):
        x = 48 + i * 71
        d.ellipse((x - 11, 60, x + 11, 82), outline=INKG, width=2)
        for y in (88, 114):
            d.rectangle((x - 15, y, x + 15, y + 21), outline=CREAMY, width=1)
    save(im, "table-three-card")
    # Craps: mirrored pass line, field, come and place boxes with the centre bets between.
    w, h = 474, 218
    im, d = felt_top(w, h, FELT, 18)
    f = font(12)
    for flip in (0, 1):
        def b(x0, y0, x1, y1, text, fill=CREAMY, fnt=None):
            if flip:
                x0, x1 = w - 1 - x1, w - 1 - x0
            d.rectangle((x0, y0, x1, y1), outline=CREAMY)
            d.text(((x0 + x1) / 2, (y0 + y1) / 2), text, font=fnt or f, fill=fill, anchor="mm")
        for i, t in enumerate(("4", "5", "SIX", "8", "NINE", "10")):
            b(26 + i * 26, 26, 52 + i * 26, 62, t if len(t) < 3 else {"SIX": "6", "NINE": "9"}[t], INKG, font(16))
        b(26, 62, 182, 98, "COME", (220, 80, 70), font(20))
        b(26, 98, 182, 128, "FIELD  2 3 4 9 10 11 12", INKG, font(10))
        b(26, 128, 182, 150, "DON'T PASS", CREAMY, font(12))
        b(26, 150, 182, 178, "PASS  LINE", INKG, font(17))
    d.rectangle((190, 26, w - 191, 178), outline=INKG)
    d.text((w / 2, 40), "HARDWAYS", font=font(12), fill=(220, 80, 70), anchor="mm")
    for i, (p, q) in enumerate(((3, 3), (5, 5), (4, 4), (2, 2))):
        x, y = 214 + (i % 2) * 48, 66 + (i // 2) * 34
        for k, v in enumerate((p, q)):
            dx = x - 11 + k * 15
            d.rectangle((dx, y - 7, dx + 13, y + 6), fill=CREAMY)
            for px, py in {2: ((3, 3), (9, 9)), 3: ((3, 3), (6, 6), (9, 9)), 4: ((3, 3), (9, 3), (3, 9), (9, 9)), 5: ((3, 3), (9, 3), (6, 6), (3, 9), (9, 9))}[v]:
                d.rectangle((dx + px, y - 7 + py, dx + px + 1, y - 6 + py), fill=(30, 20, 20))
    d.text((w / 2, 134), "ANY SEVEN", font=font(11), fill=(220, 80, 70), anchor="mm")
    d.text((w / 2, 158), "ANY CRAPS", font=font(11), fill=INKG, anchor="mm")
    save(im, "table-craps")
    # Chuck-a-luck: six numbers and the cage's spot.
    w, h = 308, 154
    im, d = felt_top(w, h, (110, 22, 32))
    d.text((w / 2, 28), "CHUCK-A-LUCK", font=font(17), fill=INKG, anchor="mm")
    d.ellipse((w / 2 - 17, 42, w / 2 + 17, 76), fill=GOLD_LO, outline=INKG, width=2)
    for i in range(6):
        x = 26 + i * 43
        d.rectangle((x, 86, x + 40, 136), outline=CREAMY, width=2)
        d.text((x + 20, 111), str(i + 1), font=font(24), fill=INKG, anchor="mm")
    save(im, "table-chuck")
    # Big Six wheel, face on.
    n = 256
    im, d = canvas(n, n)
    d.ellipse(E(128, 128, 126), fill=WOOD_LO)
    d.ellipse(E(128, 128, 122), fill=GOLD)
    symbols = [("1", (120, 26, 34)), ("2", (22, 80, 54)), ("1", (30, 40, 86)), ("5", (150, 104, 30)), ("1", (120, 26, 34)), ("2", (22, 80, 54)), ("1", (30, 40, 86)), ("10", (76, 34, 92))]
    k = 48
    for i in range(k):
        text, c = symbols[i % 8]
        if i in (0, 24):
            text, c = "♔" if False else "45", (20, 20, 24)
        d.pieslice(E(128, 128, 118), i * 360 / k, (i + 1) * 360 / k, fill=c, outline=GOLD_HI, width=2)
        t = Image.new("RGBA", (90, 90), (0, 0, 0, 0))
        ImageDraw.Draw(t).text((45, 45), text, font=font(44), fill=CREAM_HI + (255,), anchor="mm")
        ang = (i + .5) * 360 / k
        t = t.rotate(-ang - 90, Image.BICUBIC)
        r = 103 * SS
        x, y = 128 * SS + r * math.cos(math.radians(ang)), 128 * SS + r * math.sin(math.radians(ang))
        im.alpha_composite(t, (int(x - 45), int(y - 45)))
        x, y = 128 + 121 * math.cos(math.radians(i * 360 / k)), 128 + 121 * math.sin(math.radians(i * 360 / k))
        d.ellipse(E(x, y, 2), fill=IVORY)
    d.ellipse(E(128, 128, 86), fill=GOLD_LO)
    d.ellipse(E(128, 128, 82), fill=(74, 14, 22))
    for i in range(8):
        t = math.radians(i * 45)
        d.line(P((128, 128), (128 + 80 * math.cos(t), 128 + 80 * math.sin(t))), fill=GOLD, width=5 * SS)
    d.ellipse(E(128, 128, 22), fill=GOLD_HI, outline=GOLD_LO, width=2 * SS)
    save(shrink(im, n, n), "table-big-six")
    # Round table, mahjong table and the library's square card tables.
    n = 180
    im, d = canvas(n, n)
    d.ellipse(E(90, 90, 89), fill=WOOD_HI)
    d.ellipse(E(90, 90, 86), fill=WOOD)
    d.ellipse(E(90, 90, 70), fill=GOLD)
    d.ellipse(E(90, 90, 68), fill=(24, 74, 50))
    small = np.array(shrink(im, n, n), float)
    small[..., :3] += (rng.random((n, n, 1)) - .5) * 14
    Image.fromarray(np.clip(small, 0, 255).astype(np.uint8), "RGBA").save(OUT / "table-round.png", optimize=True)
    n = 142
    im, d = felt_top(n, n, (24, 78, 58), 8)
    for turn in range(4):  # four walls of tiles
        t = Image.new("RGBA", (n, n), (0, 0, 0, 0))
        td = ImageDraw.Draw(t)
        for i in range(13):
            td.rectangle((30 + i * 6, 112, 34 + i * 6, 119), fill=IVORY, outline=(30, 90, 66))
        t = t.rotate(turn * 90)
        im.paste(t, (0, 0), t)
    save(im, "table-mahjong")
    for name, c in (("blue", (26, 40, 86)), ("red", (104, 20, 30)), ("green", (24, 80, 52))):
        im, d = felt_top(168, 168, c, 9)
        for turn in range(4):
            t = Image.new("RGBA", (168, 168), (0, 0, 0, 0))
            td = ImageDraw.Draw(t)
            for i in range(9):  # a hand of cards in front of each seat
                td.rectangle((56 + i * 6, 124, 70 + i * 6, 144), fill=(124, 26, 34), outline=(230, 224, 204))
            t = t.rotate(turn * 90)
            im.paste(t, (0, 0), t)
        d.rectangle((74, 72, 90, 95), fill=(236, 232, 216), outline=(70, 60, 50))
        d.rectangle((82, 76, 98, 99), fill=(236, 232, 216), outline=(70, 60, 50))
        d.text((90, 87), "Q", font=font(13), fill=(150, 26, 30), anchor="mm")
        save(im, "table-card-" + name)


def machines():
    # The slot machine's own cabinet art, with symbols showing in its window.
    w, h = 126, 240
    cab = Image.open(RES / "slots" / "cabinet.png").convert("RGBA")
    cab = cab.crop(cab.getbbox())
    sym = Image.open(RES / "slots" / "symbols.png").convert("RGBA")
    face = Image.new("RGB", (w, h), (30, 14, 12))
    k = w / cab.width
    ch = int(cab.height * k)
    small = cab.resize((w, ch), Image.LANCZOS)
    face.paste(small, (0, 14), small)
    win = (int(w * .19), 14 + int(ch * .375), int(w * .81), 14 + int(ch * .58))
    d = ImageDraw.Draw(face)
    d.rectangle(win, fill=(232, 226, 206))
    cell = sym.width // 3
    for i, (cx, cy) in enumerate(((0, 0), (1, 0), (2, 2))):
        s = sym.crop((cx * cell, cy * cell, (cx + 1) * cell, (cy + 1) * cell))
        s = s.crop(s.getbbox())
        s.thumbnail((22, win[3] - win[1] - 2))
        x = win[0] + int((i + .5) * (win[2] - win[0]) / 3)
        face.paste(s, (x - s.width // 2, (win[1] + win[3] - s.height) // 2), s)
    y = 14 + ch
    d.rectangle((4, y, w - 5, h - 1), fill=(92, 18, 26))
    bevel(d, (4, y, w - 5, h - 1), GOLD_HI, GOLD_LO, 2)
    d.text((w / 2, y + (h - y) * .35), "FORTUNE", font=font(17), fill=GOLD_HI, anchor="mm")
    d.text((w / 2, y + (h - y) * .35 + 18), "FAVORS THE BOLD", font=font(9), fill=CREAM_HI, anchor="mm")
    d.rectangle((26, h - 32, w - 27, h - 14), fill=(24, 18, 18), outline=GOLD, width=2)
    save(face, "machine-slots")
    im = img(flat(w, h, (30, 38, 44), 4))
    d = ImageDraw.Draw(im)
    bevel(d, (0, 0, w - 1, h - 1), GOLD_HI, GOLD_LO, 3)
    d.rectangle((8, 8, w - 9, 40), fill=(28, 60, 50), outline=GOLD, width=2)
    d.text((w / 2, 24), "POKER", font=font(20), fill=GOLD_HI, anchor="mm")
    d.rectangle((9, 50, w - 10, 118), fill=(16, 22, 40), outline=GOLD, width=2)
    for i, (r, c) in enumerate((("10", 1), ("J", 1), ("Q", 1), ("K", 1), ("A", 1))):
        x = 14 + i * 20
        d.rectangle((x, 68, x + 17, 98), fill=(236, 232, 216), outline=(60, 50, 40))
        d.text((x + 9, 82), r, font=font(11), fill=(150, 26, 30), anchor="mm")
        d.rectangle((x, 104, x + 17, 112), fill=GOLD_LO)
    d.polygon([(0, 128), (w, 128), (w - 6, 150), (6, 150)], fill=(66, 74, 80))
    for i in range(5):
        d.ellipse((17 + i * 20, 133, 28 + i * 20, 144), fill=(180, 40, 40) if i % 2 == 0 else GOLD)
    d.rectangle((30, h - 60, w - 31, h - 32), fill=(12, 12, 14), outline=GOLD, width=2)
    save(im, "machine-poker")


for draw in (cream_wall, cream_floor, cream_coffer, green_marble, books, tile_wall, planks, brick, facade, plaster, casino_carpet, lawn, sand, weapons,
             medallion, relief, portraits, door, windows, curtain, backbar, mirror_and_keys, garden_gate, courts, signs, target, tables, machines):
    draw()
files = sorted(OUT.glob("*.png"))
print("%d images, %.1f MB" % (len(files), sum(f.stat().st_size for f in files) / 1e6))
