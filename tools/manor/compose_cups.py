# SPDX-License-Identifier: AGPL-3.0-or-later
"""Draws the leather dice cup of the seated dice tables, turned from mouth down to lying on its side.

    python tools/manor/compose_cups.py

The cup is the one that stands on the manor's Liar's Dice table (compose_tables.cup), seen from a chair: a stitched
leather cone with a brass band at its foot, a folded lip and a gilt crown. Each picture is ray traced from its own
turn, so it can be lifted and laid down in the game. Writes res/dice/cup.png: FRAMES pictures side by side, each
CELL grid units square at SCALE pixels a unit, with the middle of what stands on the cloth BASE units below its middle.
The first stands mouth down; the last lies with its mouth to the right.
"""
import numpy as np
from PIL import Image

from art_tools import RES, reduce
from compose_felts import CROWN, cut, soften

CELL, BASE, SCALE, FRAMES, SUPER = 64, 13, 4, 9, 2
MOUTH, FOOT, TALL, THICK = 17.5, 13.2, 33.0, 1.5  # grid units
PITCH = np.radians(46)  # how steeply the player looks down
LEATHER, INSIDE, BRASS = np.array([139, 74, 38.]), np.array([62, 30, 18.]), np.array([196, 146, 58.])
LIGHT = np.array([-.52, -.42, .74])
LIGHT = LIGHT / np.linalg.norm(LIGHT)


def grain(shape, seed):
    """Smooth leather mottling round the cup, from -1 to 1; it joins up where the hide does."""
    n = np.random.default_rng(seed).normal(size=shape)
    n = np.tile(n, (1, 3))
    out = soften(n, 2.2)[:, shape[1]:2 * shape[1]] + 1.6 * soften(n, 7)[:, shape[1]:2 * shape[1]]
    return out / np.abs(out).max()


GRAIN = grain((128, 512), 7)
STAMP = np.asarray(cut(CROWN, 0)).astype(float)[..., 3] / 255


def surface(angle, h):
    """The leather's color and shine at `angle` round the cup and `h` of the way from the lip to the foot."""
    n = angle.size
    g = GRAIN[(h * 127).astype(int).clip(0, 127), ((angle / (2 * np.pi)) % 1 * 511).astype(int)]
    rgb = LEATHER * (1 + .22 * g)[:, None]
    shine = np.full(n, .22)
    # The lip is folded back over the outside.
    lip = h < .13
    rgb[lip] *= .72
    rgb[(h > .125) & (h < .15)] *= .5
    band = (h > .83) & (h < .925)
    rgb[band] = BRASS
    shine[band] = .9
    rgb[((h > .80) & (h < .83)) | ((h > .925) & (h < .945))] *= .5
    # Waxed thread along the lip and under the band, and up the seam.
    thread = np.array([226, 190, 132.])
    dash = (angle * 13 / np.pi) % 1 < .58
    rgb[(np.abs(h - .19) < .013) & dash] = thread
    rgb[(np.abs(h - .765) < .013) & dash] = thread
    seam = (angle - 2.35 + np.pi) % (2 * np.pi) - np.pi
    rgb[(np.abs(seam) < .035) & (h > .13) & (h < .8)] *= .45
    rgb[(np.abs(np.abs(seam) - .1) < .022) & (h > .22) & (h < .74) & ((h * 13) % 1 < .55)] = thread
    # The crown, gilt, on the side that faces the player when the cup stands.
    u, v = angle / .5 + .5, (.66 - h) / .33
    on = (u >= 0) & (u < 1) & (v >= 0) & (v < 1)
    s = np.zeros(n)
    s[on] = STAMP[(v[on] * STAMP.shape[0]).astype(int), (u[on] * STAMP.shape[1]).astype(int)]
    rgb = np.where(s[:, None] > .45, np.array([214, 164, 74.]), rgb)
    shine = np.where(s > .45, .5, shine)
    return rgb, shine


def rotation(tilt, yaw):
    """From the cup's own axes (z runs from its mouth to its foot) to the room's: laid over to the left, then swung round."""
    c, s, cy, sy = np.cos(tilt), np.sin(tilt), np.cos(yaw), np.sin(yaw)
    over = np.array([[c, 0, -s], [0, 1, 0], [s, 0, c]])
    round_ = np.array([[cy, -sy, 0], [sy, cy, 0], [0, 0, 1]])
    return round_ @ over


def cup(tilt, yaw):
    """One picture, RGBA."""
    size = CELL * SCALE * SUPER
    y, x = np.mgrid[:size, :size]
    x, y = ((x + .5) / size - .5).ravel() * CELL, (.5 - (y + .5) / size).ravel() * CELL + BASE
    turn = rotation(tilt, yaw)
    # x is right, y away from the player, z up.
    look = np.array([0, np.cos(PITCH), -np.sin(PITCH)])
    up = np.array([0, np.sin(PITCH), np.cos(PITCH)])
    # The cup rests on the cloth whatever its turn: its lowest point is at height 0, and it turns about its middle.
    ring = np.linspace(0, 2 * np.pi, 180)
    rims = np.concatenate([np.stack([r * np.cos(ring), r * np.sin(ring), np.full(180, z)], 1) for r, z in ((MOUTH, 0), (FOOT, TALL))])
    lift = -(rims @ turn.T)[:, 2].min()
    middle = turn @ np.array([0, 0, TALL * .5]) * np.array([1, 1, 0]) * (tilt / LAID)
    eye = x[:, None] * np.array([1., 0, 0]) + y[:, None] * up - look * 200 + middle - np.array([0, 0, lift])
    o, d = eye @ turn, look @ turn
    best = np.full(size * size, np.inf)
    rgb, normal, shine = np.zeros((size * size, 3)), np.zeros((size * size, 3)), np.zeros(size * size)

    def take(t, ok, color, n, gloss=0.0):
        near = ok & (t > 0) & (t < best)
        best[near] = t[near]
        rgb[near] = color[near] if np.ndim(color) == 2 else color
        normal[near] = n[near] if np.ndim(n) == 2 else n
        shine[near] = gloss[near] if np.ndim(gloss) == 1 else gloss

    def cone(r0, r1, z0, z1, inner):
        """Where the ray meets the cone between two rings, both the near side and the far one."""
        k = (r1 - r0) / (z1 - z0)
        a = d[0] ** 2 + d[1] ** 2 - (k * d[2]) ** 2
        rad = r0 + k * (o[:, 2] - z0)
        b = 2 * (o[:, 0] * d[0] + o[:, 1] * d[1] - rad * k * d[2])
        c = o[:, 0] ** 2 + o[:, 1] ** 2 - rad ** 2
        disc = b * b - 4 * a * c
        root = np.sqrt(np.maximum(disc, 0))
        for sign in (-1, 1):
            t = (-b + sign * root) / (2 * a)
            p = o + t[:, None] * d
            ok = (disc > 0) & (p[:, 2] >= z0) & (p[:, 2] <= z1)
            r = np.maximum(np.hypot(p[:, 0], p[:, 1]), 1e-6)
            n = np.stack([p[:, 0] / r, p[:, 1] / r, np.full(len(r), -k)], 1)
            n /= np.linalg.norm(n, axis=1, keepdims=True)
            if inner:
                deep = (p[:, 2] / TALL).clip(0, 1)
                take(t, ok, INSIDE * (1 - .75 * deep)[:, None], -n, .05)
            else:
                # Angle 0 is the side that faces the player when the cup stands.
                color, gloss = surface(np.arctan2(p[:, 0], -p[:, 1]), (p[:, 2] / TALL).clip(0, 1))
                take(t, ok, color, n, gloss)

    cone(MOUTH, FOOT, 0, TALL, False)
    cone(MOUTH - THICK, FOOT - THICK, 0, TALL - 2, True)
    for z, out, hole, n in ((0, MOUTH, MOUTH - THICK, -1), (TALL, FOOT, 0, 1), (TALL - 2, FOOT - THICK, 0, -1)):
        t = (z - o[:, 2]) / d[2] if abs(d[2]) > 1e-9 else np.full(len(o), np.inf)
        p = o + np.where(np.isfinite(t), t, 0)[:, None] * d
        r = np.hypot(p[:, 0], p[:, 1])
        ok = np.isfinite(t) & (r <= out) & (r >= hole)
        if z == TALL:
            # The foot: a brass ring let into the leather, and a worn middle.
            q = r / FOOT
            g = GRAIN[((p[:, 1] / FOOT * .5 + .5) * 127).astype(int).clip(0, 127), ((p[:, 0] / FOOT * .5 + .5) * 200).astype(int).clip(0, 511)]
            color = LEATHER * (1.05 + .2 * g)[:, None]
            color[q > .9] *= .7
            color[(q > .54) & (q < .75)] *= .5
            brass = (q > .58) & (q < .71)
            color[brass] = BRASS
            color[q < .54] *= .88
            take(t, ok, color, np.array([0, 0, 1.]), np.where(brass, .8, .16))
        else:
            take(t, ok, INSIDE * (1.5 if z == 0 else .3), np.array([0, 0, float(n)]), .05)

    hit = np.isfinite(best)
    n = normal @ turn.T
    lit = (n @ LIGHT).clip(0, 1)
    half = LIGHT - look
    half = half / np.linalg.norm(half)
    glint = (n @ half).clip(0, 1) ** 22 * shine
    rim = (1 - np.abs(n @ look)) ** 3
    color = rgb * (.42 + .82 * lit)[:, None] * (1 - .35 * rim)[:, None] + np.array([255, 214, 150.]) * (glint * .55)[:, None]
    out = np.dstack([color.reshape(size, size, 3).clip(0, 255), np.where(hit, 255, 0).reshape(size, size)])
    return Image.fromarray(out.round().astype(np.uint8), "RGBA")


# Lying down, the cup rests along its side, so its foot is lower than the middle of its mouth; its mouth turns a little to the player.
LAID, SWUNG = np.radians(90) + np.arctan((MOUTH - FOOT) / TALL), np.radians(-34)


def main():
    sheet = Image.new("RGBA", (CELL * SCALE * FRAMES, CELL * SCALE))
    for i in range(FRAMES):
        k = i / (FRAMES - 1)
        im = reduce(cup(LAID * k, SWUNG * k), CELL * SCALE, CELL * SCALE)
        sheet.paste(im, (i * CELL * SCALE, 0))
    a = np.asarray(sheet).copy()
    a[..., 3] = np.where(a[..., 3] >= 128, 255, 0)
    a[a[..., 3] == 0] = 0
    out = RES / "dice" / "cup.png"
    Image.fromarray(a, "RGBA").save(out, optimize=True)
    print(out, sheet.size)


if __name__ == "__main__":
    main()
