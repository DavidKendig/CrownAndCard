# SPDX-License-Identifier: AGPL-3.0-or-later
"""Turns the HD renders into the game's sprites: averaged to game pixels, sharpened, given a dark edge and put on the palette.

    python tools/weapons/sprites.py [weapon ...] [--frames-only | --rack]

Draws every weapon and the rack when none is named. The renders come from render.py, by way of bin/weapons.
"""
import math
import sys
from concurrent.futures import ProcessPoolExecutor
from functools import lru_cache
from io import BytesIO
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "manor"))
sys.path.insert(0, str(Path(__file__).resolve().parent))
from art_tools import on_palette, penalties, reduce  # noqa: E402
from game_palette import COLORS, RAMPS, index, nearest  # noqa: E402
from guns import GUNS, HD, LARGE  # noqa: E402

COLUMNS = 4  # of the reload sheets


# Each part is colored from its own ramps, so a cool glint can't turn steel blue and a glove's shadow can't turn to skin.
# The keys are the mask's colors (look.PARTS).
STEEL = ("stone", "ivory")
RAMPS_OF = {(0, 0, 0): STEEL, (0, 0, 1): ("navy", "night"), (1, 1, 0): ("ivory", "stone"), (1, 1, 1): ("ivory", "stone"),
            (0, 1, 1): ("navy", "night", "stone"), (1, 0, 0): ("red", "ivory"), (1, 0, 1): ("gold", "wood", "ivory", "hair")}
OWN = dict(m60=[("olive",), ("ivory",)], p90=("wood", "hair", "gold", "stone"))  # for (0, 1, 0), the one part a weapon has to itself
# A list is woven: neighboring pixels take turns, so canvas averages to a drab that no single ramp has.


@lru_cache(maxsize=1)
def glass():
    return Image.open(ROOT / "art-source/weapons/optic-glass.png").convert("RGBA")


def reflection(rgb, lens):
    """Fit the painted reflection inside the visible glass, behind the eyecup."""
    y, x = np.nonzero(lens)
    if not len(x):
        return
    u, v = x - x.min(), y - y.min()
    patch = np.asarray(glass().resize((int(u.max()) + 1, int(v.max()) + 1), Image.LANCZOS))[v, u]
    weight = .86 * patch[:, 3:] / 255
    rgb[y, x] = rgb[y, x] * (1 - weight) + patch[:, :3] * weight


def sprite(im, w, h, mask=None, own=STEEL, lit=False, gain=1.18, gamma=.94, sharp=.85, edge=.42):
    """The HD sprite look. Gunmetal keeps its bright edges, and every silhouette gets a dark stair-step line."""
    a = np.asarray(reduce(im, w, h)).astype(float)
    solid = a[..., 3] >= 128
    a[..., 3] = solid * 255
    rgb = a[..., :3]
    # Sharpen inside the shape only, so the clear background never bleeds in.
    weight = solid.astype(float)
    kernel = np.exp(-(np.arange(-3, 4) / 1.1) ** 2 / 2)
    kernel /= kernel.sum()

    def blur(v):
        for axis in (0, 1):
            v = np.apply_along_axis(np.convolve, axis, v, kernel, "same")
        return v
    near = np.maximum(blur(weight), 1e-3)
    soft = np.stack([blur(rgb[..., c] * weight) / near for c in range(3)], -1)
    rgb = 255 * np.clip((rgb + (rgb - soft) * sharp) / 255, 0, 1) ** gamma
    part = np.zeros((h, w, 3), int)
    if mask is not None:
        part = (np.asarray(mask.convert("RGB").resize((w, h), Image.BOX)) >= 128).astype(int)
        cloth = (part[..., 0] == 1) & (part[..., 1] == 1)
        # White cloth gets more shadow, so folds and fingers keep their shape.
        rgb[cloth] = 255 * np.clip(rgb[cloth] / 236, 0, 1.08) ** 1.9
        rgb[(part == (0, 0, 1)).all(-1)] *= .86
        reflection(rgb, solid & (part == (0, 1, 1)).all(-1))
    # Dark metal is lifted more than anything bright.
    light = rgb.max(-1, keepdims=True) / 255
    rgb = rgb * (1 + (gain - 1) * np.clip(1 - light, 0, 1))
    out = np.pad(solid, 1)
    rim = solid & ~(out[:-2, 1:-1] & out[2:, 1:-1] & out[1:-1, :-2] & out[1:-1, 2:])
    # The picture's own borders aren't silhouettes.
    rim[0], rim[-1], rim[:, 0], rim[:, -1] = False, False, False, False
    rgb[rim] *= edge
    rgb = np.clip(rgb, 0, 255)
    done = np.zeros((h, w, 4), np.uint8)
    for key, ramps in (*RAMPS_OF.items(), ((0, 1, 0), own)):
        threads = ramps if isinstance(ramps, list) else [ramps]
        for turn, names in enumerate(threads):
            here = solid & (part == key).all(-1) & (np.indices((h, w)).sum(0) % len(threads) == turn)
            if here.any():
                if lit and len(threads) == 1:
                    names += ("flame", "hair", "wood")
                ids = nearest(rgb[here], penalties([n for n in RAMPS if n not in names]))
                done[here, :3] = COLORS[ids]
                done[here, 3] = 255
    return Image.fromarray(done, "RGBA")


def frames(folder, names):
    """Eight at a time."""
    with ProcessPoolExecutor(max_workers=min(8, len(names))) as pool:
        return list(pool.map(frame, [folder] * len(names), names))


def frame(folder, name):
    im = Image.open(folder / (name + ".png")).convert("RGBA")
    return sprite(im, im.width // LARGE, im.height // LARGE, Image.open(folder / (name + "-mask.png")), OWN.get(folder.name, STEEL), lit=name.endswith("fire0"))


def save(im, path):
    """A palette PNG when the colors fit in one: a third of the size, with the same pixels."""
    a = np.asarray(im.convert("RGBA")).copy()
    a[a[..., 3] == 0] = 0
    colors, ids = np.unique(a.reshape(-1, 4).view(np.uint32), return_inverse=True)
    out = BytesIO()
    if len(colors) <= 256:
        colors = colors.view(np.uint8).reshape(-1, 4)
        im = Image.fromarray(ids.reshape(a.shape[:2]).astype(np.uint8), "P")
        im.putpalette(colors[:, :3].tobytes())
        # Heaps reads no palette under 8 bits.
        im.save(out, "PNG", optimize=True, bits=8, **({} if (colors[:, 3] == 255).all() else {"transparency": bytes(colors[:, 3])}))
    else:
        im.save(out, "PNG", optimize=True)
    path = ROOT / "res" / path
    if not path.exists() or path.read_bytes() != out.getvalue():
        path.write_bytes(out.getvalue())
    print(path.name, im.size, len(out.getvalue()))


def sheet(frames, columns):
    w, h = frames[0].size
    out = Image.new("RGBA", (w * columns, h * math.ceil(len(frames) / columns)))
    for i, f in enumerate(frames):
        out.paste(f, (i % columns * w, i // columns * h))
    return out


# Fire from behind, as (degrees, reach, width) jets. The M16A4's birdcage has five open slots and the M60's hider three
# wide ones, the pistol has none, and the P90's small hider throws short fire.
JETS = dict(
    m16a4=dict(jets=((90, 66, .17), (150, 58, .15), (30, 57, .15), (205, 44, .14), (-25, 43, .14), (122, 34, .10), (62, 36, .10))),
    m60=dict(size=190, core=1.35, seed=60, jets=((90, 90, .20), (-32, 78, .19), (212, 80, .19), (128, 48, .12), (55, 46, .12), (268, 40, .12), (10, 34, .10))),
    m9=dict(size=116, core=1.15, seed=9, jets=((78, 42, .30), (140, 36, .26), (22, 34, .24), (-48, 30, .24), (225, 32, .25))),
    p90=dict(size=104, core=.8, seed=90, jets=((90, 40, .15), (45, 32, .13), (135, 34, .13), (0, 30, .12), (180, 31, .12), (-50, 25, .12), (232, 26, .12))))


def flash(jets, size=150, core=1., over=6, seed=16):
    """A hot core, jets through the flash hider's slots and thin sparks."""
    rng = np.random.default_rng(seed)
    n = size * over
    y, x = (np.indices((n, n)) - n / 2) / over
    r, a = np.hypot(x, y) + 1e-3, np.arctan2(-y, x)
    noise = np.asarray(Image.fromarray((rng.random((26, 26)) * 255).astype(np.uint8)).resize((n, n), Image.BICUBIC)) / 255
    fine = np.asarray(Image.fromarray((rng.random((80, 80)) * 255).astype(np.uint8)).resize((n, n), Image.BICUBIC)) / 255
    heat = 1.5 * np.exp(-(r / 13 / core) ** 2) + .55 * np.exp(-(r / 24 / core) ** 2) * (.6 + .8 * noise)
    for degrees, reach, wide in jets:
        off = (a - math.radians(degrees) + math.pi) % (2 * math.pi) - math.pi
        reach *= .8 + .35 * noise
        body = np.clip(1 - r / reach, 0, 1)
        heat += 1.55 * body ** .8 * np.exp(-(off / (wide * (.55 + .8 * body))) ** 2) * (.55 + .7 * fine)
    ramp = [(.20, index("flame", 5)), (.32, index("flame", 7)), (.48, index("flame", 9)), (.66, index("flame", 11)), (.88, index("flame", 13)), (1.15, index("flame", 14)), (1.5, index("ivory", 15))]
    heat = np.asarray(Image.fromarray(heat.astype(np.float32), "F").resize((size, size), Image.BOX))
    out = np.zeros((size, size, 4), np.uint8)
    for low, c in ramp:
        out[heat >= low] = (*COLORS[c].astype(int), 255)
    im = Image.fromarray(out, "RGBA")
    d = ImageDraw.Draw(im)
    for _ in range(26):
        t, near = rng.uniform(0, 2 * math.pi), rng.uniform(22, 52) * size / 150
        far = near + rng.uniform(3, 11)
        c = tuple(COLORS[index("flame", int(rng.integers(9, 14)))].astype(int)) + (255,)
        d.line([size / 2 + math.cos(t) * near, size / 2 - math.sin(t) * near, size / 2 + math.cos(t) * far, size / 2 - math.sin(t) * far], fill=c)
    return im


def scope(folder):
    """The view through the 4x optic: the eyepiece around a clear opening, with the RCO's red chevron and drop scale."""
    w, h, mid = 432, 360, (216, 180)
    im = sprite(Image.open(folder / "aim.png").convert("RGBA"), w, h, gain=1.5, gamma=.84, sharp=1.2)
    a = np.asarray(im).copy()
    y, x = np.indices((h, w))
    r = np.hypot(x - mid[0] + .5, y - mid[1] + .5)
    a[r < 112] = 0
    dark = np.append(COLORS[index("stone", 0)], 255).astype(np.uint8)
    # The edge of the exit pupil closes in a little toward the lower right, then a thin coated reflection.
    a[(r >= 109.5) & (r < 113)] = dark
    shift = np.hypot(x - mid[0] - 2, y - mid[1] - 2)
    a[(shift > 110.5) & (r < 112)] = dark
    glint = (np.abs(r - 107.5) < .8) & (np.arctan2(mid[1] - y, x - mid[0]) > math.radians(112)) & (np.arctan2(mid[1] - y, x - mid[0]) < math.radians(158))
    a[glint] = np.append(COLORS[index("navy", 9)], 255).astype(np.uint8)
    im = Image.fromarray(a, "RGBA")
    d = ImageDraw.Draw(im)
    ink, red, hot = tuple(dark), tuple(COLORS[index("red", 9)].astype(int)) + (255,), tuple(COLORS[index("red", 12)].astype(int)) + (255,)
    cx, cy = mid
    # Horizontal stadia: fine near the middle, heavy at the ends.
    for s in (1, -1):
        d.line([cx + s * 13, cy, cx + s * 60, cy], fill=ink)
        d.rectangle(sorted_box(cx + s * 60, cy - 1, cx + s * 108, cy + 1), fill=ink)
        for i in range(1, 7):
            tall = 3 if i % 2 == 0 else 2
            d.line([cx + s * (13 + i * 7), cy - tall, cx + s * (13 + i * 7), cy + tall], fill=ink)
    # Drop scale: each bar is as wide as shoulders look at that distance.
    d.line([cx, cy + 12, cx, cy + 72], fill=ink)
    for drop, half, label in ((19, 9, "4"), (29, 7, ""), (41, 6, "6"), (55, 5, ""), (72, 4, "8")):
        d.line([cx - half, cy + drop, cx + half, cy + drop], fill=ink)
        if label:
            digit(d, label, cx + half + 4, cy + drop - 2, ink)
    # The chevron's tip is the 100 meter aim point.
    for i in range(9):
        for k in range(3):
            if i + k * 1.6 >= 0:
                c = hot if k == 0 else red
                d.point([(cx - i, cy + i + k), (cx + i, cy + i + k)], fill=c)
    return im


def sorted_box(x0, y0, x1, y1):
    return [min(x0, x1), min(y0, y1), max(x0, x1), max(y0, y1)]


DIGITS = {"4": ("101", "101", "111", "001", "001"), "6": ("111", "100", "111", "101", "111"), "8": ("111", "101", "111", "101", "111")}


def digit(d, c, x, y, ink):
    for j, row in enumerate(DIGITS[c]):
        for i, v in enumerate(row):
            if v == "1":
                d.point((x + i, y + j), fill=ink)


def side(folder, w):
    im = Image.open(folder / "side.png").convert("RGBA")
    im = im.crop(im.getchannel("A").getbbox())
    return im, sprite(im, w, round(im.height * w / im.width), gain=1.2, gamma=1., sharp=.9)


def rack():
    """The four weapons against green felt, inside the frame and quivers of the manor's bow rack."""
    im = Image.open(ROOT / "res" / "manor" / "bow-rack.png").convert("RGBA")
    d = ImageDraw.Draw(im)
    rng = np.random.default_rng(5)

    def ink(ramp, step):
        return tuple(COLORS[index(ramp, int(np.clip(step, 0, 15)))].astype(int)) + (255,)
    x0, y0, x1, y1 = 68, 12, 171, 152
    for x in range(x0, x1 + 1):
        for y in range(y0, y1 + 1):
            near = min(x - x0, x1 - x, y - y0, y1 - y)
            fold = 2.4 + math.sin(.26 * x + .06 * math.sin(y / 5)) * .6 + rng.normal(0, .3) - (1.2 if near < 4 else .5 if near < 9 else 0) + (.6 if y < 60 else 0)
            d.point((x, y), fill=ink("felt", round(fold)))
    # Brass posts at the sides, and the ledge the butts stand on.
    for x in (66, 170):
        for i, step in enumerate((3, 7, 11, 7, 4)):
            d.line([x + i, 14, x + i, 150], fill=ink("wood", step - 1))
        for y in (18, 76, 138):
            d.ellipse([x - 1, y - 3, x + 5, y + 3], fill=ink("gold", 3))
            d.ellipse([x, y - 2, x + 4, y + 2], fill=ink("gold", 7))
            d.point([(x + 1, y - 1), (x + 2, y - 1)], fill=ink("ivory", 12))
    for y, step in ((137, 9), (138, 7), (139, 6), (140, 6), (141, 5), (142, 3), (143, 1)):
        d.line([72, y, 168, y], fill=ink("wood", step))
    for y in (144, 145, 146):
        d.line([73, y, 167, y], fill=ink("felt", 0))
    dark = Image.new("RGBA", im.size, ink("felt", 0))

    def hang(name, width, x, y, upright=True):
        """Puts a weapon's right side at x, its lowest pixel at y, with a shadow on the felt. Returns its picture."""
        gun = side(HD / name, width)[1]
        if upright:
            gun = gun.transpose(Image.Transpose.ROTATE_90)
        y -= gun.height
        for dx, dy, wide in ((3, 1, gun.width), (2, 1, gun.width - 1)):
            shape = gun.getchannel("A").crop((0, 0, wide, gun.height))
            im.paste(dark.crop((0, 0, *shape.size)), (x + dx, y + dy), shape)
        im.alpha_composite(gun, (x, y))
        return gun, x, y

    def peg(x, y, half):
        d.rectangle([x - half, y, x + half, y + 3], fill=ink("gold", 3))
        d.line([x - half + 1, y, x + half - 1, y], fill=ink("gold", 8))
        d.line([x - half + 1, y + 1, x + half - 1, y + 1], fill=ink("gold", 6))
    # Close to one scale, so the machine gun towers over the others. A brass fork holds each long barrel.
    for name, width, x in (("m60", 122, 73), ("m16a4", 111, 104)):
        gun, x, y = hang(name, width, x, 137)
        row = [i for i in range(gun.width) if gun.getpixel((i, 6))[3]]
        peg(x + (row[0] + row[-1]) // 2, y + 13, 6)
    hang("p90", 62, 137, 137)
    pistol, x, y = hang("m9", 32, 135, 58, upright=False)
    for at in (x + 12, x + 24):
        peg(at, y + 11, 2)
    return on_palette(im).convert("RGB")


def draw(gun, frames_only=False):
    folder = HD / gun.name
    held = frames(folder, gun.shots)
    save(sheet(held, gun.columns), f"sprites/{gun.held or gun.name}.png")
    reload = frames(folder, [f"reload{i:02d}" for i in range(gun.frames)])
    # Start and end on the exact held pixels so the change of sheets is invisible.
    for wide, still in ((reload[0], held[-1]), (reload[-1], held[0])) if gun.empty else ((reload[-1], held[0]),):
        wide.paste((0, 0, 0, 0), (0, 0, *wide.size))
        wide.paste(still, (wide.width // 2 - gun.center, 0))
    save(sheet(reload, COLUMNS), f"sprites/{gun.reload or gun.name + '_reload'}.png")
    if frames_only:
        return
    save(flash(**JETS[gun.name]), f"sprites/{gun.name}_flash.png")
    if gun.scoped:
        save(scope(folder), f"sprites/{gun.name}_scope.png")
    else:
        aim = frames(folder, ["aim-" + n for n in gun.shots])
        save(sheet([RETICLES.get(gun.name, lambda im: im)(im) for im in aim], gun.columns), f"sprites/{gun.name}_aim.png")
    save(side(folder, gun.profile)[1], f"sprites/{gun.name}_profile.png")


def ring(im):
    """The P90's reflex reticle: a wide ring for a quick look and a small one, with three bars, for the exact spot."""
    a = np.asarray(im).copy()
    h, w = a.shape[:2]
    y, x = np.indices((h, w))
    dx, dy = x - w // 2, y - 180
    r = np.hypot(dx, dy)
    ink, red = (np.append(COLORS[index(*c)], 255).astype(np.uint8) for c in (("stone", 0), ("red", 10)))
    a[np.abs(r - 21) < .8] = ink
    a[(dy == 0) & (np.abs(dx) > 7) & (np.abs(dx) < 21) | (dx == 0) & (dy > 7) & (dy < 21)] = ink
    a[np.abs(r - 4) < .6] = red
    return Image.fromarray(a, "RGBA")


RETICLES = dict(p90=ring)


def main():
    names = [a for a in sys.argv[1:] if not a.startswith("--")]
    if "--rack" not in sys.argv:
        for name in names or GUNS:
            draw(GUNS[name], "--frames-only" in sys.argv)
    if "--rack" in sys.argv or not names:
        save(rack(), "manor/rifle-rack.png")


if __name__ == "__main__":
    main()
