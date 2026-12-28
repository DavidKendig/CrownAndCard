# SPDX-License-Identifier: AGPL-3.0-or-later
"""Makes the Big Six wheel and the two betting layouts for the seated tables, from the paintings in the manor.

    python tools/manor/compose_spots.py

The seated tables stretch their felt with the window (tools/manor/compose_felts.py), which would bend a wheel and
squash lettering, so these lie on top of it at their own shape. Writes res/big-six/wheel.png and the spots of each
layout side by side in res/big-six/spots.png and res/chuck-a-luck/spots.png, two pixels to a grid unit, in the
game's colors. The screens (src/ui) bring them to the frame's pixels.
"""
import numpy as np
from PIL import Image

from art_tools import RES, load, on_palette, reduce
from compose_felts import TABLES, snap, trim

# Pixels across the wheel: half again what it covers at 720 lines, since it's shown turned.
WHEEL = 816

# The cloth of each kind of stop on the painted wheel.
KINDS = {"1": (232, 214, 172), "2": (4, 16, 48), "5": (84, 4, 8), "10": (4, 46, 22), "20": (58, 12, 92), "C": (150, 104, 24), "S": (18, 18, 20)}


def colored(im):
    """The picture in the game's colors, with the cream kept to the ivory ramp: left to itself it wanders to pink and yellow."""
    a, out = np.asarray(im.convert("RGBA")).astype(float), np.asarray(on_palette(im)).copy()
    cream = (a[..., 0] > 130) & (a[..., 2] > a[..., 0] * .55)
    # A little brighter, since the ramp is greyer than cream.
    out[..., :3] = np.where(cream[..., None], snap((a[..., :3] * 1.07).clip(0, 255), ("ivory",)), out[..., :3])
    return Image.fromarray(out, "RGBA")


def wheel():
    im = load(TABLES / "table-big-six.png")
    im = im.crop(im.getchannel("A").point(lambda v: 255 if v > 128 else 0).getbbox())
    # The screen cuts the wheel out round, so its corners needn't be clear.
    out = Image.new("RGB", (WHEEL, WHEEL), (16, 5, 3))
    out.paste(im := colored(reduce(im, WHEEL, WHEEL)), (0, 0), im)
    return out


def stops(im):
    """What's painted at each of the 54 stops, clockwise from the top: told by the cloth between the figures and the rim."""
    a, r, out = np.asarray(im.convert("RGB")).astype(float), im.width / 2, []
    for i in range(54):
        spots = []
        for off in np.linspace(-.3, .3, 9):
            for out_ in np.linspace(.785, .81, 4):
                t = (i + off) * np.pi / 27
                spots.append(a[int(r - np.cos(t) * r * out_), int(r + np.sin(t) * r * out_)])
        cloth = np.median(spots, 0)
        out.append(min(KINDS, key=lambda k: np.linalg.norm(cloth - KINDS[k])))
    return out


def big_six_spots(w=48, h=66):
    """The counter's seven panels, shortened, with the figure moved up so that chips have cloth of their own to lie on."""
    im, out = load(TABLES / "big-six-layout.png"), Image.new("RGBA", (7 * w * 2, h * 2))
    tall = round(270 * h / w)
    for i in range(7):
        x = 56 + 296 * i
        a = im.crop((x, 31, x + 270, 550))
        panel = Image.new("RGBA", (270, tall))
        # Plain cloth between the corners' ornaments, there and back so that it shows no join.
        plain, y = a.crop((0, 60, 270, 120)), 50
        while y < tall:
            panel.paste(plain, (0, y))
            plain, y = plain.transpose(Image.FLIP_TOP_BOTTOM), y + 60
        panel.paste(a.crop((0, 0, 270, 50)), (0, 0))
        panel.paste(a.crop((0, 469, 270, 519)), (0, tall - 50))
        figure = a.crop((12, 125, 258, 373))
        figure = figure.resize((round(figure.width * .76), round(figure.height * .76)), Image.LANCZOS)
        # Its cloth fades into the panel's.
        ys, xs = np.mgrid[:figure.height, :figure.width]
        edge = np.minimum(np.minimum(xs, figure.width - 1 - xs), np.minimum(ys, figure.height - 1 - ys))
        figure.putalpha(Image.fromarray(np.clip(edge * 32, 0, 255).astype(np.uint8)))
        panel.alpha_composite(figure, ((270 - figure.width) // 2, 34))
        out.paste(colored(reduce(panel, w * 2, h * 2)), (i * w * 2, 0))
    return out


def print_on_cloth(im):
    """Print lifted off its red cloth: clear wherever the cloth shows."""
    a = np.asarray(im.convert("RGB")).astype(float)
    # The cloth has next to no green in it; gold and ivory have plenty, and a pip is dark right through.
    alpha = np.clip((a[..., 1] - 45) / 60, 0, 1)
    rgb = (a - np.array([70, 0, 12.]) * (1 - alpha[..., None])) / np.maximum(alpha, .25)[..., None]
    return Image.fromarray(np.dstack([rgb.clip(0, 255), alpha * 255]).round().astype(np.uint8), "RGBA")


def chuck_spots(w=63, h=66):
    """The table's six boxes, each number beside its die instead of over it, so that chips have the lower half."""
    im, k = load(TABLES / "table-chuck.png"), 220 / w
    tall, out = round(h * k), Image.new("RGBA", (6 * w * 2, h * 2))
    gold = im.crop((330, 441, 540, 445)).resize((1, 1), Image.BOX).getpixel((0, 0))
    for i in range(6):
        x = 108 + 219.6 * i
        box = Image.new("RGBA", (220, tall))
        number = trim(print_on_cloth(im.crop((round(x) + 8, 450, round(x) + 212, 544))))
        at = [171, 392, 611, 828, 1049, 1271][i]
        die = im.crop((at, 556, at + 99, 654)).resize((86, 86), Image.LANCZOS)
        # The painted die's corners are round.
        ys, xs = np.mgrid[:86, :86]
        cx, cy = np.maximum(np.abs(xs - 42.5) - 34, 0), np.maximum(np.abs(ys - 42.5) - 34, 0)
        die.putalpha(Image.fromarray(np.where(np.hypot(cx, cy) <= 9, 255, 0).astype(np.uint8)))
        box.alpha_composite(number, (66 - number.width // 2, 62 - number.height // 2))
        box.alpha_composite(die, (108, 62 - 43))
        line = 5
        for y0, y1, x0, x1 in ((0, line, 0, 220), (tall - line, tall, 0, 220), (0, tall, 0, line if i == 0 else 3), (0, tall, 220 - (line if i == 5 else 3), 220)):
            box.paste(gold, (x0, y0, x1, y1))
        out.paste(colored(reduce(box, w * 2, h * 2)), (i * w * 2, 0))
    return out


def main():
    turned = wheel()
    print(*stops(turned))
    for folder, name, im in (("big-six", "wheel", turned), ("big-six", "spots", big_six_spots()), ("chuck-a-luck", "spots", chuck_spots())):
        (RES / folder).mkdir(exist_ok=True)
        im.save(RES / folder / (name + ".png"), optimize=True)
        print(folder, name, im.size, (RES / folder / (name + ".png")).stat().st_size)


if __name__ == "__main__":
    main()
