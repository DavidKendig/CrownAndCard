# SPDX-License-Identifier: AGPL-3.0-or-later
"""Builds the seated table felts that were never painted, from the ones that were.

    python tools/manor/compose_felts.py [name ...]

Each game gets a painted rail and corner ornaments, cloth of its own color and its
title in the blackjack table's painted lettering. The cloth is the painted cloth
too: whatever another game printed on it is filled with clean cloth from beside it.
Writes res/tabletops/<name>.png, 640 x 360, on the game's palette.

A title stands where its screen (src/ui) never puts a card, a number or a button.
The screens stretch a felt sideways to fit the window but always draw 360 pixels
down, so titles are kept clear by height first.
"""
import sys

import numpy as np
from PIL import Image

from art_tools import RES, ROOT, load, on_palette, reduce
from game_palette import COLORS, RAMPS, index, nearest

W, H = 640, 360
PAINTED = ROOT / "art-source" / "tabletops"


def soften(a, sigma):
    """A Gaussian blur over the first two axes."""
    r = int(sigma * 3)
    k = np.exp(-.5 * (np.arange(-r, r + 1) / sigma) ** 2)
    k /= k.sum()
    for axis in (0, 1):
        pad = [(r, r) if i == axis else (0, 0) for i in range(a.ndim)]
        p = np.moveaxis(np.pad(a, pad, mode="edge"), axis, 0)
        n = p.shape[0] - 2 * r
        # One row of weights for each pixel, so the whole blur is a single quick product.
        weights = np.zeros((n, n + 2 * r))
        for i in range(n):
            weights[i, i:i + 2 * r + 1] = k
        a = np.moveaxis(np.tensordot(weights, p, 1), 0, axis)
    return a


def grow(mask, by):
    """A mask widened by `by` pixels all round."""
    p = np.pad(mask, by)
    out = np.zeros_like(p)
    for dy in range(-by, by + 1):
        for dx in range(-by, by + 1):
            if dx * dx + dy * dy <= by * by + 1:
                out |= np.roll(p, (dy, dx), (0, 1))
    return out[by:-by, by:-by]


# --- Rails and cloth -----------------------------------------------------------------


def frame(path, corner=0, scale=1.0):
    """
    A painted table brought to 640 x 360. With a `corner` (pixels here), the corners are `scale` as big as in the
    painting shown whole, and so the rails as thick: seat labels start 20 pixels in and should stand on cloth.
    """
    im = load(path)
    if not corner:
        return np.asarray(im.convert("RGB") if im.size == (W, H) else reduce(im, W, H).convert("RGB")).astype(float)
    c = round(corner * im.width / W / scale)
    sx, sy, tx, ty = (0, c, im.width - c, im.width), (0, c, im.height - c, im.height), (0, corner, W - corner, W), (0, corner, H - corner, H)
    out = Image.new("RGB", (W, H))
    for i in range(3):
        for j in range(3):
            piece = im.crop((sx[i], sy[j], sx[i + 1], sy[j + 1]))
            out.paste(reduce(piece, tx[i + 1] - tx[i], ty[j + 1] - ty[j]).convert("RGB"), (tx[i], ty[j]))
    return np.asarray(out).astype(float)


def cloth_like(a, was):
    """How much each pixel looks like cloth of color `was`, 0 to 1, whatever its shade."""
    k = (a @ was) / (was @ was)
    off = np.linalg.norm(a - k[..., None] * was, axis=-1)
    return np.clip(1.7 - off / (.2 * np.linalg.norm(a, axis=-1) + 5), 0, 1) * np.clip(4 - 1.6 * k, 0, 1)


def inside(cloth, edge, turn):
    """
    Everything the rail encloses, ornaments and lettering too. `edge` is how far in from the left, top, right and
    bottom the cloth starts; only at the corners, where rails cut in as far as `turn`, does the painting decide.
    """
    x0, y0, x1, y1 = edge[0], edge[1], W - edge[2], H - edge[3]
    # Specks in the woodwork aren't cloth.
    c = (cloth > .5) & (soften((cloth > .5).astype(float), 2) > .6)
    rows = np.logical_or.accumulate(c, 1) & np.logical_or.accumulate(c[:, ::-1], 1)[:, ::-1]
    cols = np.logical_or.accumulate(c, 0) & np.logical_or.accumulate(c[::-1], 0)[::-1]
    inner = rows & cols
    inner[y0:y1, turn[0]:W - turn[0]] = inner[turn[1]:H - turn[1], x0:x1] = True
    inner[:y0] = inner[y1:] = inner[:, :x0] = inner[:, x1:] = False
    return inner


def fill(a, holes, inner):
    """Lays clean cloth over `holes`: the light of the cloth round them, with the weave of cloth from beside them."""
    good = (inner & ~holes).astype(float)
    light, near = np.zeros_like(a), np.zeros((H, W, 1))
    for sigma in (6, 20, 60):
        g = soften(good, sigma)[..., None]
        part = np.clip(g * 5, 0, 1) * (1 - near)
        light += part * soften(a * good[..., None], sigma) / np.maximum(g, 1e-4)
        near += part
    light /= np.maximum(near, 1e-4)
    weave = np.where(good[..., None] > 0, a - light, 0)
    out, left = a.copy(), holes.copy()
    for dx, dy in ((97, 0), (-97, 0), (0, 83), (0, -83), (181, 41), (-181, -41), (181, -41), (-181, 41), (260, 0), (-260, 0)):
        take = left & (np.roll(good, (dy, dx), (0, 1)) > 0)
        out[take] = (light + np.roll(weave, (dy, dx), (0, 1)))[take]
        left &= ~take
    out[left] = light[left]
    return out


def cloth(a, to, edge, keep=(), calm=.6, turn=(90, 80)):
    """
    A painted table with its cloth cleared and dyed `to`, and a mask of the bare cloth. Ornaments and print stay only
    inside the `keep` boxes (left, top, right, bottom); `calm` is how much of the painted weave shows.
    """
    was = np.median(a[110:250, 200:440].reshape(-1, 3), 0)
    like = cloth_like(a, was)
    inner = inside(like, edge, turn)
    kept = np.zeros((H, W), bool)
    for x0, y0, x1, y1 in keep:
        kept[y0:y1, x0:x1] = True
    plain = fill(a, inner & grow(like < .5, 2), inner)
    # What stays is brass and red enamel; cold colors between its scrolls are the old cloth, or a plaque to match it.
    like = np.where(kept & (a[..., 0] <= a[..., 1:].max(-1)), 1, like)
    # Little pockets of it between an ornament and the rail were too small to be told from specks.
    pocket = kept & (like > .5)
    pocket[:edge[1]] = pocket[H - edge[3]:] = pocket[:, :edge[0]] = pocket[:, W - edge[2]:] = False
    inner |= pocket
    # Near what stays, the painted shadows stay too.
    shade = np.where((kept & (like > .5))[..., None], a, plain) @ np.array([.3, .59, .11])
    level = np.median(shade[110:250, 200:440])
    broad = soften(np.where(inner, shade, level), 10)
    # The paintings darken toward the rail; half of that is enough under dark cloth.
    k = np.sqrt(broad / level) * (1 + calm * (shade / np.maximum(broad, 1) - 1))
    dyed = np.clip(k, .3, 1.6)[..., None] * np.array(to, float)
    much = np.where(inner, np.where(kept, like, 1), 0)[..., None]
    return dyed * much + a * (1 - much), much[..., 0] > .97


# --- Painted lettering and ornaments -------------------------------------------------

BLACKJACK = "materials/blackjack-table.png"
PRINT, CLOTH = np.array([232., 212., 168.]), np.array([2., 54., 38.])

# Letters of the blackjack table: box in the painting, and how far it leans (degrees clockwise).
LETTERS = {
    "B": ((519, 299, 563, 361), 0), "A": ((606, 320, 647, 366), 1), "C": ((649, 322, 683, 367), 1), "K": ((690, 324, 728, 369), 1),
    "P": ((909, 321, 941, 371), 0), "Y": ((983, 326, 1017, 370), 0), "S": ((1020, 325, 1049, 370), 0), "T": ((1125, 324, 1154, 366), 0),
    "O": ((1158, 322, 1191, 365), 0), "I": ((548, 422, 566, 453), 15), "U": ((643, 447, 672, 479), 10), "R": ((678, 455, 706, 488), 8),
    "N": ((758, 466, 789, 497), 4), "E": ((834, 471, 857, 501), 2), "D": ((663, 388, 681, 408), 0), "M": ((797, 390, 819, 409), 0),
}
CAP = 60  # Letters are kept this tall, then averaged down to size.

SUITS = {"spade": (659, 253, 700, 296), "heart": (747, 251, 791, 297), "diamond": (981, 246, 1026, 301), "club": (1074, 253, 1117, 296)}
DASH = (1119, 389, 1190, 400)
CROWN = (833, 212, 941, 303)


def cut(box, pad=3):
    """Something printed on the blackjack table, off its cloth: RGBA, clear where the cloth was."""
    a = np.asarray(load(BLACKJACK).crop((box[0] - pad, box[1] - pad, box[2] + pad, box[3] + pad)).convert("RGB")).astype(float)
    # Only the print is red-rich; the cloth has none.
    alpha = np.clip((a[..., 0] - 40) / 110, 0, 1)
    rgb = (a - CLOTH * (1 - alpha[..., None])) / np.maximum(alpha, .25)[..., None]
    return Image.fromarray(np.dstack([rgb.clip(0, 255), alpha * 255]).round().astype(np.uint8), "RGBA")


def trim(im):
    """The largest thing in a picture, cropped to it: a neighbor's serif at the edge goes."""
    a = np.asarray(im).copy()
    solid, best = a[..., 3] > 100, []
    seen = np.zeros_like(solid)
    for y, x in zip(*np.nonzero(solid)):
        if seen[y, x]:
            continue
        seen[y, x], spot, todo = True, [], [(y, x)]
        while todo:
            v, u = todo.pop()
            spot.append((v, u))
            for q, p in ((v, u - 1), (v, u + 1), (v - 1, u), (v + 1, u), (v - 1, u - 1), (v - 1, u + 1), (v + 1, u - 1), (v + 1, u + 1)):
                if 0 <= q < solid.shape[0] and 0 <= p < solid.shape[1] and solid[q, p] and not seen[q, p]:
                    seen[q, p] = True
                    todo.append((q, p))
        best = max(best, spot, key=len)
    ys, xs = np.array(best).T
    only = np.zeros_like(solid)
    only[ys, xs] = True
    a[..., 3] = np.where(grow(only, 1), a[..., 3], 0)
    return Image.fromarray(a, "RGBA").crop((int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1))


def joined(*parts):
    """Pieces of letters at their places: (piece, x, y)."""
    out = Image.new("RGBA", (max(x + p.width for p, x, _ in parts), CAP))
    for p, x, y in parts:
        out.alpha_composite(p.crop((0, 0, p.width, min(p.height, CAP - y))), (x, y))
    return out


_letters = {}


def letter(ch):
    """One painted capital, CAP tall. The table never needed a G, an H or a W, so those are made of its other strokes."""
    if ch in _letters:
        return _letters[ch]
    if ch in LETTERS:
        box, lean = LETTERS[ch]
        im = cut(box)
        if lean:
            im = im.resize((im.width * 4, im.height * 4), Image.BICUBIC).rotate(lean, Image.BICUBIC, expand=True)
        im = trim(im)
        im = im.resize((round(im.width * CAP / im.height), CAP), Image.LANCZOS)
        # Letters from the smaller lines get edges as firm as the big ones'.
        im.putalpha(im.getchannel("A").point(lambda v: max(0, min(255, round((v - 128) * 2.2 + 128)))))
    elif ch == "H":
        stem = letter("I")
        gap = round(CAP * .3)
        bar = letter("I").crop((round(stem.width * .3), 20, round(stem.width * .7), 40)).rotate(90, expand=True).resize((gap + 14, 7), Image.LANCZOS)
        im = joined((bar, stem.width - 8, 27), (stem, 0, 0), (stem, stem.width + gap - 4, 0))
    elif ch == "G":
        c, stem = letter("C"), letter("I")
        spur = stem.transpose(Image.FLIP_TOP_BOTTOM).crop((0, 0, stem.width, 24))
        im = joined((c, 0, 0), (spur, c.width - spur.width + 5, 32))
    elif ch == "W":
        # Half a turn makes an A a V; its crossbar comes out.
        a = np.asarray(letter("A").rotate(180)).copy()
        for y in range(8, 34):
            xs = np.nonzero(a[y, :, 3] > 128)[0]
            half = a.shape[1] / 2
            left, right = 4 + (y - 2) * .30, a.shape[1] - 4 - (y - 2) * .30
            a[y, int(left + 13):int(right - 8), 3] = 0
        v = Image.fromarray(a, "RGBA")
        im = joined((v, 0, 0), (v, round(v.width * .66), 0))
    else:
        raise KeyError(ch)
    _letters[ch] = im
    return im


KERN = {"RA": -4, "PT": -5, "TA": -7, "AT": -7, "YP": -5, "RY": -4, "MY": -4, "AS": -2, "ST": -2, "RT": -3}


def lettering(text, cap, tracking=9):
    """A line of the painted lettering, `cap` pixels tall."""
    x, parts = 0, []
    for i, ch in enumerate(text):
        if ch == " ":
            x += 24
            continue
        im = letter(ch)
        parts.append((im, x))
        x += im.width + tracking + KERN.get(text[i:i + 2], 0)
    out = Image.new("RGBA", (x - tracking, CAP))
    for im, at in parts:
        out.alpha_composite(im, (at, 0))
    return reduce(out, round(out.width * cap / CAP), cap)


def scaled(im, h):
    return reduce(im, max(1, round(im.width * h / im.height)), h)


def aged(im, gain=.76):
    """Print worn a little into the cloth, so the live text stays the brightest thing on the table."""
    a = np.asarray(im).astype(float).copy()
    a[..., :3] *= np.array([gain, gain * .94, gain * .82])
    return Image.fromarray(a.clip(0, 255).astype(np.uint8), "RGBA")


def row(items, gap):
    """Pictures side by side on one middle line."""
    h = max(i.height for i in items)
    out = Image.new("RGBA", (sum(i.width for i in items) + gap * (len(items) - 1), h))
    x = 0
    for i in items:
        out.alpha_composite(i, (x, (h - i.height + 1) // 2))
        x += i.width + gap
    return out


def suit(name, h):
    return scaled(trim(cut(SUITS[name])), h)


def dash(w, flip=False):
    im = trim(cut(DASH))
    im = reduce(im, w, max(3, round(im.height * w / im.width)))
    return im.transpose(Image.FLIP_LEFT_RIGHT) if flip else im


# --- The tables ----------------------------------------------------------------------


def plain_rail(a, box, dx=0, dy=0, fade=0):
    """
    Covers an ornament on a rail with the rail's plain part `dx`, `dy` pixels away, where text or cards go over it.
    Over the first and last `fade` pixels it passes into what was there, so long grain shows no joint.
    """
    x0, y0, x1, y1 = box
    at = np.arange(x1 - x0) + .5
    much = np.clip(np.minimum(at, at[::-1]) / max(fade, .5), 0, 1)[None, :, None]
    a[y0:y1, x0:x1] = a[y0 + dy:y1 + dy, x0 + dx:x1 + dx] * much + a[y0:y1, x0:x1] * (1 - much)


def corners(w, h):
    return (0, 0, w, h), (W - w, 0, W, h), (0, H - h, w, H), (W - w, H - h, W, H)


DIM_TEXT = (0x9C, 0x92, 0x7C)  # ui.TableKit.DIM, the faintest text a screen writes on its cloth


def contrast(*colors):
    """The WCAG contrast ratio of two colors."""
    c = np.array(colors, float) / 255
    a, b = np.where(c <= .03928, c / 12.92, ((c + .055) / 1.055) ** 2.4) @ np.array([.2126, .7152, .0722])
    return (max(a, b) + .05) / (min(a, b) + .05)


def snap(a, ramps):
    """The nearest of the named ramps' colors."""
    penalty = np.full(256, 1e6)
    for r in ramps:
        penalty[[index(r, step) for step in range(16)]] = 0
    return COLORS[nearest(a.reshape(-1, 3), penalty)].reshape(a.shape)


# What print may turn into; left to itself its gold goes the pink of the skin ramp.
PRINT_RAMPS = ("gold", "red")


def table(a, bare, ramps, prints):
    """
    The finished picture on the palette: `prints` are (picture, x, y), each centered there. Bare cloth keeps to its
    own `ramps`, because in shades this dark the nearest color of all wanders between hues and speckles the cloth
    behind the text.
    """
    out = np.asarray(on_palette(Image.fromarray(a.round().clip(0, 255).astype(np.uint8), "RGB")).convert("RGB")).astype(float)
    out = np.where(bare[..., None], snap(a, ramps), out)
    assert contrast(DIM_TEXT, np.median(out[bare], 0)) > 4.5, "the cloth is too light for the grey labels"
    for im, x, y in prints:
        x, y = round(x - im.width / 2), round(y - im.height / 2)
        p = np.asarray(im).astype(float)
        spot = out[y:y + im.height, x:x + im.width]
        cover = p[..., 3:] / 255
        inked = snap(p[..., :3] * cover + spot * (1 - cover), PRINT_RAMPS)
        # A pixel is print or cloth, never a color between the two.
        spot[:] = np.where(cover > .5, inked, spot)
    return Image.fromarray(out.astype(np.uint8), "RGB")


def suited():
    """The Hold'em table with slimmer rails, and no brass on them behind the score and the button hints."""
    a = frame(PAINTED / "holdem.png", 88, .8)
    for y0, y1 in ((0, 18), (334, 360)):
        plain_rail(a, (298, y0, 342, y1), dx=70)
    return a


def bridge():
    a, bare = cloth(suited(), (8, 45, 35), (19, 21, 19, 28), corners(46, 48), turn=(46, 48))
    title = row([suit("spade", 13), suit("heart", 13), lettering("BRIDGE", 22), suit("diamond", 15), suit("club", 13)], 12)
    return table(a, bare, ("felt", "teal"), [(aged(title), 320, 311)])


def hearts():
    a = suited()
    # Every corner gets the heart: the filigree is mirrored, the heart stays upright.
    c = a[21:50, W - 48:W - 18].copy()
    low = c[::-1].copy()
    low[29 - 19:29 - 2, 12:30] = c[2:19, 12:30]
    # The lower rail is the thicker one.
    a[21:50, 18:48], a[H - 57:H - 28, W - 48:W - 18], a[H - 57:H - 28, 18:48] = c[:, ::-1], low, low[:, ::-1]
    a, bare = cloth(a, (66, 17, 32), (19, 21, 19, 28), corners(46, 56), turn=(46, 48))
    title = row([suit("heart", 14), lettering("HEARTS", 22), suit("heart", 14)], 14)
    return table(a, bare, ("rose", "red"), [(aged(title), 320, 311)])


def euchre():
    a = frame("tabletops/war.png")
    # No crowns: the twins' cards come in over the side rails.
    for x0, x1 in ((0, 44), (W - 44, W)):
        plain_rail(a, (x0, 134, x1, 180), dy=-46)
        plain_rail(a, (x0, 180, x1, 214), dy=46)
    a, bare = cloth(a, (25, 28, 64), (20, 20, 21, 23))
    title = row([dash(40, True), lettering("EUCHRE", 22), dash(40)], 12)
    return table(a, bare, ("navy", "night"), [(aged(title), 320, 313)])


def canasta():
    a = frame("tabletops/solitaire.png")
    # Without the studs either side of the score and the button hints, which read as part of them.
    for x in (218, 399):
        for y0, y1 in ((0, 17), (336, H)):
            plain_rail(a, (x, y0, x + 22, y1), dx=40)
    a, bare = cloth(a, (9, 42, 56), (20, 18, 20, 25), corners(84, 90))
    crest = [(scaled(cut(CROWN, 0), 28), -32), (lettering("CANASTA", 20), 0)]
    return table(a, bare, ("teal", "night", "navy"), [(aged(im), x, 200 + dy) for x in (112, W - 112) for im, dy in crest])


def gin_rummy():
    a = frame("tabletops/draw.png")
    # Plain walnut behind the button hints.
    plain_rail(a, (224, 340, 416, H), dx=-150, fade=14)
    a, bare = cloth(a, (58, 25, 14), (19, 18, 19, 20), corners(68, 66))
    title = row([dash(40, True), lettering("GIN RUMMY", 22), dash(40)], 12)
    return table(a, bare, ("wood", "red", "dark_wood"), [(aged(title), 320, 66)])


def rat_screw():
    a = frame("tabletops/slapjack.png")
    # Sunray fans where Slapjack has lightning.
    rail = a[:30, :30].copy()
    a[19:66, 19:66] = a[60:107, 80:127]
    fans = frame("tabletops/draw.png")[19:66, 19:66]
    y, x = np.mgrid[:47, :47]
    # Without the turn of their own rail, but with the whole stud it runs round.
    a[19:66, 19:66] = np.where(((x + y > 9) | (np.maximum(x, y) < 13) & (np.minimum(x, y) > 1))[..., None], fans, a[19:66, 19:66])
    # This rail's knob stands in front.
    y, x = np.mgrid[:30, :30]
    a[:30, :30] = np.where((np.hypot(x - 18, y - 18) < 5.2)[..., None], rail, a[:30, :30])
    c = a[19:66, 19:66].copy()
    a[19:66, W - 66:W - 19], a[H - 67:H - 20, 19:66], a[H - 67:H - 20, W - 66:W - 19] = c[:, ::-1], c[::-1], c[::-1, ::-1]
    a, bare = cloth(a, (41, 20, 56), (19, 19, 19, 20), corners(66, 66))
    return table(a, bare, ("purple",), [(aged(lettering("EGYPTIAN", 20)), 168, 264), (aged(lettering("RAT SCREW", 20)), W - 168, 264)])


def durak():
    a = frame(PAINTED.parent / "roulette" / "mat.png")
    for y0, y1 in ((0, 20), (338, H)):
        plain_rail(a, (308, y0, 332, y1), dx=60)
    a, bare = cloth(a, (33, 40, 22), (20, 22, 20, 24), turn=(60, 54))
    title = row([suit("spade", 13), suit("heart", 13), lettering("DURAK", 22), suit("diamond", 15), suit("club", 13)], 12)
    return table(a, bare, ("olive", "felt"), [(aged(title), 320, 108)])


def craps():
    a = frame(BLACKJACK, 60, .887)
    # The gold border runs on where the card boxes and a fleur-de-lis stood, behind the point and the button hints.
    for x in range(180, 460, 40):
        plain_rail(a, (x, 14, x + 40, 32), dx=120 - x)
    plain_rail(a, (300, 328, 340, 346), dx=80)
    a, bare = cloth(a, (11, 48, 28), (14, 14, 14, 16), [(0, 0, W, 27), (0, H - 27, W, H), (0, 0, 27, H), (W - 27, 0, W, H), *corners(56, 56)], .9)
    title = row([dash(40, True), lettering("CRAPS", 22), dash(40)], 12)
    return table(a, bare, ("felt", "teal"), [(aged(title), 320, 42)])


def slots():
    """No table here: the machine stands on a mahogany counter before the manor's damask, in midnight blue."""
    wall = load("materials/manor-wall.png")
    # Below the gold moulding, two repeats across.
    top = 280
    strip = reduce(wall.crop((0, 40, wall.width, 40 + round(top * 3.2))), 320, top).convert("RGB")
    a = np.zeros((H, W, 3))
    a[:top] = np.tile(np.asarray(strip).astype(float), (1, 2, 1))
    y = a[:top] @ np.array([.3, .59, .11])
    k = (y / np.median(y)) ** .4
    a[:top] = k[..., None] * np.array((14, 17, 37.))
    wood = load("materials/banister-wood.png")
    front = reduce(wood.crop((0, 1030, wood.width, 1180)), W, H - top - 9).convert("RGB")
    lip = reduce(wood.crop((0, 270, wood.width, 400)), W, 9).convert("RGB")
    a[top:top + 9] = np.asarray(lip) * .9
    a[top + 9:] = np.asarray(front) * .45
    bare = np.zeros((H, W), bool)
    bare[:top] = True
    return table(a, bare, ("navy", "night"), [])


FELTS = {
    "bridge": bridge, "hearts": hearts, "euchre": euchre, "canasta": canasta, "gin-rummy": gin_rummy, "rat-screw": rat_screw, "durak": durak,
    "craps": craps, "slots": slots,
}


def main(args):
    for name, draw in FELTS.items():
        if not args or name in args:
            draw().save(RES / "tabletops" / (name + ".png"), optimize=True)
            print(name)


if __name__ == "__main__":
    main(sys.argv[1:])
