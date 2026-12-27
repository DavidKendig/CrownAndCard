# SPDX-License-Identifier: AGPL-3.0-or-later
"""Builds and rigs the M9 service pistol, an early one with the angled dust cover.

Outlines are measured from public domain photos on Wikimedia Commons: "M9 Pistol (7414627354)" (right side),
"M9-pistolet" (left side), "M9 DA-SN-91-11017" and "M9 main parts" (stripped), "KJW Beretta M9 GBB" (left front).

    blender --background --factory-startup --python tools/weapons/m9.py -- out.blend

At rest the slide is forward, the hammer down, the trigger forward and the safety on fire (levers level). What moves, in
gun space (m16a4.slide() shifts in millimeters, then turns in degrees around the bone's head):

    slide        y 0 to -50 in recoil, -LOCKED on the slide stop
    barrel       y -3, z -3, X +.7 while the slide is more than 6 mm back, on its way there in between
    spring       use squeeze(arm, back): it shortens between the guide rod's head and the slide
    hammer       X +COCKED cocked, up to X +60 while the slide passes over it
    trigger      X -6 at rest while the hammer is cocked, X -15 pulled
    slide_stop   X -STOP while it holds the slide
    safety       X -64 on safe, which covers the red dots
    mag_release  x +1.8 pressed (the button is on the left)
    magazine     leaves along DOWN; hide its "Case" and "Bullet" parts in an empty one, and its "Follower" in a full one
"""
import math
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.geometry import delaunay_2d_cdt
from mathutils.kdtree import KDTree

sys.path.insert(0, str(Path(__file__).resolve().parent))
from kit import (MM, add, box, clear, extrude, hull, lathe, loft, material, pin, smooth, tube, turn)  # noqa: E402
from m16a4 import text  # noqa: E402

# 1855 photo pixels span the pistol's 217 mm. The camera looks down by 12 degrees, so a point x mm nearer to it than the
# middle of the gun appears lower. The rest straightens the photo's lean and lens against the other two photos.
K = 217 / 1855


def P(px, py, x=0.):
    z = ((186 + (1870 - px) * .0076 - py) * K + .21 * x) / .978
    y = (px - 300) * K
    return y + .8 * (1 - ((y - 80) / 108) ** 2) + .017 * min(z, 0), z


def Q(px, py, x=0.):
    """The same for the left photo, whose camera looks up at the slide."""
    z = ((96.7 + (px - 60) * .0145 - py) * .1997 - .19 * x) / .985
    return 188 - (px - 34.5) * .1997 - .0125 * min(z, 0), z


def outline(*points, x=0.):
    return [P(*p) if len(p) > 2 else P(*p, x) for p in points]


def left(*points, x=0.):
    return [Q(*p) if len(p) > 2 else Q(*p, x) for p in points]


MUZZLE, PORT, NOSE = 188., 63.2, 160.  # the barrel's end, the front of the slide's rear block, the end of its flat sides
FLAT, CREASE, TOP, LOW = 14., -5., 8.6, -17.4  # the slide's half width, the edge along its side, its top and its bottom
LOCKED, COCKED, STOP = 45., 50., 6.
RAKE = .236  # the magazine leans forward by this much per millimeter of height
DOWN = tuple(Vector((0, -RAKE, -1)).normalized())  # the way it leaves


# Materials

def metal(name, color, rough, shine, bare, wear, grain, mottle=.18, edge=.22, worn=.30, **more):
    """kit's material, with edges rounded and worn over tenths of a millimeter to suit a small gun."""
    m = material(name, color, rough, shine, bare, wear, grain, mottle, **more)
    t = m.node_tree
    for n in list(t.nodes):
        if n.type == "BEVEL":
            n.inputs["Radius"].default_value = worn * MM
    if edge:
        n = t.nodes.new("ShaderNodeBevel")
        n.samples, n.inputs["Radius"].default_value = 6, edge * MM
        for b in [b for b in t.nodes if b.type == "BUMP" and not b.inputs["Normal"].is_linked]:
            t.links.new(n.outputs["Normal"], b.inputs["Normal"])
    return m


def materials():
    return dict(
        slide=metal("Slide steel", (.032, .032, .035), .40, .75, (.40, .39, .38), .74, (1900., .07), worn=.42),
        frame=metal("Frame alloy", (.070, .071, .077), .47, .55, (.38, .38, .375), .62, (1700., .09), edge=.3, worn=.4),
        barrel=metal("Barrel steel", (.075, .073, .072), .34, .8, (.45, .44, .42), .8, (1600., .055)),
        steel=metal("Black steel", (.024, .024, .026), .30, .75, (.42, .41, .395), .9, (1700., .06)),
        bright=metal("Bare steel", (.33, .325, .315), .30, 1., (.70, .69, .67), .7, (1300., .12), .25),
        polymer=metal("Grip plastic", (.019, .019, .021), .46, 0., (.08, .08, .085), .8, (900., .22), .14, edge=.3, worn=.35),
        checker=metal("Checkered plastic", (.021, .021, .023), .44, 0., (.10, .10, .105), .9, (900., .15), .14, edge=.08, worn=.12),
        mag=metal("Magazine steel", (.045, .046, .050), .30, .85, (.48, .47, .45), .9, (1300., .055), .25),
        follower=metal("Follower plastic", (.115, .118, .122), .45, 0., (.25, .25, .25), .6, (700., .25)),
        brass=material("Cartridge brass", (.72, .47, .17), .24, 1., None, 0., (600., .05), .12),
        copper=material("Bullet jacket", (.62, .30, .16), .28, 1., None, 0., (600., .05), .12),
        red=material("Red paint", (.62, .010, .012), .35, 0., None, 0., (900., .1), .08, coat=.5),
        dot=material("Sight dot", (.86, .86, .83), .5, 0., None, 0., (900., .1), .03, emit=((1, 1, .97), .12)),
        paint=material("Engraving", (.26, .26, .25), .7),
        dark=material("Inside", (.004, .004, .005), .8))


# Shapes

def carve(o, cutters):
    """Subtracts closed meshes with the fast solver, which copes with many small cuts."""
    for c in cutters:
        m = o.modifiers.new("Cut", "BOOLEAN")
        m.object, m.operation, m.solver = c, "DIFFERENCE", "MANIFOLD"
    bpy.context.view_layer.update()
    mesh = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    o.modifiers.clear()
    o.data = mesh
    for c in cutters:
        bpy.data.objects.remove(c, do_unlink=True)
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    mesh.set_sharp_from_angle(angle=math.radians(30))
    return o


def fuse(parts):
    """One object from several that share a material."""
    verts, faces, n = [], [], 0
    for o in parts:
        verts += [v.co.copy() for v in o.data.vertices]
        faces += [[i + n for i in p.vertices] for p in o.data.polygons]
        n = len(verts)
    whole = add(parts[0].name, verts, faces, parts[0].data.materials[0])
    for o in parts:
        bpy.data.objects.remove(o, do_unlink=True)
    return whole


def dense(points, step):
    """A closed outline, counterclockwise, without edges longer than step."""
    p = np.array(points)
    p = p[np.hypot(*(p - np.roll(p, 1, 0)).T) > 1e-3]
    if np.sum(p[:, 0] * np.roll(p[:, 1], -1) - np.roll(p[:, 0], -1) * p[:, 1]) < 0:
        p = p[::-1]
    out = []
    for a, b in zip(p, np.roll(p, -1, 0)):
        n = max(1, math.ceil(np.hypot(*(b - a)) / step))
        out += [a + (b - a) * k / n for k in range(n)]
    return np.array(out)


def measure(points, loops):
    """For each point: whether it is inside the loops, how far from them, and the nearest edge with the share along it."""
    a, b = np.concatenate(loops), np.concatenate([np.roll(q, -1, 0) for q in loops])
    d = b - a
    inside, away, which, share = [], [], [], []
    for p in np.array_split(points, max(1, len(points) // 3000)):
        v = p[:, None] - a[None]
        t = np.clip((v * d).sum(2) / (d * d).sum(1), 0, 1)
        far = np.hypot(*np.moveaxis(v - d * t[..., None], 2, 0))
        i = far.argmin(1)
        k = np.arange(len(p))
        up = (a[:, 1] > p[:, None, 1]) != (b[:, 1] > p[:, None, 1])
        with np.errstate(divide="ignore", invalid="ignore"):
            inside.append((up & (p[:, None, 0] < a[:, 0] + (p[:, None, 1] - a[:, 1]) * d[:, 0] / d[:, 1])).sum(1) % 2 == 1)
        away.append(far[k, i])
        which.append(i)
        share.append(t[k, i])
    return tuple(np.concatenate(v) for v in (inside, away, which, share))


def depth(y, z, poly):
    """How far inside a polygon each point lies. Negative outside."""
    p = np.stack([np.ravel(y), np.ravel(z)], 1)
    inside, away, *_ = measure(p, [np.array(poly)])
    return np.where(inside, away, -away).reshape(np.shape(y))


def far(y, z, line):
    """How far each point is from an open line."""
    a = np.array(line)
    a, d = a[:-1], a[1:] - a[:-1]
    v = np.stack([y, z], -1)[..., None, :] - a
    t = np.clip((v * d).sum(-1) / (d * d).sum(1), 0, 1)
    return np.hypot(*np.moveaxis(v - d * t[..., None], -1, 0)).min(-1)


def ramp(v, a, b):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def relief(name, shape, height, edge, mat, holes=(), step=.5, side=0, base=0., sharp=42, lines=()):
    """A plate cut from the (y, z) outline shape. height(y, z, side) is its half thickness for arrays of points.

    edge(y, z) -> (radius, share of the thickness left at the rim, exponent of the curve), numbers or arrays, rounds it
    toward the outline.
    side 1 or -1 makes only that half, on a back at x = base, a number or a function of (y, z).
    lines are closed loops that get their own edges, for steps in the height."""
    loops = [dense(shape, step)] + [dense(h, step)[::-1] for h in holes]
    B = np.concatenate(loops)
    N = []
    for q in loops:
        t = np.roll(q, -1, 0) - np.roll(q, 1, 0)
        N.append(np.stack([-t[:, 1], t[:, 0]], 1) / np.hypot(*t.T)[:, None])
    N = np.concatenate(N)
    reach = np.broadcast_to(edge(*B.T)[0], len(B))[:, None]
    lines = [dense(q, step) for q in lines]
    borders, start = [], 0
    for q in loops + lines:
        borders.append(start + np.roll(np.arange(len(q)), -1))
        start += len(q)
    borders = np.concatenate(borders)
    marks = np.concatenate(lines) if lines else np.zeros((0, 2))
    tree = KDTree(len(marks) + 9 * len(B))
    for i, p in enumerate(marks):
        tree.insert((*p, 0), i)
    tree.balance()
    points = [B, marks]
    for u in (.012, .05, .12, .22, .36, .54, .76, 1.):
        p = B + N * reach * u
        inside, away, *_ = measure(p, loops)
        p = p[inside & (away > .93 * u * reach[:, 0])]
        points.append(p if not lines else np.array([v for v in p if tree.find((*v, 0))[2] > .3 * step]).reshape(-1, 2))
    near = np.concatenate(points[1:])
    tree = KDTree(len(near))
    for i, p in enumerate(near):
        tree.insert((*p, 0), i)
    tree.balance()
    lo, hi = B.min(0), B.max(0)
    g = np.stack(np.meshgrid(np.arange(lo[0], hi[0], step), np.arange(lo[1], hi[1], step)), 2).reshape(-1, 2)
    g[:, 0] += (np.round((g[:, 1] - lo[1]) / step) % 2) * step / 2
    inside, away, *_ = measure(g, loops)
    points.append(np.array([p for p in g[inside & (away > .5 * step)] if tree.find((*p, 0))[2] > .55 * step]).reshape(-1, 2))
    verts, _, tris, *_ = delaunay_2d_cdt([Vector(p) for p in np.concatenate(points)], [(i, int(j)) for i, j in enumerate(borders)], [], 0, 1e-5)
    V, T = np.array([tuple(v) for v in verts]), np.array(tris)
    T = T[measure(V[T].mean(1), loops)[0]]
    away = measure(V, loops)[1]
    r, f, e = edge(*V.T)
    curve = f + (1 - f) * (1 - (1 - np.clip(away / r, 0, 1)) ** e) ** (1 / e)
    back = base(*V.T) if callable(base) else np.full(len(V), base)

    def face(s):
        return np.column_stack([s * (back + (height(V[:, 0], V[:, 1], s) - back) * curve), V])
    a = face(side or 1)
    b = np.column_stack([side * back, V]) if side else face(-1)
    n = len(V)
    count = {}
    for x, y, z in T.tolist():
        for q in ((x, y), (y, z), (z, x)):
            k = tuple(sorted(q))
            count[k] = None if k in count else q
    faces = T.tolist() + [[x + n, z + n, y + n] for x, y, z in T.tolist()] + [[q[1], q[0], q[0] + n, q[1] + n] for q in count.values() if q]
    o = add(name, np.concatenate([a, b]) * MM, faces, mat)
    m = bmesh.new()
    m.from_mesh(o.data)
    bmesh.ops.remove_doubles(m, verts=m.verts, dist=.004 * MM)
    bmesh.ops.delete(m, geom=[v for v in m.verts if not v.link_faces], context="VERTS")
    bmesh.ops.recalc_face_normals(m, faces=m.faces)
    m.to_mesh(o.data)
    m.free()
    o.data.set_sharp_from_angle(angle=math.radians(sharp))
    return o


def rounded(x0, x1, y0, y1, r, n=6):
    """A rectangle with round corners."""
    out = []
    for cx, cy, a in ((x1 - r, y1 - r, 0), (x0 + r, y1 - r, 90), (x0 + r, y0 + r, 180), (x1 - r, y0 + r, 270)):
        out += [(cx + r * math.cos(math.radians(a + 90 * k / n)), cy + r * math.sin(math.radians(a + 90 * k / n))) for k in range(n + 1)]
    return out


def oval(a, b, r, n=10):
    """A slot with round ends around the line from a to b."""
    q = math.atan2(b[1] - a[1], b[0] - a[0])
    return [(c[0] + r * math.cos(q + s + math.pi * k / n), c[1] + r * math.sin(q + s + math.pi * k / n)) for c, s in ((b, -math.pi / 2), (a, math.pi / 2)) for k in range(n + 1)]


def tilted(points, x0, x1, at, degrees, mat):
    """A plate over (y, z) points around the middle at, which faces outward and up by degrees. Side is the sign of x."""
    side = 1 if x1 > 0 else -1
    o = extrude("t", [(y, z) for y, z in points], *sorted((x0, x1)), "X", mat)
    return turn(o, "Y", (at[0], 0, at[1]), -side * degrees)


# The slide

def back(z):
    """Where the middle of the slide's rear face lies at height z."""
    return float(np.interp(z, (-17.6, -14, -9, -4, 1, 5, 8.6), (-15.5, -14.6, -12.9, -10.2, -6.6, -3.0, 1.0)))


def behind(shift=0.):
    """Everything behind the slide's rear face, which is curved both ways."""
    xs, zs = np.linspace(-20, 20, 33), np.linspace(-26, 16, 36)
    n, m = len(xs), len(zs)
    verts = [(x, back(z) + 3.6 * (abs(x) / 14) ** 2.6 + shift, z) for z in zs for x in xs] + [(x, -60, z) for z in zs for x in xs]
    faces = []
    for k in (0, n * m):
        faces += [[k + j * n + i, k + j * n + i + 1, k + (j + 1) * n + i + 1, k + (j + 1) * n + i] for j in range(m - 1) for i in range(n - 1)]
    rim = [i for i in range(n)] + [j * n + n - 1 for j in range(1, m)] + [(m - 1) * n + i for i in range(n - 2, -1, -1)] + [j * n for j in range(m - 2, 0, -1)]
    faces += [[a, b, b + n * m, a + n * m] for a, b in zip(rim, rim[1:] + rim[:1])]
    return add("behind", [Vector(v) * MM for v in verts], faces, bpy.data.materials["Slide steel"])


def section(y):
    """Half of the slide's outline at y, from the top down. Ahead of NOSE the sides scoop inward."""
    t = max(0., min(1., (y - NOSE) / 9))
    wide = FLAT - 2.6 * (1 - (1 - t) ** 2)
    ledge = .9 * (1 - t) + .06
    crease = CREASE + 6.2 * math.sin(math.pi / 2 * min(1, t * 1.05)) ** 1.15
    low = LOW + 3.3 * max(0., min(1., (y - NOSE) / 18.5)) ** .8
    top = TOP if y < NOSE else 9.7
    curve = []
    for i in range(25):
        a = math.pi / 2 * i / 24
        curve.append((3.3 + (wide - ledge - 3.3) * math.sin(a) ** (2 / 2.3), crease + (top - crease) * math.cos(a) ** (2 / 2.3)))
    foot = (8., -18.6) if y > NOSE else (8., LOW)
    return [(0, top), *curve, (wide, crease), (wide, low), foot, (0, foot[1])]


def slider(M):
    steel = M["slide"]
    rings = []
    for y, k in [(-22, 1), (NOSE, 1), (NOSE + .02, 1)] + [(NOSE + d, 1) for d in (.7, 1.5, 2.4, 3.4, 4.5, 5.8, 7.2, 9, 12, 15, 18)] + [(178.7, 1), (179.1, .965)]:
        half = section(y)
        rings.append([(x * k, y, z * k) for x, z in half] + [(-x * k, y, z * k) for x, z in reversed(half[1:-1])])
    body = loft("Slide", rings, steel)
    dark = M["dark"]
    cuts = [behind()]
    cuts.append(box("hammer slot", (-4.2, 4.2), (-30, .8), (-20, 7.7), dark, bevel=0))
    cuts.append(box("rear cavity", (-10.9, 10.9), (-30, 62.6), (-30, -8.2), dark, bevel=0))
    cuts.append(box("front cavity", (-10.9, 10.9), (62, 159.4), (-30, -4.2), dark, bevel=0))
    port = [(PORT, 20), (PORT, 8.7), (PORT + .7, 1.6), (PORT + 1., -.7), (PORT + 1.9, -2.2), (PORT + 3.4, -3), (86.2, -3), (87, -2.7), (88.3, -1), (89, -.7), (156.6, -.7)]
    port += [(158.6, -.3), (160.4, .7), (162.4, 2.1), (164, 3.8), (165.3, 6), (166.2, 8.2), (166.6, 9.9), (166.7, 20)]
    cuts.append(extrude("open top", port, -30, 30, "X", dark))
    cuts.append(box("channel", (-7.95, 7.95), (PORT + .9, 159), (-6, 2.4), dark, bevel=0))
    cuts.append(lathe("barrel hole", [(150, 7.55), (190, 7.55)], dark, n=64))
    cuts.append(lathe("breech", [(61.6, 5.2), (70, 5.2)], dark, n=40))
    grooves = []
    middle = (CREASE + LOW) / 2
    for i in range(20):
        c = 23 + i * 1.87
        for s in (1, -1):
            across = ((FLAT + .5, -.72), (FLAT + .5, .72), (FLAT - 1.05, .1), (FLAT - 1.05, -.1))
            verts = [(s * x * MM, (c + dy + (z - middle) * .2) * MM, z * MM) for z in (LOW - 1, CREASE + .15) for x, dy in across]
            grooves.append(add("g", verts, [[0, 1, 2, 3], [4, 5, 6, 7]] + [[k, (k + 1) % 4, 4 + (k + 1) % 4, 4 + k] for k in range(4)], dark))
    cuts.append(fuse(grooves))
    # Extractor, its pin, and the levers' recesses with their drums.
    cuts.append(tilted(oval((30.4, 0), (72, 0), 2.15), 10.1, 16, (11.1, 3.55), 27, dark))
    cuts[-1].data.transform(Matrix.Translation((0, 0, 3.55 * MM)))
    fan = [(1.8, -4), (2.1, -4.7), (5.3, -9.9), (8.4, -14.6), (9.7, -15.9), (11.3, -16.3), (13, -15.8), (15.4, -14.2), (18.4, -11.4), (20.6, -7.9), (21.5, -4.9), (21.6, -4)]
    for s in (1, -1):
        cuts.append(extrude("fan", fan[:3] + smooth(fan[3:11], 4) + fan[-1:], *sorted((s * 13.3, s * 20)), "X", dark))
        cuts.append(pin("drum hole", (s * 9, *DRUM), (s * 20, *DRUM), 5.25, dark, n=48, bevel=0))
        cuts.append(pin("pin hole", (s * 8, 20.3, 3.7), (s * 13, 20.3, 6.9), 1.25, dark, n=24, bevel=0))
    cuts.append(box("block recess", (-2.5, 2.5), (15.6, 25.9), (8.1, 12), dark, bevel=0))
    cuts.append(pin("top hole", (0, 39.6, 7.6), (0, 39.6, 12), 1., dark, n=24, bevel=0))
    cuts.append(box("stop notch", (-12.7, -10.5), (80.5, 88.5), (-20, -14.8), dark, bevel=0))
    out = [carve(body, cuts)]
    # The round boss below the barrel holds the recoil spring.
    boss = [(-7.6, -13), (7.6, -13)] + [(7.6 * math.cos(a), -19.8 - 7.6 * math.sin(a)) for a in (math.pi * i / 24 for i in range(25))]
    lobe = extrude("Slide boss", boss, 160.4, 179.05, "Y", steel, bevel=.45, segments=2)
    out.append(carve(lobe, [lathe("spring bore", [(150, 5.7), (174, 5.7)], dark, (0, -20.6), 40), lathe("rod hole", [(170, 3.45), (190, 3.45)], dark, (0, -20.6), 40)]))
    claw = tilted([(PORT + .25, 1.86), *oval((30.6, 0), (60.6, 0), 1.86)[11:], (PORT + .25, -1.86)], 9., 10.85, (11.1, 3.55), 27, M["steel"])
    claw.name = "Extractor"
    claw.data.transform(Matrix.Translation((0, 0, 3.55 * MM)))
    out.append(turn(claw, "Z", (11.1, 56, 3.55), -.9))  # its rear end lies deeper
    out.append(box("Extractor claw", (7.6, 10.4), (57, PORT - .3), (2, 5.2), M["steel"], bevel=.3))
    for s in (1, -1):
        p = pin("Slide pin", (s * 8, 20.3, 3.7), (s * 10.65, 20.3, 5.4), 1.05, M["bright"], n=24, bevel=.15)
        out.append(carve(p, [pin("h", (s * 10.2, 20.3, 5.11), (s * 13, 20.3, 6.9), .5, dark, n=16, bevel=0)]))
    out += [box("Firing pin block", (-2.32, 2.32), (15.8, 25.7), (7, 8.62), M["steel"], bevel=.2), pin("Slide top pin", (0, 39.6, 7), (0, 39.6, 8.4), .85, M["steel"], n=20, bevel=.15),
            pin("Firing pin", (0, -.6, 0), (0, 4, 0), 2.3, M["bright"], n=28, bevel=.35), pin("Firing pin hole", (0, 60.9, 0), (0, 61.65, 0), 1., dark, n=16, bevel=0)]
    # Sights: a blade in front, a dovetailed notch behind, three dots.
    blade = outline((1741, 120), (1743, 108), (1752, 81.5), (1758, 79), (1768, 79.5), (1782, 83), (1795, 89), (1808, 97), (1818, 105), (1829, 120), x=1.7)
    out.append(extrude("Front sight", blade, -1.7, 1.7, "X", steel, bevel=.22, segments=2))
    notch = outline((343, 164), (363, 106), (366, 104), (386, 104), (389, 106), (410, 164), x=7)
    rear = extrude("Rear sight", notch, -7.2, 7.2, "X", M["steel"], bevel=.28, segments=2)
    out.append(carve(rear, [box("notch", (-1.65, 1.65), (-10, 30), (9.7, 20), dark, bevel=0)]))
    out += [spot((x, *mid(a, b, t)), a, b, r, M) for x, (a, b), t, r in ((0, blade[1:3], .62, .95), (4.3, notch[:2], .70, 1.), (-4.3, notch[:2], .70, 1.))]
    out.append(text("U.S. 9mm M9", (-FLAT - .01, 128, -12.6), 3.1, -1, M["paint"]))
    out.append(text("ASSY 9346487", (FLAT + .01, 112, -12.2), 2.5, 1, M["paint"]))
    for s in (1, -1):
        out.append(pin("Red dot", (s * 12.9, 10.8, -12.2), (s * 13.36, 10.8, -12.2), 1.5, M["red"], n=28, bevel=.12))  # just proud of the slide, or the two flicker
    return out


def mid(a, b, t):
    return a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t


def spot(at, a, b, r, M):
    """A white dot on the rear face that runs from a up to b."""
    n = Vector((0, a[1] - b[1], b[0] - a[0])).normalized()
    c = Vector(at)
    return pin("Sight dot", c - n * .3, c + n * .06, r, M["dot"], n=28, bevel=.04)


DRUM = 5.4, .3  # the axis of the safety: y and z


def levers(M):
    """Both safety levers, level as on fire. They turn together, down on safe."""
    y, z = DRUM
    out = [pin("Safety drum", (-15.2, y, z), (15.2, y, z), 4.95, M["steel"], n=48, bevel=.35)]
    carve(out[0], [box("slot", (s * 15.9 - 1.6, s * 15.9 + 1.6), (y - 9, y + 9), (z + .9, z + 2.1), M["dark"], bevel=0) for s in (1, -1)])
    for s in (1, -1):
        rings = []
        # Along the lever: how far ahead, its lower and upper edge, its inner and outer face.
        for ahead, lo, hi, a, b in ((-4.1, -2.0, .2, 14.6, 15.9), (-3.4, -3.4, .7, 14.6, 16.5), (-1.5, -4.4, .8, 14.6, 17), (1.5, -4.3, .8, 14.7, 17.2), (5, -3.6, 1.1, 15, 17.6), (8, -3.2, 1.7, 15.3, 18.4),
                                    (11, -3.1, 2.2, 15.6, 19), (13, -2.9, 2.1, 15.8, 19), (14.3, -2.2, 1.5, 16, 18.7), (14.9, -1.3, .7, 16.3, 18.2)):
            ring = []
            for i in range(32):
                q = 2 * math.pi * i / 32
                c, d = math.cos(q), math.sin(q)
                u, v = math.copysign(abs(c) ** (2 / 3.4), c), math.copysign(abs(d) ** (2 / 3.4), d)
                ring.append((s * ((a + b) / 2 + u * (b - a) / 2), y + ahead, z + (lo + hi) / 2 + v * (hi - lo) / 2))
            rings.append(ring)
        o = loft("Safety lever", [[tuple(p) for p in r] for r in zip(*[smooth(list(line), 4) for line in zip(*rings)])], M["steel"], sharp=60)
        dish = [box("rib", (s * 18.65 - .5, s * 18.65 + .5), (y + 8.2 + k * 1.5, y + 8.8 + k * 1.5), (z - 9, z + 9), M["dark"], bevel=0) for k in range(4)]
        out.append(carve(o, dish))
    return out


# The barrel and what is under it

def barrel(M):
    steel, dark = M["barrel"], M["dark"]
    tube_ = lathe("Barrel", [(PORT + .1, 6.8), (PORT + .5, 7.2), (186.7, 7.2), (187.6, 6.95), (188, 6.4), (188, 0)][:-1], steel, n=96)
    bore = [lathe("bore", [(60, 4.5), (188.6, 4.5)], dark, n=48), lathe("crown", [(187.1, 4.4), (189, 6.3)], dark, n=48), lathe("chamber", [(60, 4.98), (82.4, 4.95)], dark, n=48)]
    lands = [turn(box("land", (-.75, .75), (150, 190), (4, 4.72), dark, bevel=0), "Y", (0, 0, 0), a) for a in range(0, 360, 60)]
    out = [carve(tube_, bore + [fuse(lands)])]
    block = extrude("Barrel block", [(7.12, 0), (-7.12, 0), (-7.12, -16.6), (-6.3, -17.4), (6.3, -17.4), (7.12, -16.6)], PORT + .15, 79, "Y", steel)
    ramp_ = pin("ramp", (0, 58, -11.5), (0, 74, 1.5), 5.2, dark, n=40, bevel=0)
    out.append(carve(block, [lathe("chamber", [(60, 5.0), (90, 5.0)], dark, n=48), ramp_]))
    # The chrome lining, and the case mouth's shoulder.
    out.append(lathe("Barrel lining", [(82.2, 4.93), (82.3, 4.42), (120, 4.42)], M["bright"], n=48, caps=False))
    out.append(lathe("Barrel dark", [(120, 4.45), (120, 0.01)], dark, n=32, caps=False))
    for s in (1, -1):
        out.append(box("Barrel lug", tuple(sorted((s * 4.4, s * 7.1))), (104, 117.4), (-16.5, -3), steel, bevel=.3))
    shape = [(79, -10.9), (79.2, -18.6), (79.7, -19.4), (84, -19.4), (87.2, -16), (90.2, -15.8), (93, -14.2), (97.5, -13.3), (104.2, -13.5), (104.2, -9), (90, -8.6)]
    out.append(extrude("Locking block", shape, -6.6, 6.6, "X", M["steel"], bevel=.3))
    for s in (1, -1):
        out.append(hull("Locking wing", [(s * x, y, z) for x in (5, 10.3) for y, z in ((79.6, -7.6), (86.8, -8.6), (87, -11.4), (79.2, -11.4))], M["steel"], bevel=.35))
        out.append(hull("Locking arm", [(s * x, y, z) for x in (5, 7.9) for y, z in ((86, -8.7), (100.5, -10.6), (101, -12.6), (86, -11.9))], M["steel"], bevel=.3))
    return out


ROD, HEAD = -20.6, 101.5  # the height of the recoil spring's axis, and where the spring starts


def guide(M):
    return [lathe("Guide rod", [(98.6, 4.6), (99, 5.2), (HEAD - .3, 5.2), (HEAD, 4.8), (HEAD, 3.4), (178.6, 3.4), (178.7, 2.95), (179.6, 2.8), (180, 2.2), (180.1, .02)], M["steel"], (0, ROD), 40)]


def spring(M):
    turns, n = 21, 16
    line = [(4.6 * math.cos(2 * math.pi * i / n), HEAD + .6 + 70.8 * i / (turns * n), ROD + 4.6 * math.sin(2 * math.pi * i / n)) for i in range(turns * n + 1)]
    return [tube("Recoil spring", line, .55, M["bright"], n=8)]


# The frame

def bodyline():
    """The frame's outline, from the front of the dust cover down and around the grip."""
    low = outline((1689, 443.5), (1500, 444), (1400, 444.5), (1330, 445.5), (1295, 448), (1262, 453), (1230, 461), (1200, 473), (1175, 489), (1155, 508), (1138, 528), (1124, 551), (1115, 573), x=4)
    front = outline((1112, 582), (1112, 688), (1108, 696), (1099, 700)) + smooth(outline((1080, 706, 1), (1040, 717, 2.5), (1000, 728, 3.5), (950, 739, 3), (900, 746, 2.5), (860, 748, 2.5), (810, 744, 2.5), (760, 735, 3), (720, 727, 3), (690, 724, 2.5), (665, 728, 2), (643, 739, 1), (626, 757), (615, 780), (608, 815), (601, 850), (592, 900), (581, 950), (570, 1000), (563, 1050), (560, 1095), (562, 1130)), 4)
    # The flat ends run past their planes, where frame() trims them.
    foot = outline((565, 1160), (568, 1260), (122, 1260), (112, 1185))
    rear = smooth(outline((104, 1145), (95, 1105), (92, 1075), (93, 1040), (99, 1000), (112, 950), (128, 900), (146, 850), (163, 800), (181, 750), (199, 700), (216, 650), (227, 620), (232, 595), (231, 570), (225, 545), (212, 518), (192, 495, 1), (168, 478, 3), (140, 465, 5), (110, 457, 6), (82, 453, 6), (64, 451, 5), (55, 444, 3), (52, 428)), 4)
    tang = smooth(outline((52, 428, 0), (55, 412, -3), (64, 403, -5), (82, 402, -5), (100, 399, -5), (120, 390, -4), (140, 376, -4), (155, 362, -4), (166, 346, -4)), 4)
    tang = [p for p in tang if p[1] < SHELF - .1]
    return [(172, -8), (172, low[0][1])] + smooth(low[3:], 3) + front + foot + rear + tang + [(-15.4, SHELF), (-15.4, -8)]


def heel():
    """What is trimmed off below the grip."""
    front = outline((600, 1120), (572, 1146), (561, 1161), (546, 1174), (520, 1186), (490, 1194), (462, 1199))
    rear = outline((165, 1200), (146, 1196), (127, 1186), (108, 1168), (80, 1130))
    return [(60, -140), (60, front[0][1])] + smooth(front, 4)[:-1] + [(16, SOLE), (-13, SOLE)] + smooth(rear, 4)[1:] + [(-60, rear[-1][1]), (-60, -140)]


SHELF, SOLE = -17.6, -118.3  # the frame's top edge and the bottom of the grip


def loop():
    """The trigger guard's opening."""
    p = outline((1000, 494, 6), (1030, 502, 5), (1055, 521, 3), (1075, 553, 1), (1085, 600, 0), (1081, 630, -2), (1067, 658, -4), (1040, 680, -5), (1000, 694, -6), (950, 704, -6), (880, 708, -6),
                (830, 705, -6), (780, 697, -6), (735, 682, -6), (700, 660, -5), (676, 636, -4), (659, 612, -1), (653, 590, 1), (657, 562, 2), (668, 540, 4), (690, 514, 5), (722, 499, 6), (760, 494, 6))
    return smooth(p + p[:1], 4)[:-1]


def thin():
    """Where the frame narrows to the width of the trigger guard."""
    return [(160, -34.3), (160, -90), (48, -90)] + smooth([(48, -65), (44.6, -61.8), (40.6, -57.6), (37.6, -52), (36.8, -46.5), (38.2, -41.6), (41.6, -37.8), (46.5, -35.4), (52, -34.5), (58, -34.3)], 6)


def girth(y, z, side):
    """Half the frame's width, before its edges are rounded."""
    top = 13.1 - .5 * ramp(y, 90, 125) if side > 0 else 13.6 - 1.6 * ramp(y, 67.2, 71.4) - .2 * ramp(y, 100, 125)
    wide = top + (12.3 - top) * ramp(z, -30, -52)
    tail = ramp(y, -9, -25) * ramp(z, -36, -30)
    wide = wide + (8.2 - wide) * tail
    d = depth(y, z, thin())
    # A crisp crease above the trigger that softens toward the grip.
    soft = ramp(y, 60, 48)
    step = np.clip(d / 1.1, 0, 1) ** .8
    return wide + (6.5 - wide) * (step + (ramp(d, -1.5, 8.5) - step) * soft)


def rims(y, z):
    """How the frame's edges are rounded. The fields run into each other, so no step shows between them."""
    field = np.stack([np.full(np.shape(y), v, float) for v in (1.5, .74, 2)])

    def lay(share, *values):
        field[:] = field + (np.array(values).reshape(3, *[1] * np.ndim(y)) - field) * share
    lay(ramp(y, 93, 96) * ramp(z, -32, -40), 1.1, .86, 2)  # the front of the guard
    above = 1 - np.clip(depth(y, z, thin()) / 1.1, 0, 1)
    lay(above * ramp(z, -37, -35.2), 1.1, .92, 2)  # the edge above the trigger
    lay(above * ramp(y, 94, 107), 5.3, .52, 2)  # the dust cover
    lay(ramp(z, -62, -76) * ramp(y, 60, 46), 9.5, 0, 2.2)  # the front strap
    lay(ramp(y, 14, 4) * ramp(z, -22, -29), 8, 0, 2)  # the back strap
    lay(ramp(y, -4, -11) * ramp(z, -43, -33), 2.5, .68, 2)  # the tang
    return field


def strap(points, x, wide, r, e, out):
    """A line along a rounded strap, x mm off its middle, set out from the surface by out."""
    d = r * (1 - (1 - (abs(x) / wide) ** e) ** (1 / e))
    p = [Vector((0, *q)) for q in points]
    line = []
    for i, c in enumerate(p):
        t = (p[min(i + 1, len(p) - 1)] - p[max(i - 1, 0)]).normalized()
        n = Vector((0, t.z, -t.y))  # inward, for points that run around the frame
        line.append((x, *(c + n * (d - out))[1:]))
    return line


def frame(M):
    alloy, dark = M["frame"], M["dark"]
    shape = bodyline()
    body = relief("Frame", shape, girth, rims, alloy, holes=[loop()], step=.62, lines=[inset(thin(), g) for g in (0, .45, 1.1)])
    cuts = [box("top", (-20, 20), (-40, 190), (SHELF, 0), dark, bevel=0), extrude("bottom", heel(), -20, 20, "X", dark), box("end", (-20, 20), (162.4, 190), (-40, 0), dark, bevel=0)]
    # The dust cover is a channel for the slide's boss; behind it is room for the locking block and the trigger.
    u = [(8., 0), (-8., 0)] + [(-8 * math.cos(a), -19.8 - 8 * math.sin(a)) for a in (math.pi * i / 20 for i in range(21))]
    cuts.append(extrude("channel", u, 97.5, 180, "Y", dark))
    cuts.append(box("cavity", (-8.3, 8.3), (62, 98), (-27, 0), dark, bevel=0))
    cuts.append(box("trigger slot", (-4.4, 4.4), (55.6, 71.5), (-44, 0), dark, bevel=0))
    cuts.append(magwell(dark, .45, SOLE - 3, 0))
    cuts.append(magwell(dark, .8, SOLE - 3, SOLE + .75))
    cuts.append(extrude("hammer slot", [(9, 0), (9, -27), (0, -29), (-9, -28), (-16, -25.6), (-22, -23.9), (-40, -22), (-40, 0)], -4.3, 4.3, "X", dark))
    # Right side: the trigger bar's pocket and the takedown button's oval.
    pocket = outline((655, 452), (700, 449), (708, 438), (718, 419), (732, 398), (752, 387), (790, 378), (850, 377), (873, 384), (888, 400), (893, 420), (887, 440), (873, 452), (850, 455), (655, 462), x=12)
    cuts.append(extrude("bar pocket", pocket, 10.6, 20, "X", dark))
    cuts.append(extrude("oval", oval(P(1055, 465, 12.7), P(1113, 465, 12.7), 2.35), 11.6, 20, "X", dark))
    cuts.append(pin("button hole", (10, *BUTTON), (20, *BUTTON), 4.25, dark, n=40, bevel=0))
    # Left side: the slide stop's bed.
    cuts.append(extrude("stop bed", [(y, z) for y, z in stop_shape(.35)], -20, -12.3, "X", dark))
    for s in (1, -1):
        cuts.append(pin("release pocket", (s * 9.2, *RELEASE), (s * 20, *RELEASE), 5.5, dark, n=48, bevel=0))
        cuts.append(pin("trigger pin hole", (s * 11.4, *PIN), (s * 20, *PIN), 1.95 if s > 0 else 2.8, dark, n=32, bevel=0))
    # The guard's front is ribbed so the other hand's finger can hold it, and both straps are grooved.
    front = P(1112, 600)[0]
    ribs = []
    for i in range(13):
        z = P(1112, 590)[1] - i * .95
        ribs.append(extrude("r", [(front + .5, z + .42), (front + .5, z - .42), (front - .42, z)], -9, 9, "X", dark))
    cuts.append(fuse(ribs))
    fore = [p for p in shape if p[0] > 24 and -115.5 < p[1] < -70]
    aft = [p for p in shape if p[0] < 0 and -114 < p[1] < -56]
    body = carve(body, cuts)
    lines = [tube("groove", strap(fore, x, 12.3, 9.5, 2.2, .05), .42, dark, n=8) for x in (-5.4, -3.6, -1.8, 0, 1.8, 3.6, 5.4)]
    lines += [tube("groove", strap(aft, x, 12.3, 8, 2, .05), .42, dark, n=8) for x in (-4.5, -2.7, -.9, .9, 2.7, 4.5)]
    out = [carve(body, [fuse(lines)])]
    # The rails run inside the slide. The rear pair closes the slide's back on both sides of the hammer.
    rails = [fuse([box("Frame rails", tuple(sorted((s * 4.35, s * 10.6))), (-24, 17.5), (-18.4, -8.7), alloy, bevel=0) for s in (1, -1)])]
    out.append(carve(rails[0], [behind(.12)]))
    for y in ((46.4, 71), (78.4, 109.4)):
        for s in (1, -1):
            out.append(box("Frame rail", tuple(sorted((s * 8.75, s * 10.6))), y, (-19, -9.2), alloy, bevel=.25))
    for s in (1, -1):  # no light through the seam between the rails
        out.append(box("Frame sill", tuple(sorted((s * 8.4, s * 10.4))), (70.8, 78.6), (-19, -16.6), alloy, bevel=0))
    out.append(extrude("Ejector", [(8, -9.2), (24, -9.2), (26.5, -10), (26.8, -12.4), (21, -13), (20, -17.5), (8, -17.5)], -6.6, -4.9, "X", M["steel"], bevel=.2))
    out += [pin("Sear pin", (-8, 12, -13), (8, 12, -13), 1.4, M["steel"], bevel=.1), box("Sear", (-3.6, 3.6), (9.5, 14.5), (-24, -12), M["steel"], bevel=.4)]
    # Takedown lever on the left, its button on the right.
    plate = left((522, 184), (574, 184), (575, 207), (571, 220), (562, 232), (550, 240), (538, 245), (524, 247), (515, 240), (513, 222), (514, 204), (516, 190), x=12)
    out.append(extrude("Takedown lever", smooth(plate[1:] + plate[:1], 3), -13.7, -11, "X", M["steel"], bevel=.5))
    arm = left((572, 193), (613, 193), (616, 196), (616, 204), (572, 205), x=13)
    out.append(extrude("Takedown arm", arm, -16.2, -11, "X", M["steel"], bevel=.55))
    pivot = Q(522, 246, 13)
    out += [pin("Takedown pivot", (-11, *pivot), (-14.4, *pivot), 2.5, M["steel"], bevel=.8)]
    dome = [(10, 4.05), (12.7, 4.05), (13.2, 3.7), (13.75, 2.9), (14.1, 1.6), (14.2, .02)]
    knob = lathe("Takedown button", dome, M["steel"], n=44, sharp=60)
    knob.data.transform(Matrix(((0, 1, 0, 0), (1, 0, 0, BUTTON[0] * MM), (0, 0, 1, BUTTON[1] * MM), (0, 0, 0, 1))))
    knob.data.flip_normals()
    out.append(knob)
    out.append(extrude("Takedown latch", oval(P(1055, 465, 12.7), P(1113, 465, 12.7), 2.0), 10, 12.1, "X", M["steel"], bevel=.3))
    # Trigger bar, pins, lanyard loop.
    bar = outline((655, 458), (655, 446), (703, 445), (716, 432), (726, 414), (738, 402), (756, 391), (790, 382), (848, 381), (869, 388), (883, 402), (888, 420), (882, 438), (870, 448), (850, 451), (760, 453), x=12)
    out.append(extrude("Trigger bar", bar, 9.6, 12.2, "X", M["steel"], bevel=.4))
    out.append(pin("Trigger pin", (10, *PIN), (12.6, *PIN), 1.6, M["steel"], bevel=.25))
    hub = pin("Trigger pin", (-10, *PIN), (-13.8, *PIN), 2.45, M["steel"], bevel=.35)
    out.append(carve(hub, [box("slot", (-15, -13.1), (PIN[0] - .4, PIN[0] + .4), (PIN[1], PIN[1] + 4), dark, bevel=0)]))
    c = -18.2, -120.4
    out.append(tube("Lanyard loop", [(0, c[0] + 3.9 * math.cos(a), c[1] + 3.9 * math.sin(a)) for a in (2 * math.pi * i / 40 for i in range(40))], .95, M["steel"], closed=True))
    out.append(text("1127403", (-11.82, 134, -22.3), 2.7, -1, M["paint"]))
    return out


BUTTON = P(1035, 392, 13)
RELEASE = (31.7, -59.6)
PIN = (61.6, -31.)


# Controls

def stop_shape(grow=0.):
    """The slide stop's plate on the left side, or the bed around it."""
    g = grow
    return [(39.4 - g * 9, -18.3 + g * 4), (48.6, -18.3 + g * 4), (49.6, -19.2 + g), (63.4, -19.2 + g)] + [(63.4 + (4.9 + g) * math.sin(a), -24.1 + (4.9 + g) * math.cos(a)) for a in (math.pi * i / 14 for i in range(1, 14))] + \
        [(63.4, -29 - g), (39.4 - g * 9, -29 - g)]


STOPPER = (63.6, -24.)  # the slide stop's pivot: y and z


def stopper(M):
    steel = M["steel"]
    out = [extrude("Slide stop", stop_shape(), -14.05, -12.4, "X", steel, bevel=.35)]
    # A step runs along the plate: its lower part is thinner on the real one, so the upper part gets a second layer.
    out.append(extrude("Slide stop face", [(39.6, -18.7), (48.4, -18.7), (49.5, -19.6), (63, -19.6), (65.6, -20.8), (66.6, -23.2), (64, -24.6), (43.6, -24.6), (42.4, -26.2), (39.6, -26.2)], -14.75, -13.5, "X", steel, bevel=.5))
    shelf = [(-13, 28.2), (-17.6, 28.4), (-18.7, 29.6), (-18.7, 38.6), (-17.4, 40.6), (-14.2, 41.6), (-13, 41.6)]
    thumb = extrude("Slide stop thumb", shelf, -23.4, -18.6, "Z", steel, bevel=.6)
    ribs = [box("r", (-20, -15.2), (30.1 + i * 1.25, 30.7 + i * 1.25), (-18.95, -17), M["dark"], bevel=0) for i in range(7)]
    out.append(carve(thumb, ribs))
    out.append(box("Slide stop tooth", (-12.6, -9.2), (36, 42.5), (-20.5, -17.9), steel, bevel=.3))
    return out


def releaser(M):
    y, z = RELEASE
    button = pin("Magazine release", (-8, y, z), (-17, y, z), 3.55, M["steel"], n=44, bevel=.5)
    carve(button, [carve(pin("ring", (-16.3, y, z), (-19, y, z), 2.35, M["dark"], n=36, bevel=0), [pin("post", (-10, y, z), (-20, y, z), 1.45, M["dark"], n=28, bevel=0)])])
    stub = pin("Magazine release stub", (8, y, z), (13.6, y, z), 4.4, M["steel"], n=44, bevel=.5)
    carve(stub, [box("slot", (12.9, 15), (y - .55, y + .55), (z - 6, z + 6), M["dark"], bevel=0)])
    return [button, stub]


HAMMER = (0., -22.5)


def hammer(M):
    hole = P(190, 177, 3.7)
    line = outline((160, 184), (161, 172), (167, 160), (176, 150), (187, 146), (198, 146), (209, 151), (221, 158), (236, 162), (252, 161), (268, 157), (279, 153), (285, 156), x=3.7)
    line += [(-.6, 6.2), (.3, -3), (1.6, -9), (3.6, -15), (5.2, -20), (5.2, -24.5), (2.5, -27.2), (-2.5, -27.2), (-5, -24.5), (-6.4, -18), (-9.5, -12.5)] + outline((193, 268), (184, 250), (176, 232), (168, 212), x=3.7)
    body = relief("Hammer", smooth(line, 3), lambda y, z, s: np.full(np.shape(y), 3.7), lambda y, z: (.7, .82, 2), M["steel"], holes=[[(hole[0] + 2.15 * math.cos(a), hole[1] + 2.15 * math.sin(a)) for a in (2 * math.pi * i / 36 for i in range(36))]], step=.45)
    ribs = []
    for i in range(9):
        a = math.radians(62 + i * 15)
        c = hole[0] + 4.05 * math.cos(a), hole[1] + 4.05 * math.sin(a)
        ribs.append(turn(box("r", (-6, 6), (c[0] - .22, c[0] + .22), (c[1] - .5, c[1] + .9), M["dark"], bevel=0), "X", (0, *c), math.degrees(a) - 90))
    return [carve(body, [fuse(ribs)])]


def trigger(M):
    front = outline((853, 492), (852, 512), (852, 532), (855, 560), (867, 594), (888, 624), (912, 647), (937, 661), (946, 668), (948, 677), (943, 686), (935, 688))
    rear = outline((918, 683), (890, 665), (860, 640), (838, 612), (824, 588), (815, 578), (804, 574), (801, 560), (803, 532), (800, 515), (790, 504), (776, 494))
    top = [(57.4, -31), (58.6, -27.6), (61.6, -26.4), (64.8, -28), (65.4, -31.4)]
    line = [(y, z) for y, z in smooth(front, 4) + smooth(rear[:5], 4)[1:] + rear[5:] + top]

    def girth_(y, z, s):
        return np.full(np.shape(y), 3.9)
    return [relief("Trigger", line, girth_, lambda y, z: (1.5, .46, 2), M["steel"], step=.4)]


# The grips

def panel_shape(side):
    x = 14
    top = outline((206, 385), (420, 385), (655, 385), x=x)
    if side < 0:  # room for the slide stop's thumb piece
        top = [top[0], (26.4, top[1][1]), (26.4, -24.9), (39.2, -24.9), (40.9, -26.4)]
    front = outline((652, 400), (642, 470), (634, 492), (620, 522), (608, 562), (597, 612), (588, 652), x=x)
    if side < 0:
        front = front[1:]
    c = RELEASE
    ring = [(c[0] + 6.9 * math.cos(math.radians(a)), c[1] + 6.9 * math.sin(math.radians(a))) for a in range(78, 267, 9)]
    low = outline((547, 790), (522, 900), (497, 1015), (474, 1125), (459, 1192), x=x)
    arch = smooth(outline((444, 1196), (430, 1190), (380, 1184), (310, 1181), (240, 1184), (190, 1191), (168, 1196), x=11), 3)
    return top + front + ring + low + arch + panel_back()


def inset(line, by):
    """A closed outline moved inward."""
    p = dense(line, 99)
    t = np.roll(p, -1, 0) - p
    n = np.stack([-t[:, 1], t[:, 0]], 1) / np.hypot(*t.T)[:, None]
    m = n + np.roll(n, 1, 0)
    m /= np.maximum((m * n).sum(1), .5)[:, None]
    return [tuple(q) for q in p + m * by]


def checkered():
    """The checkered field inside a panel."""
    c = RELEASE
    a = outline((372, 505), (581, 505), (555, 640), x=15.5)
    ring = [(c[0] + 8.7 * math.cos(math.radians(d)), c[1] + 8.7 * math.sin(math.radians(d))) for d in range(98, 243, 9)]
    b = outline((524, 780), (505, 862), (470, 1002), (437, 1150), x=15.5) + outline((300, 1156), (152, 1150), (145, 1130), (144, 1085), (152, 1040), (181, 950), (212, 862), (241, 775), (268, 700), (283, 650), (290, 622), (288, 594), x=13)
    return a + ring + b


SCREWS = {1: (P(433, 607, 15.5), P(322, 1078, 15.5)), -1: (Q(882, 262, 14.5), Q(971, 623, 15.5))}
MEDAL = (9.6, -65.4)


def across(y, z, a, b):
    """How far to the left of the line from a to b each point lies."""
    n = math.dist(a, b)
    return ((b[0] - a[0]) * (z - a[1]) - (b[1] - a[1]) * (y - a[0])) / n


def swell(y, z):
    """The smooth surface of a grip panel."""
    y, z = np.asarray(y, float), np.asarray(z, float)
    out = 16.3 - .35 * ramp(np.abs(z + 68), 24, 48)
    # The top leans in toward the slide.
    out = out - 2.0 * np.clip((z + 27.6 - .06 * (y - 12)) / 8, 0, 1) ** 1.3
    # A hollow behind the slide for the hand, then a slope up to the thick part.
    a, b, c = P(286, 532, 14.5), P(409, 432, 14.5), P(404, 380, 14.5)
    d = np.stack([across(y, z, a, b), across(y, z, b, c)])
    d = -np.log(np.exp(-d / 1.3).sum(0)) * 1.3
    out = out - (out - 12.9) * ramp(d, -.3, 5.6)
    # Its back edge curves in to meet the frame.
    d = far(y, z, panel_back())
    return 10.4 + (out - 10.4) * (1 - (1 - np.clip(d / 7.5, 0, 1)) ** 2.2) ** (1 / 2.2)


def panel_back():
    return smooth(outline((150, 1188, 10), (135, 1160, 10), (127, 1125, 10), (126, 1085, 10), (133, 1040, 10), (147, 990, 10), (175, 905, 10), (205, 815, 10), (232, 735, 10), (250, 672, 10), (258, 630, 10), (259, 590, 10), (254, 545, 10), (244, 520, 10), (222, 490, 10), (200, 462, 10), (197, 445, 11)), 6)


def grips(M):
    out = []
    plastic, dark = M["polymer"], M["dark"]
    field = checkered()
    inner = inset(field, .28)
    for s in (1, -1):
        shape = panel_shape(s)
        spine = panel_back()

        def surface(y, z, side):
            return swell(y, z) - 1.15 * np.clip(depth(y, z, field) / .28, 0, 1)

        def under(y, z):
            return 11.6 - 2.3 * ramp(y - walls(z)[0], 1.5, -3)

        def edge(y, z):
            r, f, e = 1.7, .36, 1.25  # the front edge is beveled
            for share, *new in ((ramp(z, -23, -21), 1., .72, 2), (ramp(np.hypot(y - RELEASE[0], z - RELEASE[1]), 12, 8.2), .5, .85, 2), (ramp(z, -113, -115), 1.4, .55, 2), (ramp(far(y, z, spine), 9, 7), .4, .9, 2)):
                r, f, e = (u + (v - u) * share for u, v in zip((r, f, e), new))
            return r, f, e
        panel = relief("Grip panel", shape, surface, edge, plastic, step=.62, side=s, base=under, lines=[field, inner])
        holes = [pin("h", (s * 13.4, *c), (s * 20, *c), 4.15, dark, n=48, bevel=0) for c in SCREWS[s]]
        out.append(carve(panel, holes))
        out.append(checkering(M, s, field))
        for c, slot in zip(SCREWS[s], (-28, 84) if s > 0 else (20, -42)):
            x = float(swell(np.array([c[0]]), np.array([c[1]]))[0]) - .25
            head = pin("Grip screw", (s * 11, *c), (s * x, *c), 3.95, M["bright"], n=48, bevel=.3)
            out.append(carve(head, [turn(box("slot", tuple(sorted((s * (x - .8), s * (x + 2)))), (c[0] - 6, c[0] + 6), (c[1] - .45, c[1] + .45), dark, bevel=0), "X", (0, *c), slot)]))
        # A plain medallion: a disc in a raised ring.
        x = float(swell(np.array([MEDAL[0]]), np.array([MEDAL[1]]))[0])
        coin = lathe("Grip medallion", [(x - 1.6, 10.1), (x - .15, 10.1), (x + .05, 9.9), (x + .05, 9.35), (x - .1, 9.2), (x - .42, 9.05), (x - .45, 8.8), (x - .3, 8.55), (x - .22, 8.0), (x - .12, 4), (x - .1, .02)], plastic, n=72, sharp=50)
        coin.data.transform(Matrix(((0, s, 0, 0), (1, 0, 0, MEDAL[0] * MM), (0, 0, 1, MEDAL[1] * MM), (0, 0, 0, 1))))
        if s > 0:
            coin.data.flip_normals()
        out.append(coin)
    return out


def checkering(M, side, field):
    """Rows of small pyramids on the panel's surface."""
    pitch, half = 1.42, math.radians(33)
    lean = math.radians(14)
    u, v = (np.array((math.sin(lean + a), math.cos(lean + a))) * pitch / 2 / math.sin(2 * half) for a in (half, -half))
    c = np.array(MEDAL)
    n = 150
    i, j = np.meshgrid(np.arange(-n, n + 1), np.arange(-n, n + 1), indexing="ij")
    p = c + i[..., None] * u + j[..., None] * v
    d = depth(p[..., 0], p[..., 1], field)
    ok = (d > -.9) & (np.hypot(*np.moveaxis(p - c, 2, 0)) > 8.5)
    peak = (i % 2 == 1) & (j % 2 == 1)
    x = np.where(ok, 1, 0) * swell(p[..., 0], p[..., 1]) - .80 + .78 * peak
    # It dips under the border, the medallion and the screws.
    x -= .5 * (d < 0) + .7 * (np.hypot(*np.moveaxis(p - c, 2, 0)) < 9.9)
    for s in SCREWS[side]:
        away = np.hypot(p[..., 0] - s[0], p[..., 1] - s[1])
        ok &= away > 2.6
        x -= 1.2 * (away < 4.1)
    index = np.full(ok.shape, -1)
    index[ok] = np.arange(ok.sum())
    faces = []
    for a, b in np.argwhere(ok[:-1, :-1] & ok[1:, :-1] & ok[:-1, 1:] & ok[1:, 1:]):
        q = index[a, b], index[a + 1, b], index[a + 1, b + 1], index[a, b + 1]
        if (i[a, b] + j[a, b]) % 2 == 0:
            faces += [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]
        else:
            faces += [[q[0], q[1], q[3]], [q[1], q[2], q[3]]]
    if side < 0:
        faces = [f[::-1] for f in faces]
    verts = np.column_stack([side * x[ok], p[ok]]) * MM
    o = add("Grip checkering", verts, faces, M["checker"], sharp=20)
    if o.data.polygons[len(faces) // 2].normal.x * side < 0:
        o.data.flip_normals()
    return o


# The magazine and its rounds

def walls(z):
    """The magazine body's rear and front at height z."""
    y = -11.2 + (z - SOLE) * RAKE
    return y, y + 34.3


def body_ring(z, grow, n=88, straight=False):
    a, b = walls(z)
    c, h = (a + b) / 2, (b - a) / 2
    ring = []
    for i in range(n):
        q = 2 * math.pi * i / n
        t, s = math.cos(q), math.sin(q)
        e = 7 if t < 0 else 4.2  # the front is rounder
        t, s = math.copysign(abs(t) ** (2 / e), t), math.copysign(abs(s) ** (2 / e), s)
        # The sides close in toward the lips, lower down in the middle than at the edges.
        start = 0 if straight else -36 - 11 * max(0, 1 - abs(t - .05) * 1.7)
        wide = 11 if straight else 11 - 4.3 * max(0., min(1., (z - start) / (-13 - start))) - (1.5 * max(0., (z + 12.2) / 2.7) ** 2 if z > -12.2 else 0)
        ring.append((s * (wide + grow), c + t * (h + grow), z))
    return ring


def magwell(mat, grow, z0, z1):
    """The magazine's straight body, a little larger."""
    return loft("magazine well", [body_ring(z, grow, straight=True) for z in (z0, z1)], mat, sharp=40)


LIPS = -9.7


def magazine(M):
    steel, dark = M["mag"], M["dark"]
    heights = [SOLE - .4, -60] + [-50 + i * 2.2 for i in range(17)] + [-12.6, -11.6, -10.9, -10.2, LIPS]
    shell = loft("Magazine body", [body_ring(z, 0) for z in heights], steel, sharp=40)
    inside = [[(x * .5 if z > -11.4 else x, y, z) for x, y, z in body_ring(z, -.95)] for z in [-70, -50, -44, -38, -32, -26, -20, -14, -11.9]]
    a, b = walls(LIPS)
    cuts = [loft("inside", inside, dark), box("mouth", (-4.35, 4.35), (a + 1, b + 5), (-14, 0), dark, bevel=0),
            extrude("front", [(37.5, 0), (39.5, -12), (42, -16.2), (60, -17.6), (60, 0)], -20, 20, "X", dark)]
    # Witness holes in the back, the catch's notch at the front, a pressed oval on each side.
    holes = []
    for z in (-44, -68, -92):
        y = walls(z)[0]
        holes.append(pin("hole", (0, y - 3, z + .75), (0, y + 1.6, z - .4), 1.75, dark, n=24, bevel=0))
        cuts.append(holes[-1])
    y = walls(RELEASE[1])[1]
    for s in (1, -1):
        cuts.append(box("catch", tuple(sorted((s * 8.4, s * 14))), (y - 3.1, y + 3), (RELEASE[1] - 3.3, RELEASE[1] + 2.6), dark, bevel=0))
        low, high = (sum(walls(z)) / 2 + 1 for z in (-110, -96))
        cuts.append(extrude("oval", oval((low, -110), (high, -96), 4), *sorted((s * 10.45, s * 14)), "X", dark))
    parts = [carve(shell, cuts)]
    for z in (-44, -68, -92):  # brass behind the holes of a full one
        y = walls(z)[0]
        parts.append(pin("Case behind a hole", (0, y + 1, z), (0, y + 1.4, z), 2.2, M["brass"], n=24, bevel=0))
        parts.append(box("Magazine dark", (-3, 3), (y + 1.3, y + 1.8), (z - 3, z + 3), dark, bevel=0))
    # The floor plate is deeper at the front and flares toward the bottom.
    y0, y1 = -12.9, 28.9
    rings = []
    for wide, drop, grow in ((11.5, 0, 0), (12.3, .25, .35), (12.9, .93, .6), (12.6, 1, .35)):
        ring = rounded(-wide, wide, y0 - grow, y1 + grow, 3.2)
        rings.append([(x, y, SOLE - .5 - drop * (3.9 + 2.9 * (y - y0) / (y1 - y0))) for x, y in ring])
    floor = loft("Magazine floor", rings, steel, sharp=30)
    # The spring's plate looks through a hole in it.
    under, up = Vector((0, 7, SOLE - 5.8)), Vector((0, .069, 1)).normalized()
    parts.append(carve(floor, [pin("hole", under - up * 2, under + up, 3, dark, n=36, bevel=0)]))
    parts.append(pin("Magazine floor stud", under - up * .1, under + up * 1.2, 2.6, M["steel"], n=36, bevel=.4))
    # The follower, or the top rounds, which lie level with the bore.
    top = [(walls(z)[end] + y, z) for end, y, z in ((0, 1.4, -15.5), (0, 1.6, -11.2), (0, 3, -10.3), (0, 20, -10.3), (0, 24, -11.6), (1, -2.4, -17.4), (1, -1.4, -24), (0, 1.4, -24))]
    parts.append(extrude("Follower", top, -3.9, 3.9, "X", M["follower"], bevel=1.4, segments=4))
    parts.append(extrude("Follower skirt", [(y - 4 * RAKE, z - 4) for y, z in top], -5.7, 5.7, "X", M["follower"], bevel=1.6, segments=4))
    for x, z in ((0, LIPS - 5.05), (-1.5, LIPS - 14.3), (2.7, LIPS - 21.4)):
        parts += cartridge(M, (x, walls(z)[0] + 1.7, z), tilt=2.5)
    return parts


def cartridge(M, base, bullet=True, tilt=0.):
    """A 9 mm round, 29.7 mm long, pointing at the muzzle. Without a bullet it is a spent case."""
    x, y, z = base
    case = [(0, 3.9), (.35, 4.85), (1.1, 4.97), (1.35, 4.75), (1.7, 4.4), (2.2, 4.4), (2.9, 4.93), (19, 4.83), (19.15, 4.7)] + ([] if bullet else [(19.15, 4.42), (4, 4.3), (3.8, .02)])
    out = [lathe("Case", [(y + a, r) for a, r in case], M["brass"], (x, z), 40, sharp=40)]
    face = [(-.02, 4.2), (-.03, 2.62), (.28, 2.5), (.3, 2.3), (.05, 2.12), (.02, 1.5), (.02, .9), (.35, .7), (.45, .02)] if not bullet else [(-.02, 4.2), (-.03, 2.62), (.28, 2.5), (.3, 2.3), (.05, 2.12), (.02, .02)]
    out.append(lathe("Case head", [(y + a, r) for a, r in face], M["brass"], (x, z), 40, caps=False, sharp=25))
    if bullet:
        out.append(lathe("Bullet", [(y + a, r) for a, r in ((18.8, 4.5), (21, 4.45), (23.4, 4.1), (25.6, 3.4), (27.6, 2.35), (28.9, 1.3), (29.6, .5), (29.7, .02))], M["copper"], (x, z), 40, sharp=0))
    if tilt:
        for o in out:
            turn(o, "X", (x, y, z), tilt)
    return out


# The rig

BONES = dict(  # name: (head, tail) in millimeters
    root=((0, 0, 0), (0, 60, 0)), slide=((0, 0, 0), (0, 30, 0)), barrel=((0, 98, 0), (0, 160, 0)), spring=((0, HEAD, ROD), (0, 171, ROD)), hammer=((0, *HAMMER), (-0, -12.9, 3.6)),
    trigger=((0, *PIN), (0, 66, -52)), slide_stop=((-13, *STOPPER), (-13, 34, -21)), safety=((0, *DRUM), (0, 20, .3)), mag_release=((-12, *RELEASE), (-22, *RELEASE)),
    magazine=((0, 8, SOLE), (0, 35, -10)))


def rig(fixed, moving):
    data = bpy.data.armatures.new("M9 rig")
    arm = bpy.data.objects.new("M9 rig", data)
    bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for name, (a, b) in BONES.items():
        e = data.edit_bones.new(name)
        e.head, e.tail = Vector(a) * MM, Vector(b) * MM
        if name != "root":
            e.parent = data.edit_bones["slide" if name == "safety" else "root"]
    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.context.view_layer.update()
    for bone, parts in [("root", fixed)] + list(moving.items()):
        p = arm.pose.bones[bone]
        rest = (arm.matrix_world @ p.matrix @ Matrix.Translation((0, p.length, 0))).inverted()
        for o in parts:
            o.parent, o.parent_type, o.parent_bone, o.matrix_parent_inverse = arm, "BONE", bone, rest
    return arm


def squeeze(arm, back):
    """Shortens the recoil spring while the slide is back by so many millimeters."""
    p = arm.pose.bones["spring"]
    p.matrix_basis = Matrix.Diagonal((1, max(.2, 1 - back / 71.5), 1, 1))


def build():
    clear()
    M = materials()
    fixed = frame(M) + grips(M) + guide(M)
    moving = dict(slide=slider(M), barrel=barrel(M), spring=spring(M), hammer=hammer(M), trigger=trigger(M), slide_stop=stopper(M), safety=levers(M), mag_release=releaser(M), magazine=magazine(M))
    return rig(fixed, moving), M


if __name__ == "__main__":
    build()
    out = sys.argv[sys.argv.index("--") + 1]
    bpy.ops.wm.save_as_mainfile(filepath=str(Path(out).resolve()), compress=True)
    print("PARTS", len(bpy.data.objects), "VERTS", sum(len(o.data.vertices) for o in bpy.data.objects if o.type == "MESH"))
