# SPDX-License-Identifier: AGPL-3.0-or-later
"""A white kid-leather dress glove cut around the base hand: blunt boxed fingers, outside seams with stitches, three raised
points, a set-in thumb and a loose wrist with a buttoned vent.

The folds, seams, stitches and grain are painted as height maps on the hand's UV map. The heights move the real surface.
Part of the folds only shows where a pose squeezes or stretches the leather, which settle() measures.
"""
import math

import bmesh
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

from canvas import Canvas, normals, ramp, unit
from kit import MM, smooth

SIZE = 4096  # texels along a side of the maps
HEM = 19.6  # the glove's edge in the base hand's z, millimeters. The shirt cuff starts at 20.7.
VENT = 0., -11., .4  # the slit on the inner wrist: x, the z where it ends, and half its width at the hem
PITCH = 2.4  # one stitch and its gap
WEB = dict(thumb=57, index=27, middle=29, ring=25, pinky=20)  # where each finger leaves the palm, along its bones
CROTCH = 50., -74.  # x and z between the thumb and the index finger
POINTS = (((20.5, -93), (17.5, -62), (12.5, -27)), ((-.5, -96), (-1, -60), (-2, -25)), ((-20.5, -92), (-18.5, -60), (-15.5, -28)))


def bell(x, w):
    return np.exp(-(x / w) ** 2)


class Finger:
    """A smooth line through a finger's joints. Points become the length along it, and offsets to the thumb side and the palm side."""

    def __init__(self, name, joints):
        self.name = name
        p = [tuple(j / MM) for j in joints]
        line = np.array(smooth(p, 16))
        first, last = unit(line[1] - line[0]), unit(line[-1] - line[-2])
        line = np.concatenate((line[0] - first * np.arange(30, 0, -1.5)[:, None], line, line[-1] + last * np.arange(1.5, 24, 1.5)[:, None]))
        # No bend may be tighter than the finger is thick.
        for _ in range(16):
            line[1:-1] += (line[:-2] + line[2:] - 2 * line[1:-1]) / 4
        step = np.linalg.norm(np.diff(line, axis=0), axis=1)
        self.line, self.run = line, np.concatenate(([0], np.cumsum(step))) - 30
        self.ahead = unit(np.gradient(line, axis=0))
        palm = np.array((-.55, .80, -.25) if name == "thumb" else (0, 1, 0))
        self.palm = unit(palm - self.ahead * (self.ahead @ palm)[:, None])
        self.side = np.cross(self.ahead, self.palm)
        self.joints = [self.run[np.linalg.norm(line - j, axis=1).argmin()] for j in np.array(p)]

    def place(self, points):
        k = np.concatenate([np.linalg.norm(points[i:i + 9000, None] - self.line[None], axis=2).argmin(1) for i in range(0, len(points), 9000)])
        off = points - self.line[k]
        t = (off * self.ahead[k]).sum(1)
        off = off - self.ahead[k] * t[:, None]
        return self.run[k] + t, (off * self.side[k]).sum(1), (off * self.palm[k]).sum(1), np.linalg.norm(off, axis=1)

    def at(self, s, a=0., b=0.):
        def mix(v):
            return np.stack([np.interp(s, self.run, v[:, i]) for i in range(3)], -1)
        return mix(self.line) + mix(self.side) * np.expand_dims(a, -1) + mix(self.palm) * np.expand_dims(b, -1)

    def measure(self, s, a, b):
        """Smooth half widths and middles of the finger's sections, in both directions."""
        end = s.max()
        self.tip, self.web = end + 1.2, WEB[self.name]
        at = np.arange(self.web + 1, end - 8, 2.)
        rows = []
        for q in at:
            near = np.abs(s - q) < 2.6
            rows.append((a[near].min(), a[near].max(), b[near].min(), b[near].max()))
        rows = np.array(rows)
        fit = [np.polynomial.Polynomial.fit(at, v, 4) for v in ((rows[:, 1] + rows[:, 0]) / 2, (rows[:, 1] - rows[:, 0]) / 2, (rows[:, 3] + rows[:, 2]) / 2, (rows[:, 3] - rows[:, 2]) / 2)]
        self.section = lambda q: [f(np.clip(q, at[0], at[-1])) for f in fit]


def trim(base):
    """The part of the base hand a short glove covers, level at the hem and finely subdivided."""
    b = bmesh.new()
    b.from_mesh(base)
    bmesh.ops.delete(b, geom=[f for f in b.faces if f.calc_center_median().z > .016], context="FACES")
    for e in b.edges:
        if e.is_boundary:
            for v in e.verts:
                v.co.z = HEM * MM
    mesh = bpy.data.meshes.new("Trimmed hand")
    b.to_mesh(mesh)
    b.free()
    o = bpy.data.objects.new("Trimmed hand", mesh)
    bpy.context.scene.collection.objects.link(o)
    m = o.modifiers.new("Fine", "SUBSURF")
    m.levels = 2
    bpy.context.view_layer.update()
    fine = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    points, quads, uv = np.empty(len(fine.vertices) * 3), np.empty(len(fine.loops), np.int32), np.empty(len(fine.loops) * 2)
    fine.vertices.foreach_get("co", points)
    fine.loops.foreach_get("vertex_index", quads)
    fine.uv_layers[0].data.foreach_get("uv", uv)
    for m in (mesh, fine):
        bpy.data.meshes.remove(m)
    return points.reshape(-1, 3) / MM, quads.reshape(-1, 4), uv.reshape(-1, 4, 2)


class Hand:
    """The glove's rest shape and everything the pattern needs to know about each vertex."""

    def __init__(self, base, spots):
        points, self.quads, self.uv = trim(base)
        self.fingers = {n: Finger(n, [Vector(j) for j in js]) for n, js in spots.items()}
        self.places = {n: f.place(points) for n, f in self.fingers.items()}
        far = np.stack([p[3] for p in self.places.values()])
        nearest = far.argmin(0)
        self.owns = {n: (nearest == i) & (self.places[n][0] > WEB[n] - 14) for i, n in enumerate(self.fingers)}
        self.points = self.shape(points)
        self.places = {n: f.place(self.points) for n, f in self.fingers.items()}
        self.tree = BVHTree.FromPolygons(self.points.tolist(), self.quads.tolist())

    def shape(self, p):
        """Boxes the fingers, blunts their tips and lets the leather stand off the skin, most at the wrist."""
        p = p.copy()
        for n, f in self.fingers.items():
            own = self.owns[n]
            s, a, b, _ = (v[own] for v in self.places[n])
            f.measure(s, a, b)
            am, aw, bm, bw = f.section(s)
            cap, power = 10.5, 2.35
            start = f.tip - 1.2 - cap
            u = np.clip((s - start) / cap, 0, None)
            x, y = (a - am) / aw, (b - bm) / bw
            box = (np.abs(x) ** power + np.abs(y) ** power + u ** power) ** (1 / power)
            grow = .35 * np.sqrt(x * x + y * y + u * u) / box + .65 / box
            put = ramp(s, f.web - 6, f.web + 9)
            grow = 1 + (grow - 1) * put
            slim = 1 - .09 * ramp(s, f.tip - 24, f.tip - 6)
            aw, bw = aw * slim, bw * slim
            p[own] = f.at(np.minimum(s, start) + u * grow * (cap + 1.2 * put), am + x * grow * aw, bm + y * grow * bw)
        for _ in range(2):
            p = p + .5 * self.lap(p) * ramp(np.linalg.norm(self.lap(p), axis=1), 0, .3)[:, None]
        z = p[:, 2]
        loose = .55 + 1.5 * ramp(z, -38, -14) + .5 * ramp(z, 0, HEM)
        rim = z > HEM - .01
        p = p + normals(p, self.quads) * loose[:, None]
        p[rim, 2] = HEM
        return p

    def pinch(self, center, way, inner=8.3):
        """The rest shape with a waist in the thumb where a ring sits, and slight swells beside it."""
        off = self.points - center
        along = off @ way
        off = off - along[:, None] * way
        far = np.linalg.norm(off, axis=1)
        own = self.owns["thumb"] & (np.abs(along) < 14)
        size = far + (np.minimum(far, inner) - far) * np.exp(-(along / 2.6) ** 4) + .15 * np.exp(-((np.abs(along) - 5) / 1.8) ** 2)
        return self.points + off * (own * (size / np.maximum(far, 1) - 1))[:, None]

    def lap(self, v):
        """The step from every vertex to the middle of its neighbors."""
        if not hasattr(self, "edges"):
            e = np.concatenate([self.quads[:, [i, (i + 1) % 4]] for i in range(4)])
            self.edges = np.unique(np.sort(e, 1), axis=0)
            self.count = np.bincount(self.edges.ravel(), minlength=len(v)).astype(float)
        i, j = self.edges.T
        flat = v.reshape(len(v), -1)
        out = np.stack([np.bincount(i, c[j], len(v)) + np.bincount(j, c[i], len(v)) for c in flat.T], 1) / self.count[:, None]
        return out.reshape(v.shape) - v

    def weights(self):
        """How much every bone moves every vertex."""
        p, z = self.points, self.points[:, 2]
        names = [n for n in self.fingers if n != "thumb"]
        close = np.stack([self.places[n][3] for n in names]) ** -6.
        close /= close.sum(0)
        s, a, b, away = self.places["thumb"]
        away = np.where(s < 0, np.hypot(away, s), away)
        spine = np.maximum(2, np.linalg.norm(p - np.stack([np.ones(len(p)), np.full(len(p), -3.), np.clip(z, -85, -6)], 1), axis=1) - 20)
        beside = np.min([self.places[n][3] for n in names], axis=0)
        thumb = away ** -4. / (away ** -4. + spine ** -4. + beside ** -4.) * ramp(s, -8, 16)
        out = {"forearm": (1 - thumb) * ramp(z, -21, 7)}
        rest = 1 - thumb - out["forearm"]
        out["palm"] = np.zeros(len(p))
        for n, f in self.fingers.items():
            s, a, b, _ = self.places[n]
            one, two, three = f.joints[:3]
            late = 5 * np.clip(b / 9, -1, 1)
            first = 1. if n == "thumb" else ramp(s, one - 11 + late, one + 12 + late)
            second, third = ramp(s, two - 6.5, two + 6.5), ramp(s, three - 5.5, three + 5.5)
            share = thumb if n == "thumb" else rest * close[names.index(n)]
            out["palm"] += share * (1 - first)
            out[n + "1"], out[n + "2"], out[n + "3"] = share * first * (1 - second), share * first * second * (1 - third), share * first * second * third
        w = np.stack(list(out.values()), 1)
        for _ in range(8):
            w = w + .5 * self.lap(w)
        w[w < .004] = 0
        return dict(zip(out, (w / w.sum(1, keepdims=True)).T))

    def snap(self, line, step=.7, soft=0):
        """Lays a line on the leather with even steps, rounding its bends first if soft."""
        line = np.array(line, float)
        for _ in range(soft):
            line[1:-1] += (line[:-2] + line[2:] - 2 * line[1:-1]) / 4
        for _ in range(2):
            line = np.array([self.tree.find_nearest(p)[0] for p in line])
            run = np.concatenate(([0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))))
            at = np.linspace(0, run[-1], max(4, int(run[-1] / step)))
            line = np.stack([np.interp(at, run, line[:, i]) for i in range(3)], 1)
        return line

    def near(self, *point):
        return np.array(self.tree.find_nearest(Vector(point))[0])

    def drop(self, x, z, palm):
        """The leather's surface at x and z, on the palm or the back."""
        way = 1 if palm else -1
        hit = self.tree.ray_cast(Vector((x, way * 120, z)), Vector((0, -way, 0)))[0]
        return np.array(hit) if hit else self.near(x, way * 10, z)


def curve(points, n=10):
    return np.array(smooth([tuple(p) for p in points], n))


def edge(finger, side, face, start):
    """One long corner of a finger, from the web nearly to the tip. Side is 1 toward the thumb, face is 1 on the palm and -1 on the back."""
    s = np.arange(start, finger.tip - 7, 2.5)
    am, aw, bm, bw = finger.section(s)
    # The strips between the fingers end in a point near the tip.
    slim = 1 - .55 * ramp(s, finger.tip - 26, finger.tip - 8) if face > 0 else 1
    return list(finger.at(s, am + side * aw * .97, bm + face * bw * .52 * slim))


def over(finger, first=.45, last=.45):
    """Over the blunt end of a finger, from the thumb side to the other. First and last are how far toward the back it starts and stops."""
    am, aw, bm, bw = (float(v) for v in finger.section(finger.tip))
    return [finger.at(np.array(finger.tip - d), am + x * aw, bm - bw * y) for x, y, d in
            ((.97, first, 4.5), (.86, .08 + first * .5, 1.2), (.5, .18, -.5), (0, .16, -.6), (-.5, .18, -.5), (-.86, .08 + last * .5, 1.2), (-.97, last, 4.5))]


def pattern(hand):
    """The lines of the seams, and those of the three points."""
    f = hand.fingers
    index, middle, ring, pinky = row = [f[n] for n in ("index", "middle", "ring", "pinky")]
    crotch = hand.near(CROTCH[0] + 1, 14, CROTCH[1] + 3)

    def fork(a, b, palm):
        p = (a.at(np.array(a.web - 3.)) + b.at(np.array(b.web - 3.))) / 2
        return hand.drop(p[0], p[2] + 5, palm)
    # On the back one seam rounds every fingertip and dips into the forks, from the crotch of the thumb to the hem.
    line = [crotch, hand.near(46, 5, -84)] + edge(index, 1, -.1, 27)
    for a, b in zip(row, row[1:]):
        line += over(a, .05 if a is index else .45) + edge(a, -1, -1, a.web + 5)[::-1] + [fork(a, b, False)] + edge(b, 1, -1, b.web + 5)
    line += over(pinky, last=.05) + edge(pinky, -1, -.1, pinky.web + 5)[::-1]
    line += [hand.near(*p) for p in ((-48, 6, -96), (-45, 6, -80), (-42, 5, -60), (-38, 4, -40), (-34, 3, -20), (-32, 2, 0), (-31, 1, HEM - 1))]
    lines = [(line, 30)]
    # On the palm a seam runs down one finger, through the fork and up the next.
    for a, b in zip(row, row[1:]):
        lines.append((edge(a, -1, 1, a.web + 5)[::-1] + [fork(a, b, True)] + edge(b, 1, 1, b.web + 5), 30))
    # The set-in thumb: round its base over the back and in a deep curve through the palm, then up its inner side and over the tip.
    base = hand.near(36, 12, -9)
    lines.append(([crotch] + [hand.drop(*p, False) for p in ((45, -62), (41, -46), (37.5, -30), (34.5, -18))] + [base]
                  + [hand.drop(*p, True) for p in ((25, -5), (15.5, -14), (9.5, -28), (8, -42), (12, -56), (23, -67), (37, -73))] + [crotch], 140))
    thumb = f["thumb"]
    lines.append(([crotch] + edge(thumb, -1, -.1, thumb.web - 1) + over(thumb, .05, .05)[::-1], 90))
    return [hand.snap(curve(line), soft=soft) for line, soft in lines], [hand.snap(curve([hand.drop(*p, False) for p in line])) for line in POINTS]


class Relief:
    """The painted layers, one value per texel. Heights are millimeters above the plain leather."""

    def __init__(self, canvas):
        n = len(canvas.texels)
        self.canvas = canvas
        self.fold, self.squeeze, self.stretch, self.raised, self.fine, self.thread, self.dark = (np.zeros(n, np.float32) for _ in range(7))
        self.open, self.calm = np.ones(n, np.float32), np.ones(n, np.float32)  # calm is how much of the folds is left

    def raise_(self, k, height):
        """Where two sewn lines meet, the stronger one shows."""
        self.raised[k] = np.where(np.abs(height) > np.abs(self.raised[k]), height, self.raised[k])

    def shade(self, k, amount):
        self.dark[k] = np.maximum(self.dark[k], amount)

    def seam(self, line, first=3, last=3, flat=0, high=.72, wide=.58, offset=1.2):
        """Two edges sewn together outside: a crisp lip in a slight ditch, with running stitches along one foot. It fades in and out over its first and last
        millimeters, and lies flat for as long as flat says."""
        k, d, l, total = self.canvas.along(line, 9.)
        far, ends = np.abs(d), ramp(l, 0, first) * ramp(total - l, 0, last)
        self.calm[k] = np.minimum(self.calm[k], 1 - .8 * ends * ramp(far, 9, 1.5))
        ditch = .32 + .08 * np.cos(2 * np.pi * l / PITCH)
        high = high * ramp(l, flat, flat * 2.4) if flat else high
        self.raise_(k, ends * (high * np.exp(-(far / wide) ** 4) - ditch * bell(far - offset - .1, .55) + .16 * bell(far - 3.2, 1.1)))
        self.stitch(k, d - offset, l, ends)
        self.fine[k] -= .12 * bell(far, .16) * ends
        self.shade(k, ends * (.55 * bell(far - offset + .25, .42) + .35 * bell(far, .16)))

    def cord(self, line, high=2.0, wide=1.0, offset=1.7):
        """A raised point: a pinched tuck of leather that tapers at both ends, sewn along its feet."""
        k, d, l, total = self.canvas.along(line, 6.)
        far, rise = np.abs(d), ramp(l, 0, 9) * ramp(total - l, 0, 13)
        self.raise_(k, rise * (high * np.exp(-(far / wide / (.62 + .38 * rise)) ** 2.7) - .42 * bell(far - offset, .7) + .2 * bell(far - 3.6, 1.3)))
        self.stitch(k, far - offset, l, ramp(l, 1, 4) * ramp(total - l, 1, 4))
        self.shade(k, .6 * rise * bell(far - offset + .2, .55))

    def stitch(self, k, d, l, ends):
        """Short threads that dip into the leather at both ends. D is the distance to the row, l the length along it."""
        half = .3 * PITCH
        past = np.abs((l / PITCH) % 1 - .5) * PITCH - half
        body = ramp(np.hypot(np.maximum(past + .25, 0), d), .32, .17) * ends
        hole = bell(np.hypot(past - .2, d), .27) * ends
        self.fine[k] += body * .22 - hole * .20
        self.thread[k] = np.maximum(self.thread[k], body)
        self.shade(k, hole * .35)

    def crease(self, line, layers, deep, wide, lean):
        """A single fold along a line, tapering to both ends. Layers are (array, share of the depth)."""
        k, d, l, total = self.canvas.along(line, wide * 7)
        h = valley(d, deep * np.clip(1 - (2 * l / total - 1) ** 2, 0, 1) ** .7, wide, lean)
        for layer, share in layers:
            layer[k] += h * share

    def folds(self, layers, k, u, v, strokes, mask=1., around=None):
        """A family of valleys in a flat chart (u across, v along). Each is u0, v0, half length, depth, width, lean, slope, bow and wave.
        Layers are (array, share of the depth). Around is the length at which u closes on itself."""
        low, high = np.zeros(len(k), np.float32), np.zeros(len(k), np.float32)
        order = np.argsort(v)
        ranked = v[order]
        for u0, v0, half, deep, wide, lean, slope, bow, wave in strokes:
            reach = 7 * wide + abs(bow) + abs(slope) * half + 1
            i = order[slice(*np.searchsorted(ranked, (v0 - reach, v0 + reach)))]
            t = u[i] - u0
            if around:
                t = (t + around / 2) % around - around / 2
            t = t / half
            inside = np.abs(t) < 1
            i, t = i[inside], t[inside]
            c = v0 + slope * half * t + bow * t * t + wave * np.sin(3.7 * t + 5 * v0)
            tilt = (slope * half + 2 * bow * t + 3.7 * wave * np.cos(3.7 * t + 5 * v0)) / half
            d = (v[i] - c) / np.sqrt(1 + tilt * tilt)
            h = valley(d, deep * (1 - t * t) ** .7, wide, lean)
            low[i], high[i] = np.minimum(low[i], h), np.maximum(high[i], h)
        for layer, share in layers:
            layer[k] += (low + high) * mask * share


def valley(d, deep, wide, lean):
    """A sharp cleft between two rounded swells. Lean makes one side steep and the other a slow roll."""
    w = np.where(d > 0, wide * lean, wide / lean)
    r = np.abs(d) / w
    return deep * (.62 * bell(r - 2.5, 1.35) - np.exp(-r * 1.15))


def bunch(relief, rng):
    """The loose wrist: long slanting folds round a cylinder. U runs round it from the middle of the palm side."""
    c = relief.canvas
    k = c.pick((c.centers[:, 2] > -52) & (np.abs(c.centers[:, 0]) < 60))
    x, y, z = c.read(c.points, k).T
    round_ = 27.
    vent = ramp(np.abs(x - VENT[0]), 7.5, 3.5) * ramp(z, VENT[1] - 9, VENT[1] - 2) * (y > 0)
    strokes = []
    for row, v in enumerate(np.arange(8.3, -37, -4.7)):
        weak = 1 - .6 * ramp(-v, 14, 37)
        for part in (-57, 0, 57):
            u = part + rng.normal(0, 13) + (row % 2) * 24
            strokes.append((u, v + rng.normal(0, .9), rng.uniform(24, 50), rng.choice((.75, 1.2, 1.7)) * rng.uniform(.85, 1.15) * weak, rng.uniform(1., 1.55), rng.choice((.65, 1.5)),
                            rng.normal(.09 * math.cos(u / round_ + .5), .04), rng.normal(0, 1.8), rng.uniform(.3, .9)))
    relief.folds(((relief.fold, 1.25), (relief.squeeze, 1.)), k, np.arctan2(x - 1, y) * round_, z, strokes, ramp(z, HEM - 3.2, HEM - 7) * (1 - vent), around=2 * np.pi * round_)


def wrinkle(hand, name, relief, rng):
    """One finger: creases at the joints, slack between them and gathers at the tip. U runs round the finger, v along it."""
    c, f, near = relief.canvas, hand.fingers[name], rng.normal
    reach = hand.places[name][0][c.quads].mean(1)
    k = c.pick(hand.owns[name][c.quads].all(1) & (reach > f.web - 12))
    s, a, b = (c.read(v, k) for v in hand.places[name][:3])
    am, aw, bm, bw = f.section(s)
    half = np.pi * 9.5
    front = np.arctan2((a - am) / aw, (b - bm) / bw) * 9.5
    back = np.where(front > 0, front - half, front + half)
    fade = ramp(s, f.web - 10, f.web + 1)
    inner, outer, pull = [], [], []
    for joint, wide, much in ((f.joints[1], 1., 1.), (f.joints[2], .8, .85)):
        for off in (-6.4, -3.3, 0., 3.2, 6.2):
            inner.append((near(0, 1.2), joint + near(off, .35) * wide, rng.uniform(12, 16), (1.45 - .13 * abs(off)) * much, .72, rng.choice((.8, 1.2)), near(0, .05), -.5 * off, .3))
        for off in (-5.2, -2.5, .2, 2.8, 5.4):
            outer.append((near(0, 1), joint + near(off, .3) * wide, rng.uniform(5.5, 8.5), .42 - .03 * abs(off), .62, 1., near(0, .06), .28 * off, .25))
        for side in (-5.2, -1.6, 2., 5.6):
            pull.append((near(joint, 2), near(side, .5), rng.uniform(7, 12), .20, .95, 1., near(0, .06), near(0, .6), .2))
    relief.folds(((relief.fold, .22), (relief.squeeze, 1)), k, front, s, inner, fade)
    # Stretched knuckles pull smooth, but for faint lines along the finger.
    relief.folds(((relief.fold, 1), (relief.squeeze, 1.6), (relief.stretch, -.8)), k, back, s, outer, fade)
    relief.folds(((relief.stretch, 1),), k, s, back, pull, fade)
    for u in (front, back):
        slack = [(near(0, 4), near(v, 1.4), rng.uniform(7, 13), rng.choice((.3, .55, .8)), rng.uniform(1., 1.5), rng.choice((.7, 1.4)), near(0, .12), near(0, 1.6), .3)
                 for low, high in ((f.web - 2, f.joints[1] - 6), (f.joints[1] + 9, f.joints[2] - 4), (f.joints[2] + 7, f.tip - 14)) for v in np.arange(low, high, 5.4)]
        relief.folds(((relief.fold, 1),), k, u, s, slack, fade)
    relief.folds(((relief.fold, 1),), k, s, front, [(f.tip - 6.5, v, rng.uniform(3, 6.5), rng.uniform(0, .16), .7, 1., near(0, .2), 0., .1) for v in rng.uniform(-26, 26, 6)], fade)


def rays(relief, rng):
    """Folds that spread from the crotch of the thumb, on the back and into the palm."""
    c = relief.canvas
    x, z = c.centers[:, 0] - CROTCH[0], c.centers[:, 2] - CROTCH[1]
    k = c.pick((np.hypot(x, z) < 50) & (z < 60) & (x < 12) & (x > -50))
    p, facing = c.read(c.points, k), c.read(c.normals, k)[:, 1]
    x, z = p[:, 0] - CROTCH[0], p[:, 2] - CROTCH[1]
    r, angle = np.hypot(x, z), np.degrees(np.arctan2(z, x)) % 360
    for face, turns in ((-1, (108, 125, 143, 162, 180)), (1, (102, 121, 139, 157, 178))):
        low, high, swirl = np.zeros(len(k), np.float32), np.zeros(len(k), np.float32), rng.choice((-6, 6))
        for turn in turns:
            start, half = rng.uniform(5, 13), rng.uniform(9, 15)
            off = angle - rng.normal(turn, 2) - swirl * (r / 25) ** 2
            deep = rng.uniform(.45, .85) * np.clip(1 - ((r - start - half) / half) ** 2, 0, 1) ** .7 * (np.abs(off) < 60)
            h = valley(np.sin(np.radians(off)) * r, deep, rng.uniform(.8, 1.3), rng.choice((.7, 1.4)))
            low, high = np.minimum(low, h), np.maximum(high, h)
        h = (low + high) * ramp(facing * face, .05, .4)
        relief.fold[k] += h * .8
        relief.squeeze[k] += h * 1.2


def creases(hand, relief, rng):
    """Lines the palm folds on and slack over its heel, then soft drags on the back. Points are x and z."""
    for line, deep, wide in ((((34, -87), (14, -90), (-6, -85), (-26, -77)), 1.3, 1.5), (((24, -76), (10, -73), (-8, -63), (-24, -51)), 1.0, 1.7), (((22, -78), (8, -70), (0, -54), (1, -36)), 1.2, 1.4),
                             (((16, -101), (2, -102), (-12, -99)), .8, 1.3), (((-10, -46), (-22, -42), (-34, -43)), .8, 1.3), (((4, -24), (-10, -30), (-28, -30)), .9, 1.2), (((-4, -36), (-16, -37), (-30, -34)), .7, 1.2)):
        relief.crease(hand.snap(curve([hand.drop(*p, True) for p in line])), ((relief.fold, .22), (relief.squeeze, 1)), deep, wide, rng.choice((.75, 1.3)))
    for line in (((21, -103), (16, -92), (7, -80)), ((-19, -102), (-13, -91), (-9, -78)), ((22, -99), (30, -84), (33, -70)), ((8, -78), (5, -60), (7, -44)),
                 ((-9, -76), (-12, -58), (-8, -40)), ((-27, -78), (-29, -60), (-24, -42)), ((26, -64), (22, -50), (24, -36))):
        relief.crease(hand.snap(curve([hand.drop(*p, False) for p in line])), ((relief.fold, 1),), .32, 1.5, rng.choice((.7, 1.4)))


def hem(relief):
    """The turned edge with its row of stitches."""
    c = relief.canvas
    k = c.pick(c.centers[:, 2] > HEM - 8)
    x, y, z = c.read(c.points, k).T
    d, l = HEM - z, np.arctan2(x - 1, y) * 31
    turned = .42 * ramp(d, 4.5, 3.9) + .05 * np.cos(2 * np.pi * l / PITCH) * ramp(d, 4.2, 3.4)
    relief.raised[k] = np.where(d < 4.6, turned, relief.raised[k] - .22 * bell(d - 5, .5))
    relief.stitch(k, d - 3.1, l, 1.)
    relief.shade(k, .7 * bell(d - 4.75, .35))


def vent(relief):
    """The slit on the inner wrist: an opening that shows the skin, with a bound and stitched edge."""
    c = relief.canvas
    k = c.pick((c.centers[:, 2] > VENT[1] - 8) & (np.abs(c.centers[:, 0] - VENT[0]) < 9) & (c.centers[:, 1] > 0))
    x, _, z = c.read(c.points, k).T
    x = np.abs(x - VENT[0])
    slit = VENT[2] * np.sqrt(np.clip((z - VENT[1]) / (HEM - VENT[1]), 0, 1))
    d = np.hypot(np.maximum(x - slit, 0), np.minimum(z - VENT[1], 0))
    relief.raised[k] = np.where(d < 2.6, .5 * ramp(d, 2.6, 2.0) - .75 * ramp(d, .7, 0), relief.raised[k])
    relief.stitch(k, d - 1.7, z, 1.)
    relief.shade(k, .8 * ramp(d, .5, 0) + .6 * bell(d - 2.8, .35))
    relief.open[k] = ramp(x - slit + np.maximum(VENT[1] + .5 - z, 0) * 3, -.05, .12)


def grain(relief, rng):
    """The skin's own surface: pebbles finer than a stitch, and slow swells."""
    c = relief.canvas
    p = c.read(c.points, np.arange(len(c.texels)))

    def waves(short, long):
        return sum(np.sin(p @ unit(rng.normal(size=3)).astype(np.float32) * np.float32(2 * np.pi / rng.uniform(short, long)) + np.float32(rng.uniform(0, 7))) for _ in range(16))
    slow = waves(9, 30)
    # Lines of two wave fields cross and close into small pebbles.
    fine = np.minimum(np.minimum(np.abs(waves(.5, .95)), np.abs(waves(.5, .95))) / 1.5, 1) ** .6
    relief.fine += (fine - .7) * .034 * (1 - relief.thread) * (1 + .09 * slow)
    relief.fold += slow * .07
    relief.dark = np.maximum(relief.dark, (1 - fine) * .07)


def paint(hand):
    """Both images: the relief that moves the surface, and the fine detail for shading."""
    c = Canvas(hand.points, hand.quads, hand.uv, SIZE)
    rng = np.random.default_rng(1925)
    r = Relief(c)
    bunch(r, rng)
    for name in hand.fingers:
        wrinkle(hand, name, r, rng)
    rays(r, rng)
    creases(hand, r, rng)
    grain(r, rng)
    seams, points = pattern(hand)
    # The seams that meet in the crotch of the thumb sink into it, and the thumb's own fades at its tip.
    for line, ends in zip(seams, [(16, 3, 17)] + [(3, 3)] * (len(seams) - 3) + [(16, 16), (16, 26)]):
        r.seam(line, *ends)
    for line in points:
        r.cord(line)
    hem(r)
    vent(r)
    # Folds flatten where the leather is sewn.
    calm = np.minimum(r.calm, 1 - .75 * np.clip(np.abs(r.raised) / .5, 0, 1))
    c.image("Glove relief", (r.fold * calm + r.raised, r.squeeze * calm, r.stretch * calm), shrink=2, precise=True)
    c.image("Glove detail", (np.clip(r.fine + .5, 0, 1), np.clip(r.thread, 0, 1), np.clip(r.dark, 0, 1), r.open), plain=(.5, 0, 0, 1))


def leather():
    """Ivory kid leather: warm valleys, darker threads, a soft sheen, and light through the open vent."""
    m = bpy.data.materials.new("Ivory glove")
    m.use_nodes = True
    t = m.node_tree
    link = t.links.new
    p = next(n for n in t.nodes if n.type == "BSDF_PRINCIPLED")
    end = next(n for n in t.nodes if n.type == "OUTPUT_MATERIAL")

    def math_(op, a, b=0., c=0., clamp=False):
        n = t.nodes.new("ShaderNodeMath")
        n.operation, n.use_clamp = op, clamp
        for i, v in enumerate((a, b, c)):
            if isinstance(v, (int, float)):
                n.inputs[i].default_value = v
            else:
                link(v, n.inputs[i])
        return n.outputs[0]

    def picture(name):
        n = t.nodes.new("ShaderNodeTexImage")
        n.name, n.interpolation = name, "Cubic"
        s = t.nodes.new("ShaderNodeSeparateColor")
        link(n.outputs["Color"], s.inputs[0])
        return [*s.outputs, n.outputs["Alpha"]]

    def attribute(name):
        n = t.nodes.new("ShaderNodeAttribute")
        n.attribute_name = name
        return n.outputs["Fac"]

    def mix(a, b, k):
        n = t.nodes.new("ShaderNodeMix")
        n.data_type = "RGBA"
        link(k, n.inputs[0])
        for i, v in ((6, a), (7, b)):
            if isinstance(v, tuple):
                n.inputs[i].default_value = (*v, 1)
            else:
                link(v, n.inputs[i])
        return n.outputs[2]
    still, squeeze, stretch, _ = picture("Glove relief")
    fine, thread, dark, opened = picture("Glove detail")
    height = math_("MULTIPLY_ADD", squeeze, attribute("squeeze"), math_("MULTIPLY_ADD", stretch, attribute("stretch"), still))
    valley_ = math_("MULTIPLY_ADD", height, -.8, -.12, clamp=True)
    where = t.nodes.new("ShaderNodeTexCoord").outputs["Generated"]
    cloud = t.nodes.new("ShaderNodeTexNoise")
    cloud.inputs["Scale"].default_value, cloud.inputs["Detail"].default_value = 7., 4.
    link(where, cloud.inputs["Vector"])
    color = mix((.80, .735, .63), (.765, .69, .575), cloud.outputs["Fac"])
    color = mix(color, (.46, .345, .24), math_("MULTIPLY_ADD", dark, .72, math_("MULTIPLY", valley_, .6), clamp=True))
    link(mix(color, (.50, .41, .30), thread), p.inputs["Base Color"])
    rough = math_("MULTIPLY_ADD", valley_, .16, math_("MULTIPLY_ADD", cloud.outputs["Fac"], .10, .37))
    link(math_("MULTIPLY_ADD", thread, .2, rough), p.inputs["Roughness"])
    p.inputs["Sheen Weight"].default_value, p.inputs["Sheen Roughness"].default_value = .06, .4
    p.inputs["Specular IOR Level"].default_value = .22  # or the edge light glints blue along the seams
    bump = t.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value, bump.inputs["Distance"].default_value = 1., MM
    link(fine, bump.inputs["Height"])
    link(bump.outputs["Normal"], p.inputs["Normal"])
    clear, both = t.nodes.new("ShaderNodeBsdfTransparent"), t.nodes.new("ShaderNodeMixShader")
    link(opened, both.inputs[0])
    link(clear.outputs[0], both.inputs[1])
    link(p.outputs[0], both.inputs[2])
    link(both.outputs[0], end.inputs["Surface"])
    return m


def lift():
    """Geometry nodes that push the surface out by the painted heights and the pose's squeeze and stretch."""
    g = bpy.data.node_groups.get("Glove relief")
    if g:
        return g
    g = bpy.data.node_groups.new("Glove relief", "GeometryNodeTree")
    g.interface.new_socket("Geometry", in_out="INPUT", socket_type="NodeSocketGeometry")
    g.interface.new_socket("Geometry", in_out="OUTPUT", socket_type="NodeSocketGeometry")
    link = g.links.new

    def node(kind, **props):
        n = g.nodes.new(kind)
        for k, v in props.items():
            setattr(n, k, v)
        return n

    def named(name, kind):
        n = node("GeometryNodeInputNamedAttribute", data_type=kind)
        n.inputs["Name"].default_value = name
        return n.outputs["Attribute"]
    image = node("GeometryNodeImageTexture", interpolation="Cubic", extension="EXTEND")
    image.inputs["Image"].default_value = bpy.data.images["Glove relief"]
    link(named("UVMap", "FLOAT_VECTOR"), image.inputs["Vector"])
    split = node("FunctionNodeSeparateColor")
    link(image.outputs["Color"], split.inputs[0])
    height = split.outputs[0]
    for i, name in ((1, "squeeze"), (2, "stretch")):
        n = node("ShaderNodeMath", operation="MULTIPLY_ADD")
        link(split.outputs[i], n.inputs[0])
        link(named(name, "FLOAT"), n.inputs[1])
        link(height, n.inputs[2])
        height = n.outputs[0]
    # Heights are read at face corners, so the two sides of a cut in the unwrap agree.
    corner = node("GeometryNodeFieldOnDomain", data_type="FLOAT", domain="CORNER")
    link(height, corner.inputs[0])
    push = node("ShaderNodeVectorMath", operation="SCALE")
    link(node("GeometryNodeInputNormal").outputs[0], push.inputs[0])
    size = node("ShaderNodeMath", operation="MULTIPLY")
    size.inputs[1].default_value = MM
    link(corner.outputs[0], size.inputs[0])
    link(size.outputs[0], push.inputs["Scale"])
    move = node("GeometryNodeSetPosition")
    link(node("NodeGroupInput").outputs[0], move.inputs["Geometry"])
    link(push.outputs[0], move.inputs["Offset"])
    link(move.outputs[0], node("NodeGroupOutput").inputs[0])
    return g


def rim(quads, uv):
    """The vertices along the open edge in order, and where in the map each edge starts and ends."""
    after = {(a, b): (i, k) for i, q in enumerate(quads.tolist()) for k, (a, b) in enumerate(zip(q, q[1:] + q[:1]))}
    after = {a: (b, where) for (a, b), where in after.items() if (b, a) not in after}
    out = [next(iter(after))]
    while after[out[-1]][0] != out[0]:
        out.append(after[out[-1]][0])
    ends = np.array([(uv[i, k], uv[i, (k + 1) % 4]) for i, k in (after[a][1] for a in out)])
    return np.array(out), ends


def sew(name, base, spots, M, arm, band=None):
    """The glove as a rigged mesh that keeps the hand's bones. Band is the center and direction of a ring worn over the thumb."""
    hand = Hand(base, spots)
    if "Glove relief" not in bpy.data.images:
        paint(hand)
    for picture in ("Glove relief", "Glove detail"):
        M["glove"].node_tree.nodes[picture].image = bpy.data.images[picture]
    # The hem turns over and runs back inside, so the edge shows its thickness.
    edge, ends = rim(hand.quads, hand.uv)
    points, quads, uv = [hand.points if band is None else hand.pinch(*band)], [hand.quads], [hand.uv]
    out = unit((hand.points[edge] - hand.points[edge].mean(0)) * (1, 1, 0))
    n, count = len(edge), len(hand.points)
    last = edge
    for up, inward in ((.45, .12), (.75, .5), (.8, .95), (.55, 1.4), (0, 1.6), (-2, 1.7), (-5, 1.8), (-9, 1.9)):
        points.append(hand.points[edge] - out * inward + (0, 0, up))
        row = np.arange(count, count + n)
        quads.append(np.stack([np.roll(last, -1), last, row, np.roll(row, -1)], 1))
        uv.append(ends[:, [1, 0, 0, 1]])
        last, count = row, count + n
    points, quads, uv = np.concatenate(points), np.concatenate(quads), np.concatenate(uv)
    mesh = bpy.data.meshes.new("Glove")
    mesh.from_pydata((points * MM).tolist(), [], quads.tolist())
    mesh.uv_layers.new(name="UVMap").data.foreach_set("uv", uv.ravel())
    mesh.materials.append(M["glove"])
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    o = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(o)
    source = np.concatenate([np.arange(len(hand.points))] + [edge] * 8)
    for bone, w in hand.weights().items():
        group = o.vertex_groups.new(name=bone)
        w = w[source]
        for i in np.flatnonzero(w):
            group.add([int(i)], w[i], "REPLACE")
    # The way the leather runs, which settle() measures along.
    way = np.zeros((len(hand.points), 3)) + (0, 0, -1.)
    for f, line in hand.fingers.items():
        s = hand.places[f][0]
        k = ramp(s, line.web - 16, line.web - 2) * hand.owns[f]
        way += (np.stack([np.interp(s, line.run, line.ahead[:, i]) for i in range(3)], 1) - way) * k[:, None]
    x, z = hand.points[:, 0] - CROTCH[0], hand.points[:, 2] - CROTCH[1]
    ray = unit(np.stack([-z, np.zeros(len(x)), x], 1))
    way += (ray - way) * (ramp(np.hypot(x, z), 42, 26) * ramp(hand.places["thumb"][0], WEB["thumb"] + 4, WEB["thumb"] - 6) * (hand.points[:, 0] > 8) * ~hand.owns["index"])[:, None]
    mesh.attributes.new("way", "FLOAT_VECTOR", "POINT").data.foreach_set("vector", unit(way)[source].astype(np.float32).ravel())
    for layer, start in (("squeeze", .15), ("stretch", 0.)):
        mesh.attributes.new(layer, "FLOAT", "POINT").data.foreach_set("value", np.full(len(points), start, np.float32))
    m = o.modifiers.new("Rig", "ARMATURE")
    m.object, m.use_deform_preserve_volume = arm, True
    m = o.modifiers.new("Relax", "CORRECTIVE_SMOOTH")
    m.factor, m.iterations, m.smooth_type = .5, 16, "LENGTH_WEIGHTED"
    m = o.modifiers.new("Skin", "SUBSURF")
    m.levels = m.render_levels = 2
    o.modifiers.new("Relief", "NODES").node_group = lift()
    o.parent = arm
    return o, hand


def settle(o):
    """Measures how the pose squeezes and stretches the leather, and lets the folds follow."""
    mesh = o.data
    late = [m for m in o.modifiers if m.name in ("Skin", "Relief")]
    for m in late:
        m.show_viewport = False
    posed = o.evaluated_get(bpy.context.evaluated_depsgraph_get())
    skin = posed.to_mesh()
    n = len(mesh.vertices)
    before, after, way = (np.empty(n * 3, np.float32) for _ in range(3))
    mesh.vertices.foreach_get("co", before)
    skin.vertices.foreach_get("co", after)
    mesh.attributes["way"].data.foreach_get("vector", way)
    posed.to_mesh_clear()
    for m in late:
        m.show_viewport = True
    before, after, way = before.reshape(-1, 3), after.reshape(-1, 3), way.reshape(-1, 3)
    edges = np.empty(len(mesh.edges) * 2, np.int32)
    mesh.edges.foreach_get("vertices", edges)
    i, j = edges.reshape(-1, 2).T
    old, new = before[j] - before[i], ((after[j] - after[i]) ** 2).sum(1)
    size = (old ** 2).sum(1)
    top, low = np.zeros(n), np.full(n, 1e-12)
    for k in (i, j):
        w = ((old * way[k]).sum(1) ** 2 / np.maximum(size, 1e-14)) ** 2
        top += np.bincount(k, w * new, n)
        low += np.bincount(k, w * size, n)
    length = np.sqrt(top / low)
    count = np.bincount(i, minlength=n) + np.bincount(j, minlength=n)
    for _ in range(14):
        length = .5 * length + .5 * (np.bincount(i, length[j], n) + np.bincount(j, length[i], n)) / count
    mesh.attributes["squeeze"].data.foreach_set("value", (np.clip((.98 - length) / .34, 0, 1.25)).astype(np.float32))
    mesh.attributes["stretch"].data.foreach_set("value", (np.clip((length - 1.03) / .25, 0, 1)).astype(np.float32))
    mesh.update_tag()
    bpy.context.view_layer.update()
