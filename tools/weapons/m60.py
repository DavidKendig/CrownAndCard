# SPDX-License-Identifier: AGPL-3.0-or-later
"""Builds and rigs the M60 machine gun, with its bandoleer and a belt of 7.62 mm.

Outlines are measured from the US Army's public domain photo "M60 Medium Machine Gun (7414626098)", turned level by
12.4 degrees. The right side comes from the US Navy's "M60 machine gun", the folded bipod from the CC0 photo
"Vietnam, M-60 (10470306103)", and the inside of the feed from TM 9-1005-224-10 and -23&P (public domain).

    blender --background --factory-startup --python tools/weapons/m60.py -- out.blend

The mesh rests with the cover shut, the bolt forward, the sight leaf up and the carrying handle up. Bones, for slide():
    cover            turns around X, 0 to -115 degrees. Past -88 it needs the sight leaf folded, and past -98 its top
                     sinks into the sight's ears, which only shows from the front.
    latch, feed_pawl ride on the cover. latch turns around X, 0 to 35. feed_pawl shifts along X, 0 to -12 mm.
    bolt, operating_rod    slide along Y together, 0 (fired) to -150 mm (cocked: the gun waits there, bolt open).
    cocking_handle   slides along Y, 0 to -150 mm.
    trigger          turns around X, 0 to -14. safety turns around X, 0 (F) to 90 (S).
    sight            turns around X, 0 (up) to -90 (folded forward).
    carrying_handle  turns around Y, 0 (up) to 105 (down on the right side) or -105 (left).
    bandoleer        hangs on the hanger; its head is the middle of its mouth.
    round_00.., link_00..  belong to belt(), which lays them along any path.
"""
import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector, noise

sys.path.insert(0, str(Path(__file__).resolve().parent))
from kit import MM, add, box, clear, cut, extrude, hull, lathe, loft, material, pin, smooth, soften, tube, turn  # noqa: E402
from m16a4 import slide, text  # noqa: E402,F401

# 2696 photo pixels span the gun's 1105 mm. The bore sits at row 817, and the receiver droops by .014 behind column 1850.
K = 1105 / 2696
HINGE = (98.8, 33.)  # the cover's hinge pin: y and z
PITCH, ROUNDS = 14.4, 22  # millimeters between two rounds of the belt, and how many there are
TRAY = 8.  # the feed tray's floor above the bore
BASE = 12.5  # y of the case heads in the tray


def Y(px):
    return (2140 - px) * K


def Z(py):
    return (817 - py) * K


def P(px, py):
    return Y(px), Z(py + max(0, px - 1850) * .014)


def outline(*points):
    return [P(*p) for p in points]


def materials():
    bare = (.50, .49, .47)
    M = dict(
        barrel=material("Phosphated barrel", (.088, .080, .072), .47, .55, (.40, .38, .35), .8, (1000., .24), .24),
        receiver=material("Phosphated receiver", (.098, .094, .088), .43, .6, bare, .9, (1200., .18), .2),
        steel=material("Parkerized steel", (.060, .060, .062), .40, .7, (.46, .45, .43), .9, (1100., .2)),
        lacquer=material("Black lacquer", (.020, .019, .020), .33, .1, (.42, .41, .39), .7, (700., .14), .2, coat=.2),
        polymer=material("Black polymer", (.027, .027, .029), .36, 0., (.10, .10, .10), .9, (700., .22), .14),
        hanger=material("Hanger steel", (.150, .145, .138), .40, .75, (.52, .50, .47), 1., (900., .16), .2),
        bright=material("Worn bolt steel", (.125, .122, .116), .44, .85, (.55, .54, .52), .9, (900., .10), .08),
        link=material("Link steel", (.135, .130, .125), .38, .85, (.50, .49, .46), 1., (900., .12), .2),
        brass=material("Cartridge brass", (.72, .47, .17), .24, 1., None, 0., (300., .05), .12),
        copper=material("Bullet jacket", (.62, .30, .16), .28, 1., None, 0., (300., .05), .12),
        tracer=material("Tracer tip", (.52, .018, .012), .38, 0., None, 0., (300., .05), .10),
        canvas=material("Olive canvas", (.072, .074, .036), .86, 0., None, 0., (1500., .45), .22, bump2="weave"),
        paint=material("Engraving", (.34, .33, .31), .7),
        dark=material("Inside", (.004, .004, .005), .8))
    # Cotton has no sheen, and any would gray the color.
    next(n for n in M["canvas"].node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Specular IOR Level"].default_value = 0.
    return M


# Helpers for parts that repeat

def join(name, parts, bevel=0., sharp=34, **k):
    """One object out of several plain ones, each keeping its material."""
    verts, faces, mats, which = [], [], [], []
    for o in parts:
        n = len(verts)
        verts += [v.co.copy() for v in o.data.vertices]
        m = o.data.materials[0]
        if m not in mats:
            mats.append(m)
        for p in o.data.polygons:
            faces.append([n + v for v in p.vertices])
            which.append(mats.index(m))
        bpy.data.objects.remove(o, do_unlink=True)
    o = add(name, verts, faces, mats[0], sharp=0)
    for m in mats[1:]:
        o.data.materials.append(m)
    o.data.polygons.foreach_set("material_index", which)
    if bevel:
        soften(o, bevel, **k)
    elif sharp:
        o.data.set_sharp_from_angle(angle=math.radians(sharp))
    return o


def boxes(name, sizes, mat, bevel=0., **k):
    """Many boxes ((x0, x1), (y0, y1), (z0, z1)) as one object."""
    verts, faces = [], []
    for x, y, z in sizes:
        n = len(verts)
        verts += [Vector((a, b, c)) * MM for c in z for a, b in ((x[0], y[0]), (x[1], y[0]), (x[1], y[1]), (x[0], y[1]))]
        faces += [[n + i for i in f] for f in ((3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7))]
    return add(name, verts, faces, mat, bevel=bevel, **k)


def rivet(name, x, y, z, r, mat, high=1.5):
    """A domed head on a side of the gun: x = (inside, face)."""
    s = 1 if x[1] > 0 else -1
    return pin(name, (x[0], y, z), (x[1] + s * high, y, z), r, mat, n=24, bevel=high * .85)


def screw(name, start, end, r, mat, slot=1.3, turned=0.):
    """A round head with a real slot in its face."""
    o = pin(name, start, end, r, mat, n=36, bevel=.5)
    a, b = Vector(start), Vector(end)
    d = (b - a).normalized()
    u = d.orthogonal().normalized()
    u = Matrix.Rotation(math.radians(turned), 3, d) @ u
    v = d.cross(u)
    corners = [b + d * h + u * i * (r + 1) + v * j * slot / 2 for h in (-1.1, 2) for i in (-1, 1) for j in (-1, 1)]
    return cut(o, [hull("slot", corners, mat)])


def knurl(name, start, end, r, mat, teeth=36, deep=.5, bevel=.5):
    """A round grip with straight teeth, between two points."""
    a, b = Vector(start), Vector(end)
    d = (b - a).normalized()
    u = d.orthogonal().normalized()
    v = d.cross(u)
    long = (b - a).length
    rings = []
    for t, grow in ((0, -bevel), (bevel, 0), (long - bevel, 0), (long, -bevel)):
        ring = []
        for i in range(teeth * 4):
            q = 2 * math.pi * (i + .5) / (teeth * 4)
            ring.append(a + d * t + (u * math.cos(q) + v * math.sin(q)) * (r + grow - (deep if i % 4 > 1 else 0)))
        rings.append(ring)
    return loft(name, rings, mat, sharp=25)


def coil(name, start, end, r, wire, turns, mat):
    a, b = Vector(start), Vector(end)
    d = (b - a).normalized()
    u = d.orthogonal().normalized()
    v = d.cross(u)
    n = int(turns * 12)
    return tube(name, [a + (b - a) * i / n + (u * math.cos(2 * math.pi * turns * i / n) + v * math.sin(2 * math.pi * turns * i / n)) * r for i in range(n + 1)], wire, mat, n=6)


def arc(cx, cz, r, a, b, n=8):
    return [(cx + r * math.cos(math.radians(a + (b - a) * i / n)), cz + r * math.sin(math.radians(a + (b - a) * i / n))) for i in range(n + 1)]


def shell(name, sections, wall, mat, **k):
    """A stamped sheet along Y. sections are (y, [(x, z), ...]) from its left edge over the top to its right edge."""
    rings = []
    for y, line in sections:
        inside = []
        for i, p in enumerate(line):
            a, b = Vector(line[max(0, i - 1)]), Vector(line[min(len(line) - 1, i + 1)])
            d = (b - a).normalized()
            inside.append((p[0] + d.y * wall, p[1] - d.x * wall))
        rings.append([(x, y, z) for x, z in list(line) + inside[::-1]])
    return loft(name, rings, mat, **k)


def step(v, a, b):
    """0 at a, 1 at b, eased between."""
    t = max(0., min(1., (v - a) / (b - a)))
    return t * t * (3 - 2 * t)


# The gun, from the muzzle back

def barrel(M):
    b = M["barrel"]
    out = [lathe("Barrel", [(Y(1800), 13.4), (Y(1165), 12.7), (Y(924), 11.8), (Y(923), 10.3), (Y(573), 10.25), (Y(571), 11.6), (Y(474), 11.6), (Y(472), 10.6), (Y(422), 10.6)], b)]
    # Six fluted slots that end in points, open to the bore.
    hider = lathe("Flash hider", [(Y(425), 9), (Y(424), 12.3), (Y(421), 12.9), (Y(262), 12.6), (Y(250), 12.1), (Y(214), 8.2), (Y(208), 7.2), (Y(207), 6.4)], b, n=96)
    cutters = [lathe("bore", [(Y(396), 5.0), (Y(230), 5.0), (Y(200), 5.4)], b, n=32)]
    flutes = []
    for i in range(6):
        f = hull("flute", [(x, Y(px), z) for px in (252, 340) for x, z in ((-7.2, 14.6), (7.2, 14.6), (-.9, 3.6), (.9, 3.6))] + [(0, Y(209), 7.2), (-1, Y(209), 12), (1, Y(209), 12), (0, Y(392), 12.4), (-1, Y(392), 15), (1, Y(392), 15)], b)
        flutes.append(turn(f, "Y", (0, 0, 0), 60 * i + 30))
    out.append(cut(hider, cutters + flutes))
    out.append(lathe("Barrel bore", [(Y(400), .1), (Y(398), 4.9), (Y(396), 4.9)], M["dark"], n=32, caps=False))
    # Front sight: a pinned A-frame with a thin blade on its tip.
    frame = extrude("Front sight frame", outline((476, 796), (474, 760), (471, 660), (470, 634), (475, 628), (508, 626), (512, 635), (521, 660), (546, 721), (573, 782), (574, 796)), -3.3, 3.3, "X", b, bevel=.8)
    cut(frame, [extrude("w", smooth(outline((499, 781), (498, 740), (493, 705), (492, 682), (497, 673), (504, 672), (511, 682), (529, 730), (550, 772), (549, 785), (541, 790), (507, 790)), 4)[:-1], -9, 9, "X", b)])
    (y0, z0), (y1, z1) = P(509.4, 629), P(521.6, 663)
    ramp = [(y0 + (y1 - y0) * t - d, z0 + (z1 - z0) * t) for i in range(9) for t, d in ((i / 9, .2), ((i + .8) / 9, .9))] + [(y1 + 1, z1), (y0 + 1, z0)]
    out += [frame, extrude("Front sight blade", outline((477, 640), (476, 623), (480, 618), (490, 615), (493, 615), (494, 640)), -1.5, 1.5, "X", M["steel"], bevel=.18),
            # The grooved ramp behind the blade is blackened, so the blade stands out in the notch.
            extrude("Front sight ramp", ramp, -3., 3., "X", M["dark"]), box("Front sight saddle", (-5.2, 5.2), (Y(571), Y(476)), (7, 11.9), b, bevel=1.)]
    for px in (494, 556):
        out.append(pin("Front sight pin", (-10.2, Y(px), 7.6), (10.2, Y(px), 7.6), 2.2, M["steel"], bevel=.4))
        out.append(pin("Front sight boss", (-9.4, Y(px), 7.6), (9.4, Y(px), 7.6), 4.2, b, bevel=1.))
    # The gas cylinder hangs from the barrel on two bands.
    c = (0, Z(890.5))
    for a, z in ((759, 799), (882, 922)):
        out.append(lathe("Gas band", [(Y(z), 12.0), (Y(z) + .8, 13.4), (Y(a) - .8, 13.4), (Y(a), 12.0)], b))
        out.append(extrude("Gas band web", [(-7.5, -6), (7.5, -6), (9, -24), (-9, -24)], Y(z) + .6, Y(a) - .6, "Y", b, bevel=.8))
        out.append(box("Gas band key", (-3.4, 3.4), (Y(z) + 3.4, Y(a) - 3), (11, 15.6), b, bevel=1.1))
        out.append(pin("Gas band pin", (-11.6, Y((a + z) / 2 - 2), 9.6), (11.6, Y((a + z) / 2 - 2), 9.6), 1.7, M["steel"], bevel=.3))
    body = [(Y(1165), 8), (Y(1164), 11.2), (Y(1140), 11.2), (Y(1138), 9.8), (Y(1134), 9.8), (Y(1133), 11.6), (Y(1123), 11.8), (Y(1121), 13.8), (Y(1117), 13.8), (Y(1115), 13.0), (Y(1066), 13.0), (Y(1064), 12.9), (Y(800), 12.9), (Y(760), 14.2), (Y(733), 14.2), (Y(730), 12.6), (Y(728), 11.2), (Y(718), 11.2), (Y(716), 10.7), (Y(592), 10.7), (Y(584), 9.4), (Y(581), 7.2), (Y(581), 4.6), (Y(590), 4.2)]
    out.append(lathe("Gas cylinder", body, b, c))
    out.append(lathe("Gas port", [(Y(581) + .1, .1), (Y(581) - 1, 4.6)], M["dark"], c, 24, caps=False))
    out += [knurl("Gas cylinder nut", (0, Y(1114), c[1]), (0, Y(1088), c[1]), 14.4, b, 56, .6), knurl("Gas extension nut", (0, Y(755), c[1]), (0, Y(735), c[1]), 14.9, b, 56, .6)]
    out += [pin("Gas port plug", (0, Y(907), Z(915)), (0, Y(907), Z(966)), 7.6, b, bevel=.5), pin("Gas plug collar", (0, Y(907), Z(947)), (0, Y(907), Z(964)), 8.4, b, n=6, bevel=.8)]
    for z in (898, 913):
        out.append(pin("Gas cylinder hole", (-13.4, Y(1057), Z(z)), (0, Y(1057), Z(z)), 1.3, M["dark"], n=16, bevel=0))
    wire = smooth([(-9, Y(742), -44), (-13.6, Y(757), -22), (-12.6, Y(775), -15), (-11.5, Y(800), -14.5), (-11, Y(850), -15), (-11.5, Y(885), -15.6), (-13, Y(935), -17.4), (-13.9, Y(990), -28), (-12.6, Y(1055), -41), (-7, Y(1100), -44.5), (-3, Y(1116), -45)], 14)
    out += twist("Safety wire", wire, .45, .5, M["bright"])
    return out


def twist(name, points, wire, apart, mat):
    """Two strands around one line."""
    out = []
    for turned in (0, math.pi):
        line = []
        for i, p in enumerate(points):
            a, b = Vector(points[max(0, i - 1)]), Vector(points[min(len(points) - 1, i + 1)])
            d = (b - a).normalized()
            u = d.cross(Vector((0, 0, 1)) if abs(d.z) < .9 else Vector((1, 0, 0))).normalized()
            q = i * 1.1 + turned
            line.append(Vector(p) + (u * math.cos(q) + d.cross(u) * math.sin(q)) * apart)
        out.append(tube(name, line, wire, mat, n=6))
    return out


def bipod(M):
    """Folded back along the barrel. F turns the standing leg of the photo, whose screw is at (443, 945), into place."""
    s = M["steel"]
    ys, zs = Y(443), Z(945)

    def F(px, py):
        b = (945 - py) * K
        return ys + b * (1.03 if b < 0 else 1), zs - (443 - px) * K
    half = [(0, 14.6)] + arc(0, 0, 14.6, 78, 0, 8) + [(15.6, -12), (29.6, -40), (29.6, -60), (24, -63), (17, -63), (17, -50), (9.5, -30), (0, -27)]
    head = extrude("Bipod yoke", half + [(-x, z) for x, z in reversed(half[1:-1])], Y(470), Y(425), "Y", s, bevel=1.5)
    cut(head, [lathe("bore", [(Y(480), 11.8), (Y(410), 11.8)], s)])
    out = [head, lathe("Bipod collar", [(Y(472), 11.7), (Y(471), 13.2), (Y(464), 13.2), (Y(463), 12.6)], s, caps=False)]
    for side in (-1, 1):
        x = side * 34.
        out.append(extrude("Bipod leg head", [F(*p) for p in ((430, 884), (464, 884), (468, 925), (480, 945), (478, 962), (466, 1004), (432, 1004), (422, 962), (420, 940), (428, 915))], x - 4.6, x + 4.6, "X", s, bevel=1.4))
        out.append(screw("Bipod screw", (x, ys, zs), (x + side * 7.4, ys, zs), 8.6, s, 1.5, 70))
        # Its toothed sector holds the leg at each angle.
        teeth = []
        for i in range(29):
            q = math.radians(200 + i * 5)
            r = 17.4 if i % 7 < 4 else 14.2
            teeth.append((ys + r * math.cos(q), zs + r * math.sin(q)))
        out.append(extrude("Bipod sector", [(ys + 8, zs + 4)] + [(ys - 8, zs + 4)] + teeth, *sorted((side * 24.4, side * 29.6)), "X", s, bevel=.5))
        z = F(449, 0)[1]
        out += [pin("Bipod leg tube", (x, F(0, 1003)[0], z), (x, F(0, 1534)[0], z), 5.3, s, bevel=.5), pin("Bipod leg slide", (x, F(0, 1500)[0], z), (x, F(0, 1575)[0], z), 4.1, M["bright"], bevel=.3)]
        # The guard plate: a strip on the tube, then a wing bent outward, each with its row of holes.
        fold = F(500, 0)[1]
        strip = extrude("Bipod guard", [(F(0, 1006)[0], z), (F(0, 1006)[0], fold), (F(0, 1528)[0], fold), (F(0, 1528)[0], z)], x + side * .2, x + side * 1.8, "X", s, bevel=.3)
        rows = [1078 + 36.3 * i for i in range(10)] + [1465]
        cut(strip, [join("h", [pin("h", (x - 9, F(0, q)[0], F(481, 0)[1]), (x + 9, F(0, q)[0], F(481, 0)[1]), 4.4 if q < 1460 else 3.6, s, n=20, bevel=0) for q in rows], sharp=0)])
        y0, y1, top = F(0, 1006)[0], F(0, 1530)[0], fold + 32
        shape = [(y0, fold)] + [(y0 - 27 + 27 * math.cos(q), top - 27 + 27 * math.sin(q)) for q in (math.pi / 2 * i / 10 for i in range(11))]
        shape += [(y1 + 20 + 20 * math.cos(q), top - 20 + 20 * math.sin(q)) for q in (math.pi / 2 * (1 + i / 10) for i in range(11))] + [(y1, fold)]
        wing = extrude("Bipod wing", shape, x + side * .2, x + side * 1.8, "X", s, bevel=.3)
        cut(wing, [join("h", [pin("h", (x - 9, F(0, 1067 + 36.2 * i)[0], fold + 21.5), (x + 9, F(0, 1067 + 36.2 * i)[0], fold + 21.5), 5.1, s, n=20, bevel=0) for i in range(12)], sharp=0)])
        out += [strip, turn(wing, "Y", (x + side, 0, fold), side * 38), pin("Bipod fold", (x + side, y0 - 1, fold), (x + side, y1 + 1, fold), 1.5, s, n=12, bevel=.4)]
        out += [rivet("Bipod rivet", (x, x + side * 1.8), F(0, q)[0], F(481, 0)[1], 2.3, s) for q in (1018, 1037, 1498, 1520)]
        out.append(pin("Bipod plunger", (x, F(0, 1432)[0], F(478, 0)[1]), (x + side * 5.6, F(0, 1432)[0], F(478, 0)[1]), 5.8, s, bevel=.8))
        y = F(0, 1574)[0]
        foot = [box("Bipod foot", (x - 21, x + 21), (y - 2.2, y), (z - 23, z + 17), s, bevel=1.),
                cut(box("Bipod foot rim", (x - 21, x + 21), (y - 5.4, y - 1), (z - 23, z + 17), s, bevel=.9), [box("i", (x - 18.4, x + 18.4), (y - 9, y - 2.4), (z - 20.4, z + 14.4), s, bevel=0)]),
                lathe("Bipod foot boss", [(y - 1, 9), (y + 1.4, 8), (y + 5, 5.2)], s, (x, z), 32)]
        out += [turn(o, "X", (0, y, z), 14) for o in foot]
    return out


def side_curve():
    """The right half of the forearm's cross-section, from its top edge down to the middle of the belly."""
    return smooth([(28.6, -5), (28.8, -14), (29.4, -24), (31.2, -36), (33.6, -46), (33.8, -52), (31.4, -58.4), (25, -62.2), (14, -63.3), (0, -63.4)], 5)


def forearm(M):
    p, s = M["polymer"], M["receiver"]
    half = side_curve()

    def ring(y, deep):
        out = []
        for i, q in enumerate(half):
            a, b = Vector(half[max(0, i - 1)]), Vector(half[min(len(half) - 1, i + 1)])
            d = (b - a).normalized()
            k = deep * max(0., min(1., (-19.5 - q[1]) / 2.5))
            out.append((q[0] + d.y * k, y, q[1] - d.x * k))
        return out + [(-x, y, z) for x, y, z in reversed(out[:-1])]
    # Thirty-one ribs around the shell.
    pitch = (1808 - 1192) / 31
    rings = [ring(Y(1812), 0)]
    for i in range(31):
        a = 1808 - i * pitch
        rings += [ring(Y(a - k * pitch), d) for k, d in ((.04, -.8), (.20, 1.35), (.36, 1.6), (.60, 1.6), (.78, 1.35), (.94, -.8))]
    rings.append(ring(Y(1188), 0))
    out = [loft("Forearm", rings, p, sharp=40)]
    # The rail that carries the shield, two beads high, and the bolts below it.
    for side in (-1, 1):
        def x(a, b):
            return tuple(sorted((side * a, side * b)))
        out += [box("Forearm rail", x(26, 30.2), (Y(1838), Y(1190)), (Z(840), Z(829)), p, bevel=1.1), box("Forearm rail", x(26, 30.6), (Y(1838), Y(1190)), (Z(851), Z(841)), p, bevel=1.1)]
        for px in (1427, 1581, 1671):
            out += [rivet("Forearm bolt", (side * 27, side * 30), Y(px), Z(860), 2.2, M["steel"], 1.2), pin("Forearm bolt seat", (side * 27, Y(px), Z(860)), (side * 30, Y(px), Z(860)), 3.5, p, bevel=.6)]
    # Steel end frames.
    face = [(a * 1.022, b * 1.006 if b < -20 else b) for a, b in half]
    face = [(face[0][0], -4.5)] + face[1:]
    solid = face + [(-a, b) for a, b in reversed(face[:-1])]
    front = extrude("Forearm front frame", solid, Y(1189), Y(1167), "Y", s, bevel=.8)
    cut(front, [lathe("b", [(Y(1200), 17), (Y(1150), 17)], s), lathe("g", [(Y(1200), 14.6), (Y(1150), 14.6)], s, (0, Z(890.5)))] + [pin("h", (x, Y(1200), -52.5), (x, Y(1150), -52.5), 4.6, s, bevel=0) for x in (-15, 15)] + [box("t", (-3.4, 3.4), (Y(1200), Y(1150)), (-56.5, -50), s, bevel=0)])
    rear = extrude("Forearm rear frame", solid, Y(1833), Y(1811), "Y", s, bevel=.8)
    out += [front, rear, extrude("Forearm hollow", [(a * .9, max(b * .95, -58)) for a, b in solid], Y(1193), Y(1190), "Y", M["dark"], bevel=0)]
    for px, rows in ((1179, (858, 932)), (1821, (879, 930))):
        for row in rows:
            z = Z(row)
            wide = next(a for a, b in reversed(half) if b >= z) if z > -52 else 33.6
            out += [rivet("Forearm rivet", (side * (wide - 3), side * (wide + .6)), Y(px), z, 2.7, M["hanger"], 1.2) for side in (-1, 1)]
    return out + shield(M) + swivel(M)


def shield(M):
    """The perforated barrel shield: an arch with a raised rim around each of its 24 slots."""
    s, centers = M["receiver"], [1212 + 37.2 * i for i in range(12)]

    def section(grow):
        r = 28.9 + grow
        return [(-r, -5.2)] + arc(0, -3.4, r, 180, 0, 44) + [(r, -5.2)]
    marks = [(1168, .9), (1174, .9), (1177, 0)]
    for c in centers:
        marks += [(c - 14.5, 0), (c - 11.5, .8), (c + 11.5, .8), (c + 14.5, 0)]
    marks += [(1650, 0), (1671, 0)]
    arch = shell("Barrel shield", [(Y(px), section(g)) for px, g in reversed(marks)], 1.4, s, sharp=30)
    slots = [extrude("s", [(Y(c) + 3.4, 24.0), (Y(c) + 3.4, 9)] + [(Y(c) + 3.4 * math.cos(q), 9 - 3.4 * math.sin(q)) for q in (math.pi * i / 8 for i in range(1, 8))] + [(Y(c) - 3.4, 9), (Y(c) - 3.4, 24.0)], -40, 40, "X", s) for c in centers]
    notches = [extrude("n", [(Y(a - 3), -9), (Y(a), 3.6), (Y(b), 3.6), (Y(b + 3), -9)], -40, 40, "X", s) for a, b in ((1242, 1292), (1400, 1452), (1556, 1606))]
    cut(arch, [join("s", slots, sharp=0), join("n", notches, sharp=0)])
    soften(arch, .35, 2)
    out = [arch]
    for a, b in ((1238, 1298), (1396, 1458), (1552, 1612)):
        out += [box("Shield tab", (side * 27.2 - .7, side * 27.2 + .7), (Y(b), Y(a)), (-5, 5.4), M["polymer"], bevel=.3) for side in (-1, 1)]
    out += [rivet("Shield rivet", (side * 26, side * 28.9), Y(1180), Z(804), 2.5, M["hanger"], 1.6) for side in (-1, 1)]
    return out


def swivel(M):
    """The front sling swivel on the forearm's left."""
    x = -38.4
    plate = extrude("Sling plate", outline((1206, 938), (1277, 874), (1301, 902), (1230, 960)), x, x + 2.6, "X", M["steel"], bevel=.7)
    base = extrude("Sling plate base", outline((1212, 938), (1277, 880), (1296, 902), (1231, 954)), x + 2, x + 8, "X", M["steel"], bevel=.5)
    out = [plate, base] + [screw("Sling screw", (x + 1, *P(*q)), (x - 1.9, *P(*q)), 4.1, M["hanger"], 1.2, t) for q, t in (((1229, 940), 0), ((1262, 908), 55))]
    a, b = Vector(P(1271, 856)), Vector(P(1322, 910))
    d = (b - a).normalized()
    n = Vector((-d.y, d.x))
    ring = [a + (n * math.cos(q) - d * math.sin(q)) * 6.6 for q in (math.pi * i / 8 for i in range(9))] + [b + (-n * math.cos(q) + d * math.sin(q)) * 6.6 for q in (math.pi * i / 8 for i in range(9))]
    out.append(tube("Sling loop", [(x - .6, *q) for q in ring], 1.9, M["steel"], closed=True))
    c = (a + b) / 2 - n * 6.6 if (Vector(P(1262, 908)) - (a + b) / 2).dot(-n) > 0 else (a + b) / 2 + n * 6.6
    out.append(pin("Sling loop sleeve", (x - .6, *(c - d * 6)), (x - .6, *(c + d * 6)), 3.4, M["steel"], bevel=.6))
    return out


def receiver(M):
    s, steel = M["receiver"], M["steel"]
    fixed, moving = [], {}
    # A riveted channel, open on top: lower plates, two beads, and thinner upper walls with inward lips.
    half = [(21.5, -43.2), (21.5, -9.3), (20.5, -8.7), (20.5, -7.8), (21.6, -7.2), (21.6, -5.4), (19.6, -4.4), (19.6, 5.2), (18.2, 6.8), (13.4, 6.8), (13.4, 5.0), (17.2, 5.0), (17.4, -41.4)]
    y0, y1 = Y(2640), Y(1850)
    body = extrude("Receiver", half + [(-x, z) for x, z in reversed(half)], y0, y1, "Y", s, bevel=.45)
    cut(body, [box("p", (12, 30), (10, 91), (-4.6, 5.4), s, bevel=0)] + [pin("h", (side * 14, Y(px), P(px, py)[1]), (side * 30, Y(px), P(px, py)[1]), 1.6, s, n=16, bevel=0) for side in (-1, 1) for px, py in ((2158, 845), (2157, 880))])
    fixed.append(body)
    fixed.append(box("Receiver floor", (-17, 17), (y0 + 1, y1 - 2), (-41.6, -40.6), M["dark"], bevel=0))
    fixed.append(boxes("Bolt rails", [((side * 15.6 - 1.7, side * 15.6 + 1.7), (y0 + 2, 88), (z, z + 2.4)) for side in (-1, 1) for z in (-14.6, 2.2)], M["bright"], bevel=.3))
    for side in (-1, 1):
        fixed += [rivet("Receiver rivet", (side * 20, side * 21.5), *P(px, py), 2.9, s, 1.1) for px, py in ((2207, 844), (2402, 841))]
        fixed.append(extrude("Receiver panel", [(Y(2538), -3.2), (Y(2532), 3.4), (Y(2352), 3.4), (Y(2346), -3.2)], *sorted((side * 19, side * 20.3)), "X", s, bevel=.5))
    fixed.append(hull("Mount plate", [(x, *P(*q)) for x in (-15, 15) for q in ((2372, 912), (2382, 920), (2466, 920), (2473, 912))], steel, bevel=.7))
    fixed.append(pin("Mount plate rivet", (0, Y(2428), -45), (0, Y(2428), -48.4), 5.4, s, bevel=.8))
    fixed += [text("U.S. MACHINE GUN\n7.62 MM   M60", (-21.56, Y(2310), -23), 5.2, -1, M["paint"]), text("No. 25060", (-21.56, Y(2460), -24.5), 3.6, -1, M["paint"])]
    # The trunnion: side plates with three rivets, the barrel housing and the forearm's catch.
    for side in (-1, 1):
        x = tuple(sorted((side * 21.4, side * 23.6)))
        fixed.append(extrude("Trunnion plate", outline((1850, 797), (1893, 797), (1893, 826), (1908, 836), (1908, 926), (1864, 928), (1864, 948), (1858, 958), (1848, 959), (1838, 950), (1834, 930), (1834, 852), (1850, 846)), *x, "X", steel, bevel=.6))
        fixed += [rivet("Trunnion rivet", (side * 22, side * 23.6), *P(px, py), 3.4, steel, 1.5) for px, py in ((1876, 819), (1859, 859), (1883, 859))]
        fixed.append(pin("Forearm pin", (side * 21, *P(1852, 949)), (side * 26.2, *P(1852, 949)), 3.7, s, bevel=.6))
    fixed.append(extrude("Trunnion", arc(0, 0, 23.4, 0, 180, 28) + [(-23.4, -14), (-19, -42), (19, -42), (23.4, -14)], Y(1846), Y(1671), "Y", s, bevel=1.))
    fixed.append(box("Trunnion block", (-21.3, 21.3), (Y(1894), Y(1800)), (-41, Z(770)), s, bevel=1.))
    bore = lathe("b", [(80, 13.2), (Y(1846) + 24, 13.2)], s)
    cut(fixed[-1], [bore, box("w", (-11, 11), (80, Y(1868)), (0, 30), s, bevel=0)])
    fixed.append(lathe("Barrel socket", [(Y(1893), 10.6), (Y(1893) + .6, 13), (Y(1846) + 2, 13)], M["bright"], n=48, caps=False))
    fixed.append(lathe("Barrel chamber", [(Y(1893), 10.6), (Y(1872), 9.2), (Y(1868), 6.2), (Y(1846), 6.0), (Y(1846), .1)], M["dark"], n=48, caps=False))
    fixed.append(hull("Trunnion ridge", [(x, y, z) for x in (-9, 9) for y, z in (P(1722, 762), P(1728, 757), P(1782, 757), P(1784, 762))], s, bevel=.6))
    # Ears for the cover's hinge.
    y, z = HINGE
    for side in (-1, 1):
        ear = [(Y(1874), 18), (Y(1880), 30)] + [(y + 7 * math.cos(q), z + 7 * math.sin(q)) for q in (math.radians(20 + 14 * i) for i in range(11))] + [(Y(1920), 24), (Y(1916), 16)]
        fixed.append(extrude("Hinge ear", ear, *sorted((side * 21.4, side * 24.2)), "X", steel, bevel=.6))
        fixed.append(pin("Hinge pin head", (side * 23, y, z), (side * 27.6, y, z), 5.9, s, bevel=.8))
    fixed.append(pin("Hinge pin", (-24, y, z), (24, y, z), 3.2, M["bright"], bevel=.2))
    fixed.append(coil("Hinge spring", (-9, y, z), (9, y, z), 4.9, .85, 9, M["bright"]))
    # The barrel lock: its round end on the left, its lever on the right.
    c = P(1705, 779)
    fixed += [pin("Barrel lock", (-20, *c), (-25.4, *c), 7.3, s, bevel=.9), pin("Barrel lock face", (-25, *c), (-26, *c), 4.2, steel, bevel=.4), pin("Barrel lock shaft", (18, *c), (27, *c), 6.2, s, bevel=.8),
              extrude("Barrel lock lever", [(c[0] - 6, c[1] - 6), (c[0] + 5, c[1] - 6), (c[0] + 5, c[1] + 6), (c[0] + 9, c[1] + 16), (c[0] + 6, c[1] + 21), (c[0] - 1, c[1] + 18), (c[0] - 6, c[1] + 6)], 25.6, 28.4, "X", steel, bevel=.8)]
    # Cocking handle: a knurled bar on a long flat slide.
    zc = -23.4
    fixed.append(box("Cocking rail", (21, 22.6), (y0 + 2, 90), (-33.4, -31), s, bevel=.4))
    fixed.append(box("Cocking rail", (21, 22.4), (y0 + 2, 90), (-16.6, -14.6), s, bevel=.4))
    moving["cocking_handle"] = [box("Cocking slide", (21.7, 23.6), (-86, 95), (-29.6, -17.4), s, bevel=.5), box("Cocking slide rib", (23, 24.4), (-84, 74), (-19.6, -17.6), s, bevel=.5),
                                pin("Cocking boss", (22, 87, zc), (31, 87, zc), 8.2, steel, bevel=.9), knurl("Cocking handle", (31, 87, zc), (69, 87, zc), 6.3, steel, 30, .5), pin("Cocking knob", (68, 87, zc), (74.5, 87, zc), 8.2, steel, bevel=1.), pin("Cocking knob face", (74, 87, zc), (75, 87, zc), 2.2, M["dark"], bevel=.2)]
    # The bolt rides the rails and carries the feed cam's roller. The operating rod lies below it.
    f = 134.
    bolt = lathe("Bolt", [(f - 176, 9), (f - 175, 11.2), (f - 160, 11.2), (f - 159, 12.6), (f - 15, 12.6), (f - 14, 11.6), (f - 13, 11.6)], M["bright"])
    # Its top is flat, so that only the lug passes through the tray's slot.
    flat = [box("flat", (-15, 15), (f - 146, f + 9), (7.2, 20), M["bright"], bevel=0) for _ in range(2)]
    cut(bolt, [flat[0], hull("cam", [(x, y, z) for x in (-4, 4) for y, z in ((f - 110, -14), (f - 52, -14), (f - 52, -2), (f - 110, -2))], M["bright"])])
    head = lathe("Bolt head", [(f - 14, 9.6), (f - 13.4, 10.6), (f - .8, 10.6), (f, 9.8), (f, 6.4), (f - 1.4, 6.2), (f - 1.4, .1)], M["bright"])
    moving["bolt"] = [bolt, cut(head, [flat[1]]),
                      boxes("Bolt lugs", [((-12.6, 12.6), (f - 13, f - 2), (-3.6, 3.6))], M["bright"], bevel=.6),
                      box("Stripping lug", (-3.6, 3.6), (f - 42, f - 2.4), (6, TRAY + 4.4), M["bright"], bevel=.7), box("Bolt rib", (-3.4, 3.4), (f - 146, f - 41), (6, TRAY + 1.4), M["bright"], bevel=.7),
                      box("Actuator", (-13, 13), (f - 172, f - 148), (-9, 10.4), M["steel"], bevel=1.6), pin("Actuator post", (0, f - 160, 9), (0, f - 160, 14), 4.4, M["bright"], bevel=.4), pin("Actuator roller", (0, f - 160, 13.4), (0, f - 160, 20.4), 7., M["bright"], bevel=.8),
                      box("Extractor", (7.4, 11), (f - 26, f - .6), (-2.4, 2.8), M["steel"], bevel=.5)]
    zr = Z(890.5)
    moving["operating_rod"] = [pin("Operating rod", (0, -46, zr), (0, 200, zr), 8.6, M["bright"], bevel=.8), box("Rod yoke", (-8.4, 8.4), (28, 62), (zr - 4, -11.6), M["steel"], bevel=1.2), box("Rod tower", (-3.6, 3.6), (32, 58), (-14, -3), M["bright"], bevel=.8), pin("Rod roller", (-7.4, 45, -13.6), (7.4, 45, -13.6), 4.2, M["bright"], bevel=.6)]
    fixed += [pin("Drive spring guide", (0, y0 + 2, zr), (0, -30, zr), 4.2, M["bright"], bevel=.4), coil("Drive spring", (0, y0 + 4, zr), (0, -44, zr), 6.8, .8, 46, M["bright"])]
    return fixed, moving


def tray(M):
    """The feed tray, its flared ears on the left, and the hanger that swings from the tray's edge."""
    s, h = M["hanger"], M["hanger"]
    y0, y1 = 1.2, 88.6
    t = TRAY
    line = [(23.2, t - 1.5), (23.2, t)] + arc(-39, t - 8.4, 8.4, 90, 176, 8) + arc(-39, t - 8.4, 6.9, 176, 90, 8)
    floor = extrude("Feed tray", line, y0, y1, "Y", s, bevel=.35)
    # The slot lets the bolt's lug pass; the window holds the pawl that keeps the belt from slipping back.
    cut(floor, [extrude("s", [(-4.1, -9), (4.1, -9), (4.1, 76), (2.4, 84), (-2.4, 84), (-4.1, 76)], -9, 30, "Z", s), box("w", (-31.4, -19.6), (24, 40), (-9, 30), s, bevel=0)] + [box("k", (-60, -38.6), (Y(px) - 2.2, Y(px) + 2.2), (-9, 30), s, bevel=0) for px in (2009, 2073)] + [pin("h", (x, y, -5), (x, y, 20), 2.1, s, n=20, bevel=0) for x, y in ((-34, 14), (-34, 74))])
    out = [floor, hull("Retaining pawl", [(x, y, z) for y in (24.8, 39.2) for x, z in ((-31, t - 3), (-20, t - 3), (-20, t - .4), (-24.6, t + 2.2), (-31, t + .2))], M["bright"], bevel=.4)]
    # Raised folds that guide the case and the bullet, and the stop on the right.
    out += [box("Tray groove", (4.8, 7.4), (10, 60), (t - .8, t + 2.4), s, bevel=.9), box("Tray groove", (-9.4, -7.4), (10, 20), (t - .8, t + 1.1), s, bevel=.7), box("Tray groove", (-9.4, -7.4), (48, 80), (t - .8, t + 1.1), s, bevel=.7),
            hull("Cartridge stop", [(x, y, z) for x, z in ((8.4, t - 1), (10, t + 7.4), (22.8, t + 8.4), (23.2, t - 1)) for y in (14, 52)] + [(12, 9, t - 1), (22.8, 9, t - 1)], s, bevel=1.3),
            hull("Link chute", [(x, y, z) for x, z in ((9, t - 1), (12, t + 5), (22.8, t + 6), (23.2, t - 1)) for y in (57, 70)], s, bevel=1.2),
            *(hull("Bullet guide", [(x, y, z) for x, low in ((a, 0), (14.1, 1.9)) for y, z in ((76, t - .6 - low * .3), (87, t + 5.4 - low), (88.6, t + 5.4 - low), (88.6, t - 1.4), (76, t - 1.4))], M["receiver"], bevel=.5) for a in (5, 23))]
    # Ends of the tray, flared where the belt comes in.
    for px0, px1, lean in ((1918, 1895, 1), (2116, 2139, -1)):
        a, b = Y(px0), Y(px1)
        rings = []
        for x, zt, zb, f in ((-26, t + 5, t - 1.4, .15), (-34, t + 7.6, t - 2, .35), (-41, t + 9.6, t - 5, .7), (-45, t + 10.6, t - 9.6, 1.), (-47, t + 9, t - 11, 1.)):
            y = a + (b - a) * f
            rings.append([(x, y, zt), (x, y, zb), (x, y + lean * 1.7, zb), (x, y + lean * 1.7, zt)])
        out.append(loft("Tray ear", rings, s, bevel=.5))
        out.append(box("Tray wall", (-27, 23), tuple(sorted((a + (b - a) * .15 + lean * 1.7, a + (b - a) * .15))), (t - 1.4, t + 5), s, bevel=.5))
    # Behind it two posts and a low bridge, notched for the bolt's lug.
    for side in (-1, 1):
        out.append(box("Tray post", tuple(sorted((side * 14, side * 24))), (Y(2183), Y(2141)), (-.8, P(2160, 771)[1]), M["receiver"], bevel=1.1))
        out.append(hull("Tray bridge", [(side * x, y, z) for x in (4.4, 15) for y, z in ((-8, 7.8), (-8, 11), (-5.4, 12.6), (-.8, 12.6), (-.8, 7.8))], M["receiver"], bevel=.7))
    ears = [(Y(1893), t - 1), (Y(1893), 20), (HINGE[0] + 6, HINGE[1])] + [(HINGE[0] + 6 * math.cos(q), HINGE[1] + 6 * math.sin(q)) for q in (math.radians(30 * i) for i in range(1, 7))] + [(88, 20), (86, t - 1)]
    out += [extrude("Tray hinge ear", ears, *sorted((side * 19, side * 21)), "X", s, bevel=.4) for side in (-1, 1)]
    # The hanger: a rolled top edge, notches for the bandoleer, one long bead and four spot welds.
    x = -50.4
    rows = [(-47, 1.6), (-49.4, -.4), (-51.6, -3.4), (-52.2, -7.4), (-51.4, -11.4), (x, -14.6), (x, Z(1078))]
    rows = smooth(rows[:-1], 3) + [rows[-1]]
    sheet = loft("Hanger", [[(a, Y(2126), b), (a, Y(1913), b), (a + 1.5, Y(1913), b), (a + 1.5, Y(2126), b)] for a, b in rows], h, bevel=0, sharp=40)
    sides = []
    for pts in (((1890, 780), (1946, 780), (1946, 812), (1934, 816), (1924, 823), (1916, 833), (1912, 842), (1914, 847), (1924, 848), (1924, 904), (1948, 917), (1953, 921), (1953, 945), (1961, 953), (1950, 951), (1923, 952), (1922, 1060), (1928, 1070), (1928, 1090), (1890, 1090)),
                ((2150, 780), (2094, 780), (2094, 812), (2106, 816), (2116, 822), (2123, 831), (2127, 841), (2124, 846), (2112, 847), (2110, 903), (2086, 918), (2084, 944), (2078, 950), (2084, 953), (2108, 948), (2106, 1060), (2099, 1066), (2099, 1090), (2150, 1090))):
        sides.append(extrude("n", outline(*pts), -70, -30, "X", h))
    sides += [pin("r", (-60, *P(*q)), (-40, *P(*q)), 2.3, h, n=20, bevel=0) for q in ((1956, 951), (2083, 950))]
    cut(sheet, sides + [extrude("b", outline((1900, 1072), (2130, 1067), (2130, 1100), (1900, 1100)), -70, -30, "X", h)])
    soften(sheet, .4, 2)
    out += [sheet, pin("Hanger shaft", (-46.4, Y(2100), .4), (-46.4, Y(1940), .4), 1.9, M["bright"], bevel=.3)]
    out.append(hull("Hanger bead", [(x + a, *P(px, py)) for a, w in ((.4, 7), (-1.5, 3)) for px in (1990 - w, 1990 + w) for py in (856 - w + 7, 1046 + w - 7)], h, bevel=.7))
    for px in (2009, 2073):
        out.append(extrude("Hanger loop", arc(-46.4, .4, 4., 0, 360, 24)[:-1], Y(px) - 1.9, Y(px) + 1.9, "Y", h, bevel=.4))
        out.append(hull("Hanger strap", [(a, Y(px) + q, b) for q in (-1.9, 1.9) for a, b in ((-49.8, 1.8), (-47.6, 4.2), (-51.4, -5), (-49.6, -5))], h, bevel=.4))
    out += [rivet("Hanger weld", (x + 1, x), *P(px, py), 2.2, h, .7) for px in (2030, 2062) for py in (981, 1027)]
    out += [extrude("Hanger tab", outline((1921, 931), (1948, 931), (1948, 951), (1921, 951)), x + 3.5, x + 5, "X", h, bevel=.4), extrude("Hanger tab", outline((2087, 928), (2102, 928), (2106, 945), (2087, 948)), x + 3.5, x + 5, "X", h, bevel=.4)]
    return out


def cover(M):
    """The feed cover with everything that hangs under it. Returns the parts of the cover, the latch and the feed pawl."""
    s, steel, bright = M["lacquer"], M["steel"], M["bright"]

    def line(lx, lb, lt, crown, rx, rt, rb, round_=0.):
        """From the left wall's foot over the top to the right wall's foot."""
        flat = [(-lx, lb), (-lx, lb + (lt - lb) * .5), (-lx, lt - 1.4), (-lx + 1, lt), (-lx * .82, lt + (crown - lt) * .42), (-lx * .60, lt + (crown - lt) * .84), (-lx * .40, crown - .5), (-lx * .15, crown), (rx * .25, crown), (rx * .55, crown - .5), (rx * .80, rt + (crown - rt) * .72), (rx * .95, rt + 1), (rx, rt - 1.4), (rx, rb + (rt - rb) * .5), (rx, rb)]
        if not round_:
            return flat
        q = [180, 180, 168, 156, 143, 129, 114, 98, 82, 66, 51, 37, 24, 0, 0]
        top = [(lx * math.cos(math.radians(a)), 15.4 + (crown - 15.4) * math.sin(math.radians(a))) for a in q]
        top[0], top[1], top[-2], top[-1] = (-lx, lb), (-lx, 12), (rx, 12), (rx, rb)
        return [(a[0] + (b[0] - a[0]) * round_, a[1] + (b[1] - a[1]) * round_) for a, b in zip(flat, top)]

    def section(*a):
        q = line(*a)
        return q[:3] + smooth(q[3:12], 12) + q[12:]

    def stamped(px, *a):
        """The front box's section with what the press raised and sank: one broad rib and two pockets, all lying askew."""
        out = []
        for x, z in section(*a):
            u = (2140 - px) * K - .36 * x
            up = 3.2 * step(u, 42.5, 48.5) * step(u, 65, 58.5)
            side = step(x, -39, -32) * step(x, 0, -8)
            down = 2.2 * side * (step(u, 21, 26.4) * step(u, 42, 36.6) + step(u, 0, 5.4) * step(u, 18.6, 13.2))
            low = max(0, min(1, (z - 36) / 3))
            out.append((x, z + (up * step(x, -40.5, -31) * step(x, 27.5, 19) - down) * low))
        return out
    front, r = 29.4, 28.4
    # px, then the section's numbers. The tail is a round tube, the front a wide box that ends in a step at 2184. The last row only makes the tail arrive there level.
    tail = smooth([(2404, 21.6, 7, 0, 36.2, 21.6, 0, 7, 1.), (2372, 21.6, 7, 0, 36.2, 21.6, 0, 7, 1.), (2340, 23.4, 6.6, 28, 36.4, 22.6, 29, 6.6, .75),
                   (2300, 27.6, 5.6, 31.4, 38.0, 24.6, 32.4, 6, .35), (2250, 33.8, 4.6, 34.4, 40.8, 27, 36.4, 6, .08), (2212, 38.8, 3.8, 36.8, 43.6, r, 39.4, 6, 0.), (2184, 41, 3.6, 38.2, 46.7, r, 41.2, 6, 0.), (2156, 38.8, 3.6, 38.8, 48.2, r, 42, 6, 0.)], 8)[8:-8]
    # Crown, left edge and right edge of the box go on in the same curve.
    box_line = smooth([(2212, 43.6, 36.8, 39.4), (2184, 46.7, 38.2, 41.2), (2156, 48.2, 38.8, 42), (2110, 49.1, 39, 42), (2060, 49.4, 39, 41.8), (2010, 49.4, 38.9, 41.5), (1960, 48.9, 38.6, 41.2), (1920, 48.4, 38.2, 41)], 10)
    keys = [(Y(2684), section(21.6, 7, 0, 36.4, 21.6, 0, 7, 1.))] + [(Y(q[0]), section(*q[1:])) for q in tail]
    for px in [2183.6] + [2181 - 1.8 * i for i in range(139)] + [1931, 1927.5, 1925.5]:
        crown, lt, rt = (value([(q[0], q[i]) for q in box_line], px) for i in (1, 2, 3))
        edge = max(0, 1931 - px) / 5.5
        keys.append((Y(px), stamped(px, 41 - edge, front, lt - edge, crown - 1.2 * edge ** 2, r - edge, rt - edge, 6 if px > 1980 else 22)))
    lid = shell("Feed cover", keys, 2.2, s, sharp=0)
    cut(lid, [box("w", (20, 40), (27, 58), (12.8, 26.4), s, bevel=0), pin("l", (-30, Y(2640), 15.6), (-10, Y(2640), 15.6), 4.4, s, bevel=0)])
    soften(lid, .8, 3, 42)
    o = [lid]
    o.append(extrude("Cover front", section(39.2, front, 36.4, 46.6, r - 1.8, 38.4, 22), Y(1933), Y(1927), "Y", s, bevel=.8))
    # A raised band and the plunger's button on top, and the lip where the cheek pad begins.
    o += [pin("Cover button", (3, Y(1956), 46), (3, Y(1956), 51.4), 3.6, bright, bevel=.7), pin("Cover button seat", (3, Y(1956), 46), (3, Y(1956), 49.6), 5.2, s, bevel=.5)]

    def lips(k, high=0.):
        return [(x * k, 21 + (z - 21) * k + high * step(z, 20, 37)) for x, z in section(21.6, 7, 0, 36.2, 21.6, 0, 7, 1.)]
    pad = M["polymer"]
    flare = smooth([(2388, 1.045, 0), (2382, 1.082, 0), (2368, 1.088, .3), (2359, 1.11, 1.5), (2352, 1.14, 3.), (2347, 1.125, 2.7)], 5)
    o.append(shell("Cheek pad lip", [(Y(px), lips(k, high)) for px, k, high in flare], 2.2, pad, bevel=.5))
    o.append(shell("Cheek pad", [(Y(2672), lips(1.03)), (Y(2670), lips(1.045)), (Y(2388), lips(1.045)), (Y(2384), lips(1.03))], 1.5, pad, bevel=.5))
    o.append(shell("Cheek pad end", [(Y(2690), lips(1.02)), (Y(2688), lips(1.075, .3)), (Y(2676), lips(1.075, .3)), (Y(2667), lips(1.02))], 2., pad, bevel=.6))
    cut(o[-2], [pin("l", (-30, Y(2640), 15.6), (-10, Y(2640), 15.6), 4.4, s, bevel=0)])
    for side in (-1, 1):
        o += [rivet("Cover rivet", (side * 20, side * 22.8), *P(px, 776), 2.3, M["hanger"], 1.) for px in (2396, 2556)]
        o += [rivet("Cover rivet", (side * (a - 3), side * a), *P(px, py), 2.1, M["hanger"], 1.) for px, py, a in (((2212, 795, 38.6), (2250, 793, 33.6), (2296, 785, 27.9)) if side < 0 else ((2212, 795, 28.2), (2300, 787, 24.8)))]
    # Hinge knuckles and the rod that the cartridge guides turn on.
    y, z = HINGE
    for side in (-1, 1):
        o.append(hull("Cover knuckle", [(side * x, y + 5.6 * math.cos(q), z + 5.6 * math.sin(q)) for x in (11, 18) for q in (math.radians(30 * i) for i in range(12))] + [(side * x, Y(1930), h) for x in (11, 18) for h in (28, 45.6)] + [(side * x, Y(1893), 45.4) for x in (11, 18)], steel, bevel=.8))
        # A spring tab curls up ahead of each knuckle.
        o.append(extrude("Cover spring tab", [(y + a, z + b) for a, b in ((3, 5), (6, 7.6), (8.4, 11), (9.4, 14), (11, 13.6), (10.4, 9.6), (8.4, 5), (5.6, 1.6))], *sorted((side * 12, side * 17)), "X", steel, bevel=.45))
    gx, gz = -38.6, 25.4
    o.append(pin("Guide rod", (gx, Y(2181), gz), (gx, Y(1933), gz), 2.6, bright, bevel=.4))
    o.append(box("Guide rod seat", (gx - 1.6, gx + 5), (Y(2182), Y(2142)), (gz - 3.6, gz + 8), steel, bevel=.6))
    o.append(box("Guide rod seat", (gx - 1.6, gx + 5), (Y(1957), Y(1934)), (gz - 3.6, gz + 8), steel, bevel=.6))
    o += guides(M, gx, gz)
    # The frame that closes the box above the guides, the studs of the feed lever and its spring.
    o += [box("Cover floor", (-36.5, 25), (-12, 86), (34.6, 35.6), M["dark"], bevel=0), box("Cover rib", (13.4, 17), (4, 84), (27, 35), steel, bevel=.6), box("Cover rib", (-36, 25), (1, 4), (27, 35), steel, bevel=.6),
          pin("Lever stud", (9, -26, 41), (9, -26, 24), 4.2, bright, bevel=.5), pin("Lever stud head", (9, -26, 25.6), (9, -26, 23.4), 6., bright, bevel=.5),
          hull("Feed lever", [(x, y, z) for z in (32, 34.2) for x, y in ((14, -34), (4, -34), (-4, 25), (-13, 25), (-13, 16), (4, -20))], bright, bevel=.6),
          pin("Guide plunger", (3, Y(1956), 48), (3, Y(1956), 27.6), 2.6, bright, bevel=.4), coil("Guide spring", (3, Y(1956), 43), (3, Y(1956), 30), 3.7, .6, 8, bright)]
    o += feed_cam(M)
    # Latch: a hook under the cover's tail, turned by the lever on its right.
    ly, lz = Y(2640), 15.6
    latch = [pin("Latch shaft", (-19.4, ly, lz), (27, ly, lz), 3.6, steel, bevel=.5), pin("Latch boss", (22.4, ly, lz), (28, ly, lz), 6., steel, bevel=.8),
             hull("Latch hook", [(x, y, z) for x in (-9, 9) for y, z in ((ly - 6, lz + 5), (ly + 6, lz + 5), (ly + 6, lz - 6), (ly + 1, lz - 13), (ly - 8, lz - 12), (ly - 8, lz - 9), (ly - 3, lz - 6))], steel, bevel=.8)]
    lever = extrude("Latch lever", [(ly + a, lz + b) for a, b in smooth([(-6.4, 0), (-5.4, 6), (0, 8.4), (5.4, 6), (6.6, 0), (6.2, -12), (5.4, -22), (1.4, -27.4), (-3.4, -26), (-5.6, -20), (-6.2, -10)], 4)], 27.4, 31., "X", steel, bevel=.8)
    cut(lever, [boxes("k", [((30.4, 33), (ly - 9, ly + 9), (lz - 25 + 2.2 * i, lz - 24 + 2.2 * i)) for i in range(9)], steel)])
    latch += [turn(lever, "X", (0, ly, lz), -16), pin("Latch pin", (30, ly, lz), (32, ly, lz), 2.4, bright, bevel=.5)]
    y = 17.5
    # The pawl reaches through the rear guide's window and pushes the belt from the left.
    pawl = [box("Pawl carriage", (-19, -4), (y - 7, y + 7), (27.8, 31), steel, bevel=.8), hull("Feed pawl", [(x, y + b, z) for b in (-7.6, 7.6) for x, z in ((-20, 29.6), (-14.4, 29.6), (-13.4, 21), (-16.4, 20.6), (-20.6, 26))], bright, bevel=.5),
            coil("Pawl spring", (-17.4, y - 6, 31.8), (-17.4, y + 6, 31.8), 2.4, .55, 8, bright), pin("Pawl shaft", (-17.4, y - 8.6, 31.2), (-17.4, y + 8.6, 31.2), 1.5, bright, bevel=.3), pin("Pawl post", (-8, y, 27.8), (-8, y, 26.2), 3.4, bright, bevel=.4)]
    return o, latch, pawl



def guides(M, gx, gz):
    """Two sprung frames that press on the belt from above, hinged on the rod at the cover's left edge."""
    out = []
    for name, y0, y1, holes in (("Rear cartridge guide", 3, 47.6, ((-31, -2, 32.5, 41), (-33.6, -2, 7.5, 27.5))), ("Front cartridge guide", 49.4, 80, ((-30, -3, 55, 63), (-24, -3, 68.6, 74)))):
        plate = extrude(name, [(gx + 1, y0), (6, y0 + 3), (9.4, y0 + 3), (9.4, y1 - 2), (6, y1 - 2), (gx + 1, y1)], 22.4, 24.8, "Z", M["hanger"], bevel=.6)
        cut(plate, [extrude("h", [(a + 2.4, c), (b - 2.4, c), (b, c + 2), (b, d - 2), (b - 2.4, d), (a + 2.4, d), (a, d - 2), (a, c + 2)], 10, 40, "Z", M["hanger"]) for a, b, c, d in holes])
        out += [plate, pin(name + " tube", (gx, y0, gz), (gx, y1, gz), 4., M["hanger"], bevel=.6), box(name + " foot", (6.4, 10), (y0 + 4, y1 - 4), (20.8, 25.4), M["hanger"], bevel=.7),
                boxes(name + " runner", [((-28, 5), (y, y + 1.8), (21.2, 23)) for y in (y0 + 3, y1 - 5)], M["hanger"], bevel=.5)]
    return out


def feed_cam(M):
    """The curved channel that the bolt's roller runs in."""
    line = smooth([(0, -214, 17.6), (-1, -170, 18.4), (-2.4, -120, 21), (.6, -70, 25), (7, -30, 28), (11, 2, 29)], 10)
    rings = []
    for i, p in enumerate(line):
        a, b = Vector(line[max(0, i - 1)]), Vector(line[min(len(line) - 1, i + 1)])
        d = (b - a).normalized()
        n = Vector((d.y, -d.x, 0)).normalized()
        u = n.cross(d)
        rings.append([Vector(p) + n * x + u * z for x, z in ((-10.6, -5.6), (-8.4, -5.6), (-8.4, 1.2), (8.4, 1.2), (8.4, -5.6), (10.6, -5.6), (10.6, 3), (-10.6, 3))])
    track = loft("Feed cam", rings, M["hanger"], sharp=30)
    spots = [.36, .42] + [.55 + .04 * i for i in range(10)]
    holes = [pin("h", (line[int(t * (len(line) - 1))][0], line[int(t * (len(line) - 1))][1], 10), (line[int(t * (len(line) - 1))][0], line[int(t * (len(line) - 1))][1], 40), 2.9, M["hanger"], n=18, bevel=0) for t in spots]
    cut(track, [join("h", holes, sharp=0)])
    soften(track, .45, 2)
    a = Vector(line[0])
    return [track, pin("Cam pivot", a + Vector((0, 0, -4)), a + Vector((0, 0, 7)), 5.4, M["bright"], bevel=.6), pin("Cam roller", (9.6, -4, 24), (9.6, -4, 34), 5.2, M["bright"], bevel=.6)]


def stock(M):
    p = M["polymer"]
    # Rings stand upright between its top edge and its belly.
    ys = [Y(px) for px in (2560, 2600, 2650, 2700, 2711, 2717, 2740, 2770, 2800, 2830, 2850, 2866)]
    tops = [798, 797, 796, 794, 757, 712, 706, 697, 688, 680, 678, 679]
    lows = [939, 942, 975, 1011, 1019, 1023, 1037, 1050, 1055, 1052, 1043, 1030]
    rings = []
    for y, px, a, b in zip(ys, (2560, 2600, 2650, 2700, 2711, 2717, 2740, 2770, 2800, 2830, 2850, 2866), tops, lows):
        z1, z0 = P(px, a)[1], P(px, b)[1]
        mid, h = (z1 + z0) / 2, (z1 - z0) / 2
        ring = []
        for i in range(88):
            q = 2 * math.pi * i / 88
            c, s = math.cos(q), math.sin(q)
            z = mid + math.copysign(abs(s) ** (2 / 6), s) * h
            # Flat sides whose top rounds over like the cover and whose belly rounds like a tube.
            wide = 23.4
            if z > z1 - 20 and px > 2712:
                wide *= math.sqrt(max(0, 1 - ((z - (z1 - 20)) / 20) ** 2)) * .72 + .28 * (z < z1 - .01)
            if z < z0 + 17:
                wide *= math.sqrt(max(0, 1 - ((z0 + 17 - z) / 17) ** 2)) * .8 + .2 * (z > z0 + .01)
            ring.append((math.copysign(min(1, abs(c) ** (2 / 6)) * wide, c), y, z))
        rings.append(ring)
    # The open bolt runs back into a well, up to the buffer.
    out = [loft("Buttstock", rings, p, sharp=42)]
    cut(out[0], [box("well", (-15.4, 15.4), (-207, -160), (-41, 30), p, bevel=0)])
    out += [pin("Stock buffer", (0, -209, 0), (0, -203, 0), 9.4, M["steel"], bevel=1.), box("Stock well", (-15.4, 15.4), (-208.4, -207), (-41, 5), M["dark"], bevel=0)]

    lip = extrude("Stock front", outline((2522, 911), (2548, 911), (2548, 800), (2572, 796), (2572, 940), (2560, 939), (2536, 926)), -23.8, 23.8, "X", p, bevel=1.2)
    out.append(cut(lip, [extrude("r", [(-22, -43.8), (22, -43.8), (22, 20), (-22, 20)], Y(2600), Y(2500), "Y", p)]))
    # The ribbed panels end along the round top, the belly and the butt plate.
    ribs = []
    for i in range(25):
        row = 742 + 11.4 * i
        left = 2574 if row < 928 and row > 804 else 2722 if row <= 804 else 2660 + (row - 930) * 1.52
        if row < 776:
            left = 2722 + (776 - row) * 3.2
        right = 2864 - (row - 740) * .15
        if right - left < 12:
            continue
        for side in (-1, 1):
            z = P(2700, row - 2)[1]
            ribs.append((tuple(sorted((side * 22.6, side * 24.6))), (Y(right), Y(left)), (z - 1.25, z + 1.25)))
    out.append(boxes("Stock ribs", ribs, p, bevel=.75, segments=3))
    for px, py in ((2581, 822), (2631, 822), (2681, 822), (2784, 817), (2729, 845)):
        for side in (-1, 1):
            y, z = P(px, py + 1.5)
            out += [pin("Stock rivet cup", (side * 20, y, z), (side * 24.7, y, z), 5.4, p, bevel=.5), rivet("Stock rivet", (side * 22, side * 24.4), y, z, 3.6, M["steel"], 1.6)]
    # The collar behind the cover, the butt plate, and the shoulder rest folded against it.
    for a, b, r, h, low in ((2718, 2693.5, 21.6, 35.4, 4), (2696, 2680, 19.2, 33.4, -3)):
        out.append(extrude("Stock collar", [(r * math.cos(q), 14 + (h - 14) * math.sin(q)) for q in (math.pi * i / 28 for i in range(29))] + [(-r, low), (r, low)], Y(a), Y(b), "Y", p, bevel=1.))
    out.append(box("Stock cradle", (-19, 19), (Y(2690), -207.4), (-6, 4.6), p, bevel=1.))
    # A bead runs along the edge of the cradle and over the top of its rear end.
    bead = smooth(outline((2566, 803), (2640, 802.5), (2684, 801), (2702, 795), (2712, 780), (2716, 765)), 6)
    over = [(-22 * math.cos(q), Y(2717), 14 + 20.6 * math.sin(q)) for q in (math.pi * i / 24 for i in range(25))]
    out.append(tube("Stock bead", [(-22.4, y, z) for y, z in bead] + over + [(22.4, y, z) for y, z in reversed(bead)], 2.1, p, n=12))
    plate, rows = [], (683, 685, 689, 695, 703, 712, 740, 780, 880, 980, 1010, 1020, 1028, 1034, 1038, 1040)
    backs = [(683, 2892), (689, 2900), (700, 2903), (720, 2901), (780, 2890), (880, 2876), (980, 2865), (1016, 2860), (1032, 2854), (1040, 2844)]
    for row in rows:
        t = (row - 683) / (1049 - 683)
        back = value(backs, row)
        fore = min(2868 - 31 * t, back - 9)
        wide = 24.6 - 14 * (1 - math.sqrt(1 - max(0, 1 - (row - 683) / 34) ** 2)) - 14 * (1 - math.sqrt(1 - max(0, 1 - (1040 - row) / 34) ** 2))
        z0 = P(2870, row)[1]
        turned = [(math.cos(q), math.sin(q)) for q in (math.pi / 2 * i / 8 for i in range(9))]
        half = [(wide, fore)] + [(wide - 7 + 7 * c, back - 11 + 11 * s) for c, s in turned] + [(wide * .4, back + 1)]
        plate.append([(x, Y(px), z0) for x, px in half] + [(-x, Y(px), z0) for x, px in reversed(half)])
    out.append(loft("Butt plate", plate, M["receiver"], bevel=.9, angle=42))
    for row in (708, 1006):
        out += [rivet("Butt rivet", (side * 20, side * 24.4), *P(2880 - (row - 708) * .135, row), 3., M["steel"], .8) for side in (-1, 1)]
    a, b = Vector(P(2888.5, 790)), Vector(P(2861, 1036))
    d = (b - a).normalized()
    n = Vector((d.y, -d.x))
    n = n if n.x < 0 else -n
    rest = [a - n * 3, a + n * 1.6, a + d * 50 + n * 2., b - d * 30 + n * 2., b - d * 8 + n * 3., b + n * 1.6, b - n * 2]
    out += [extrude("Shoulder rest", [tuple(q) for q in rest], -18, 18, "X", M["polymer"], bevel=1.1), pin("Shoulder rest hinge", (-19, *(a - n * 1.4)), (19, *(a - n * 1.4)), 3.6, M["steel"], bevel=.5)]
    # The rear sling swivel on the heel.
    c = [P(2752, 703), P(2790, 692), P(2822, 683), P(2850, 677)]
    out.append(loft("Rear sling strap", [[(-7, q[0], q[1] - 3), (7, q[0], q[1] - 3), (7, q[0], q[1] + 1.8), (-7, q[0], q[1] + 1.8)] for q in c], M["steel"], bevel=.5))
    out += [screw("Rear sling screw", (0, *P(px, py + 5)), (0, *P(px, py - 1)), 4.2, M["steel"], 1.2, t) for px, py, t in ((2773, 690, 20), (2816, 680, 70))]
    e, f = Vector(P(2828, 668)), Vector(P(2886, 681))
    ring = smooth([(-8, 0), (-13, .1), (-15, .3), (-15, .7), (-13, .92), (-8, 1), (8, 1), (13, .92), (15, .7), (15, .3), (13, .1), (8, 0)], 4)
    out.append(tube("Rear sling loop", [(x, *(e + (f - e) * t)) for x, t in ring], 1.8, M["steel"], closed=True))
    out.append(pin("Rear sling sleeve", (-6.6, *(e + (f - e) * .0)), (6.6, *(e + (f - e) * .0)), 3.4, M["steel"], bevel=.6))
    return out


def grip(M):
    """The trigger housing, the ribbed grip, the guard, and the parts that move in them."""
    p, steel = M["polymer"], M["steel"]
    fixed, moving = [], {}
    house = extrude("Trigger housing", outline((1866, 920), (2240, 920), (2241, 940), (2236, 956), (2224, 966), (2196, 968), (2184, 984), (2086, 984), (2076, 975), (1888, 975), (1878, 968), (1866, 946)), -14.4, 14.4, "X", p, bevel=2.2)
    fixed.append(house)
    # The leaf spring that holds the housing, on the right, with its two pins.
    fixed.append(extrude("Housing spring", [(-3, -46.4), (84, -46.4), (88, -49), (88, -56), (80, -60.4), (-3, -60.4)], 14.2, 16.4, "X", steel, bevel=.6))
    for y in (-8, 82):
        fixed += [pin("Housing pin", (side * 13, y, -50.4), (side * 17.6, y, -50.4), 3.6, steel, bevel=.6) for side in (-1, 1)]
    fixed += [rivet("Housing rivet", (-13, -14.6), *P(px, py), 2.6, steel, .8) for px, py in ((2050, 940), (1990, 940))]
    # The grip: rings at the same height front and back, cut by eleven grooves.
    back = [(960, 2184), (985, 2182), (1000, 2174), (1020, 2175), (1045, 2186), (1070, 2202), (1090, 2213), (1108, 2218), (1122, 2216), (1132, 2207), (1141, 2192), (1148, 2170)]
    fore = [(960, 2066), (985, 2066), (1000, 2068), (1020, 2074), (1045, 2083), (1070, 2093), (1090, 2101), (1108, 2106), (1122, 2105), (1134, 2100), (1146, 2101), (1154, 2116)]

    def edge(line, t):
        t *= len(line) - 1
        q = smooth([(b, a) for a, b in line], 6)
        k = t * 6
        j = min(int(k), len(q) - 2)
        return P(*(u + (v - u) * (k - j) for u, v in zip(q[j], q[j + 1])))
    marks = [i / 119 for i in range(120)]
    rings = []
    for t in marks:
        a, b = edge(back, t), edge(fore, t)
        row = (-a[1] / K + 817 - 5)
        deep = 0.
        if 1016 < row < 1130 and (row - 1018) % 10.9 < 3.1:
            deep = 1.
        wide = 13.7 + 1.4 * t - 9 * max(0, t - .93) / .07 * .6
        ring = []
        for i in range(64):
            q = 2 * math.pi * i / 64
            c, s = math.cos(q), math.sin(q)
            u, v = math.copysign(abs(c) ** (2 / 2.7), c), math.copysign(abs(s) ** (2 / 2.7), s)
            half = (b[0] - a[0]) / 2
            ring.append((v * (wide - deep), a[0] + half * (1 + u * (1 - deep / half)), a[1] + (b[1] - a[1]) * (1 + u) / 2))
        rings.append(ring)
    fixed.append(loft("Pistol grip", rings, p, sharp=32))
    # The guard: a thick loop from the housing's front to the grip.
    path = smooth([(2090, 1050), (2060, 1046), (2025, 1044), (1985, 1042), (1955, 1034), (1932, 1016), (1922, 992), (1921, 968)], 5)
    rings = []
    for i, q in enumerate(path):
        a, b = Vector(P(*path[max(0, i - 1)])), Vector(P(*path[min(len(path) - 1, i + 1)]))
        d = (b - a).normalized()
        n = Vector((-d.y, d.x))
        c = Vector(P(*q))
        t = i / (len(path) - 1)
        w, h = 7.4, 4.4 - 1.0 * math.sin(math.pi * t)
        rings.append([(w * math.copysign(abs(math.cos(k)) ** .7, math.cos(k)), *(c + n * h * math.copysign(abs(math.sin(k)) ** .8, math.sin(k)))) for k in (2 * math.pi * j / 28 for j in range(28))])
    fixed.append(loft("Trigger guard", rings, p, sharp=60))
    fixed.append(extrude("Guard web", outline((2110, 1000), (2084, 1000), (2068, 1016), (2058, 1040), (2064, 1050), (2110, 1056)), -8.6, 8.6, "X", p, bevel=2.6))
    front = smooth([(52, -60), (49, -68), (47.4, -76), (49, -83), (53, -88.6)], 5)
    behind = smooth([(50.6, -90), (43, -86), (38.6, -78), (37, -68), (36, -60)], 5)
    moving["trigger"] = [extrude("Trigger", front + behind, -4.2, 4.2, "X", steel, bevel=1.2)]
    # The safety: a wedge-shaped drum, its flat face to the left.
    y, z = P(2160, 938)
    wedge = outline((2133, 921), (2183, 921), (2182, 934), (2172, 960), (2164, 974), (2156, 975), (2146, 964), (2136, 944))
    fixed.append(extrude("Safety pocket", [(y + (a - y) * 1.12, z + (b - z) * 1.1) for a, b in wedge], -14.7, -13, "X", p, bevel=.4))
    moving["safety"] = [extrude("Safety", wedge, -17.4, -13.4, "X", steel, bevel=.9), hull("Safety rib", [(x, *P(*q)) for x, pts in ((-17, ((2136, 948), (2138, 936), (2176, 922), (2180, 936))), (-20.2, ((2141, 943), (2141, 939), (2174, 929), (2176, 934)))) for q in pts], steel, bevel=.6),
                        pin("Safety shaft", (-15, y, z), (15.4, y, z), 5., steel, bevel=.6)]
    fixed += [text("F", (-14.5, *P(2121, 938)), 4., -1, M["paint"]), text("S", (-14.5, *P(2132, 972)), 4., -1, M["paint"])]
    return fixed, moving


def sights(M):
    """The rear sight stands up. Returns its fixed base and the leaf."""
    s, steel = M["receiver"], M["steel"]
    y, z = P(1838, 711)
    fixed = [extrude("Sight dovetail", [(-10, 18.6), (10, 18.6), (7.8, 23.4), (-7.8, 23.4)], Y(1880), Y(1804), "Y", steel, bevel=.4)]
    for x in (-10.4, 10.4):
        ear = outline((1812, 772), (1860, 772), (1858, 750), (1856, 722)) + [(y + 7.6 * math.cos(q), z + 7.6 * math.sin(q)) for q in (math.radians(180 - 18 * i) for i in range(11))] + outline((1818, 735), (1814, 755))
        fixed.append(extrude("Sight ear", ear, x - 1.5, x + 1.5, "X", s, bevel=.5))
    fixed += [box("Sight spring block", (-8.8, 8.8), (Y(1856), Y(1816)), (21, 32), steel, bevel=1.4), hull("Dovetail ramp", [(x, *P(*q)) for x in (-10, 10) for q in ((1782, 762), (1784, 752), (1796, 752), (1802, 760), (1802, 770))], s, bevel=.8)]
    fixed += [pin("Sight axle", (-13, y, z), (13, y, z), 3., M["bright"], bevel=.3), pin("Sight axle nut", (11.6, y, z), (15.4, y, z), 5., steel, n=6, bevel=.6)]
    # The windage knob on the left is a star with five blunt points.
    lobes = []
    for i in range(64):
        q = 2 * math.pi * i / 64
        r = 8.8 + 2.1 * math.tanh(2.2 * math.cos(5 * (q - math.radians(20))))
        lobes.append((y + r * math.cos(q), z + r * math.sin(q)))
    knob = extrude("Windage knob", lobes, -18.4, -13.8, "X", steel, bevel=.8)
    fixed += [knob, pin("Windage hub", (-12, y, z), (-20, y, z), 5.6, steel, bevel=.7), pin("Windage socket", (-19, y, z), (-20.2, y, z), 2.9, M["dark"], bevel=0), pin("Windage drum", (-11.8, y, z), (-14, y, z), 7.4, M["hanger"], bevel=.4)]
    # The leaf: two rails with a window, a sliding notch, a hood on top, the elevation wheel and the range scale.
    leaf = extrude("Sight leaf", [(-7.6, z - 6), (7.6, z - 6), (7.6, z + 58), (-7.6, z + 58)], y - 2.8, y + 2.8, "Y", s, bevel=.6)
    cut(leaf, [box("w", (-3.7, 3.7), (y - 9, y + 9), (z + 23, z + 70), s, bevel=0), box("e", (1.4, 12), (y - 9, y + 9), (z + 13, z + 18.6), s, bevel=0)])
    foot = extrude("Sight leaf foot", [(y + 5.4 * math.cos(q), z + 5.4 * math.sin(q)) for q in (math.radians(15 * i) for i in range(24))], -7.6, 7.6, "X", s, bevel=.5)
    hood = box("Sight hood", (-6.8, 6.8), (y - 2.2, y + 2.2), (z + 53, z + 63.4), s, bevel=1.2)
    cut(hood, [box("w", (-3.7, 3.7), (y - 9, y + 9), (z + 40, z + 60.6), s, bevel=0)])
    zs = P(493, 615)[1]  # the notch looks level at the front sight's tip
    body = extrude("Sight slide", [(y - 5.6, zs - 11), (y - 4, zs - 13.4), (y + 4, zs - 13.4), (y + 5.6, zs - 11), (y + 5.6, zs - 5), (y + 4, zs - 2.6), (y - 4, zs - 2.6), (y - 5.6, zs - 5)], -9.6, 9.6, "X", steel, bevel=.4)
    notch = extrude("Sight notch", [(-6.2, zs - 4), (6.2, zs - 4), (6.2, zs + 1.4), (2.2, zs + 1.4), (2.2, zs - 2.2), (-2.2, zs - 2.2), (-2.2, zs + 1.4), (-6.2, zs + 1.4)], y - 5.2, y - 3.8, "Y", steel, bevel=.12)
    parts = [leaf, foot, hood, body, notch, pin("Sight release", (9, y, zs - 8), (14.4, y, zs - 8), 5.2, steel, bevel=.7), pin("Sight release face", (14, y, zs - 8), (14.8, y, zs - 8), 2., M["dark"], bevel=.1),
             knurl("Elevation wheel", (5.4, y, z + 13.4), (5.4, y, z + 18.2), 5.6, steel, 18, .6), pin("Elevation screw", (5.4, y, z + 18), (5.4, y, z + 54), 1.5, M["bright"], bevel=.2),
             pin("Hood pin", (-5.4, y - 3.4, z + 55.6), (-5.4, y + 3.4, z + 55.6), 1.2, M["bright"], bevel=.2), pin("Hood pin", (5.4, y - 3.4, z + 55.6), (5.4, y + 3.4, z + 55.6), 1.2, M["bright"], bevel=.2),
             screw("Scale screw", (-5.5, y - 2, z + 17), (-5.5, y - 4.4, z + 17), 1.9, M["hanger"], .6)]
    parts.append(box("Range scale", (-7.2, -4.1), (y - 3.5, y - 2.6), (z + 14, z + 52), M["hanger"], bevel=.2))
    parts.append(boxes("Range marks", [((-7., -5.2 if i % 2 else -4.4), (y - 3.62, y - 3.4), (z + 20 + 3.4 * i, z + 20.5 + 3.4 * i)) for i in range(10)], M["dark"]))
    return fixed, parts


def handle(M):
    """The carrying handle, standing up. Returns its mount and the handle."""
    s, steel = M["receiver"], M["steel"]
    z = P(0, 738)[1]
    fixed = [extrude("Handle mount", [(-7, 18), (7, 18), (6.6, z)] + arc(0, z, 6.4, 10, 170, 12) + [(-6.6, z)], Y(1718), Y(1683), "Y", s, bevel=.7)]
    wire = smooth([(0, *P(*q)) for q in ((1642, 740), (1632, 735), (1620, 729), (1600, 727), (1556, 727), (1536, 722), (1523, 710), (1519, 692), (1520, 640), (1520, 604), (1523, 589), (1533, 581), (1548, 579), (1572, 580))], 6)
    top = outline((1564, 566), (1600, 566.6), (1700, 570), (1790, 573))
    low = smooth(outline((1564, 601), (1590, 596), (1618, 603), (1648, 598), (1675, 605), (1705, 600), (1731, 607), (1760, 602), (1784, 608), (1790, 607)), 6)
    rings = []
    for i in range(61):
        t = i / 60
        px = 1564 + 227 * t
        a, b = value(top, Y(px)), value(low, Y(px))
        end = 1 - .22 * max(0, 1 - min(t, 1 - t) * 60 / 1.5) ** 2
        rings.append([(7.4 * end * math.sin(q), Y(px), (a + b) / 2 + (a - b) / 2 * end * math.cos(q)) for q in (2 * math.pi * j / 40 for j in range(40))])
    parts = [tube("Carrying handle", wire, 4.1, s, n=18), loft("Handle grip", rings, M["polymer"], sharp=40), pin("Handle shaft", (0, Y(1727), z), (0, Y(1640), z), 3.9, s, bevel=.5),
             pin("Handle collar", (0, Y(1684), z), (0, Y(1676), z), 5.8, steel, bevel=.6), pin("Handle nut", (0, Y(1728), z), (0, Y(1718), z), 5.6, steel, n=6, bevel=.6)]
    return fixed, parts


def value(line, y):
    """The z of a (y, z) curve at y."""
    for a, b in zip(line, line[1:]):
        if min(a[0], b[0]) <= y <= max(a[0], b[0]) and a[0] != b[0]:
            return a[1] + (b[1] - a[1]) * (y - a[0]) / (b[0] - a[0])
    return min((line[0], line[-1]), key=lambda q: abs(q[0] - y))[1]


# Ammunition

def cartridge(M, base=(0, 0, 0), bullet=True, tracer=False, name="Round"):
    """A 7.62 x 51 mm round, 71 mm long, pointing at the muzzle. base is the middle of its head."""
    x, y, z = base
    case = [(0, 4.2), (.3, 5.7), (1.2, 5.98), (1.5, 5.98), (1.9, 5.2), (3.1, 5.2), (3.8, 5.95), (39.2, 5.76), (40.2, 5.55), (43.6, 4.42), (44.4, 4.36), (51.1, 4.34)] + ([] if bullet else [(51.1, 3.9), (40, 3.9)])
    parts = [lathe("c", [(y + a, r) for a, r in case], M["brass"], (x, z), 36)]
    parts.append(lathe("c", [(y - .12, 0), (y - .12, 2.4), (y + .12, 2.7), (y + .12, 3.0), (y - .06, 3.1), (y - .06, 4.4), (y + .4, 5.4)], M["brass"], (x, z), 36, caps=False))
    if bullet:
        shape = [(50.8, 3.9), (54, 3.9), (57.4, 3.68), (61, 3.15), (64.4, 2.36), (67.6, 1.42), (70.2, .62), (71, .1)]
        cutoff = 5 if tracer else 8
        parts.append(lathe("c", [(y + a, r) for a, r in shape[:cutoff]], M["copper"], (x, z), 32, caps=False))
        if tracer:
            parts.append(lathe("c", [(y + a, r) for a, r in shape[cutoff - 1:]], M["tracer"], (x, z), 32, caps=False))
    return join(name, parts, sharp=30)


CENTER = 25.  # a round's bone and the belt's path run through its case, this far ahead of its head


def link(M, name="Link"):
    """An M13 link: two loops around its own round at x = 0, one around the next at x = PITCH, all open below."""
    def ribbon(cx, start, end, y0, y1, r=6.15, wall=.75):
        line = arc(cx, 0, r + wall, start, end, 20) + arc(cx, 0, r, end, start, 20)
        return extrude("l", line, y0 - CENTER, y1 - CENTER, "Y", M["link"], bevel=0, sharp=40)
    parts = [ribbon(0, 236, 52, 7.4, 14.2), ribbon(0, 236, 52, 29, 36), ribbon(PITCH, 128, -56, 16.4, 26.8)]
    # The web dips between the two rounds and joins all three loops.
    a, b = arc(0, 0, 6.5, 78, 44, 5), arc(PITCH, 0, 6.5, 136, 102, 5)
    line = a + b
    for y0, y1 in ((9.4, 34),):
        parts.append(extrude("l", [(x, z + .42) for x, z in line] + [(x, z - .36) for x, z in reversed(line)], y0 - CENTER, y1 - CENTER, "Y", M["link"], sharp=40))
    # The tab that snaps into the case's groove.
    parts.append(hull("l", [(x, y - CENTER, z) for x in (-2, 2) for y, z in ((8, 6.2), (8, 7), (2.2, 7), (1.7, 6.6), (1.9, 5.3), (2.8, 5.3))], M["link"]))
    return join(name, parts, sharp=40)


def ammunition(M):
    """The belt's rounds and links, each on a bone of its own at the origin. belt() puts them in place."""
    ball, hot = cartridge(M, (0, -CENTER, 0), name="Round 00"), cartridge(M, (0, -CENTER, 0), tracer=True, name="Tracer round")
    ball.data.name, hot.data.name = "Ball round", "Tracer round"
    hot.data.use_fake_user = True
    bpy.data.objects.remove(hot, do_unlink=True)
    one = link(M, "Link 00")
    out = {"round_00": [ball], "link_00": [one]}
    for i in range(1, ROUNDS):
        for kind, first in (("Round", ball), ("Link", one)):
            o = bpy.data.objects.new(f"{kind} {i:02d}", first.data)
            bpy.context.scene.collection.objects.link(o)
            out[f"{kind.lower()}_{i:02d}"] = [o]
    return out


# Where the belt lies at rest: from the round under the bolt over the tray's left edge into the bandoleer.
IN_TRAY = [(0, BASE + CENTER, TRAY + 5.2), (-14.4, BASE + CENTER, TRAY + 6.2), (-28.8, BASE + CENTER, TRAY + 6.2)]
AT_REST = IN_TRAY + [(x, BASE + CENTER, z) for x, z in ((-41, 13.6), (-52, 9.6), (-60.4, 1), (-65, -11), (-67, -27), (-67.4, -50), (-67.2, -84), (-69.6, -98), (-76, -104), (-82.4, -98), (-84.8, -84), (-84.6, -62), (-84.4, -44))]


def belt(arm, path=None, phase=0., fired=0, axis=(0, 1, 0), first=0, last=ROUNDS):
    """Lays the linked rounds along a smooth path of (x, y, z) points in gun millimeters, from the chamber's side outward.

    Round 0 sits on the path's first point. phase (0 to 1) feeds the belt toward the gun by that share of one round, and
    whatever passes the start is gone; phase 1 looks like phase 0 with one more round fired, so raise fired by one then
    to keep every fifth round a tracer. Rounds past the path's end are hidden too: let it end inside the bandoleer.
    axis is the way the bullets point, or a function of the share of the path that returns it. first and last pick the
    rounds to show. path=None hides the whole belt."""
    marks = [Vector(p) for p in smooth([tuple(p) for p in path], 24)] if path else []
    total = sum((b - a).length for a, b in zip(marks, marks[1:]))
    ball, hot = bpy.data.meshes["Ball round"], bpy.data.meshes["Tracer round"]
    spots, run, i, at = [], 0., 0, None
    # The first round's place along the path, then steps of one pitch, measured straight from round to round.
    start = -phase * PITCH
    while start < -1e-6:
        start += PITCH
        spots.append(None)
    for a, b in zip(marks, marks[1:]):
        size = (b - a).length
        if size < 1e-9:
            continue
        while True:
            if at is None:
                t = (start - run) / size
            else:
                # Solve |a + (b - a) t - at| = PITCH.
                d, e = b - a, a - at
                k = e.dot(d) / size ** 2
                root = k * k - (e.length_squared - PITCH ** 2) / size ** 2
                t = -k + math.sqrt(root) if root >= 0 else 2
            if not 0 <= t <= 1:
                break
            at = a + (b - a) * t
            spots.append((at, (run + size * t) / total))
        run += size
    spots = (spots + [None] * (ROUNDS + 1))[:ROUNDS + 1]

    def put(name, o, where):
        arm.pose.bones[name].matrix_basis = where
    parts = {o.name: o for o in arm.children}
    for i in range(ROUNDS):
        o, l = parts[f"Round {i:02d}"], parts[f"Link {i:02d}"]
        here, after = spots[i], spots[i + 1]
        show = here is not None and first <= i < last
        joined = show and after is not None and i + 1 < last
        o.hide_render = o.hide_viewport = not show
        l.hide_render = l.hide_viewport = not joined
        o.data = hot if (i + fired) % 5 == 4 else ball
        if not show:
            continue
        c, share = here
        y = Vector(axis(share) if callable(axis) else axis).normalized()
        ahead = (after[0] - c) if after else (c - spots[i - 1][0]) if i and spots[i - 1] else Vector((-1, 0, 0))
        x = (ahead - y * ahead.dot(y)).normalized()
        turned = Matrix((x, y, x.cross(y))).transposed().to_4x4()
        m = Matrix.Translation(c * MM) @ turned
        put(f"round_{i:02d}", o, m)
        # x points away from the gun, so its cross product with the bullets' way points down through the open side.
        put(f"link_{i:02d}", l, Matrix.Translation(c * MM) @ Matrix((x, -y, -x.cross(y))).transposed().to_4x4() @ Matrix.Diagonal((1, -1, 1, 1)))


def bandoleer(M):
    """A cloth bandoleer on the hanger: a soft bag with an open mouth, its flap thrown back, hems, stitches and a strap."""
    c = M["canvas"]
    cx, cy, z0, z1 = -76., 47., -19., -138.
    n = 120

    def bag(t, q, inside=0.):
        """A point on the bag at depth t (0 to 1) and angle q."""
        cs, sn = math.cos(q), math.sin(q)
        full = math.sin(math.pi * min(1, .12 + t * .86)) ** .55
        hx, hy = 19.6 + 3.8 * full - inside, 40.4 + 3.2 * full - inside
        e = 2 / (3.4 - .5 * full)
        x, y = math.copysign(abs(cs) ** e, cs) * hx, math.copysign(abs(sn) ** e, sn) * hy
        z = z0 + (z1 - z0) * t
        # Slack cloth: slow bulges, and creases that run down and slantwise from the corners.
        v = Vector((x * .030, y * .030, z * .022))
        d = 1.9 * noise.noise(v + Vector((3, 7, 1))) + 1.5 * (.5 - abs(noise.noise(Vector((x * .05 + z * .018, y * .055 - z * .025, z * .012)) + Vector((9, 2, 5)))) * 2.2)
        d *= min(1, t * 5 + .25) * min(1, (1 - t) * 6 + .3)
        k = 1 + d / max(12, math.hypot(x, y)) if not inside else 1
        return min(cx + x * k, -52.4), cy + y * k, z + (0 if inside else 1.4 * noise.noise(Vector((q * 1.4, t * 2, 0))))
    turns = [2 * math.pi * i / n for i in range(n)]
    rings = [[bag(t, q, 2.2) for q in turns] for t in (.90, .6, .3)] + [[bag(t, q, 1.7) for q in turns] for t in (.12, .02)]
    rim = [bag(0, q) for q in turns]
    rings.append([(cx + (x - cx) * .985, cy + (y - cy) * .99, z + .8) for x, y, z in rim])
    rings += [[bag(t, q) for q in turns] for t in (.004, .02, .05, .075, .09)]
    rings += [[bag(.09 + .87 * (j / 46), q) for q in turns] for j in range(1, 47)]
    for grow, drop in ((.93, 1.8), (.80, 3.4), (.55, 4.4), (.2, 4.8)):
        rings.append([(cx + (x - cx) * grow, cy + (y - cy) * (grow * .5 + .5 if grow > .5 else grow), z - drop) for x, y, z in (bag(.96, q) for q in turns)])
    parts = [loft("Bandoleer", rings, c, sharp=0)]
    # The hem around the mouth is a doubled roll of cloth.
    hem = [bag(.035, q) for q in turns]
    parts.append(tube("Bandoleer hem", [(cx + (x - cx) * 1.012, cy + (y - cy) * 1.006, z) for x, y, z in hem], 1.5, c, n=8, closed=True, squash=1.6))
    # The flap hangs over the outer side.
    rows, cols = 26, 36

    def flap(u, v, off):
        """u runs from the mouth outward and down, v from the rear to the front."""
        wide = 35.5 - 5 * max(0, u - .82) / .18
        y = cy + (v * 2 - 1) * wide
        s = u * 62
        bend = min(s, 9.4)
        a = bend / 6.
        x, z = -95.8 - 6 * math.sin(a) + 0, z0 - 1.2 + 6 * (1 - math.cos(a)) * -1 + 4.4 * math.sin(min(a, 1.57))
        z -= max(0, s - 9.4)
        x -= .03 * max(0, s - 9.4) + 1.7 * math.sin(v * 9 + u * 3) * u + 1.2 * noise.noise(Vector((v * 4, u * 3, 4)))
        return x - off, y + 1.2 * noise.noise(Vector((u * 3, v * 2, 8))), z
    verts = [Vector(flap(i / rows, j / cols, off)) * MM for off in (0, 1.5) for i in range(rows + 1) for j in range(cols + 1)]
    m, faces = (rows + 1) * (cols + 1), []
    for i in range(rows):
        for j in range(cols):
            a = i * (cols + 1) + j
            faces += [[a, a + 1, a + cols + 2, a + cols + 1], [m + a + cols + 1, m + a + cols + 2, m + a + 1, m + a]]
    edge = [j for j in range(cols + 1)] + [i * (cols + 1) + cols for i in range(1, rows + 1)] + [rows * (cols + 1) + j for j in range(cols - 1, -1, -1)] + [i * (cols + 1) for i in range(rows - 1, 0, -1)]
    faces += [[a, b, m + b, m + a] for a, b in zip(edge, edge[1:] + edge[:1])]
    parts.append(add("Bandoleer flap", verts, faces, c, sharp=60))
    line = [flap(.12 + .80 * i / 40, .045, 1.9) for i in range(41)] + [flap(.94, .045 + .91 * i / 50, 1.9) for i in range(51)] + [flap(.92 - .80 * i / 40, .955, 1.9) for i in range(41)]
    parts.append(stitches("Bandoleer stitches", line, 2.4, c))
    parts.append(stitches("Bandoleer seam", [bag(.10, q) for q in turns] + [bag(.10, 0)], 2.6, c))
    # Side seams, and the strap that hangs loose at the back.
    for q in (math.pi * .5, math.pi * 1.5):
        parts.append(tube("Bandoleer side seam", [bag(.05 + .9 * i / 40, q) for i in range(41)], 1.3, c, n=8))
    strap = smooth([(-70, 4.6, -26), (-72, .6, -44), (-80, -3.6, -84), (-92, -4, -126), (-104, 6, -150), (-108, 30, -154), (-106, 56, -146), (-101.6, 78, -118), (-98, 88.4, -76), (-90, 91.6, -40), (-84, 90, -26)], 10)
    sheet = []
    for i, p in enumerate(strap):
        a, b = Vector(strap[max(0, i - 1)]), Vector(strap[min(len(strap) - 1, i + 1)])
        d = (b - a).normalized()
        out = Vector((p[0] - cx, p[1] - cy, 0)).normalized()
        w = d.cross(out).normalized()
        o = w.cross(d).normalized()
        k = 8.6 * (1 + .10 * math.sin(i * .5))
        sheet.append([Vector(p) + w * k + o * .5, Vector(p) + w * k * .4 + o * 1.2, Vector(p) - w * k * .4 + o * 1.0, Vector(p) - w * k + o * .5, Vector(p) - w * k - o * .7, Vector(p) + w * k - o * .7])
    parts.append(loft("Bandoleer strap", sheet, c, sharp=60))
    return parts


def stitches(name, line, pitch, mat):
    """Short raised threads along a line."""
    verts, faces, run = [], [], 0.
    for a, b in zip(line, line[1:]):
        a, b = Vector(a), Vector(b)
        size = (b - a).length
        run += size
        if run < pitch:
            continue
        run = 0.
        d = (b - a).normalized()
        u = d.orthogonal().normalized()
        v = d.cross(u)
        n = len(verts)
        verts += [((a + b) / 2 + d * s * pitch * .32 + (u * math.cos(q) + v * math.sin(q)) * .42) * MM for s in (-1, 1) for q in (0, 2.1, 4.2)]
        faces += [[n + i for i in f] for f in ((0, 2, 1), (3, 4, 5), (0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5))]
    return add(name, verts, faces, mat, sharp=0)


# The rig

def bones():
    ly = Y(2640)
    out = dict(  # name: (head, tail, parent) in millimeters
        root=((0, 0, 0), (0, 60, 0), None), cover=((0, *HINGE), (0, HINGE[0] - 80, HINGE[1]), "root"), latch=((0, ly, 15.6), (0, ly, -10), "cover"), feed_pawl=((-8, 17.5, 30), (-20, 17.5, 30), "cover"),
        bolt=((0, 40, 0), (0, 100, 0), "root"), operating_rod=((0, 40, Z(890.5)), (0, 100, Z(890.5)), "root"), cocking_handle=((22, 87, -23.4), (70, 87, -23.4), "root"),
        trigger=((0, 44, -58), (0, 44, -84), "root"), safety=((-15, *P(2160, 938)), (-30, *P(2160, 938)), "root"), sight=((0, *P(1838, 711)), (0, P(1838, 711)[0], 104), "root"),
        carrying_handle=((0, Y(1700), P(0, 738)[1]), (0, Y(1600), P(0, 738)[1]), "root"), bandoleer=((-76, 47, -19), (-76, 47, -80), "root"))
    for i in range(ROUNDS):
        out[f"round_{i:02d}"] = out[f"link_{i:02d}"] = ((0, 0, 0), (0, 20, 0), "root")
    return out


BONES = bones()


def rig(fixed, moving):
    data = bpy.data.armatures.new("M60 rig")
    arm = bpy.data.objects.new("M60 rig", data)
    bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for name, (a, b, parent) in BONES.items():
        e = data.edit_bones.new(name)
        e.head, e.tail = Vector(a) * MM, Vector(b) * MM
        e.parent = data.edit_bones[parent] if parent else None
    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.context.view_layer.update()
    for bone, parts in [("root", fixed)] + list(moving.items()):
        p = arm.pose.bones[bone]
        back = (arm.matrix_world @ p.matrix @ Matrix.Translation((0, p.length, 0))).inverted()
        for o in parts:
            o.parent, o.parent_type, o.parent_bone, o.matrix_parent_inverse = arm, "BONE", bone, back
    return arm


def build():
    clear()
    M = materials()
    fixed, moving = receiver(M)
    fixed += barrel(M) + bipod(M) + forearm(M) + tray(M) + stock(M)
    for part, bone in ((sights, "sight"), (handle, "carrying_handle")):
        a, moving[bone] = part(M)
        fixed += a
    a, b = grip(M)
    fixed += a
    moving.update(b)
    moving["cover"], moving["latch"], moving["feed_pawl"] = cover(M)
    moving["bandoleer"] = bandoleer(M)
    moving.update(ammunition(M))
    arm = rig(fixed, moving)
    belt(arm, AT_REST)
    return arm, M


if __name__ == "__main__":
    build()
    out = sys.argv[sys.argv.index("--") + 1]
    bpy.ops.wm.save_as_mainfile(filepath=str(Path(out).resolve()), compress=True)
    print("PARTS", len(bpy.data.objects), "VERTS", sum(len(o.data.vertices) for o in bpy.data.objects if o.type == "MESH"))
