# SPDX-License-Identifier: AGPL-3.0-or-later
"""Pack Claude's pixel paintings into five-view PNGs for SpriteArt and GuestRounds.

Run python tools/build_claude.py with Pillow and NumPy. The source sheets have
transparent gutters of unequal width. Register each pose on the kepi and floor,
keeping the same feet through gestures and the same head through the walk.
"""
import numpy as np
from PIL import Image

from build_legionnaire import ART, SPRITES, VIEWS, SIZES, chair, over
from game_palette import COLORS, nearest

SOURCE = ART / "pixel"
OUTPUT = SPRITES / "claude"


def spans(mask):
    pixels = np.flatnonzero(mask)
    for group in np.split(pixels, np.flatnonzero(np.diff(pixels) > 1) + 1):
        yield slice(group[0], group[-1] + 1)


def read(name, columns, rows):
    pixels = np.asarray(Image.open(SOURCE / (name + ".png")).convert("RGBA"))
    solid = pixels[..., 3] >= 128
    frames = []
    for y in spans(solid.any(1)):
        line = []
        for x in spans(solid[y].any(0)):
            band = solid[y, x].any(1)
            top, bottom = np.flatnonzero(band)[[0, -1]]
            line.append(pixels[y, x][top:bottom + 1])
        assert len(line) == columns, name
        frames.append(line)
    assert len(frames) == rows, name
    return frames


def fit(cell, size, height, anchor, width_scale, hem=None):
    """Import into a bottom-aligned frame. Anchor is the middle of the cap."""
    w, h = size
    width = round(cell.shape[1] * height * width_scale / cell.shape[0])
    cap = np.nonzero(cell[:cell.shape[0] // 20, :, 3] >= 128)[1]
    x = round(anchor - (cap.min() + cap.max() + 1) * .5 * width / cell.shape[1])
    y = h - height - 1
    x = max(1, min(x, w - width - 1))
    assert 0 < x and x + width < w and y > 0, (size, x, width, height)
    frame = np.zeros((h, w, 4), np.uint8)
    def sample(pixels, lines):
        return np.asarray(Image.fromarray(pixels).resize((width, lines), Image.Resampling.BOX))

    if hem is None:
        frame[y:-1, x:x + width] = sample(cell, height)
    else:
        # Match the gentleman's long legs. Register the different tunic lengths
        # on the same line instead of letting them change Claude's proportions.
        cut = round(cell.shape[0] * hem)
        line = round(height * .505)
        frame[y:y + line, x:x + width] = sample(cell[:cut], line)
        frame[y + line:-1, x:x + width] = sample(cell[cut:], height - line)
    on = frame[..., 3] >= 128
    frame[~on] = 0
    frame[on, 3] = 255
    frame[on, :3] = COLORS[nearest(frame[on, :3])]
    return frame


def lift(frame, line, amount):
    """Shift the upper body for a breath or nod, leaving the feet fixed."""
    out = frame.copy()
    out[:line] = frame[np.clip(np.arange(line) + amount, 0, line - 1)]
    return out


def upright(art, v, t):
    size = (80 * t, 128 * t)
    height = 114 * t
    top = size[1] - 1 - height
    anchor = (40, 41, 41, 41, 40)[v] * t

    def pose(name, row, width, hem):
        return fit(art[name][row][v], size, height, anchor, width, hem)

    idle = pose("turn", 0, .84, .555)
    salute = [pose("salute", i, .84, .56) for i in range(3)]
    tidy = [pose("details", i, .70, .60) for i in range(2)]
    speech = [pose("talk", i, .76, .605) for i in range(3)]
    # The hem and hands clear this line, but his legs must stay absolutely still.
    for frame in salute + tidy + speech:
        frame[top + 67*t:] = idle[top + 67*t:]
    for frame in salute[:2] + tidy:
        frame[:top + 18*t] = idle[:top + 18*t]
    standing = [idle, lift(idle, top + 42*t, t), *salute,
                lift(salute[2], top + 23*t, -2*t), *tidy]
    # Alternate mouth positions independently of the hand's longer holds.
    talk = [idle, *speech]
    for gesture, mouth in [(1, 0), (2, 1)]:
        frame = speech[gesture].copy()
        frame[:top + 22*t] = speech[mouth][:top + 22*t]
        talk.append(frame)
    steps = []
    for row, cell in enumerate(art["walk"][v]):
        bob = (0, -1, 1, 1)[row % 4] * t
        step = fit(cell, size, height + bob, anchor, .89, .54)
        step[top - bob:top - bob + 18*t] = idle[top:top + 18*t]
        steps.append(step)
    return standing, talk, steps


def sitting(art, v, t, seat):
    w, h = 168*t, 224*t
    back = np.zeros((h, w, 4), np.uint8)
    back[-144*t:, 36*t:132*t] = seat
    # The chair stays centered. He bends forward as his hips move back.
    def pose(name, row, height=174, lean=0):
        x = 84 + (0, 9, 15, 8, 0)[v] + lean * (0, .7, 1, .7, 0)[v]
        width = .69 if v == 0 else .77
        if row == 0 or name == "details":
            width -= .04
        return fit(art[name][row][v], (w, h), height*t, x*t, width)

    rest = pose("seat", 1)
    hand = pose("details", 2)
    twist = pose("seat", 2)
    for frame in (hand, twist):
        frame[161*t:] = rest[161*t:]
    poses = [rest, lift(rest, 132*t, 2*t), pose("seat", 0, 202, 32),
             pose("seat", 0, 183, 19), hand, twist, lift(twist, 131*t, 2*t),
             lift(rest, 98*t, -4*t)]
    return [over(back, p) if v > 2 else over(p, back) for p in poses]


def previews():
    """Animated PNGs at 128 texels per metre. Keep the floor fixed across all four."""
    folder = SOURCE / "animations"
    folder.mkdir(exist_ok=True)

    def save(name, frames, ms):
        frames[0].save(folder / (name + ".png"), save_all=True, append_images=frames[1:],
                       duration=ms, loop=0, disposal=0, blend=0)

    def clip(name, sheet, view, order, ms):
        atlas = Image.open(OUTPUT / ("legionnaire" + sheet + ".png"))
        w, h = (168, 224) if sheet == "_seated" else (160, 256)
        frames = [atlas.crop((view*w, row*h, (view+1)*w, (row+1)*h)) for row in order]
        save(name, frames, ms)
        return frames

    talk = clip("talking", "_talk_2x", 0, [2, 4, 2, 4, 3, 5, 3, 1, 0, 0, 0, 1], 150)
    walk = clip("walking", "_walk_2x", 2, range(8), 200)
    sit = clip("sitting", "_seated", 1, [0, 0, 1, 1, 4, 5, 6, 5, 6, 4, 0, 7, 0, 0, 3, 2, 2, 3], 200)
    salute = clip("saluting", "_2x", 1, [4, 4, 5, 5, 4, 3, 2, 0, 0, 0, 0, 0, 1, 1, 0, 2, 3, 4], 150)
    # A compact contact strip with all four loops on a shared 150 ms clock.
    frames = []
    for i in range(72):
        strip = Image.new("RGBA", (672, 256))
        ticks = (i, i * 2 // 3, i * 3 // 4, i)
        for j, (sequence, tick) in enumerate(zip((talk, walk, sit, salute), ticks)):
            frame = sequence[tick % len(sequence)]
            strip.paste(frame, (168*j + (168 - frame.width)//2, 256 - frame.height))
        frames.append(strip)
    save("claude", frames, 150)


def build():
    art = {name: read(name, 5, 1 if name == "turn" else 3)
           for name in ("turn", "salute", "talk", "seat", "details")}
    art["walk"] = [sum(read("walk-" + view, 4, 2), []) for view in VIEWS]
    OUTPUT.mkdir(exist_ok=True)
    for t, suffix in SIZES:
        chairs = chair(t)
        angles = [(*upright(art, v, t), sitting(art, v, t, chairs[v])) for v in range(5)]
        for kind, columns in zip(("", "_talk", "_walk", "_seated"), zip(*angles)):
            sheet = np.hstack([np.vstack(column) for column in columns])
            path = OUTPUT / ("legionnaire" + kind + suffix + ".png")
            Image.fromarray(sheet).save(path, optimize=True)
            print(path.name, sheet.shape[1], sheet.shape[0])
    previews()


if __name__ == "__main__":
    build()
