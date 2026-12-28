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
    """One painted capital, CAP tall. The table never needed a G, an H, an L or a W, so those are made of its other strokes."""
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
    elif ch == "L":
        # An I with the foot of an E.
        stem, foot = letter("I"), letter("E")
        im = joined((foot.crop((round(foot.width * .3), CAP - 16, foot.width, CAP)), stem.width - 6, CAP - 16), (stem, 0, 0))
    elif ch == "'":
        tick = letter("I").crop((0, 0, letter("I").width, 20)).resize((round(letter("I").width * .55), 18), Image.LANCZOS)
        im = joined((tick, 0, 0))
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


# The casino's newer games have painted tables of their own in the manor (art-source/manor/tables). Their seated felts
# take the rail, the corners, the dye and the title from those.
TABLES = ROOT / "art-source" / "manor" / "tables"


def title(name, box, cap):
    """A line of print off a manor table's painting: RGBA, `cap` pixels tall, clear where the cloth was."""
    return scaled(print_of(load(TABLES / (name + ".png")).crop(box)), cap)


def print_of(im):
    """The light print in a piece of a painting, off its cloth and cropped to it: RGBA."""
    a = np.asarray(im.convert("RGB")).astype(float)
    light = a @ np.array([.3, .59, .11])
    dark = np.median(light)
    alpha = np.clip((light - dark - 45) / 70, 0, 1)
    rgb = (a - np.median(a.reshape(-1, 3), 0) * (1 - alpha[..., None])) / np.maximum(alpha, .25)[..., None]
    im = Image.fromarray(np.dstack([rgb.clip(0, 255), alpha * 255]).round().astype(np.uint8), "RGBA")
    return im.crop(im.getchannel("A").point(lambda v: 255 if v > 100 else 0).getbbox())


def from_table(name, dye, ramps, prints=(), corner=56, scale=.8, edge=(13, 13, 13, 14), keep=(36, 36), calm=.6, rails=()):
    """
    A manor table's painting, cleared of its print and brought to the seated shape. `rails` are places along the top and
    bottom rails (left, right) whose ornament comes off, for the score and the button hints to lie there.
    """
    a = frame(TABLES / (name + ".png"), corner, scale)
    for x0, x1 in rails:
        for y0, y1 in ((0, edge[1] + 8), (H - edge[3] - 8, H)):
            plain_rail(a, (x0, y0, x1, y1), dx=x1 - x0)
    a, bare = cloth(a, dye, edge, corners(*keep), calm, turn=keep)
    return table(a, bare, ramps, prints)


def baccarat():
    """The three betting lanes of the manor's table, straightened, with a place for a guest at each side of the player's (ui.BaccaratTableUI)."""
    name, top, lane, places = "table-baccarat", 184, 26, (32, 192, 448, 608)
    a = frame(TABLES / (name + ".png"), 56, .8)
    for y0, y1 in ((0, 21), (H - 22, H)):
        plain_rail(a, (300, y0, 340, y1), dx=40)
    # The ends of the first and last seats' rings, too near the corners to be cleared with the print.
    for x, dx in ((22, 55), (W - 38, -55)):
        plain_rail(a, (x, 320, x + 16, 330), dx)
    a, bare = cloth(a, (8, 44, 24), (13, 13, 13, 14), corners(36, 36), turn=(36, 36))
    rules = np.zeros((3 * lane + 1, places[-1] - places[0] + 1, 4), np.uint8)
    rules[::lane] = rules[:, [x - places[0] for x in places]] = (232, 190, 104, 255)
    prints = [(Image.fromarray(rules, "RGBA"), (places[0] + places[-1] + 1) / 2, top + rules.shape[0] / 2)]
    for box, cap, x, y in (((716, 36, 798, 98), 15, 320, 27), ((530, 100, 985, 176), 16, 320, 46), ((225, 98, 435, 145), 11, 173, 26), ((1070, 98, 1295, 145), 11, 467, 26)):
        prints.append((title(name, box, cap), x, y))
    for i, box in enumerate(((585, 264, 930, 311), (615, 324, 897, 369), (618, 384, 892, 426))):
        im = title(name, box, 11)
        prints.append((im, places[1] + 8 + im.width / 2, top + lane * (i + .5) + 1))
    return table(a, bare, ("felt", "teal"), [(aged(im), x, y) for im, x, y in prints])


def chemin_de_fer():
    """BANQUE and PONTE stand over the two hands (ui.CheminDeFerTableUI)."""
    name, prints = "table-chemin-de-fer", []
    # The Q's tail counts toward its line's height.
    for box, cap, x, y in (((445, 97, 1065, 163), 15, 320, 32), ((270, 215, 540, 272), 13, 230, 57), ((1000, 215, 1230, 272), 11, 410, 56)):
        prints.append((aged(title(name, box, cap)), x, y))
    return from_table(name, (16, 24, 58), ("navy", "night"), prints, rails=[(300, 340)])


def three_card_poker():
    # A wider rail than the others', so its gold line runs inside the purse and the button hints instead of through them.
    a = frame(TABLES / "table-three-card.png", 112, 1.7)
    # Without the ornaments in the middle of its sides.
    for y0, y1 in ((0, 36), (H - 36, H)):
        plain_rail(a, (280, y0, 360, y1), dx=80)
    for x0, x1 in ((0, 36), (W - 36, W)):
        plain_rail(a, (x0, 150, x1, 200), dy=50)
    a, bare = cloth(a, (14, 24, 62), (26, 27, 26, 28), corners(88, 82), turn=(88, 82))
    # The title lies between the dealer's cards and the bets, as on the table itself.
    return table(a, bare, ("navy", "night"), [(aged(title("table-three-card", (392, 248, 1148, 318), 17)), 320, 97)])


def unbent(im, middle, top, foot):
    """
    Print set on an arch, on one straight line. `top` and `foot` are the heights of the letters' tops and feet, at the
    `middle` and at the left end: letters that grow toward the ends are brought back to one size.
    """
    a = np.asarray(im.convert("RGB")).astype(float)
    bend = ((np.arange(a.shape[1]) - middle) / middle) ** 2
    y0, y1 = top[0] + (top[1] - top[0]) * bend, foot[0] + (foot[1] - foot[0]) * bend
    tall = foot[0] - top[0]
    # Columns as wide as they're high: where each one comes to stand, and from which each pixel is taken.
    at = np.cumsum(tall / (y1 - y0))
    cols = np.searchsorted(at, np.arange(int(at[-1])))
    pad = 4
    rows = y0[cols] + (np.arange(-pad, tall + pad)[:, None] / tall) * (y1 - y0)[cols]
    rows = np.clip(rows, 0, a.shape[0] - 1.01)
    low = rows.astype(int)
    part = (rows - low)[..., None]
    return Image.fromarray((a[low, cols] * (1 - part) + a[low + 1, cols] * part).round().astype(np.uint8), "RGB")


def stud():
    """The title is arched over the pot in the manor; here it goes in the strip of cloth between the hands."""
    a = frame(TABLES / "table-stud.png", 60, .8)
    for y0, y1 in ((0, 24), (H - 24, H)):
        plain_rail(a, (300, y0, 340, y1), dx=40)
    # The scrolls stay in the lower corners. The upper ones lie under the other players' names, and the spade clears without a trace.
    a[:64, W - 64:] = a[:64, 63::-1]
    scrolls = [(0, H - 60, 38, H), (0, H - 38, 60, H), (W - 38, H - 60, W, H), (W - 60, H - 38, W, H)]
    a, bare = cloth(a, (62, 14, 26), (19, 20, 19, 20), scrolls, turn=(30, 30))
    words = print_of(unbent(load(TABLES / "table-stud.png").crop((340, 88, 1200, 240)), 430, (10, 56), (73, 148)))
    prints = [suit("spade", 12), suit("heart", 12), scaled(words, 16), suit("diamond", 14), suit("club", 12)]
    return table(a, bare, ("red",), [(aged(row(prints, 11)), 320, 133)])


def deep_rails(a, bare, top, bottom, was=11, cut=250):
    """
    Makes the leather rails along the top and bottom `top` and `bottom` pixels deep instead of `was`, and a little
    darker, so that the score and the button hints lie on them and not across the gold line inside. The rows it
    costs come out of the plain cloth at `cut`.
    """
    def rail(rows, deep):
        at = np.linspace(0, len(rows) - 1, deep)
        low, part = np.floor(at).astype(int), (at % 1)[:, None, None]
        return (rows[low] * (1 - part) + rows[np.minimum(low + 1, len(rows) - 1)] * part) * .7

    more = top + bottom - 2 * was
    inner, clear = np.delete(a[was:H - was], np.s_[cut:cut + more], 0), np.delete(bare[was:H - was], np.s_[cut:cut + more], 0)
    edge = np.zeros((1, W), bool)
    return np.vstack([rail(a[:was], top), inner, rail(a[H - was:], bottom)]), np.vstack([edge.repeat(top, 0), clear, edge.repeat(bottom, 0)])


def chuck_a_luck():
    a = frame(TABLES / "table-chuck.png", 56, .8)
    for y0, y1 in ((0, 21), (H - 22, H)):
        plain_rail(a, (300, y0, 340, y1), dx=40)
    # The boxes come off, since they're drawn over the felt (compose_spots.py). Their pips are too near the cloth's color
    # to be told from it, so the part above goes over the dice.
    a[274:328, 40:W - 40] = a[220:274, 40:W - 40][::-1].copy()
    # Their outer corners reach into the felt's.
    for x0, x1 in ((32, 46), (W - 46, W - 32)):
        plain_rail(a, (x0, 314, x1, 330), dy=-124)
    a, bare = cloth(a, (70, 14, 24), (13, 13, 13, 14), corners(44, 44), turn=(44, 44))
    a, bare = deep_rails(a, bare, 17, 22)
    # Small and right at the top: the cage stands in the middle.
    return table(a, bare, ("rose", "red"), [(aged(title("table-chuck", (372, 126, 1168, 206), 12), .9), 320, 28)])


def oval(path, middle, reach, rail):
    """
    A round table's painting seen from a chair: an oval round `middle` that reaches `reach` pixels to the sides and up and
    down, its wood drawn in to the outer `rail` of the way from the middle. Also how far out each pixel lies, 1 at the edge.
    """
    im = load(path).convert("RGB")
    a = np.asarray(im).astype(float)
    half, wood = im.width * .4865, .846  # the painted table's own size, and where its wood starts
    out, far = np.zeros((H, W, 3)), np.zeros((H, W))
    for v in range(3):
        for u in range(3):
            y, x = np.mgrid[:H, :W]
            dx, dy = (x + (u + .5) / 3 - middle[0]) / reach[0], (y + (v + .5) / 3 - middle[1]) / reach[1]
            r = np.hypot(dx, dy)
            to = np.where(r < 1 - rail, r / (1 - rail) * wood, wood + (r - 1 + rail) / rail * (1 - wood))
            k = to / np.maximum(r, 1e-6) * half
            px, py = (im.width / 2 + dx * k).astype(int).clip(0, im.width - 1), (im.height / 2 + dy * k).astype(int).clip(0, im.height - 1)
            out += a[py, px] / 9
            far += r / 9
    return out, far


def arched(text, cap, middle, reach, spread):
    """A title set along an oval, over its top, as wide as `spread` (radians): one picture of the whole table, to print over it."""
    letters = [(None if c == " " else letter(c)) for c in text]
    widths = [24 if l is None else l.width + 9 for l in letters]
    out = Image.new("RGBA", (W * 4, H * 4))
    at = 0
    for l, w in zip(letters, widths):
        t = ((at + (0 if l is None else l.width / 2)) / (sum(widths) - 9) - .5) * spread
        at += w
        if l is None:
            continue
        x, y = middle[0] + reach[0] * np.sin(t), middle[1] - reach[1] * np.cos(t)
        lean = np.degrees(np.arctan2(reach[1] * np.sin(t), reach[0] * np.cos(t)))
        im = l.resize((round(l.width * cap * 4 / CAP), cap * 4), Image.LANCZOS).rotate(-lean, Image.BICUBIC, expand=True)
        out.alpha_composite(im, (round(x * 4 - im.width / 2), round(y * 4 - im.height / 2)))
    return reduce(out, W, H)


def liars_dice():
    """The round table that stands in the manor, from the player's chair: the same rail and the same two brass rings."""
    a, far = oval(TABLES / "round-top.png", (320, 180), (322, 178), .1)
    light = a @ np.array([.3, .59, .11])
    weave = light / np.maximum(soften(light, 6), 1)
    cloth_ = far < .895
    k = (1 + .35 * (weave - 1)) * (1.08 - .5 * np.clip(far, 0, 1) ** 3)
    a = np.where(cloth_[..., None], np.clip(k, .3, 1.6)[..., None] * np.array((19, 29, 70.)), a)
    # The room's floor, dark, with the table's shadow.
    edge = np.clip((1 - far) * 120 + .5, 0, 1)[..., None]
    a = a * .82 * edge + np.array((9, 9, 20.)) * (1 - edge)
    y, x = np.mgrid[:H, :W]
    for w, h in ((138, 41), (131, 38)):
        r = np.hypot((x + .5 - 320) / w, (y + .5 - 135) / h)
        ring = np.abs(r - 1) * np.hypot((x + .5 - 320) / r, (y + .5 - 135) / r) < (1 if w > 135 else .75)
        a[ring] = (118, 82, 38)
        cloth_ &= ~ring
    return table(a, cloth_, ("navy", "night"), [(aged(arched("LIAR'S DICE", 13, (320, 135), (160, 51.5), 1.1)), W / 2, H / 2)])


def big_six():
    """The ballroom's burgundy damask behind the wheel, and the green betting counter in front of it."""
    a = frame(TABLES / "table-baccarat.png", 56, .8)
    for y0, y1 in ((0, 21), (H - 22, H)):
        plain_rail(a, (300, y0, 340, y1), dx=40)
    # Baccarat's outer seats reach into the corners that stay.
    for x0, x1 in ((24, 84), (W - 84, W - 24)):
        plain_rail(a, (x0, 262, x1, 330), dy=-68)
    a, bare = cloth(a, (12, 40, 26), (13, 13, 13, 14), corners(38, 37), turn=(38, 37))
    a, bare = deep_rails(a, bare, 17, 22, cut=100)
    wall = load("materials/manor-wall.png")
    top = 200
    strip = reduce(wall.crop((0, 40, wall.width, 40 + round(top * 3.2))), 320, top).convert("RGB")
    damask = np.tile(np.asarray(strip).astype(float), (1, 2, 1)) @ np.array([.3, .59, .11])
    # Darker toward the ceiling, so that the score reads and the wheel stands out.
    a[:top] = ((damask / np.median(damask)) ** .5 * np.linspace(.7, 1, top)[:, None])[..., None] * np.array((54, 10, 22.))
    # The counter's polished edge, and its shadow on the cloth.
    lip = reduce(load("materials/banister-wood.png").crop((0, 270, 1200, 400)), W, 9).convert("RGB")
    a[top:top + 9] = np.asarray(lip)
    a[top + 9:top + 13] *= np.array([.45, .6, .75, .9])[:, None, None]
    bare[:top] = True
    bare[top:top + 13] = False
    felt = table(a, bare, ("felt", "teal"), [])
    out = np.asarray(felt).copy()
    out[:top] = snap(a[:top], ("rose", "red"))
    return Image.fromarray(out, "RGB")


def video_poker():
    return slots()


FELTS = {
    "baccarat": baccarat, "chemin-de-fer": chemin_de_fer, "three-card-poker": three_card_poker, "stud": stud, "chuck-a-luck": chuck_a_luck,
    "liars-dice": liars_dice, "big-six": big_six, "video-poker": video_poker,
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
