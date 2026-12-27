# SPDX-License-Identifier: AGPL-3.0-or-later
"""Builds and rigs the M16A4. Outlines are measured from the US Army's public domain side photo (PEO M16A4 Rifle).

    blender --background --factory-startup --python tools/weapons/m16a4.py -- out.blend
"""
import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from kit import (MM, add, at, between, box, clear, cut, extrude, hull, lathe, loft, material, pin, scale, smooth, soften, tube, turn)  # noqa: E402

# 1748 photo pixels span the rifle's 1006 mm. The photo leans by .0095, and the bore sits at row 198 near the muzzle.
K = 1006 / 1748
RAIL = 31.75  # top of the flat top above the bore
AXIS = 70.  # the optic's line above the bore


def P(px, py):
    return ((px - 600) * K, (198 + (px - 1600) * .0095 - py) * K)


def Y(px):
    return (px - 600) * K


def outline(*points):
    return [P(*p) for p in points]


def materials():
    bare = (.50, .49, .47)
    return dict(
        upper=material("Anodized receiver", (.050, .050, .056), .40, .55, bare, 1., (1500., .16)),
        lower=material("Anodized lower", (.058, .055, .060), .43, .55, bare, 1., (1500., .16)),
        rail=material("Anodized rail", (.044, .044, .048), .44, .5, bare, 1., (1300., .16)),
        steel=material("Parkerized steel", (.058, .058, .060), .39, .75, (.46, .45, .43), .9, (1100., .2)),
        bright=material("Worn bolt steel", (.30, .295, .285), .30, 1., (.75, .74, .72), .9, (900., .12), .25),
        polymer=material("Black polymer", (.030, .030, .032), .48, 0., (.13, .13, .13), .9, (700., .32), .14),
        grip=material("Checkered polymer", (.028, .028, .030), .50, 0., (.13, .13, .13), .9, (700., .28), .14, bump2="checker"),
        rubber=material("Rubber", (.013, .013, .014), .72, 0., None, 0., (600., .3)),
        optic=material("Optic housing", (.036, .036, .040), .42, .4, (.38, .37, .35), .9, (1500., .22)),
        mag=material("Magazine aluminum", (.20, .207, .215), .40, .7, (.66, .65, .62), 1., (420., .22), .22),
        brass=material("Cartridge brass", (.72, .47, .17), .24, 1., None, 0., (300., .05), .12),
        copper=material("Bullet jacket", (.62, .30, .16), .28, 1., None, 0., (300., .05), .12),
        follower=material("Green follower", (.05, .12, .05), .5),
        fiber=material("Red fiber", (.42, .004, .008), .18, 0., None, 0., (10., 0.), .05, coat=1., emit=((1., .005, .01), .16)),
        glass=material("Coated lens", (.016, .034, .11), .06, 0., None, 0., (10., 0.), .05, coat=1.),
        paint=material("Engraving", (.34, .33, .31), .7),
        dark=material("Inside", (.004, .004, .005), .8))


def rail(name, y0, y1, mat, first=0., pitch=10., slot=5.3, height=9.6, top=RAIL):
    """A MIL-STD-1913 rail with cross slots. Its top is at z = top."""
    def section(cutoff):
        s = [(-7.9, -height), (-7.9, -6.6), (-10.6, -4.0), (-10.6, -2.4), (-9.0, 0)]
        s = [(x, z) for x, z in s if z <= -cutoff] + ([(-10.6, -cutoff)] if cutoff and cutoff < 4 else [])
        s = sorted(set(s), key=lambda q: q[1])
        return [(x, top + z) for x, z in s] + [(-x, top + z) for x, z in reversed(s)]
    parts = [extrude(name + " base", section(3.), y0, y1, "Y", mat, bevel=.25, segments=2)]
    y = y0 + first
    while y < y1 - 1:
        end = min(y + pitch - slot, y1)
        parts.append(extrude(name + " tooth", section(0), y, end, "Y", mat, bevel=.35, segments=2))
        y += pitch
    return parts


def text(body, where, size, side, mat):
    c = bpy.data.curves.new("Engraving", "FONT")
    c.body, c.size, c.extrude, c.align_x = body, size * MM, .00004, "CENTER"
    o = bpy.data.objects.new("Engraving " + body.replace("\n", " "), c)
    bpy.context.scene.collection.objects.link(o)
    with bpy.context.temp_override(object=o, active_object=o, selected_objects=[o], selected_editable_objects=[o]):
        bpy.ops.object.convert(target="MESH")
    o = bpy.data.objects[o.name]
    s = 1 if side > 0 else -1
    o.data.transform(Matrix(((0, 0, s, where[0] * MM), (s, 0, 0, where[1] * MM), (0, 1, 0, where[2] * MM), (0, 0, 0, 1))))
    o.data.materials.clear()
    o.data.materials.append(mat)
    return o


def receiver(M):
    fixed, moving = [], {}
    y0, y1 = Y(606), Y(929)
    body = [(-11.6, -10.3), (-14.6, -7.5), (-15.6, -2), (-15.6, 5), (-14.3, 11.5), (-11.2, 17), (-9.2, 20), (-8.6, 25.4)]
    upper = extrude("Upper receiver", body + [(-x, z) for x, z in reversed(body)], y0, y1, "Y", M["upper"], bevel=.9)
    bore = lathe("bore", [(y0 - 5, 12.9), (y1 - 12, 12.9)], M["dark"])
    port = extrude("port", [(Y(774), 1.2), (Y(909), 1.2), (Y(909), 12.5), (Y(904), 16.2), (Y(774), 16.2)], 4, 30, "X", M["dark"])
    cut(upper, [bore, port])
    fixed.append(upper)
    # The front ring that carries the barrel nut, and the thicker shell around the port.
    fixed.append(lathe("Receiver ring", [(Y(912), 14.5), (Y(913), 16.6), (Y(934), 16.6), (Y(935), 15)], M["upper"]))
    frame = extrude("Port frame", [(Y(766), 17.6), (Y(916), 17.6), (Y(920), 13), (Y(920), -7), (Y(766), -7)], 13.2, 16.7, "X", M["upper"], bevel=.8)
    cut(frame, [extrude("p", [(Y(774), 1.2), (Y(909), 1.2), (Y(909), 12.5), (Y(904), 16.2), (Y(774), 16.2)], 4, 30, "X", M["dark"])])
    fixed.append(frame)
    fixed += rail("Flat top", Y(622), y1, M["upper"], first=24.6)
    # Brass deflector and forward assist.
    a, b, c, d = P(731, 146), P(731, 178), P(769, 180), P(769, 158)
    e, f, g = P(743, 142), P(749, 154), P(764, 165)
    fixed.append(hull("Brass deflector", [(12, *a), (12, *b), (12, *c), (12, *d), (12, *e), (19, a[0], a[1] - 4), (21, *b), (24.5, f[0], f[1]), (22, f[0], b[1]), (17, *c), (17, *g)], M["upper"], bevel=.9))
    fixed.append(loft("Forward assist housing", [[(cx + r * math.cos(q), y, cz + r * math.sin(q)) for q in (2 * math.pi * i / 40 for i in range(40))]
                                                   for y, cx, cz, r in ((14, 15.4, 12.2, 1), (14, 15.4, 12.2, 8.2), (18, 15.3, 12.1, 8.4), (34, 13.0, 10.3, 8.0), (48, 10.2, 8.6, 7.0), (60, 7.5, 7, 5.4))], M["upper"], sharp=50))
    moving["forward_assist"] = [pin("Forward assist plunger", (16.9, 1, 13.3), (15.0, 17, 12.0), 5.6, M["steel"], bevel=.3),
                                pin("Forward assist button", (17.4, -4, 13.7), (16.8, 1.5, 13.2), 7.0, M["steel"], bevel=.9),
                                pin("Forward assist face", (17.5, -4.6, 13.75), (17.3, -3, 13.6), 4.2, M["bright"], bevel=.3)]
    # Dust cover, modeled shut.
    lid = [box("Dust cover", (16.0, 17.2), (Y(774), Y(910)), (-.6, 17.6), M["steel"], bevel=.5)]
    lid += [box("Dust cover panel", (16.6, 18.2), (Y(p), Y(q)), (2.4, 15.6), M["steel"], bevel=.7) for p, q in ((779, 822), (862, 905))]
    lid += [box("Dust cover latch", (14, 18.4), (Y(833), Y(851)), (4.5, 12), M["steel"], bevel=.6)]
    moving["dust_cover"] = lid
    fixed.append(pin("Dust cover hinge", (16.9, Y(762), -.9), (16.9, Y(936), -.9), 1.5, M["steel"]))
    fixed.append(pin("Hinge end", (16.9, Y(760), -.9), (16.9, Y(765), -.9), 2.4, M["steel"], bevel=.6))
    # Bolt carrier group.
    bolt = lathe("Bolt carrier", [(Y(640), 11), (Y(641), 12.6), (Y(862), 12.6), (Y(864), 11.6), (Y(866), 11.6)], M["bright"])
    notches = [box("n", (8, 20), (Y(772) + i * 3.4, Y(772) + i * 3.4 + 1.5), (2.5, 8.5), M["dark"], bevel=0) for i in range(12)]
    cut(bolt, notches + [box("cam", (2, 9), (Y(822), Y(858)), (11, 14), M["dark"], bevel=0)])
    head = lathe("Bolt head", [(Y(860), 6.5), (Y(896), 6.5), (Y(897), 9.4), (Y(908), 9.4), (Y(909), 8.4)], M["bright"])
    key = box("Gas key", (-4, 4), (Y(730), Y(812)), (11, 18), M["steel"], bevel=1.)
    moving["bolt"] = [bolt, head, key, box("Extractor", (7.6, 10), (Y(866), Y(907)), (-2.5, 3), M["steel"], bevel=.4)]
    # Charging handle: a swept T with a latch on the left.
    half = [(0, Y(597)), (9, Y(597)), (20, Y(593)), (25.5, Y(596)), (26, Y(606)), (21, Y(613)), (10, Y(618)), (0, Y(618))]
    tee = extrude("Charging handle", half + [(-x, y) for x, y in reversed(half[1:-1])], 17.2, 24.4, "Z", M["upper"], bevel=1.1)
    cut(tee, [box("s", (sx * 24.6 - .8, sx * 24.6 + 3 if sx > 0 else sx * 24.6 + .8) if sx > 0 else (sx * 24.6 - 3, sx * 24.6 + .8), (Y(596) + i * 2.1, Y(596) + i * 2.1 + .9), (16, 26), M["dark"], bevel=0) for sx in (1, -1) for i in range(3)])
    latch = extrude("Charging handle latch", [(-11, Y(599)), (-25.8, Y(595)), (-28.6, Y(600)), (-28.2, Y(612)), (-24, Y(618)), (-17, Y(630)), (-12.6, Y(630))], 18.4, 23.4, "Z", M["steel"], bevel=.9)
    moving["charging_handle"] = [tee, latch, box("Charging handle bar", (-6, 6), (Y(612), Y(760)), (17.6, 21.4), M["steel"], bevel=.7),
                                 pin("Latch pin", (-14.5, Y(608), 17), (-14.5, Y(608), 24.9), 1.4, M["steel"], bevel=.2)]

    # Lower receiver.
    fcg = extrude("Lower receiver", outline((640, 207), (790, 207), (790, 262), (735, 262), (690, 265), (626, 263), (623, 256), (611, 245), (597, 240), (585, 239), (585, 215), (608, 200), (622, 203)), -11.4, 11.4, "X", M["lower"], bevel=1.6)
    fixed.append(fcg)
    fixed.append(loft("Buffer tower", [[(w * math.sin(q), y, z0 + h * math.cos(q)) for q in (2 * math.pi * i / 56 for i in range(56))]
                                       for y, z0, w, h in ((Y(584), 0, 15.0, 16.8), (Y(585.5), 0, 16.4, 18.4), (Y(602), 0, 16.4, 18.4), (Y(604), 0, 15.6, 17.6), (Y(613), -3.5, 13.4, 13.6), (Y(626), -8, 11.2, 8.))], M["lower"], sharp=50))
    fixed.append(box("Tower web", (-10.6, 10.6), (Y(585), Y(630)), (-26, -6), M["lower"], bevel=2.6))
    well = extrude("Magazine well", outline((772, 208), (925, 208), (925, 222), (915, 232), (914, 246), (918, 292), (801, 311), (801, 262), (772, 262)), -14.2, 14.2, "X", M["lower"], bevel=2.0)
    fixed.append(well)
    rim = extrude("Well lip", outline((799, 304), (921, 285.5), (922, 291), (920, 293.5), (801, 312.5)), -16.0, 16.0, "X", M["lower"], bevel=1.4)
    fixed.append(rim)
    # The lip and well stay solid; the opening is a dark plate the magazine passes through.
    mouth = outline((806, 305.5), (914, 288.5), (914, 293.6), (806, 311.6))
    fixed.append(extrude("Well mouth", [(y, z - .5) for y, z in mouth], -12.2, 12.2, "X", M["dark"], bevel=.3))
    for side in (1, -1):
        fixed.append(extrude("Fence", outline((774, 208), (921, 208), (924, 214), (921, 221), (781, 221), (774, 217)), *sorted((side * 11, side * 16.2)), "X", M["lower"], bevel=2.2))
        fixed.append(hull("Pivot lug", [(side * x, *P(*p)) for x in (9, 14.4) for p in ((916, 209), (931, 210), (934, 216), (931, 223), (916, 240))], M["lower"], bevel=1.6))
        fixed.append(pin("Pivot pin", (side * 13, *P(927, 215.5)), (side * 15.6, *P(927, 215.5)), 4.0, M["steel"], bevel=.8))
        fixed.append(pin("Takedown pin", (side * 10, *P(637, 216)), (side * 14.6, *P(637, 216)), 5.2, M["steel"], bevel=1.4))
        fixed.append(pin("Hammer pin", (side * 10, *P(765, 234)), (side * 12.0, *P(765, 234)), 2.1, M["steel"], bevel=.35))
        fixed.append(pin("Trigger pin", (side * 10, *P(726, 247)), (side * 12.0, *P(726, 247)), 2.1, M["steel"], bevel=.35))
        fixed.append(pin("Auto sear pin", (side * 10, *P(674, 213.5)), (side * 12.0, *P(674, 213.5)), 1.7, M["steel"], bevel=.3))
    fixed.append(extrude("Release fence", outline((773, 216), (801, 216), (803, 222), (803, 257), (799, 262), (773, 262)), 11, 16.4, "X", M["lower"], bevel=1.8))
    fixed.append(extrude("Release rib", outline((806, 214), (819, 214), (819, 268), (814, 278), (808, 270), (806, 262)), 11, 16.4, "X", M["lower"], bevel=2.2))
    moving["mag_release"] = [extrude("Magazine release", smooth(outline((784, 226), (790, 223.5), (796, 226), (796, 246), (790, 249), (784, 246)) + outline((784, 226)), 5)[:-1], 14.8, 18.0, "X", M["steel"], bevel=.7),
                             pin("Release screw", (17, *P(790, 236.5)), (18.6, *P(790, 236.5)), 2.1, M["steel"], bevel=.3)]
    # Left side: bolt catch, release boss and selector.
    fixed.append(extrude("Release boss", outline((776, 222), (812, 222), (818, 228), (818, 246), (812, 252), (776, 252)), -16.4, -11, "X", M["lower"], bevel=2.4))
    moving["bolt_catch"] = [extrude("Bolt catch paddle", outline((757, 199), (777, 199), (778, 214), (772, 221), (762, 221), (757, 213)), -18.2, -14.6, "X", M["steel"], bevel=1.2),
                            extrude("Bolt catch leg", outline((761, 218), (773, 218), (773, 243), (767, 247), (761, 243)), -16.4, -12, "X", M["steel"], bevel=1.)]
    fixed.append(hull("Catch lugs", [(-x, *P(*p)) for x in (10, 15.6) for p in ((752, 222), (782, 222), (782, 232), (752, 232))], M["lower"], bevel=1.2))
    s = P(674, 237)
    moving["selector"] = [pin("Selector drum", (-15.2, *s), (12.6, *s), 5.0, M["steel"], bevel=.8), pin("Selector hub", (-16.2, *s), (-11.6, *s), 7.0, M["steel"], bevel=1.),
                          hull("Selector lever", [(-x, s[0] + a, s[1] + b) for x, a, b in ((17.6, 0, 5), (17.6, 0, -5), (17.6, 24, 3.2), (17.6, 24, -3.2), (15.2, 0, 5), (15.2, 0, -5), (14.6, 24, 3.2), (14.6, 24, -3.2), (18.4, 22, 2), (18.4, 22, -2))], M["steel"], bevel=.9)]
    # Trigger group.
    fixed.append(extrude("Trigger guard", outline((697, 316.5), (800, 317.5), (800, 326), (697, 327)), -5.4, 5.4, "X", M["lower"], bevel=1.4))
    fixed.append(extrude("Guard front", smooth(outline((779, 262), (789, 275), (794, 290), (789, 303), (785, 312), (787, 320)), 5) + outline((800, 320), (801, 262)), -6.4, 6.4, "X", M["lower"], bevel=1.2))
    fixed.append(extrude("Guard rear", smooth(outline((712, 262), (703, 272), (701, 290), (706, 303), (716, 312), (717, 319)), 5) + outline((692, 320), (690, 262)), -6.4, 6.4, "X", M["lower"], bevel=1.2))
    fixed.append(pin("Guard pin", (-6.8, *P(793, 313)), (6.8, *P(793, 313)), 2., M["steel"], bevel=.3))
    front = smooth(outline((746, 262), (742, 270), (734, 280), (731, 292), (733, 304), (739, 316)), 6)
    back = smooth(outline((733, 317), (725, 306), (721, 292), (721, 278), (720, 262)), 6)
    moving["trigger"] = [extrude("Trigger", front + back, -3.2, 3.2, "X", M["steel"], bevel=1.)]

    back = smooth(outline((622, 260), (624, 272), (621, 288), (606, 312), (584, 344), (561, 377), (542, 401), (533, 414), (535, 420), (540, 422)), 6)
    front = smooth(outline((688, 260), (692, 274), (692, 300), (691, 324), (680, 334), (671.5, 348), (678, 357), (676, 367), (663, 371), (650, 389), (637, 408), (633, 416), (637, 427), (632, 441)), 6)
    grip = loft("Pistol grip", between(back, front, lambda t: 10.9 + .7 * min(1, max(0, t - .05) * 9) + 1.6 * t + (2.2 * max(0, t - .9) * 10), lambda t: 2.7, rows=90, n=72, crown=lambda t, u: -.8 * max(0, u - .72) * 6 * (t < .9)), M["grip"], sharp=60)
    shade = grip.data.attributes.new("panel", "FLOAT", "POINT")
    lo, hi = Vector(P(640, 300)), Vector(P(585, 398))
    for i, v in enumerate(grip.data.vertices):
        q = Vector((v.co.y, v.co.z)) / MM
        t = (q - lo).dot(hi - lo) / (hi - lo).length_squared
        off = (q - lo - (hi - lo) * t).length
        shade.data[i].value = max(0., min(1., min(t * 8, (1 - t) * 8, (15 - off) / 2.5))) if 0 < t < 1 else 0.
    fixed.append(grip)
    a, b = Vector(P(541, 416)), Vector(P(611, 432))
    n = Vector((-(b - a).y, (b - a).x)).normalized()
    mid = (a + b) / 2 + Vector((0, 0))
    ring = [(8.6 * math.sin(q), *(mid + (b - a) * .5 * math.cos(q))) for q in (2 * math.pi * i / 40 for i in range(40))]
    fixed.append(loft("Grip hollow", [[(x, y - n.x * 3.4, z - n.y * 3.4) for x, y, z in ring], [(x, y + n.x * 6, z + n.y * 6) for x, y, z in ring]], M["dark"], sharp=0))

    for t, where, size in (("SAFE", (11.45, *P(703, 243)), 2.6), ("SEMI", (11.45, *P(674, 225)), 2.6), ("BURST", (11.45, *P(645, 243)), 2.6)):
        fixed.append(text(t, where, size, 1, M["paint"]))
        fixed.append(text(t, (-where[0], where[1] + (4 if t == "SAFE" else 0), where[2] + (8.5 if t == "SAFE" else 0)), size, -1, M["paint"]))
    fixed.append(text("PROPERTY OF U.S. GOVT.\nM16A4\nCAL. 5.56 MM", (-14.28, *P(860, 243)), 3.5, -1, M["paint"]))
    return fixed, moving


def stock(M):
    top = outline((110, 155), (300, 156.5), (583, 159.5))
    low = smooth(outline((119, 367), (135, 366), (200, 346), (300, 317), (400, 287), (450, 271.5), (500, 261), (545, 253), (583, 249)), 6)
    body = loft("Buttstock", between(top, low, lambda t: 20.5 - 3.6 * t, lambda t: 3.2 - .8 * t, rows=60, n=80), M["polymer"], bevel=0, sharp=50)
    pad = [outline((88, 156.5), (92, 154.5), (110.5, 154.5)), outline((102, 370.5), (106, 371.5), (120, 368.5))]
    plate = loft("Buttplate", [[(x, *p) for x, p in ring] for ring in pad_rings(pad)], M["polymer"], sharp=40)
    grooves = []
    for i in range(24):
        p = at([P(88, 156.5), P(102, 370.5)], .02 + i * .041)
        grooves.append(box("g", (-30, 30), (p[0] - 2, p[0] + 1.1), (p[1] - 1.1, p[1] + 1.1), M["dark"], bevel=0))
    cut(plate, grooves)
    c = P(156, 353)
    loop = [(0, *P(*p)) for p in ((149, 352), (148, 362), (153, 378), (160, 388), (168, 388), (170, 376), (165, 362), (158, 352))]
    return [body, plate, tube("Rear swivel", loop, 2.0, M["steel"], closed=True), pin("Swivel pin", (-9, *c), (9, *c), 2.6, M["steel"]),
            extrude("End plate", outline((578, 160), (586, 160), (586, 248), (578, 249)), -15.5, 15.5, "X", M["steel"], bevel=3.)]


def pad_rings(pad):
    """Upright superellipse rings for the buttplate."""
    rings = []
    for (a, b, grow) in ((pad[0][0], pad[1][0], .93), (pad[0][1], pad[1][1], 1.), (pad[0][2], pad[1][2], 1.)):
        ring = []
        for i in range(80):
            q = 2 * math.pi * i / 80
            u = math.copysign(abs(math.cos(q)) ** (2 / 3.4), math.cos(q))
            x = math.copysign(abs(math.sin(q)) ** (2 / 3.4), math.sin(q)) * 20.9 * grow
            ring.append((x, (a[0] + (b[0] - a[0]) * (u + 1) / 2, a[1] + (b[1] - a[1]) * (u + 1) / 2)))
        rings.append(ring)
    return rings


def magazine(M):
    back = smooth(outline((801, 222), (800.5, 262), (801, 305), (805, 345), (814, 395), (829, 450), (845, 498)), 8)
    front = smooth(outline((911, 208), (911, 250), (912, 291), (916, 345), (927, 398), (941, 438), (955, 469)), 8)

    def crown(t, u):
        """Pressed ribs that follow the curve of the body."""
        d = -1.3
        for a, b in ((.045, .10), (.17, .27), (.44, .50), (.70, .77)):
            d += 1.9 * max(0., min(1., (u - a) / .014)) * max(0., min(1., (b - u) / .014)) if a < u < b else 0
        return d - (.6 if u < .03 else 0)
    ring = between(back, front, lambda t: 11.6, lambda t: 9., rows=70, n=220, crown=crown)
    body = loft("Magazine body", ring, M["mag"], sharp=60)
    base = extrude("Floor plate", outline((842, 497), (858, 492.5), (953, 466.5), (957, 469), (954, 477), (936, 487), (872, 504), (853, 508)), -12.4, 12.4, "X", M["mag"], bevel=1.1)
    tab = extrude("Floor plate tab", outline((872, 493), (930, 477), (931, 482), (874, 498)), -12.9, 12.9, "X", M["dark"], bevel=.3)
    parts = [body, base, tab]
    for side in (1, -1):
        parts.append(extrude("Feed lip", outline((802, 205), (880, 205), (886, 210), (886, 224), (801, 224)), *sorted((side * 11.4, side * 8.6)), "X", M["mag"], bevel=.7))
        parts.append(turn(extrude("Feed lip fold", outline((804, 203.5), (870, 203.5), (870, 205.5), (804, 205.5)), *sorted((side * 11.2, side * 5.2)), "X", M["mag"], bevel=.4), "Y", (side * 11, 0, P(840, 204.5)[1]), side * 14))
    parts.append(box("Follower", (-8.4, 8.4), (Y(806), Y(905)), (P(850, 224)[1], P(850, 213)[1]), M["follower"], bevel=1.2))
    # The full magazine shows its top rounds in the dark instead of the follower.
    for x, y in ((-2.4, 206.5), (3.8, 219.4), (-3.8, 229.7)):
        parts += cartridge(M, (x, Y(806), P(840, y)[1]))
    parts.append(box("Case bed", (-8.5, 8.5), (Y(810), Y(905)), (P(850, 224)[1], P(850, 214)[1]), M["dark"], bevel=.3))
    return parts


def cartridge(M, base, bullet=True):
    """A 5.56 mm round, 57.4 mm long, pointing at the muzzle."""
    x, y, z = base
    case = [(0, 3.4), (.4, 4.8), (1.1, 4.8), (1.4, 4.2), (2.8, 4.2), (3.2, 4.78), (36.5, 4.5), (39.6, 3.2), (44.7, 3.18)] + ([] if bullet else [(44.7, 2.75), (30, 2.7)])
    out = [lathe("Case", [(y + a, r) for a, r in case], M["brass"], (x, z), 36, sharp=40)]
    if bullet:
        out.append(lathe("Case primer", [(y - .12, 0), (y - .12, 1.9), (y + .1, 2.15), (y + .1, 2.45), (y - .06, 2.6), (y - .06, 4.2), (y + .3, 4.6)], M["brass"], (x, z), 36, sharp=20))
        out.append(lathe("Bullet", [(y + a, r) for a, r in ((44, 2.84), (46, 2.84), (49, 2.6), (52, 2.05), (55, 1.2), (57, .5), (57.4, .1))], M["copper"], (x, z), 36, sharp=0))
    return out


def handguard(M):
    out = [lathe("Delta ring", [(Y(933), 20), (Y(934), 24.6), (Y(937), 26.4), (Y(946), 26.4), (Y(949), 25.6), (Y(968), 22.6), (Y(972), 22.4)], M["rail"], (0, 0)),
           lathe("Barrel nut", [(Y(927), 14), (Y(928), 17.8), (Y(934), 17.8)], M["steel"])]
    y0, y1 = Y(970), Y(1481)
    f, c = 21.6, 9.4
    shape = [(-c, f), (c, f), (f, c), (f, -c), (c, -f), (-c, -f), (-f, -c), (-f, c)]
    body = extrude("Rail system body", shape, y0, y1, "Y", M["rail"], bevel=1.2)
    holes = [lathe("bore", [(y0 - 5, 17.6), (y1 + 5, 17.6)], M["dark"])]
    r = (f + c) / 2
    for i in range(16):
        y = Y(998) + i * 32 * K
        if y < y1 - 8:
            for sx in (1, -1):
                holes.append(pin("h", (sx * (r - 12), y, r - 12), (sx * (r + 12), y, r + 12), 5.9, M["dark"], bevel=0))
                holes.append(pin("h", (sx * (r - 12), y, -r + 12), (sx * (r + 12), y, -r - 12), 5.9, M["dark"], bevel=0))
    cut(body, holes)
    out += [body, lathe("Heat shield", [(y0, 13.5), (y1, 13.5)], M["bright"]), lathe("Handguard cap", [(Y(1476), 15), (Y(1477), 23.2), (Y(1484), 23.2), (Y(1486), 20), (Y(1489), 11)], M["steel"])]
    for turned in (0, 90, 180, 270):
        for part in rail("Rail", y0 + (0 if turned == 0 else 2), y1 - 6, M["rail"], first=1.5):
            out.append(turn(part, "Y", (0, 0, 0), turned) if turned else part)
    # Ribbed panels on the left, right and bottom rails.
    def panel(turned, start, ribs):
        parts = []
        pitch = 12.75
        def wrap(grow):
            half = [(18.2 + grow * .6, 20.6), (18.6 + grow * .6, 25.5), (16.6 + grow * .7, 30.5), (12.4 + grow * .5, 33.9 + grow), (6, 35.1 + grow)]
            return half + [(-x, z) for x, z in reversed(half)]
        end = start + ribs * pitch
        parts.append(extrude("Rail cover", wrap(0), start, end, "Y", M["polymer"], bevel=.9))
        for i in range(ribs):
            parts.append(extrude("Rail cover rib", wrap(1.5), start + i * pitch + (0 if i else -.8), start + (i + 1) * pitch - 2.7, "Y", M["polymer"], bevel=1.0))
        return [turn(p, "Y", (0, 0, 0), turned) for p in parts]
    out += panel(90, Y(977), 12) + panel(-90, Y(977), 12) + panel(180, Y(977), 12)
    out += panel(90, Y(1290), 6) + panel(-90, Y(1290), 6)
    return out


def barrel(M):
    out = [lathe("Barrel", [(Y(912), 9.5), (Y(1488), 9.5), (Y(1489), 9.6), (Y(1630), 9.5), (Y(1632), 9.35), (Y(1754), 9.35), (Y(1758), 8.8), (Y(1760), 8.8)], M["steel"]),
           pin("Gas tube", (0, Y(935), 16.4), (0, Y(1505), 16.4), 2.4, M["bright"])]
    hider = lathe("Flash hider", [(Y(1757), 9.2), (Y(1758.5), 11), (Y(1772), 11), (Y(1773.5), 9.9), (Y(1776), 9.9), (Y(1777.5), 11), (Y(1784), 11), (Y(1785.5), 10), (Y(1788), 10), (Y(1789.5), 11), (Y(1832), 11), (Y(1835), 9.8)], M["steel"], n=96)
    cutters = [lathe("bore", [(Y(1796), 6.6), (Y(1826), 6.6), (Y(1840), 8.2)], M["dark"], n=48), lathe("hole", [(Y(1770), 2.9), (Y(1800), 2.9)], M["dark"], n=32)]
    for a in (-108, -54, 0, 54, 108):
        cutters.append(turn(box("slot", (-1.5, 1.5), (Y(1798), Y(1828)), (3, 14), M["dark"], bevel=0), "Y", (0, 0, 0), a))
    cut(hider, cutters)
    out.append(hider)
    flats = [turn(box("Wrench flat", (-4.6, 4.6), (Y(1760), Y(1770)), (10.2, 11.3), M["steel"], bevel=.3), "Y", (0, 0, 0), a) for a in (90, -90)]
    out += flats
    # Front sight base. Photo heights here run 6 percent small.
    def S(px, py):
        y, z = P(px, py)
        return y, z * 1.06
    tower = extrude("Front sight base", [S(*p) for p in ((1480, 186), (1480, 160), (1518, 106), (1522, 116), (1546, 116), (1549, 112), (1561, 184), (1561, 200), (1480, 200))], -5.0, 5.0, "X", M["steel"], bevel=1.4)
    cut(tower, [extrude("w", smooth([S(*p) for p in ((1493, 158), (1511, 126), (1515, 123), (1526, 123), (1530, 133), (1540, 140), (1543, 160), (1539, 165), (1498, 165), (1493, 158))], 4)[:-1], -20, 20, "X", M["dark"])])
    out.append(tower)
    for side in (1, -1):
        ear = [S(*p) for p in ((1514, 118), (1521, 102), (1527, 93.5), (1535, 90), (1542, 92), (1547, 100), (1550, 118))]
        o = extrude("Sight ear", ear, *sorted((side * 4.8, side * 8.6)), "X", M["steel"], bevel=1.2)
        out.append(turn(o, "Y", (side * 5, 0, S(1532, 116)[1]), side * 9))
    z = S(1532, 116)[1]
    out += [box("Sight shelf", (-6.8, 6.8), (S(1516, 0)[0], S(1549, 0)[0]), (z - 3.4, z + .6), M["steel"], bevel=1.),
            pin("Sight post base", (0, S(1535, 0)[0], z), (0, S(1535, 0)[0], z + 2.6), 3.6, M["steel"]),
            pin("Sight post", (0, S(1535, 0)[0], z), (0, S(1535, 0)[0], z + 10.4), 1.5, M["steel"], bevel=.2)]
    out += [lathe("Sight band", [(Y(a), 10.5), (Y(a + 1.5), 13), (Y(b - 1.5), 13), (Y(b), 10.5)], M["steel"]) for a, b in ((1488, 1509), (1543, 1564))]
    out += [box("Sight web", (-4.4, 4.4), (Y(1492), Y(1560)), (8, 19), M["steel"], bevel=1.2),
            hull("Bayonet lug", [(x, *P(*p)) for x in (-5.5, 5.5) for p in ((1546, 206), (1566, 206), (1577, 216), (1579, 222), (1573, 232), (1552, 232), (1546, 222))], M["steel"], bevel=1.),
            pin("Taper pin", (-13.4, Y(1498), -7.6), (13.4, Y(1498), -7.6), 2., M["steel"], bevel=.3), pin("Taper pin", (-13.4, Y(1556), -7.6), (13.4, Y(1556), -7.6), 2., M["steel"], bevel=.3),
            box("Swivel lug", (-3.4, 3.4), (Y(1492), Y(1506)), (-22, -10), M["steel"], bevel=1.2)]
    loop = [(sx, y, z) for sx, (y, z) in zip((-3, -14, -15, -13, 13, 15, 14, 3), [P(*p) for p in ((1499, 226), (1497, 229), (1488, 246), (1477, 262), (1477, 262), (1488, 246), (1497, 229), (1499, 226))])]
    out.append(tube("Front swivel", loop, 1.9, M["steel"], closed=True))
    return out


def optic(M):
    """Trijicon's 4x32 RCO on a thumbscrew rail mount."""
    c = (0, AXIS)
    o = []
    o.append(lathe("Eyepiece", [(-18, 14.6), (-18, 17.2), (-15, 17.6), (-6, 17.4), (-5.4, 16.8), (-4.6, 16.8), (-4, 17.3), (5, 17.2), (5.6, 16.5), (6.4, 16.5), (7, 17.1), (13, 16.7), (17, 16.5), (24, 17.6)], M["optic"], c, 96, caps=False))
    o.append(lathe("Eyecup", [(-15, 13.2), (-18.6, 13.6), (-19.4, 14.6), (-19.2, 16.2), (-17.8, 17.0)], M["rubber"], c, 96, caps=False))
    o.append(lathe("Eyepiece wall", [(-17.6, 13.7), (-8, 12.6), (-8, .1)], M["dark"], c, 64, caps=False))
    lens = [(-9.2 + 1.7 * (r / 12.4) ** 2, r) for r in (.05, 3, 6, 8, 10, 11.4, 12.4)]
    o.append(lathe("Eye lens", lens, M["glass"], c, 64, caps=False, sharp=0))
    body = [(16, 16.4), (22, 18.2), (52, 18.6), (60, 19.4), (92, 21.6), (100, 21.8), (128, 21.8), (128.8, 20.8), (130.2, 20.8), (131, 22), (134, 22.2), (138, 22.2), (138.6, 21.4), (158, 21.4), (160, 20.8), (160, 19)]
    o.append(lathe("Optic body", body, M["optic"], c, 96, caps=False))
    o.append(lathe("Front cell", [(160, 19.2), (150, 18.6), (150, .1)], M["dark"], c, 64, caps=False))
    o.append(lathe("Front lens", [(152 - 2 * (r / 18.4) ** 2, r) for r in (.05, 4, 8, 12, 16, 18.4)], M["glass"], c, 64, caps=False, sharp=0))
    # The prism housing is a rounded block between the eyepiece and the tapered front.
    side = [(12, -15), (12, 11), (17, 18), (24, 21), (50, 21.4), (60, 18), (60, -15), (54, -20), (18, -20)]
    o.append(extrude("Prism housing", [(y, z + AXIS) for y, z in side], -19.6, 19.6, "X", M["optic"], bevel=5., segments=5))
    # The bridge rises toward the front, with the red fiber along its spine.
    ridge = [(44, 14), (44, 21), (58, 24.6), (75, 27.8), (95, 30.2), (112, 31.2), (120, 31), (124, 29), (125, 20), (100, 14)]
    o.append(extrude("Fiber bridge", [(y, z + AXIS) for y, z in ridge], -7.4, 7.4, "X", M["optic"], bevel=2.6, segments=4))
    dome = smooth([(50, 19.0, 21.0), (60, 19.8, 23.0), (76, 21.2, 25.6), (96, 22.2, 27.8), (112, 22.5, 28.8), (121, 22.4, 27.6), (126.5, 22.1, 23.4)], 5)
    flare = []
    for y, wide, top in dome:
        ring = []
        for i in range(64):
            q = 2 * math.pi * i / 64
            c, s = math.cos(q), math.sin(q)
            x = math.copysign(abs(c) ** (2 / (2.0 if s < 0 else 1.75)), c) * wide
            ring.append((x, y, AXIS + (math.copysign(abs(s) ** (2 / 2.2), s) * top if s > 0 else s * wide)))
        flare.append(ring)
    o.append(loft("Optic shell", flare, M["optic"], sharp=50))
    curve = smooth([(47, 22.6), (58, 25.4), (75, 28.8), (95, 31.2), (107, 32.0)], 6)
    o.append(tube("Fiber optic", [(0, y, AXIS + z) for y, z in curve], 2.7, M["fiber"], n=20, squash=.8))
    o.append(tube("Fiber bed", [(0, y, AXIS + z - 1.7) for y, z in curve], 4.3, M["dark"], n=16, squash=.6))
    # Adjuster caps: elevation on top, windage on the right, and the blank left boss.
    top = AXIS + 20
    o += [pin("Elevation boss", (0, 35, top - 3), (0, 35, top + 4), 9.8, M["optic"], bevel=.8), pin("Elevation cap", (0, 35, top + 4.4), (0, 35, top + 12.6), 10.6, M["optic"], n=40, bevel=1.3),
          pin("Elevation groove", (0, 35, top + 3.6), (0, 35, top + 5), 9.2, M["dark"], bevel=0),
          pin("Windage boss", (15, 38, AXIS), (21, 38, AXIS), 10.6, M["optic"], bevel=.8), pin("Windage cap", (21.4, 38, AXIS), (29.6, 38, AXIS), 11.4, M["optic"], n=40, bevel=1.3),
          pin("Left boss", (-16, 38, AXIS), (-21, 38, AXIS), 9.2, M["optic"], bevel=1.2), pin("Left boss screw", (-20, 38, AXIS), (-21.6, 38, AXIS), 3.6, M["steel"], bevel=.4)]
    for i in range(20):
        a = 2 * math.pi * i / 20
        o.append(pin("Cap knurl", (10.4 * math.cos(a), 35 + 10.4 * math.sin(a), top + 5.6), (10.4 * math.cos(a), 35 + 10.4 * math.sin(a), top + 11.4), .8, M["optic"], n=8, bevel=0))
        o.append(pin("Cap knurl", (22.6, 38 + 11.2 * math.cos(a), AXIS + 11.2 * math.sin(a)), (28.4, 38 + 11.2 * math.cos(a), AXIS + 11.2 * math.sin(a)), .8, M["optic"], n=8, bevel=0))
    for x in (13, -13):
        for z in (13, -13):
            o.append(pin("Housing screw", (x, 6, AXIS + z), (x, 17, AXIS + z), 3.3, M["optic"], bevel=.8))
    wire = smooth([(6, 26, top + 7), (10, 18, top + 3), (15, 14, AXIS + 15), (20, 20, AXIS + 8), (26, 27, AXIS + 4)], 8)
    o += [tube("Cap tether", wire, .55, M["bright"]), pin("Tether crimp", (21.5, 21.5, AXIS + 7), (24, 24.6, AXIS + 5.2), 1.3, M["brass"], bevel=.2)]
    # Mount.
    o.append(extrude("Optic foot", [(y, z) for y, z in ((28, 43.5), (30, 53), (56, 53), (108, 52), (116, 46), (118, 43.5))], -8.5, 8.5, "X", M["optic"], bevel=1.6))
    o.append(box("Mount deck", (-13, 13), (26, 119), (40.4, 44.6), M["optic"], bevel=1.1))
    o.append(box("Mount body", (-13.6, 13.6), (31, 121), (26.6, 41.6), M["optic"], bevel=1.5))
    for y in (47, 104):
        o += [pin("Mount bolt", (13, y, 34), (15, y, 34), 3.4, M["steel"], bevel=.4), pin("Thumbscrew stem", (-13, y, 33.4), (-18, y, 33.4), 5, M["steel"], bevel=.4),
              pin("Thumbscrew", (-17, y, 33.4), (-25.5, y, 33.4), 9.2, M["steel"], n=44, bevel=1.)]
        o.append(box("Thumbscrew slot", (-26, -24.6), (y - 1, y + 1), (27, 39.8), M["dark"], bevel=0))
        for i in range(22):
            a = 2 * math.pi * i / 22
            o.append(pin("Thumbscrew knurl", (-18, y + 9.1 * math.cos(a), 33.4 + 9.1 * math.sin(a)), (-24.6, y + 9.1 * math.cos(a), 33.4 + 9.1 * math.sin(a)), .75, M["steel"], n=8, bevel=0))
    return o


BONES = dict(  # name: (head, tail) in millimeters
    root=((0, 0, 0), (0, 60, 0)), bolt=((0, Y(700), 0), (0, Y(760), 0)), charging_handle=((0, Y(606), 21), (0, Y(560), 21)), trigger=((0, *P(727, 247)), (0, *P(727, 300))),
    selector=((-16, *P(674, 237)), (-40, *P(674, 237))), magazine=((0, *P(856, 300)), (0, *P(880, 420))), mag_release=((18, *P(790, 236)), (30, *P(790, 236))),
    bolt_catch=((-15, *P(767, 228)), (-15, *P(767, 200))), dust_cover=((16.9, Y(774), -.9), (16.9, Y(910), -.9)), forward_assist=((16, 10, 12.6), (17.4, -4, 13.7)))


def rig(fixed, moving):
    data = bpy.data.armatures.new("M16A4 rig")
    arm = bpy.data.objects.new("M16A4 rig", data)
    bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for name, (a, b) in BONES.items():
        e = data.edit_bones.new(name)
        e.head, e.tail = Vector(a) * MM, Vector(b) * MM
        if name != "root":
            e.parent = data.edit_bones["root"]
    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.context.view_layer.update()
    for bone, parts in [("root", fixed)] + list(moving.items()):
        p = arm.pose.bones[bone]
        back = (arm.matrix_world @ p.matrix @ Matrix.Translation((0, p.length, 0))).inverted()
        for o in parts:
            o.parent, o.parent_type, o.parent_bone, o.matrix_parent_inverse = arm, "BONE", bone, back
    return arm


def slide(arm, bone, offset=(0, 0, 0), axis=None, degrees=0.):
    """Moves a bone in rifle space: a shift in millimeters, then a turn around its own head."""
    p = arm.pose.bones[bone]
    rest = p.bone.matrix_local
    m = Matrix.Translation(Vector(offset) * MM)
    if axis:
        m = m @ Matrix.Translation(rest.translation) @ Matrix.Rotation(math.radians(degrees), 4, axis) @ Matrix.Translation(-rest.translation)
    p.matrix_basis = rest.inverted() @ m @ rest


def build():
    clear()
    M = materials()
    fixed, moving = receiver(M)
    fixed += stock(M) + handguard(M) + barrel(M) + optic(M)
    moving["magazine"] = magazine(M)
    arm = rig(fixed, moving)
    return arm, M


if __name__ == "__main__":
    build()
    out = sys.argv[sys.argv.index("--") + 1]
    bpy.ops.wm.save_as_mainfile(filepath=str(Path(out).resolve()), compress=True)
    print("PARTS", len(bpy.data.objects), "VERTS", sum(len(o.data.vertices) for o in bpy.data.objects if o.type == "MESH"))
