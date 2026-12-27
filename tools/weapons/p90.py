# SPDX-License-Identifier: AGPL-3.0-or-later
"""Builds and rigs the FN P90 with its short barrel and ring sight. All photos measured are CC0 or public domain, from
Wikimedia Commons: PS90c.png and PS90d.png (both sides of the same frame, receiver and magazine), FN-P90_2.jpg (short
barrel, flash hider and sight), P90 Cyprus.jpg (left side with the sight) and Security guards pet a Cheetah.jpg (from above).

    blender --background --factory-startup --python tools/weapons/p90.py -- out.blend

What moves (rest is the loaded weapon at rest; use slide from m16a4, in millimeters and degrees):
  magazine         turns about X at its front hooks (0, 135, 20), then slides back. It touches nothing on this way out, given
                   as Y, Z, degrees: (0, 0, -6.8), (-14, 0, -7), (-30, 3, -7), (-150, 6, -7), (-230, 22, -8).
                   follower and rounds hang from it.
  latch            slides back 0 to -8 on Y (both wings) and springs forward again.
  charging_handle  slides back 0 to -60 on Y, both sides together. The bolt follows it.
  bolt             slides back 0 to -45 on Y. It shows through the feed well without a magazine, and through the chute.
  trigger          slides back 0 to -6 on Y.
  selector         turns about Z: 0 is A, 45 is 1, 90 is S.
  follower         0 with a full magazine, EMPTY (-184) on Y with an empty one. load() sets it, and the rounds and springs.
  rounds           all fifty cartridges, for a small shift while firing.
"""
import math
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.geometry import delaunay_2d_cdt
from mathutils.kdtree import KDTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
from kit import (MM, add, box, clear, cut, extrude, lathe, loft, material, pin, soften, tube, turn)  # noqa: E402
from m16a4 import slide, text  # noqa: E402

AXIS = 68.5  # the sight's line above the bore
EMPTY = -184.
WELL = -115.5  # the feed well's center, where the rounds turn to face the barrel
LOADED, DRAINED = ("Round", "Spring packed"), ("Spring stretched",)


def materials():
    return dict(
        polymer=even(material("Black polymer", (.030, .030, .032), .47, 0., (.12, .12, .12), .5, (900., .26), .06)),
        shell=even(material("Receiver polymer", (.024, .024, .027), .40, 0., (.17, .17, .17), .9, (1100., .10), .08)),
        optic=even(material("Optic housing", (.030, .031, .036), .38, .3, (.34, .33, .32), .8, (1500., .09), .08)),
        steel=material("Parkerized steel", (.058, .058, .060), .39, .75, (.46, .45, .43), .9, (1100., .2)),
        rail=material("Slide steel", (.21, .205, .195), .40, .9, (.55, .53, .50), .8, (900., .16), .2),
        bright=material("Worn bolt steel", (.30, .295, .285), .30, 1., (.75, .74, .72), .9, (900., .12), .25),
        gloss=material("Trigger polymer", (.014, .014, .015), .34, 0., (.09, .09, .09), .7, (500., .10), .1),
        rubber=material("Rubber", (.016, .016, .017), .62, 0., None, 0., (600., .3)),
        smoke=smoke(),
        brass=material("Cartridge brass", (.72, .47, .17), .24, 1., None, 0., (300., .05), .12),
        copper=material("Bullet jacket", (.62, .30, .16), .28, 1., None, 0., (300., .05), .12),
        follower=material("Magazine follower", (.10, .10, .105), .5),
        glass=material("Coated lens", (.016, .034, .11), .06, 0., None, 0., (10., 0.), .05, coat=1.),
        window=material("Light window", (.05, .055, .06), .12, 0., None, 0., (10., 0.), .05, coat=1.),
        paint=material("Engraving", (.34, .33, .31), .7),
        dark=material("Inside", (.004, .004, .005), .8))


def even(m, spread=.03):
    """Takes the clouds out of a wide molded surface, and the wear off its gentle curves: only real edges are worn."""
    for n in m.node_tree.nodes:
        if n.type == "MAP_RANGE" and n.outputs[0].links:
            low, high, start = n.inputs["To Min"], n.inputs["To Max"], n.inputs["From Min"]
            if n.outputs[0].links[0].to_socket.name == "Roughness":
                middle = (low.default_value + high.default_value) / 2
                low.default_value, high.default_value = middle - spread, middle + spread
            elif start.default_value > .9:
                start.default_value = .955
    return m


def smoke():
    """Smoky brown see-through polymer that stays opaque in the alpha channel.

    The near wall is a tinted window without refraction, so 40 samples are enough. The far wall, seen from its inside, is
    solid. Light passes through both."""
    m = bpy.data.materials.new("Smoked magazine")
    m.use_nodes = True
    t = m.node_tree
    link, new = t.links.new, t.nodes.new
    gloss = next(n for n in t.nodes if n.type == "BSDF_PRINCIPLED")
    out = next(n for n in t.nodes if n.type == "OUTPUT_MATERIAL")
    gloss.inputs["Base Color"].default_value = (.046, .033, .025, 1)
    gloss.inputs["Roughness"].default_value = .22
    back = new("ShaderNodeBsdfPrincipled")
    back.inputs["Base Color"].default_value = (.046, .035, .028, 1)
    back.inputs["Roughness"].default_value = .55
    back.inputs["Emission Color"].default_value = (.17, .12, .085, 1)  # daylight that would come through the far wall
    back.inputs["Emission Strength"].default_value = .035
    clear_ = new("ShaderNodeBsdfTransparent")
    clear_.inputs["Color"].default_value = (.92, .83, .70, 1)
    edge = new("ShaderNodeLayerWeight")
    edge.inputs["Blend"].default_value = .28
    amount = new("ShaderNodeMapRange")
    amount.inputs["To Min"].default_value, amount.inputs["To Max"].default_value = .13, .85
    link(edge.outputs["Fresnel"], amount.inputs["Value"])
    near = new("ShaderNodeMixShader")
    link(amount.outputs["Result"], near.inputs[0])
    link(clear_.outputs[0], near.inputs[1])
    link(gloss.outputs[0], near.inputs[2])
    side, path = new("ShaderNodeNewGeometry"), new("ShaderNodeLightPath")
    solid = new("ShaderNodeMixShader")
    link(side.outputs["Backfacing"], solid.inputs[0])
    link(near.outputs[0], solid.inputs[1])
    link(back.outputs[0], solid.inputs[2])
    last = new("ShaderNodeMixShader")
    link(path.outputs["Is Shadow Ray"], last.inputs[0])
    link(solid.outputs[0], last.inputs[1])
    link(clear_.outputs[0], last.inputs[2])
    link(last.outputs[0], out.inputs["Surface"])
    return m


# Sculpted shells: one half of a part, drawn as a side view whose every point gets a height.

def ease(t):
    t = np.clip(t, 0., 1.)
    return t * t * (3 - 2 * t)


def curve(points, closed):
    """A spline through (y, z, a, b), thinned where it is straight. The longer neighbor sets the direction at a point, so long
    stretches stay straight."""
    p = np.array(points, float)
    if closed:
        p = np.vstack([p[-1], p, p[:2]])
    h = np.maximum(np.hypot(*np.diff(p[:, :2], axis=0).T), 1e-6)
    d = np.diff(p, axis=0) / h[:, None]
    m = np.vstack([d[:1], (d[:-1] * h[:-1, None] + d[1:] * h[1:, None]) / (h[1:] + h[:-1])[:, None], d[-1:]])
    m[:, 2:] = 0
    q = []
    for i in range(1, len(p) - 2) if closed else range(len(p) - 1):
        n = max(24, math.ceil(h[i]))
        t = (np.arange(n) / n)[:, None]
        s = p[i] * (2 * t ** 3 - 3 * t ** 2 + 1) + m[i] * h[i] * (t ** 3 - 2 * t ** 2 + t) + p[i + 1] * (3 * t ** 2 - 2 * t ** 3) + m[i + 1] * h[i] * (t ** 3 - t ** 2)
        q.append(s)
    q = np.vstack(q + [p[-2:-1] if closed else p[-1:]])
    keep, last = [0], 0
    for i in range(2, len(q)):
        chord = q[i, :2] - q[last, :2]
        size = max(np.hypot(*chord), 1e-9)
        off = q[last:i + 1, :2] - q[last, :2]
        if size > 1.4 or np.abs(off[:, 0] * chord[1] - off[:, 1] * chord[0]).max() / size > .012:
            keep.append(i - 1)
            last = i - 1
    return q[sorted({*keep, len(q) - 1})]


def trace(points):
    """Runs of a closed outline. Points are (y, z) or (y, z, a, b): there the edge rounds over a mm inward and b mm deep, and it
    blends toward the next such point. None makes the point before it a corner, and the last point then repeats the first.
    An outline without corners is one smooth curve."""
    def fill(run, closed=False):
        size = [0.]
        for p, q in zip(run, run[1:] + run[:closed]):
            size.append(size[-1] + math.dist(p[:2], q[:2]))
        known = [(s, *p[2:]) for s, p in zip(size, run) if len(p) == 4]
        known += [(size[-1], *known[0][1:])] if closed else []
        s, a, b = zip(*known)
        return curve([(*p[:2], np.interp(t, s, a), np.interp(t, s, b)) for t, p in zip(size, run)], closed)
    if None not in points:
        return [fill(points, True)]
    runs, now = [], []
    for p in points:
        if p is None:
            if len(now) > 1:  # not when an outline starts at a corner
                runs.append(fill(now))
                now = [(*now[-1][:2], *runs[-1][-1, 2:])]
        elif len(now) == 1 and p[:2] == now[0][:2]:
            now = [p]  # the same corner again, with another rounding
        else:
            now.append(p)
    return runs


def ring_of(runs):
    """The points of a closed outline without repeats."""
    return np.vstack([r[:-1] for r in runs])


def dense(ring, step=1.4):
    """A closed outline with no side longer than step, so that a wall follows the surface under it."""
    out = []
    for p, q in zip(ring, np.roll(ring, -1, 0)):
        n = max(1, math.ceil(math.dist(p, q) / step))
        out.append(p + (q - p) * (np.arange(n) / n)[:, None])
    return np.vstack(out)


def inside(q, poly):
    """Whether each point lies in the polygon."""
    a, b = poly[:, :2], np.roll(poly[:, :2], -1, 0)
    a, b = a[a[:, 1] != b[:, 1]], b[a[:, 1] != b[:, 1]]
    lean = (b[:, 0] - a[:, 0]) / (b[:, 1] - a[:, 1])
    hit = np.zeros(len(q), bool)
    for i in range(0, len(q), 500):
        y, z = q[i:i + 500, :1], q[i:i + 500, 1:2]
        hit[i:i + 500] = (((a[:, 1] > z) != (b[:, 1] > z)) & (y < lean * (z - a[:, 1]) + a[:, 0])).sum(1) % 2
    return hit


def reach(q, p, soft=False, spare=(0, 0)):
    """Distance from each point to a polyline, the segment and share where it is nearest, and the rounding there.

    Soft melts the creases where two parts of the line are equally near: away from the line every segment counts, by the
    eighth power of its distance, which is exact beside a straight line. Spare: how many segments at either end only do that
    and are never the nearest, because the line really stops before them."""
    a, d = p[:-1, :2], np.diff(p[:, :2], axis=0)
    dd = np.maximum((d * d).sum(1), 1e-12)
    lo, hi = spare[0], len(a) - spare[1]
    out = []
    for i in range(0, len(q), 500):
        y, z = q[i:i + 500, :1] - a[:, 0], q[i:i + 500, 1:2] - a[:, 1]
        share = np.clip((y * d[:, 0] + z * d[:, 1]) / dd, 0, 1)
        e = (y - share * d[:, 0]) ** 2 + (z - share * d[:, 1]) ** 2
        k = e[:, lo:hi].argmin(1) + lo
        r = np.arange(len(k))
        t = share[r, k]
        near = np.sqrt(e[r, k])
        past = (lo > 0) & (k == lo) & (t <= 0) | (spare[1] > 0) & (k == hi - 1) & (t >= 1)
        size = np.repeat(p[:1, 2:4], len(k), 0) if p.shape[1] > 2 else np.zeros((len(k), 2))
        if soft or np.ptp(p[:, 2:4], 0).any():
            c = (1 / np.maximum(e, 1e-9)) ** 2
            c = c * c * np.sqrt(dd)
            total = c.sum(1)
            # Every segment's own rounding counts too, or it would jump where the nearest segment changes.
            size = np.c_[[((p[:-1, m] + share * (p[1:, m] - p[:-1, m])) * c).sum(1) / total for m in (2, 3)]].T
        if soft:
            most = np.where(past, 0, ease((near - .4) / 2.))
            near = near + ((total / .98175) ** (-1 / 7) - near) * most
        out.append(np.c_[near, k, size])
    out = np.vstack(out)
    return out[:, 0], out[:, 1].astype(int), out[:, 2], out[:, 3]


def normals2(ring):
    """The left hand normal at every point of a closed ring."""
    d = np.roll(ring, -1, 0) - ring
    d /= np.maximum(np.hypot(*d.T), 1e-9)[:, None]
    n = np.c_[-d[:, 1], d[:, 0]]
    m = n + np.roll(n, 1, 0)
    return m / np.maximum((m * m).sum(1) / 2, .5)[:, None]  # longer at corners, so an offset keeps its distance


def ccw(ring, want=True):
    y, z = ring[:, 0], ring[:, 1]
    area = (y * np.roll(z, -1) - np.roll(y, -1) * z).sum()
    return ring if (area > 0) == want else ring[::-1]


def relief(name, loops, width, mat, side=1, inner=None, marks=(), rows=(), creases=(), seam=.22, gap=3.4, known=None):
    """Half a part (side 1: the right one), from its side view.

    loops: outlines from trace, first the outer one, then its holes. width(y, z): half the part's width before the edges are
    rounded. inner(y, z): how far it is hollow from the middle. marks: (outline, height, wall) raised or sunk areas with a
    wall that many mm wide. rows: extra points where the surface bends. creases: lines where it
    bends sharply. known: a dict that both halves share, because
    measuring takes long. Returns the object and height(y, z)."""
    known = {} if known is None else known
    runs = [r for l in loops for r in l]
    whole = [len(l) == 1 for l in loops for r in l]
    marks = [(dense(ccw(m[:, :2])), h, w) for m, h, w in marks]
    rings = [ccw(ring_of(l), i == 0) for i, l in enumerate(loops)]

    def within(q):
        ok = inside(q, rings[0])
        for r in rings[1:]:
            ok &= ~inside(q, r)
        return ok

    def longer(r):
        """A run that goes on straight past its corners. If that leads out of the part, the roundings on both sides cross
        there. If not, only as a guide: see reach."""
        spare = []
        for end in (0, -1):
            way = r[end, :2] - r[1 if end == 0 else -2, :2]
            s = np.r_[.3, np.arange(1, 3 * r[end, 2] + 3, 1.5)][:, None]
            more = np.c_[r[end, :2] + way / np.hypot(*way) * s, np.repeat(r[end, None, 2:4], len(s), 0)]
            spare.append(len(s) if within(more[:, :2]).any() else 0)
            r = np.vstack([more[::-1], r] if end == 0 else [r, more])
        return r, spare
    fields = [(r, (0, 0)) if closed else longer(r) for r, closed in zip(runs, whole)]

    def base(q):
        """Height before marks."""
        keys = (q[:, 0] + 1j * q[:, 1]).tolist()
        new = [i for i, k in enumerate(keys) if k not in known]
        if new:
            known.update(zip([keys[i] for i in new], measure(q[new]).tolist()))
        return np.array([known[k] for k in keys])

    def measure(q):
        total = np.zeros(len(q))
        for r, spare in fields:
            wide = r[:, 2].max()
            on = np.where(reach(q, np.vstack([r[::8, :2], r[-1:, :2]]))[0] < wide + 2)[0]  # the others keep the full width
            if not len(on):
                continue
            d, _, a, b = reach(q[on], r, wide > 4, spare)
            u = np.maximum(1 - d / a, 0)
            drop = b * (1 - np.sqrt(np.maximum(1 - u * u, 1e-7)))
            total[on] += drop ** 3  # so that the larger one counts most where two meet
        return width(q[:, 0], q[:, 1]) - np.cbrt(total)

    def bend(q, h, e=1e-3):
        """The slope at each point."""
        return np.c_[base(q + (e, 0)) - h, base(q + (0, e)) - h] / e

    def stamp(q):
        h = np.zeros(len(q))
        for m, up, wall in marks:
            near = (q[:, 0] > m[:, 0].min()) & (q[:, 0] < m[:, 0].max()) & (q[:, 1] > m[:, 1].min()) & (q[:, 1] < m[:, 1].max())
            near = np.where(near)[0]
            near = near[inside(q[near], m)]
            if len(near):
                h[near] += up * np.clip(reach(q[near], np.vstack([m, m[:1]]))[0] / wall, 0, 1)
        return h

    points, edges = [], []

    def lay(ring, closed=True):
        n = sum(len(p) for p in points)
        points.append(ring)
        edges.extend((n + i, n + (i + 1) % len(ring)) for i in range(len(ring) - (not closed)))
    soft = []
    for r in rings:
        lay(r[:, :2])
        n = normals2(r[:, :2])
        most = r[:, 2].max()
        steps = 4 if most < 1.6 else 6 if most < 4 else 10 if most < 9 else 13
        for k in range(1, steps + 1):
            off = r[:, 2] * (1 - math.cos(k / steps * math.pi / 2))
            soft.append((r[:, :2] + n * off[:, None], off))
    for m, up, wall in marks:
        lay(m)
        lay(m + normals2(m) * wall)
    for line in creases:
        lay(line, False)

    laid = len(points)
    all_runs = [np.vstack([r[:, :2], r[:1, :2]]) for r in rings]
    for q, off in soft:
        d = np.min([reach(q, r)[0] for r in all_runs], 0)
        points.append(q[within(q) & (d > .86 * off)])
    for q in rows:  # not on a rounded edge, where they would chip it
        q = q[within(q)]
        clear_ = np.ones(len(q), bool)
        for run in runs:
            d, _, a, _ = reach(q, run)
            clear_ &= d > np.minimum(a, 3)
        points.append(q[clear_])
    taken = np.vstack(points)
    tree = KDTree(len(taken))
    for i, (y, z) in enumerate(taken):
        tree.insert((y, z, 0), i)
    tree.balance()
    lo, hi = rings[0][:, :2].min(0), rings[0][:, :2].max(0)
    ys, zs = np.meshgrid(np.arange(lo[0], hi[0], gap), np.arange(lo[1], hi[1], gap * .866))
    ys = ys + (np.arange(len(ys)) % 2)[:, None] * gap / 2
    q = np.c_[ys.ravel(), zs.ravel()]
    q = q[within(q)]
    points.append(np.array([p for p in q if tree.find((*p, 0))[2] > gap * .5]).reshape(-1, 2))
    flat = np.vstack(points)
    for more in range(3, -1, -1):
        v, _, f, *_ = delaunay_2d_cdt([Vector(p) for p in flat], edges, [], 0, 1e-4, False)
        v, f = np.array([tuple(p) for p in v]), np.array(f)
        a, b, c = v[f[:, 0]], v[f[:, 1]], v[f[:, 2]]
        area = (b[:, 0] - a[:, 0]) * (c[:, 1] - a[:, 1]) - (b[:, 1] - a[:, 1]) * (c[:, 0] - a[:, 0])
        f[area < 0] = f[area < 0][:, ::-1]
        f = f[np.abs(area) > 1e-7]
        # A triangle with a corner in the part lies in it.
        sure = np.isin(v.astype(np.float32).view(np.complex64)[:, 0], flat[len(np.vstack(points[:laid])):].astype(np.float32).view(np.complex64)[:, 0])[f].any(1)
        doubt = np.where(~sure)[0]
        sure[doubt] = within(v[f[doubt]].mean(1))
        f = f[sure]
        height = base(v)
        if not more:
            break
        # Split the triangles that cut a curve short.
        g = f[(height < width(v[:, 0], v[:, 1]) - 1e-6)[f].any(1)]
        sides = np.dstack([np.hypot(*(v[g[:, i]] - v[g[:, i - 1]]).T) for i in range(3)])[0]
        worst = sides.argmax(1)
        n = np.where(sides.max(1) > .8)[0]
        i, j = g[n, worst[n]], g[n, worst[n] - 1]
        mid = (v[i] + v[j]) / 2
        bad = np.abs(base(mid) - (height[i] + height[j]) / 2) > .035
        mid = np.unique((.8 * mid + .2 * v[g[n].sum(1) - i - j])[bad].round(5), axis=0)  # not on the side, where slivers would come
        for run, _ in fields:  # but keep the even strips along the edges
            d, _, a, _ = reach(mid, run)
            mid = mid[d > np.where(a < 3, a, .12 * a)]
        flat = np.vstack([flat, mid])

    # The rim: triangle edges that no second triangle shares.
    pairs = np.vstack([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]])
    code = np.sort(pairs, 1) @ np.array([len(v), 1])
    _, first, count = np.unique(code, return_index=True, return_counts=True)
    rim = pairs[first[count == 1]]
    on_rim = np.zeros(len(v), bool)
    on_rim[rim.ravel()] = True
    bent = np.zeros(len(v), bool)
    for line in creases:
        bent |= reach(v, line)[0] < 1e-3

    slope = bend(v, height)
    high = np.maximum(height + stamp(v), .3)
    low = np.zeros(len(v)) if inner is None else np.minimum(np.maximum(inner(v[:, 0], v[:, 1]), 0), high - .25)
    n3 = np.c_[np.ones(len(v)), -slope]
    corner = n3[f]
    # At the rim and at creases the slope depends on where a triangle lies, so look a hair inside each one.
    ti, ci = np.where((on_rim | bent)[f])
    mid = v[f].mean(1)
    here = v[f[ti, ci]]
    into = mid[ti] - here
    here = here + into / np.maximum(np.hypot(*into.T), 1e-9)[:, None] * .004
    corner[ti, ci] = np.c_[np.ones(len(ti)), -bend(here, base(here), 2e-5)]
    corner /= np.linalg.norm(corner, axis=2)[..., None]

    def true(tri, x):
        p = np.dstack([x[tri], v[tri]])
        n = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
        return n / np.maximum(np.linalg.norm(n, axis=1), 1e-12)[:, None]
    face = true(f, high)
    wall = (np.ptp(stamp(v)[f], 1) > .03) | bent[f].all(1)
    off = ((corner * face[:, None]).sum(2) < .80) & wall[:, None]  # walls keep their own flat shading
    corner = np.where(off[..., None], face[:, None], corner)

    verts = np.c_[high, v]
    faces, norms = f.tolist(), [corner.reshape(-1, 3)]
    # Across the thickness, down to the hollow or to a fine seam where both halves meet.
    d = v[rim[:, 1]] - v[rim[:, 0]]
    out = np.c_[d[:, 1], -d[:, 0]] / np.maximum(np.hypot(*d.T), 1e-9)[:, None]
    into, outof = {}, {}
    for i, (p, q) in enumerate(rim):
        outof[p], into[q] = i, i
    flow = np.zeros((len(v), 2))
    np.add.at(flow, rim[:, 0], -out)
    np.add.at(flow, rim[:, 1], -out)
    flow /= np.maximum(np.hypot(*flow.T), 1e-9)[:, None]
    hollow = low > 0
    n = len(v)
    lip = np.where(hollow, low, seam if inner is None or (low == 0).any() else 0.)
    verts = np.vstack([verts, np.c_[lip, v], np.c_[np.zeros(n), v + flow * seam]])
    quads, rows_ = [], []

    def blend(i, p, other):
        j = other.get(p)
        if j is not None and out[i] @ out[j] > .82:
            m = out[i] + out[j]
            return m / np.hypot(*m)
        return out[i]
    for i, (p, q) in enumerate(rim):
        np_, nq = blend(i, p, into), blend(i, q, outof)
        quads.append([q, p, n + p, n + q])
        rows_.append([(0, *nq), (0, *np_), (0, *np_), (0, *nq)])
        if seam and not (hollow[p] and hollow[q]):
            quads.append([n + q, n + p, 2 * n + p, 2 * n + q])
            rows_.append([(-.7, *nq * .7), (-.7, *np_ * .7), (-.7, *np_ * .7), (-.7, *nq * .7)])
    faces += quads
    norms.append(np.array(rows_, float).reshape(-1, 3))
    if hollow.any():
        g = f[hollow[f].any(1)]
        flipped = g[:, ::-1]
        lows = np.where(hollow, low, 0.)
        fn = true(flipped, lows)
        vn = np.zeros((n, 3))
        np.add.at(vn, flipped.ravel(), np.repeat(fn, 3, 0))
        vn /= np.maximum(np.linalg.norm(vn, axis=1), 1e-9)[:, None]
        cn = vn[flipped]
        cn = np.where(((cn * fn[:, None]).sum(2) < .85)[..., None], fn[:, None], cn)
        verts = np.vstack([verts, np.c_[lows, v]])
        faces += (flipped + 3 * n).tolist()
        norms.append(cn.reshape(-1, 3))
    norms = np.vstack(norms)
    if side < 0:
        verts[:, 0] *= -1
        norms[:, 0] *= -1
        ends = np.cumsum([len(k) for k in faces])
        norms = np.vstack([norms[e - len(k):e][::-1] for e, k in zip(ends, faces)])
        faces = [k[::-1] for k in faces]
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata((verts * MM).tolist(), [], faces)
    mesh.materials.append(mat)
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    mesh.normals_split_custom_set((norms / np.maximum(np.linalg.norm(norms, axis=1), 1e-9)[:, None]).tolist())
    o = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(o)

    def at(y, z):
        q = np.array([(y, z)], float)
        return float((base(q) + stamp(q))[0])
    return o, at


def circle(y, z, r, n=40, start=0., end=360.):
    a = np.radians(np.linspace(start, end, n, endpoint=end - start < 360))
    return np.c_[y + r * np.cos(a), z + r * np.sin(a)]


def rounded(y0, z0, y1, z1, r, n=6):
    """A rectangle with round corners."""
    return np.vstack([circle(y, z, r, n, s, s + 90) for y, z, s in ((y1 - r, z1 - r, 0), (y0 + r, z1 - r, 90), (y0 + r, z0 + r, 180), (y1 - r, z0 + r, 270))])


def strip(points, w=.45):
    """A thin groove along a line."""
    p = np.array(points, float)
    d = np.gradient(p, axis=0)
    n = np.c_[-d[:, 1], d[:, 0]] / np.hypot(*d.T)[:, None] * w / 2
    return np.vstack([p + n, (p - n)[::-1]])


def lines(ys, zs):
    y, z = np.meshgrid(ys, zs)
    return np.c_[y.ravel(), z.ravel()]


# The frame. Each corner list runs forward along the top, around the front and back along the bottom.

FRAME = [
    (-275.3, 35.9, 14, 15), (-258, 36.2), (-240, 36.6), (-222, 37.5), (-205, 38.2), (-185, 38.8), (-165, 39.0), (-150, 39.1), (-137, 39.1, 1.8, 1.8), (-134.2, 38.8), (-132.3, 38.1),
    (-131, 37.3, 1.2, 1.2), None,
    (-131, 17.6, 1.2, 1.2), None, (-104, 17.0), (-98, 16.2), (-50, 16.1), (-5, 16, 1.2, 1.2), (-3.2, 15.1), (-2.3, 13), (-1.4, 9.6), (.8, 6.6), (4, 4.7), (8, 4.1, .9, .9),
    None, (33.5, 4.1, .9, .9), None,
    (33.5, -9.8, .9, .9), None, (174.6, -9.8, 1., 1.), None, (174.9, -22, 1.2, 1.2), (171.5, -59, 1.4, 1.4), (170.9, -61.2, 2, 2), (169, -62.1), (163.5, -62.2), (161, -61.8), (159.6, -60.2, 2, 2.4),
    (159.2, -56), (159.1, -51.5, 2.6, 3.2), (158.4, -47.7), (156.6, -44.6), (153.6, -42.2, 5.5, 5), (149.5, -41), (143, -40.8), (137, -40.9), (133.2, -41.9), (130.5, -43.8),
    (128.4, -46.8, 10, 8.5), (127.4, -51),
    (127.1, -57), (125.6, -65), (122.6, -73, 14, 12.5), (118.6, -80), (113, -87), (106.5, -92.7), (99.5, -97.1), (92, -100), (84, -101.7), (75, -102.2), (62, -102.2), (52, -102.1),
    (48.6, -101.2, 14, 12.5), None,
    (48.6, -101.2, 6, 6), (47.6, -99), (47.7, -96), (50, -87), (52.2, -79), (52.9, -75), (52.2, -71.6, 6, 6), (50.4, -68.8), (47.8, -67), (44.2, -66), (36, -65.8, 6.5, 6), (29, -66),
    (25, -67.1, 8, 8), (21.8, -69.2),
    (14, -76.8, 14, 12), (5.5, -83.7), (-3.5, -89.3), (-13, -93.9), (-23, -97.6), (-34, -100.2), (-46, -101.7), (-60, -102.1, 15, 12.5), (-74, -102.1), (-83.5, -102), (-86.6, -100.7, 14, 12), None,
    (-86.6, -100.7, 2.5, 2.5), (-88.4, -98.4), (-90, -96.4, 2.5, 2.5), None,
    (-147, -78.3, 2.5, 2.5), None, (-156.6, -78.3, 1.5, 1.5), None, (-160.2, -82, 1.5, 1.5), None, (-160.2, -82, 12, 14), (-276.4, -81.9, 12, 14), None,
    (-276.4, -81.9, .6, .6), (-278.9, -77), (-280, -68), (-279.6, -45), (-278.7, -20), (-278.3, -5), (-278.2, 10), (-277.6, 22), (-276.6, 30.5), (-275.3, 35.9, .6, .6), None]
THUMBHOLE = [
    (-69.5, -22.9, 6, 5), (-63, -21.7), (-55, -21.4), (-40, -21.4), (-31, -21.5, 6.5, 5.5), (-26, -22.1), (-21.2, -23.9), (-17.7, -27), (-15.7, -30.3), (-14.9, -34.2, 12.5, 10.5),
    (-15.1, -38.4), (-16.4, -42.9), (-18.6, -46.8),
    (-22, -50.1), (-27, -52.8), (-39, -58.2, 13, 11.5), (-51.5, -63.8), (-57, -65.7), (-62, -66.3), (-67.2, -65.7), (-73, -63.5), (-78.2, -59.7), (-82, -54.8), (-84.3, -49.2),
    (-85, -43.8, 13, 11.5), (-84.2, -38.3), (-82.2, -32.9),
    (-79, -28.5, 9, 8), (-74.6, -25.1)]
GUARD = [
    (66.9, -51.3, .7, .7), (64.2, -51.3, .8, .8), None, (64.2, -56, .8, .8), None, (40.6, -56, .8, .8), (38.6, -54.4), (38.4, -49), (36.2, -45.4), (34.2, -41), (33.4, -35, 5.5, 4.6),
    (34, -29.6), (36.2, -25.2), (40, -21.6),
    (45.2, -19.2), (51, -18.3, 5, 4), (60, -18.2), (70, -18.3), (75.6, -19), (80, -21.3), (83.6, -25, 5.5, 5), (86.6, -29.8), (90.2, -32.3), (93.8, -35.7), (96.4, -40.2),
    (97.4, -45.6, 9, 8), (96.5, -50.8), (93.9, -55.2),
    (90, -58.6), (85.6, -60.5), (81, -60.9, 9, 8), (76, -59.9), (71.6, -57.4, 4, 3.6), (69.2, -54.9, 1.7, 1.6), (66.9, -51.3, .7, .7), None]
SCREWS = ((-267.5, 12.4), (-207.1, 18.2), (-237.2, -66.1), (-162.5, -57.9), (-78.1, -79.1), (-17.4, -74.2), (4.2, -27.3), (79.2, -79.4), (120.9, -26.5), (169.4, -27.3))


def frame_width(y, z):
    """The upper half is the widest. It steps in to the stock below, and further to the waist that the hands hold."""
    waist = ease((y + 158.5) / 6.5)
    lower = 22.4 - 2.6 * waist - 1.6 * ease((y - 118) / 55)
    upper = 24.6 - 4.4 * np.clip((y - 33.5) / .12, 0, 1) - 1.4 * ease((y - 118) / 55)
    k = ease((z + 13.6 + 2.6 * waist) / (3.6 + 2.8 * waist))
    scoop = 4.6 * np.exp(-((y - 50) / 15) ** 2 - ((z + 50.5) / 9) ** 2)  # so a finger reaches the selector
    return lower + (upper - lower) * k - scoop


def well(y, r):
    return np.sqrt(np.maximum(r * r - (y - WELL) ** 2, 0))


def frame_hollow(y, z):
    """The chute behind the grip, the bolt's channel, and the round bed of the magazine's rear end."""
    chute = 13.5 * ((y > -152) & (y < -94) & (z < -8))
    channel = 22.9 * ((y > -131.02) & (z > -9.5) & (z < 25))
    bed = np.where((z > 6) & (y < -128), well(y, 22.7), 0)
    return np.maximum(np.maximum(chute, channel), bed)


def frame(M):
    out = []
    loops = [trace(FRAME), trace(THUMBHOLE), trace(GUARD)]
    rows = [lines(np.arange(-279, 34, 3.2), np.arange(-18, -8.6, .8)), lines(np.arange(-159.6, -150.5, .8), np.arange(-80, -14, 2.8)),
            lines(np.arange(28, 74, 2.2), np.arange(-72, -36, 2.2)),
            lines(WELL - 22.69 * np.sin(np.radians(np.r_[42:90:5, 87.5, 89.5])), np.arange(7, 39, 3.)), lines((-138.35, -138.1), np.arange(7, 39, 3.)),
            np.vstack([lines((-152.05, -151.95, -94.05, -93.95), np.arange(-97, -8, 4)), lines(np.arange(-151.9, -94, 4), (-8.05, -7.95))])]
    step = [np.array([(y, z) for z in np.arange(-20, -9, .8)]) for y in (33.5, 33.62)]
    slot = rounded(-268.6, -74.3, -242, -70.7, 1.75)
    latch = np.array([(-158, 17.6), (-120, 17.6), (-120, 31.9), (-158, 31.9)])
    known = {}
    for side in (1, -1):
        holes = [(circle(y, z, 3.55, 30) if side > 0 else circle(y, z, 4.35, 6, 30, 390), -2.4, .12) for y, z in SCREWS]
        half, at = relief("Frame", loops, frame_width, M["polymer"], side, frame_hollow,
                          holes + [(slot, -9, .15), (latch, -5.4, .25), (circle(-97.2, -27, 1.2, 16), -5, .1)], rows, step, known=known)
        out.append(half)
        for y, z in SCREWS:
            out += (screw if side > 0 else nut)(M, side * (at(y, z) + 2.25), y, z, side)
        out.append(pin("Sling bar", (side * 16.5, -269, -72.4), (side * 16.5, -241, -72.4), 1.5, M["rail"], bevel=0))
        out.append(box("Slot floor", sorted((side * 14.6, side * 15)), (-269, -241), (-75, -70), M["dark"], bevel=0))
    # The feed well stands out of the frame on both sides, as wide as the weapon gets.
    ring = lathe("Feed well", [(17.4, 22.6), (17.6, 22.9), (17.6, 27.1), (17.1, 27.6), (8.6, 27.7), (6.6, 27.2), (5.2, 25.9), (4.4, 23.4), (4.2, 20), (5, 20), (5, 22.6), (17.4, 22.6)], M["polymer"], n=96, caps=False, sharp=40)
    out.append(upright(ring, WELL))
    floor = extrude("Well floor", circle(0, WELL, 22.8, 64).tolist(), 5., 7., "Z", M["steel"], bevel=.3)
    cut(floor, [extrude("slot", rounded(-6.4, -137, 6.4, -94, 2).tolist(), 0, 20, "Z", M["dark"], bevel=0), extrude("lead", rounded(-9.5, -139.5, 9.5, -92, 3).tolist(), 6.2, 20, "Z", M["dark"], bevel=0)])
    out.append(floor)
    # The deck under the magazine closes the bolt's channel. Its window shows the barrel.
    deck = box("Deck", (-22.85, 22.85), (-130.9, 33.6), (12.6, 15.0), M["shell"], bevel=.4)
    cutters = [pin("c", (0, WELL, 0), (0, WELL, 30), 23.2, M["dark"], n=64, bevel=0)]
    cutters += [extrude("w", rounded(-8, -70, 8, -8, 3).tolist(), 5, 20, "Z", M["dark"], bevel=0)]
    cutters += [extrude("g", rounded(x - 1.4, -84, x + 1.4, 28, 1.3).tolist(), 14.1, 20, "Z", M["dark"], bevel=0) for x in (-21.2, 21.2)]
    raised = box("Deck ridge", (-19.4, 19.4), (-91.4, 33.4), (14.4, 19.2), M["steel"], bevel=.6)
    cut(raised, [extrude("w", rounded(-8, -70, 8, -8, 3).tolist(), 5, 30, "Z", M["dark"], bevel=0)] + [extrude("g", rounded(x - 1.2, -84, x + 1.2, 28, 1.1).tolist(), 18.3, 30, "Z", M["dark"], bevel=0) for x in (-14.6, 14.6)])
    out += [cut(deck, cutters), raised, box("Channel floor", (-22.8, 22.8), (-92, 33), (-9.4, -8.6), M["dark"], bevel=0)]
    out += [box("Chute wall", (-13.4, 13.4), (-152, -151), (-77.4, -9), M["dark"], bevel=0), box("Chute wall", (-13.4, 13.4), (-95, -94), (-95, -9), M["dark"], bevel=0)]
    # Nothing shines through the gap behind the straps.
    out += [box("Channel wall", sorted((side * 21.9, side * 22.4)), (-6, 8), (3, 13), M["dark"], bevel=0) for side in (1, -1)]
    # The cover on the hand stop's nose.
    nose = [(174.7, -22.2), (179.4, -22.6), (178.6, -31), (175.9, -58.6), (174.9, -60.4), (171.2, -60.9)]
    cover = extrude("Nose cover", nose, -15.6, 15.6, "X", M["optic"], bevel=.9)
    cut(cover, [pin("h", (0, 170, -33), (0, 185, -33), 4.2, M["dark"], bevel=0), pin("h", (0, 170, -49), (0, 185, -49), 2.6, M["dark"], bevel=0)])
    out += [cover, pin("Nose screw", (0, 174, -49), (0, 175.6, -49), 2.6, M["steel"], bevel=.4), pin("Nose glass", (0, 174, -33), (0, 177.6, -33), 4.3, M["dark"], bevel=0)]
    return out


def upright(o, y):
    """Stands a lathe up: its Y becomes Z, around the vertical line through y."""
    o.data.transform(Matrix.Translation((0, y * MM, 0)) @ Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1))))
    return o


def aside(o, side):
    """Turns a lathe's Y toward the side it is fitted on."""
    o.data.transform(Matrix(((0, side, 0, 0), (-side, 0, 0, 0), (0, 0, 1, 0), (0, 0, 0, 1))))
    return o


def placed(o, x, y, z):
    o.data.transform(Matrix.Translation(Vector((x, y, z)) * MM))
    return o


def hexed(o, r):
    """Turns the ring of a lathe at radius r into a hexagon."""
    for v in o.data.vertices:
        d = math.hypot(v.co.x, v.co.z)
        if abs(d - r * MM) < 1e-6:
            a = math.atan2(v.co.z, v.co.x)
            k = math.cos(math.pi / 6) / math.cos((a % (math.pi / 3)) - math.pi / 6) * 1.12
            v.co.x, v.co.z = v.co.x * k, v.co.z * k
    return o


def screw(M, x, y, z, side):
    """A button head with a hexagon socket, sunk in its hole."""
    o = hexed(lathe("Screw", [(-2.2, 3.2), (-1.2, 3.2), (-.55, 2.85), (-.25, 2.2), (-.2, 1.5), (-1.5, 1.49), (-1.7, .1)], M["steel"], n=36, caps=False, sharp=50), 1.5)
    return [placed(aside(hexed(o, 1.49), side), x, y, z)]


def nut(M, x, y, z, side):
    """The other end: a nut in a hexagon hole with the end of the screw."""
    o = lathe("Nut", [(-2.2, 3.5), (-1.3, 3.35), (-.75, 2.7), (-.75, 2.1), (-1.5, 1.9), (-1.5, 1.6), (-.45, 1.55), (-.25, 1.2), (-.2, .1)], M["steel"], n=36, caps=False, sharp=40)
    return [placed(aside(o, side), x, y, z)]


BUTT = [(-275.6, 36.1, 14, 15), (-280, 35.7), (-283.2, 34.9, 14, 15), None, (-283.2, 34.9, 5, 6), (-284.3, 33.4), (-284.7, 30), (-284.7, 20), (-284.2, 5), (-284.2, -15), (-284.9, -33),
    (-286.6, -52), (-288.7, -70), (-288.8, -76), (-288.2, -79.2), (-287, -80.6, 5, 6), None,
        (-287, -80.6, 12, 14), (-283, -81.6), (-276.6, -82, 12, 14), None, (-276.6, -82, .6, .6), (-279.1, -77), (-280.2, -68), (-279.8, -45), (-278.9, -20), (-278.5, -5), (-278.4, 10),
    (-277.8, 22), (-276.8, 30.5), (-275.6, 36.1, .6, .6), None]


def butt(M):
    """The plate at the shoulder, with the fine line that runs beside its joint."""
    known = {}
    joint = [p[:2] for p in BUTT[-11:-2]]
    groove = strip([(y - 2.6, z) for y, z in joint[::-1]], .5)
    rows = [lines(np.arange(-288, -277, 2.4), np.arange(-18, -8.6, .8))]
    return [relief("Buttplate", [trace(BUTT)], frame_width, M["rubber"], side, None, [(groove, -.5, .2)], rows, known=known)[0] for side in (1, -1)]


# The upper receiver: a block around the barrel, straps that guide the magazine, and the housing of the sight.

SHELL = [
    (33.8, 4.7, .8, .8), None, (8.6, 4.7), (4.6, 5.6), (1.6, 8.2), (.1, 12, 1.3, 1.3), (-.4, 17), (-.2, 23), (.6, 29.5), (2.2, 35.8), (4.7, 42.3), (8.2, 49.8), (11.5, 56.3), (14, 61.5),
    (18.7, 71.6), (23.2, 81.2, 1.3, 1.3), None,
    (45, 81.2, 1, 1), (57, 81), (67, 79.4), (80, 77), (92, 75.2), (101, 74.4), (120, 74.2), (134, 74.2), (139, 74.8), (143.5, 77), (148, 79.8), (150.8, 82, 1.3, 1.3), (152, 84.6),
    (153.6, 86.2), (157, 86.5), (164.4, 86.1), (166.4, 85, 1.5, 1.5), (168, 81.6), (169.6, 75.5, 2.4, 2.4),
    (170.8, 67), (172.2, 57), (173.6, 46), (174.6, 34), (174.8, 22), (174.3, 10.6, 2.4, 2.4), None, (168, 10.6, .8, .8), None, (168, -9.7, .8, .8), None, (33.8, -9.7, .8, .8),
    None, (33.8, 4.7, .8, .8), None]
WINDOW = [
    (33.7, 15.6, .25, .25), (33.7, 18, .9, .9), (33.7, 20), (34.2, 26.5), (36, 33.6), (39.4, 41), (43.7, 48.8), (46.4, 53.9), (48.3, 55.2), (51, 54.9), (56, 53.6), (70, 51), (85, 48.7),
    (96, 47.6), (108, 47.4), (132, 47.4), (137.6, 46.6), (140.7, 44), (141.8, 40), (141.8, 20),
    (141.4, 15.2), (139, 11.9), (134.6, 11), (126.4, 11), (122.4, 12), (117.4, 14.9), None, (66, 15.1), None, (36, 15.6, .9, .9), (33.7, 15.6, .25, .25), None]


def fold(y):
    """Where the strap bends inward."""
    return 61.9 - (y - 19) * .2


def shell_width(y, z):
    """The straps stand out to pass the magazine, and lean in to the narrower housing on top."""
    pillar = 17.6 + 3.4 * np.where(z > 30, (1 - ease((z - 40) / 17)) * ease((y - 104) / 28), 1)
    t, soft = (z - fold(y)) / 6.4 + 1, .1
    strap = 25.6 - 8. * soft * np.log((1 + np.exp(np.minimum(t, 9) / soft)) / (1 + np.exp((np.minimum(t, 9) - 1) / soft)))
    past = np.where(z < 15.65, np.clip((y - 33.6) / .12, 0, 1), ease((y - 45.5) / 6))
    return strap + (pillar - strap) * past


def shell_hollow(y, z):
    """The magazine's way between the straps, and the light's way through the sight."""
    tunnel = 22.5 * ((z < 56 - (y - 4) * .095) & (y < 60) & ((y < 33.3) | (z > 15.7)))
    bore = np.where(z > 55.1, np.sqrt(np.maximum(np.where(y > 126, 13.4, 12.3) ** 2 - (z - AXIS) ** 2, 0)), 0)
    bore = np.where((z > AXIS + 1) & (y > 133), 13.2 + 2.6 * (z > 76.5), bore)
    return np.maximum(tunnel, bore)


def receiver(M):
    out = []
    loops = [trace(SHELL), trace(WINDOW)]
    a = np.degrees(np.arcsin(np.linspace(-.995, .995, 13)))
    ahead = np.arange(2, 52, 2.2)
    rows = [lines(np.arange(14, 170, 5), AXIS + 12.29 * np.sin(np.radians(a))), lines(np.arange(134, 174, 3), (AXIS + .9, AXIS + 1.1, 76.4, 76.6)), lines(np.arange(104, 174, 4), np.arange(40, 58, 2.4)),
            *[np.c_[ahead, fold(ahead) - k] for k in np.arange(-2.4, 9, .8)], *[np.c_[ahead, 56 - (ahead - 4) * .095 + k] for k in (-.05, .05)],
            lines(np.arange(44, 54, 1.3), np.arange(54, 62, 1.3))]
    step = [np.array([(y, z) for z in np.arange(-10, 16, 1.3)]) for y in (33.6, 33.72)] + [np.array([(y, z) for y in np.arange(134, 173, 1.4)]) for z in (76.4, 76.6)]
    recess = np.array([(20.6, 63.4), (22.8, 62.6), (52.8, 58.2), (54.6, 58.7), (55.1, 60.2), (55.1, 73.3), (54.2, 74.8), (52.6, 75.3), (28.2, 75.6), (25.9, 74.2)])
    # The boss and the ear in front of it stand out together.
    boss = np.vstack([circle(150.3, 68.4, 10.8, 40, 140, 318), [(160, 63.8), (161.6, 66.8), (163.4, 68.6), (165.4, 69), (167.2, 68), (168.4, 65.8), (169.2, 61.5), (176, 61.5), (176, 92), (141.8, 92)]])
    slot = np.vstack([[(28, 3.5), (28, -12), (134, -12)], circle(134.2, -1.3, 8.8, 12, -60, 60), [(134, 3.5)]])
    common = [(recess, -4.6, .5), (rounded(145.2, 16, 172.4, 37.3, 2.6), -8, 1.4), (boss, 1.3, .5), (slot, -3.4, .2),
              (strip([(67, 52.6), (67, 79)]), -.3, .15), (strip([(143.6, 3.3), (150, 3.4), (168.4, 3.2)]), -.35, .15), (strip([(67.6, 14.6), (67.7, 9.9)]), -.3, .15), (strip([(68.2, 9.8),
    (95, 9.7), (124.4, 9.7)]), -.3, .15)]
    here = {1: [(circle(65.6, 63.9, 2.05, 24), -4.6, .15), (circle(126.2, 63.9, 2.05, 24), -4.6, .15), (circle(150.3, 68.4, 10.2, 48), .9, .8), (circle(150.3, 68.4, 8.2, 48), -5.9, .5)],
            -1: [(circle(150.3, 68.4, 1.7, 20), -1.4, .15), (strip(np.vstack([circle(131.5, 65.8, 4.9, 14, -90, 90), circle(76.5, 65.8, 4.9, 14, 90, 270), [(131.5, 60.9)]]), .5), -.35, .16),
                 (strip(np.vstack([rounded(56.4, 61.2, 63, 73.6, 1.8), [(63, 63.1)]]), .5), -.35, .16), (strip([(138.4, 50.4), (150, 50.4), (171, 50.4)]), -.35, .15)]}
    known = {}
    for side in (1, -1):
        out.append(relief("Receiver shell", loops, shell_width, M["shell"], side, shell_hollow, common + here[side], rows, step, known=known)[0])
        out.append(pin("Sling pin", (side * 15.4, 21, 70.4), (side * 15.4, 56, 70.4), 1.5, M["steel"], bevel=0))
        # The post of the backup sight on its ledge.
        out.append(extrude("Front post", [(152.5, 78), (152.5, 79.8), (158.6, 85.2), (160.6, 85.2), (161.4, 78)], *sorted((side * 13.5, side * 15.)), "X", M["steel"], bevel=.25))
        ledge = [(139, 74.6), (143.8, 76.6), (148, 79.1), (150.6, 80.4), (166.4, 80.4), (168.4, 76), (168.6, 74.6)]
        out.append(extrude("Post base", ledge, *sorted((side * 13.1, side * 16.2)), "X", M["shell"], bevel=.4))
    # The channel in front of the sight, wide enough to stay out of the window.
    path = [(1, (73.6 - AXIS) / 13.15), *((math.cos(a), -math.sin(a)) for a in np.linspace(0, math.pi, 37)), (-1, (73.6 - AXIS) / 13.15)]
    n = len(path)
    out.append(add("Sight channel", [Vector((x * r, y, AXIS + z * r)) * MM for y, r in ((126, 12.2), (133, 13.15), (171, 13.15)) for x, z in path],
                   [[k + i, k + i + 1, n + k + i + 1, n + k + i] for k in (0, n) for i in range(n - 1)], M["shell"], sharp=0))
    # The night lamp's lid on the right.
    lid = lathe("Lamp lid", [(-3.7, 8.1), (-3.6, 8.1), (-3.1, 7.6), (-3.1, .1)], M["steel"], n=48, caps=False, sharp=40)
    out += [placed(aside(lid, 1), 17.6, 150.3, 68.4), box("Lamp slot", (14.4, 14.56), (149.6, 151), (62, 74.8), M["dark"], bevel=0)]
    # Raised letters in the frame on the left, molded with the shell.
    name = text("P90 CAL 5.7x28", (0, 104, 63.6), 6.8, -1, M["shell"])
    name.data.transform(Matrix.Translation((-17.6 * MM, 0, 0)) @ Matrix.Diagonal((8, 1, 1, 1)))
    out.append(name)
    # The nose between the ears, stepped like the real one.
    nose = [(168, 55.3), (170, 55.1), (173.6, 54.4), (174.9, 46.4), (175.9, 34), (176.1, 22), (175.6, 12.6), (168, 12.6)]
    front = extrude("Receiver nose", nose, -11.6, 11.6, "X", M["shell"], bevel=1.2)
    cut(front, [box("s", (-9, 9), (174.4, 180), (39, 52), M["dark"], bevel=0), box("s", (-9, 9), (174.9, 180), (16, 35), M["dark"], bevel=0)])
    out.append(front)
    # The magazine's way in: a step down for its cap, and hooks shaped to let it tilt.
    out += [box("Bay plate", (-19, 19), (33.6, 107), (14.4, 19.2), M["steel"], bevel=.6), box("Bay step", (-19, 19), (106, 134), (12.5, 15.8), M["steel"], bevel=.4),
            extrude("Hook bar", [(137.9, 25), (139.8, 25.3), (141.6, 29.6), (141.6, 32), (140.7, 35.6), (139.4, 36)], -15, 15, "X", M["steel"], bevel=.6),
            extrude("Hook foot", [(120, 11.6), (127, 11.3), (141.6, 11.3), (141.6, 18.5), (139.6, 18.5), (139.2, 14.4), (124, 14.2)], -17, 17, "X", M["steel"], bevel=.5)]
    return out


HUMP = [(44, 77.4, .5, .5), None, (44, 81), (46.2, 83.4, 1.2, 1.2), (50.5, 84.4), (57, 87.6), (63.2, 92.6), (68.4, 97.4), (70.6, 98.6), None, (129.6, 98.6, 1.2, 1.2),
    None, (130.9, 84, 1, 1), (131.6, 75), (132, 66, .5, .5), None, (72, 66), None, (58, 77.4), None, (44, 77.4, .5, .5), None]


def sight(M):
    """The ring sight: its own housing between the shells, a tube with a lens at both ends, and the rear sight's plate."""
    out = []

    def width(y, z):
        return 17.1 - 3.7 * ease((z - 79) / 20)

    def bore(y, z):
        return np.sqrt(np.maximum(13.2 ** 2 - (z - AXIS) ** 2, 0))  # behind the tube
    rows = [lines(np.arange(46, 132, 6), AXIS + 13.19 * np.sin(np.radians(np.arange(-16, 90, 7.5))))]
    known = {}
    for side in (1, -1):
        out.append(relief("Sight housing", [trace(HUMP)], width, M["optic"], side, bore, [(circle(93, 81.5, 2.2, 24), -.8, .15)], rows, seam=0, known=known)[0])
        dome = lathe("Housing screw", [(-1., 1.9), (-.35, 1.8), (0, 1.2), (.1, .1)], M["rail"], n=28, caps=False, sharp=50)
        out.append(placed(aside(dome, side), side * (width(0, 81.5) - .35), 93, 81.5))
    c = (0, AXIS)
    wall = [(28, 12.2), (130.6, 12.2), (130.6, 13.7), (132.1, 13.7), (132.6, 13.2), (132.6, 12.), (131.6, 11.9), (128, 11.8), (112, 11.5), (111.4, 10.9), (110, 10.9), (109.4, 11.2),
            (90, 10.9), (89.4, 10.5), (88, 10.5), (87.4, 10.8), (64, 10.6), (63.4, 10.2), (62, 10.2), (61.4, 10.5), (30, 10.4), (28, 10.8), (28, 12.2)]
    out += [lathe("Sight tube", wall, M["dark"], c, 72, caps=False),
            lathe("Front lens", [(127 - 1.6 * (r / 11.6) ** 2, r) for r in (.05, 3, 6, 8.5, 10.4, 11.7)], M["glass"], c, 64, caps=False, sharp=0),
            lathe("Eye lens", [(34 + 1.4 * (r / 10.4) ** 2, r) for r in (.05, 3, 6, 8, 9.4, 10.5)], M["glass"], c, 64, caps=False, sharp=0),
            lathe("Eye ring", [(24.6, 10.9), (23.4, 11.4), (23.2, 12.6), (24.4, 13.5), (31, 13.5)], M["rubber"], c, 72, caps=False)]
    # A smooth ceiling over the magazine's way in.
    out.append(extrude("Sight floor", [(10.95, 55.6), (10.4, 54.5), (33.4, 52.6), (33.4, 53.5)], -22.45, 22.45, "X", M["shell"], bevel=.12))
    out.append(box("Roof plate", (-10.4, 10.4), (26.4, 45), (80.4, 81.7), M["optic"], bevel=.4))
    # Roof: end lips and the smoked window that gathers light.
    for y in (71.8, 128.3):
        out.append(box("Roof lip", (-12.2, 12.2), (y - 1.2, y + 1.2), (97.6, 100.2), M["optic"], bevel=.7))
    out += [box("Roof frame", (-9.6, 9.6), (78, 123), (98, 99.3), M["optic"], bevel=.4), box("Roof window", (-7.8, 7.8), (80, 121), (98.6, 99.45), M["window"], bevel=.3)]
    # The plate leans back along the strap's edge. Two notches for the eye beside the ring.
    half = [(0, 55.2), (21.2, 55.2), (18.5, 61.4), (18.5, 84.8), (17, 88.4), (15.3, 88.4), (15.3, 84.6), (13.2, 84.6), (13.2, 88.4), (11.6, 88.4), (10, 85.4), (0, 85.4)]
    plate = extrude("Rear sight", half + [(-x, z) for x, z in half[-2:0:-1]], 0, 2.6, "Y", M["shell"], bevel=.35)
    cut(plate, [pin("h", (0, -5, AXIS), (0, 9, AXIS), 11.95, M["dark"], n=64, bevel=0)])
    lean = .462
    plate.data.transform(Matrix(((1, 0, 0, 0), (0, 1, lean, (13.2 - 61.5 * lean) * MM), (0, 0, 1, 0), (0, 0, 0, 1))))
    out.append(plate)
    ring = [[(11.88 * math.cos(a), y, AXIS + 11.88 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 72, endpoint=False)] for y in (0, 30)]
    ring[0] = [(x, 13.4 + lean * (z - 61.5), z) for x, _, z in ring[0]]
    verts = [Vector(p) * MM for r in ring for p in r]
    out.append(add("Eye tunnel", verts, [[i, (i + 1) % 72, 72 + (i + 1) % 72, 72 + i] for i in range(72)], M["rubber"], sharp=0))
    return out


def barrel(M):
    out = [lathe("Barrel", [(-92, 8.6), (-91, 9.2), (-60, 9.2), (-58, 8.2), (120, 8.2), (120, 8.9), (178.8, 8.9), (178.8, 3)], M["steel"], n=80)]
    cut(out[0], [box("flat", sorted((s * 8.05, s * 12)), (172.6, 178.4), (-12, 12), M["dark"], bevel=0) for s in (1, -1)] + [lathe("bore", [(-95, 4), (-70, 2.85), (190, 2.85)], M["dark"], n=24)])
    hider = lathe("Flash hider", [(178.7, 8.4), (181.0, 8.4), (181.5, 10.1), (183.3, 10.1), (183.7, 8.5), (185.5, 8.5), (186.1, 10.3), (214, 10.3)], M["steel"], n=96)
    slant = box("slant", (-20, 20), (0, 30), (-40, 40), M["dark"], bevel=0)
    turn(slant, "X", (0, 0, 0), 13.5)
    slant.data.transform(Matrix.Translation((0, 206.9 * MM, 0)))
    ports = [turn(pin("port", (0, y, 4), (0, y, 14), 2.15, M["dark"], n=24, bevel=0), "Y", (0, 0, 0), a) for y in (194.4, 201.6) for a in (38, -38)]
    cut(hider, [slant, lathe("mouth", [(188.6, 3), (190.4, 7.6), (216, 7.9)], M["dark"], n=48), lathe("bore", [(170, 2.85), (190, 2.85)], M["dark"], n=24)] + ports)
    soften(hider, .3, 2)
    return out + [hider, pin("Bore end", (0, 40, 0), (0, 42, 0), 3.2, M["dark"], bevel=0)]


HANDLE = [(116.6, -8.4, 1, 1), (116.6, 4.4), (117.4, 5.6), (120, 5.8), (125, 5.9), (128.6, 6.8), (131, 8.1), (134.2, 8.7), (138.4, 7.8), (142, 5), (144, 1.2), (144.3, -2.6), (143, -6.6),
    (140, -9.6), (136.6, -11), (133, -11.3), (130, -10.8), (126.5, -10), (120, -9.9), (117.4, -9.7)]


def handle_height(y, z):
    """A finger's hook: a horseshoe with a tongue inside it. Its arms run down to the block with the screw."""
    r = np.hypot(np.maximum(y - 134.2, 0), z + 1.3)
    floor = 23.8 - 1.9 * ease((y - 124.2) / 1.2)
    arms = ease((r - 4.5 - 1.2 * ease((y - 125) / 7.5)) / 1.3)
    top = 23.8 + 3.2 * ease((y - 124.6) / 8.6) + .4 * np.exp(-((r - 8.2) / .5) ** 2) * ease((y - 131) / 4)
    return np.maximum(floor + (top - floor) * arms, floor + (23.4 - floor) * (1 - ease((r - 4.) / .45)))


def handles(M):
    out, known = [], {}
    ys = np.r_[124.2:125.4:.3, 125.4:134:.8]

    def around(r, grow):
        """A line around the tongue. The horseshoe's arms close in on it."""
        rs = r - 1.2 * (1 - ease((ys - 125) / 7.5)) * grow
        return np.vstack([np.c_[ys, -1.3 + rs], circle(134.2, -1.3, r, int(r * 5), 90, -90), np.c_[ys, -1.3 - rs][::-1]])
    creases = [around(r, 0) for r in (4., 4.45, 7.7, 8.2, 8.7)] + [around(5.7 + k * .325, 1) for k in range(5)]
    creases += [np.array([(y, z) for z in np.arange(-10, 6, .9)]) for y in (124.2, 124.5, 124.8, 125.1, 125.4)]
    for side in (1, -1):
        out.append(relief("Charging handle", [trace(HANDLE)], handle_height, M["gloss"], side, lambda y, z: np.full(len(y), 19.5), [(circle(122.7, -1.6, 2.7, 24), -1.6, .3)], creases=creases, seam=0, gap=1.4, known=known)[0])
        out.append(pin("Handle rivet", (side * 21.6, 122.6, -1.7), (side * 23.7, 122.6, -1.7), 2.1, M["rail"], bevel=.8))
        out.append(box("Slide rail", sorted((side * 18.2, side * 21.7)), (-24, 117), (-9.0, 3.1), M["rail"], bevel=.7))
        out.append(box("Slide rail groove", sorted((side * 21.6, side * 21.74)), (-24, 116), (-5.6, -5.2), M["dark"], bevel=0))
    return out


TRIGGER = [
    (30, -35, .7, .7), (30.6, -27), (34, -20.6), (41, -16.6), (51, -15.6), (60, -15.6), (69.5, -15.8), (80, -16.6), (90, -21), (96, -26, .7, .7), None, (94.6, -29.6, .7, .7),
    None, (94.6, -29.6, 1.4, 1.4), (89, -28.7), (84.4, -26.6), (80.4, -24, 2.6, 2.6), (77, -22.3),
    (72.5, -21.6), (67.2, -22), (62.6, -24.1), (58.8, -27.8), (56.6, -32.4), (55.6, -38), (55.9, -43.6), (56.9, -49.7, 2.6, 2.6), None, (56.9, -49.7, .7, .7), (38.2, -49.7), (33, -45.6),
    (30.4, -41), (30, -35, .7, .7), None]


def controls(M):
    """The trigger, the selector under it, and the latch behind the magazine."""
    known = {}
    moving = {"trigger": [relief("Trigger", [trace(TRIGGER)], lambda y, z: 9.6 + 0 * y, M["gloss"], side, seam=0, gap=3, known=known)[0] for side in (1, -1)]}
    dial = []
    for i in range(180):
        a = math.radians(i * 2)
        d = abs(((i * 2 + 180) % 360) - 180)  # from the front
        r = 11.6 if d < 40 else 12.4 - (.75 if d < 112 and int(d / 4.5) % 2 else 0)
        dial.append((r * math.sin(a), 51.1 + r * math.cos(a)))
    moving["selector"] = [extrude("Selector", dial, -56.4, -49.2, "Z", M["polymer"], bevel=.3, segments=2), pin("Selector stem", (0, 51.1, -58), (0, 51.1, -50), 3, M["steel"])]
    for side in (1, -1):
        letter = text("A", (side * 12.4, 0, -53.5), 3., side, M["paint"])
        letter.data.transform(Matrix.Translation((0, 51.1 * MM, 0)) @ Matrix.Rotation(math.radians(-32 * side), 4, "Z"))
        moving["selector"].append(letter)
    wings = []
    for side in (1, -1):
        shape = [(15, -146), (22.4, -146), (23.4, -145), (24.3, -136.6)]
        for i in range(4):
            shape += [(25.5, -136 + i * 1.5), (25.5, -135.1 + i * 1.5), (24.6, -134.8 + i * 1.5)]
        shape += [(24.4, -129.9), (18.4, -129.9), (18.4, -139), (15, -139)]
        wings.append(extrude("Latch wing", [(side * x, y) for x, y in shape], 18.3, 31.3, "Z", M["shell"], bevel=.35, segments=2))
    moving["latch"] = wings
    moving["bolt"] = bolt(M)
    return moving


def bolt(M):
    body = box("Bolt", (-12.6, 12.6), (-212, -92.6), (-9.2, 4.8), M["bright"], bevel=1.)
    cut(body, [box("g", (x - .8, x + .8), (-213, -96), (4, 6), M["dark"], bevel=0) for x in (-8.6, 8.6)] + [box("n", (-6, 6), (-138, -134), (3.6, 6), M["dark"], bevel=0), box("k", (-6, 6), (-190, -110), (-10, -8.4), M["dark"], bevel=0),
              lathe("face", [(-95, 4.2), (-90, 4.2)], M["dark"], n=32)])
    return [body, box("Extractor", (4.4, 7.2), (-118, -92.2), (-2, 2.4), M["steel"], bevel=.4)]


# The magazine. Fifty rounds lie crosswise in two rows, bullets to the left, and turn to face the barrel in the neck.

def magazine(M):
    """Parts that stay together, and those of the follower and the rounds."""
    r, y0, mid = 21.8, -114.5, 21.8
    ends = [y0 - r * math.sin(math.radians(a)) for a in (88.5, 86, 82, 77, 71, 64, 56, 47, 38, 29, 20, 10, 0)]
    ribs = [-91.6 + 18.5 * i for i in range(12)]
    ys = sorted(set(ends + [-111.4, -110.2, 125.4, 126.6, 133.4] + [y + d for y in ribs for d in (-1., -.45, .45, 1.)]))
    rings = []
    for y in ys:
        w = math.sqrt(max(r * r - min(0, y - y0) ** 2, 0))
        k = w / r
        sunk = .6 * float(ease(np.array((y + 111.4) / 1.2)) * ease(np.array((126.6 - y) / 1.2)))
        if any(abs(y - b) < .5 for b in ribs):
            sunk *= .25
        top = 39. - 1.2 * (1 - k) ** 2
        half = [(0, 20), (mid - 1.4, 20), (mid - .4, 20.4), (mid, 21.4), (mid, 22.5), (mid - sunk, 23), (mid - sunk, 36.2), (mid, 36.7), (mid, 37.7), (mid - .4, top - .35), (mid - 1.4, top),
                (8.4, top), (8., top + .5), (6.6, top + .5), (6.2, top), (0, top)]
        rings.append([(x * k, y, z) for x, z in half] + [(-x * k, y, z) for x, z in reversed(half[1:-1])])
    shell = loft("Magazine shell", rings, M["smoke"], sharp=30)
    # The follower's spring and the rounds show through it. These parts are solid.
    neck = [upright(lathe("Magazine neck", [(20.6, 20.9), (20.6, 22.1), (18.2, 22.1), (17.7, 21.8), (9.2, 21.8), (8.2, 21.1), (7.8, 19.6), (8.4, 17.6), (9.6, 17.6), (9.6, 20.9), (20.6, 20.9)], M["shell"], n=80, caps=False, sharp=40), WELL)]
    for side in (1, -1):  # the lips on both sides of the opening
        lip = [(side * x, WELL + y) for x, y in circle(0, 0, 18.6, 25, -72, 72)]
        neck.append(extrude("Magazine lip", lip, 8.1, 9.8, "Z", M["shell"], bevel=.35))
    fixed = [shell] + neck + [box("Neck roof", (-7, 7), (WELL - 20, WELL + 20), (17.2, 17.8), M["dark"], bevel=0),
             extrude("Magazine collar", [(-128, 20.7), (-128, 18.3), (-105, 18.2), (-100.5, 18.6), (-95.4, 20.6), (-95.4, 20.9), (-128, 20.9)], -22.2, 22.2, "X", M["shell"], bevel=.4)]
    cap = [(127.8, 43.4), (134.6, 43.6), (136.6, 42.6), (137.2, 40.6), (137.2, 19.4), (136.6, 17.4), (134.6, 16.4), (127.8, 16.6), (127.8, 19.7), (132.8, 19.9), (132.8, 39.3), (127.8, 39.5)]
    fixed.append(extrude("Magazine cap", cap, -22.2, 22.2, "X", M["shell"], bevel=.7))
    for x, y in ((0, -131.5), (13.5, -125), (-13.5, -125), (0, -109.5)):
        fixed.append(pin("Magazine stud", (x, y, 37.4), (x, y, 39.5), 1.2, M["shell"], n=20, bevel=.35))
    for i, n in enumerate((10, 20, 30, 40)):
        fixed.append(ontop(str(n), (-13.6, -84 + 4 + 40 * (i + .6), 38.96), 4.2, M["smoke"]))
    fixed.append(ontop("CAL 5.7x28", (0, 108, 38.96), 5., M["smoke"]))
    follower = [extrude("Follower", [(93, 21), (92, 24), (93.4, 29.6), (96.4, 32), (96.4, 36.8), (103, 37.8), (111, 37.8), (113, 36), (113, 23), (111, 21)], -20.4, 20.4, "X", M["follower"], bevel=1.)]
    fixed += [spring("Spring packed", 113, 132, 15, M["bright"]), spring("Spring stretched", 113 + EMPTY, 132, 15, M["bright"])]
    return fixed, follower, rounds(M)


def ontop(body, where, size, mat):
    """Molded figures that the player reads from behind."""
    o = text(body, (0, 0, 0), size, 1, mat)
    o.name = "Molded " + body
    o.data.transform(Matrix.Translation(Vector(where) * MM) @ Matrix(((0, 1, 0, 0), (0, 0, 1, 0), (1, 0, 0, 0), (0, 0, 0, 1))))
    return o


def spring(name, y0, y1, turns, mat):
    """A flat coil that fills the magazine's section."""
    path = []
    for i in range(turns * 20 + 1):
        a = 2 * math.pi * i / 20
        c, s = math.cos(a), math.sin(a)
        path.append((math.copysign(abs(c) ** .5, c) * 16.5, y0 + (y1 - y0) * i / (turns * 20), 29.4 + math.copysign(abs(s) ** .7, s) * 6.4))
    return tube(name, path, .62, mat, n=8)


CASE = [(0, 3.3), (.35, 3.9), (1.1, 3.9), (1.4, 3.2), (2.5, 3.2), (3.1, 3.95), (22.4, 3.9), (25., 3.2), (28.9, 3.2)]


def cartridge(M, base, bullet=True, crosswise=False, turned=0., name="Case"):
    """A 5.7x28 mm round, 40.5 mm long, whose base sits at base and which points at the barrel, or to the left."""
    out = [lathe(name, [(-.05, .1), (-.05, 1.7), (.12, 1.9), (.12, 2.2), (0, 2.4)] + CASE + ([] if bullet else [(28.9, 2.8), (6, 2.8), (6, .1)]), M["brass"], n=28, caps=False, sharp=40)]
    if bullet:
        out.append(lathe(name + " bullet", [(28.6, 2.84), (31, 2.84), (34, 2.45), (37, 1.7), (39.4, .8), (40.4, .25), (40.5, .02)], M["copper"], n=24, caps=False, sharp=0))
    for o in out:
        if crosswise:
            o.data.transform(Matrix.Rotation(math.radians(90 - turned), 4, "Z"))
        o.data.transform(Matrix.Translation(Vector(base) * MM))
    return out


def rounds(M):
    """Case and bullet meshes for all fifty, joined to one object each."""
    spots = [(-84 + 8 * i, 33.4, 0) for i in range(22)] + [(-80 + 8 * i, 26.2, 0) for i in range(22)]
    spots += [(-90.4, 28., 0), (-97.2, 32.8, 0), (-105, 32.8, 0), (-112.2, 29., 6), (-113.6, 20.6, 40), (WELL, 12.6, 90)]
    made = [[], []]
    for y, z, a in spots:
        t = math.radians(a)
        for o, group in zip(cartridge(M, (20.3 * math.cos(t), y - 20.3 * math.sin(t), z), True, True, a, "Round"), made):
            group.append(o)
    out = []
    for group, name in zip(made, ("Round cases", "Round bullets")):
        verts, faces, n = [], [], 0
        for o in group:
            verts += [v.co.copy() for v in o.data.vertices]
            faces += [[n + i for i in p.vertices] for p in o.data.polygons]
            n = len(verts)
            bpy.data.objects.remove(o, do_unlink=True)
        out.append(add(name, verts, faces, M["brass" if name.endswith("cases") else "copper"], sharp=40))
    return out


BONES = dict(  # name: (head, tail, parent) in millimeters
    root=((0, 0, 0), (0, 60, 0), None), bolt=((0, -150, 0), (0, -92, 0), "root"), charging_handle=((0, 122, -1), (0, 144, -1), "root"), trigger=((0, 55, -36), (0, 70, -36), "root"),
    selector=((0, 51.1, -52), (0, 51.1, -72), "root"), latch=((0, -146, 25), (0, -130, 25), "root"), magazine=((0, 135, 20), (0, 60, 20), "root"),
    follower=((0, 92, 29), (0, 112, 29), "magazine"), rounds=((0, -84, 29), (0, 88, 29), "magazine"))


def rig(fixed, moving):
    data = bpy.data.armatures.new("P90 rig")
    arm = bpy.data.objects.new("P90 rig", data)
    bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for name, (a, b, parent) in BONES.items():
        e = data.edit_bones.new(name)
        e.head, e.tail = Vector(a) * MM, Vector(b) * MM
        if parent:
            e.parent = data.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.context.view_layer.update()
    for bone, parts in [("root", fixed)] + list(moving.items()):
        p = arm.pose.bones[bone]
        back = (arm.matrix_world @ p.matrix @ Matrix.Translation((0, p.length, 0))).inverted()
        for o in parts:
            o.parent, o.parent_type, o.parent_bone, o.matrix_parent_inverse = arm, "BONE", bone, back
    return arm


def load(arm, full=True):
    """Shows the magazine with its fifty rounds, or empty with the follower at the rear."""
    slide(arm, "follower", (0, 0 if full else EMPTY, 0))
    for o in arm.children:
        if o.name.startswith(LOADED + DRAINED):
            o.hide_render = o.hide_viewport = full != o.name.startswith(LOADED)


def build():
    clear()
    M = materials()
    fixed = frame(M) + butt(M) + receiver(M) + sight(M) + barrel(M)
    moving = controls(M)
    moving["charging_handle"] = handles(M)
    moving["magazine"], moving["follower"], moving["rounds"] = magazine(M)
    arm = rig(fixed, moving)
    load(arm)
    return arm, M


if __name__ == "__main__":
    build()
    out = sys.argv[sys.argv.index("--") + 1]
    bpy.ops.wm.save_as_mainfile(filepath=str(Path(out).resolve()), compress=True)
    print("PARTS", len(bpy.data.objects), "VERTS", sum(len(o.data.vertices) for o in bpy.data.objects if o.type == "MESH"))
