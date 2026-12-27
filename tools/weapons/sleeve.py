# SPDX-License-Identifier: AGPL-3.0-or-later
"""What the guest wears around the glove: a French shirt cuff with its link, the coat sleeve and the signet ring.

Everything rides on the hand rig's bones. Coordinates are the base hand's, in millimeters: +Z runs up the forearm.
"""
import math

import bpy
from mathutils import Matrix, Vector, noise

from kit import MM, loft, material, pin

CENTER = (-.4, -3.)  # the forearm's axis


def ring(z, rx, ry, n=144, swell=None):
    """An oval around the forearm. swell adds to the radius from the angle."""
    out = []
    for i in range(n):
        q = 2 * math.pi * i / n
        g = swell(q) if swell else 0.
        out.append((CENTER[0] + (rx + g) * math.cos(q), CENTER[1] + (ry + g) * math.sin(q), z))
    return out


def cloth(name, color, rough, thread, strength, sheen, slant=1.):
    """Woven cloth: a slanted twill, a little fuzz and uneven dye. thread is the twill's pitch in millimeters."""
    m = material(name, color, rough, 0., None, 0., (1700., .10), .12, sheen=sheen)
    t = m.node_tree
    p = next(n for n in t.nodes if n.type == "BSDF_PRINCIPLED")
    p.inputs["Sheen Roughness"].default_value = .45
    around = t.nodes.new("ShaderNodeTexCoord").outputs["Object"]
    height = None
    for tilt, share in ((slant, 1.), (-.35 * slant, .45)):
        w = t.nodes.new("ShaderNodeTexWave")
        w.bands_direction, w.inputs["Scale"].default_value = "Z", 2 * math.pi / (20 * thread * MM)
        w.inputs["Distortion"].default_value, w.inputs["Detail Scale"].default_value = .5, 2.
        turned = t.nodes.new("ShaderNodeMapping")
        turned.inputs["Rotation"].default_value = (0, math.radians(38 * tilt), math.radians(20))
        t.links.new(around, turned.inputs["Vector"])
        t.links.new(turned.outputs["Vector"], w.inputs["Vector"])
        k = t.nodes.new("ShaderNodeMath")
        k.operation, k.inputs[1].default_value = "MULTIPLY", share
        t.links.new(w.outputs["Fac"], k.inputs[0])
        if height is None:
            height = k.outputs[0]
        else:
            both = t.nodes.new("ShaderNodeMath")
            t.links.new(height, both.inputs[0])
            t.links.new(k.outputs[0], both.inputs[1])
            height = both.outputs[0]
    bump = t.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value, bump.inputs["Distance"].default_value = strength, .0002
    t.links.new(height, bump.inputs["Height"])
    t.links.new(p.inputs["Normal"].links[0].from_socket, bump.inputs["Normal"])
    t.links.new(bump.outputs["Normal"], p.inputs["Normal"])
    return m


def materials():
    return dict(cuff=cloth("Shirt cuff", (.76, .75, .72), .66, .24, .12, .12, 1.),
                wool=cloth("Navy wool", (.0045, .0075, .030), .86, .40, .35, .05),
                gold=material("Gold", (.95, .62, .17), .22, 1., None, 0., (300., .04), .05),
                navy=material("Navy enamel", (.008, .014, .05), .12, 0., None, 0., (10., 0.), .05, coat=1.))


def cuff(M):
    """Two starched layers with a turned edge and a row of stitching, a little wider on the thumb side."""
    def flare(q):
        return .5 * math.cos(q) + .18 * math.sin(3 * q + .6)
    inner = [(70, 33.4, 28.4), (40, 34.2, 29.2), (23.2, 35., 30.), (21.4, 35.3, 30.3)]
    outer = [(20.7, 35.8, 30.8), (21.2, 36.4, 31.4), (22.6, 36.7, 31.7), (25., 36.75, 31.75), (26.6, 36.75, 31.75), (27., 36.45, 31.45), (27.5, 36.45, 31.45), (27.9, 36.8, 31.8), (40, 37.1, 32.1), (74, 37.6, 32.6)]
    return loft("Cuff", [ring(z, a, b, swell=flare) for z, a, b in inner + outer], M["cuff"], sharp=0)


def folds(seed):
    """Creases that lean around the arm: (start along it, lean, width, depth, where on the arm, how far round)."""
    import random
    r = random.Random(seed)
    out, z = [], 62.
    while z < 330:
        out.append((z, r.uniform(-16, 16), r.uniform(5, 9), r.uniform(1.6, 3.6), r.uniform(-math.pi, math.pi), r.uniform(.8, 1.7)))
        z += r.uniform(9, 17)
    return out


def sleeve(M, left):
    """Navy wool with drag folds, snug at the hem and looser up the arm."""
    seed = 3.1 if left else 11.7
    creases = folds(5 if left else 9)

    def swell(z):
        def at(q):
            c, s = math.cos(q), math.sin(q)
            g = 1.5 * noise.noise((c * 1.3, s * 1.3 + seed, z * .016)) * min(1., max(0., (z - 54) / 50))
            for start, lean, width, depth, place, span in creases:
                off = math.remainder(q - place, 2 * math.pi)
                here = math.exp(-(off / span) ** 2)
                if here < .02:
                    continue
                d = (z - start - lean * off - 2.4 * math.sin(2 * off + place)) / width
                # A narrow valley beside a full, rounded crest.
                g += depth * here * (math.exp(-(d - .9) ** 2 * 1.1) - .9 * math.exp(-(d * 2.1) ** 2))
            return g * min(1., max(0., (z - 52) / 14))
        return at
    edge = [(70, 39.4, 34.4), (54, 39.2, 34.2), (50.6, 39.6, 34.6), (49.4, 40.6, 35.6), (49.6, 41.8, 36.8), (51, 42.5, 37.5)]
    rows = [ring(z, a, b) for z, a, b in edge]
    z = 52.
    while z < 340:
        rows.append(ring(z, 42.7 + .085 * (z - 52), 37.7 + .085 * (z - 52), swell=swell(z)))
        z += 1.5 if z < 200 else 4
    return loft("Sleeve", rows, M["wool"], sharp=0)


def cufflink(M, out):
    """A domed gold stud in a gold rim, standing on the cuff at the angle of out."""
    q = math.atan2(out.y / 32.4, out.x / 37.4)
    at = Vector((CENTER[0] + 36.6 * math.cos(q), CENTER[1] + 31.6 * math.sin(q), 36))
    return [pin("Cufflink", at, at + out * 1.4, 4.0, M["gold"], n=40, bevel=.4), pin("Cufflink rim", at + out * 1.2, at + out * 3.4, 5.8, M["gold"], n=48, bevel=.9),
            pin("Cufflink dome", at + out * 2.4, at + out * 5.2, 4.3, M["gold"], n=40, bevel=2.4)]


def buttons(M):
    """Three small gold buttons along the sleeve's outer seam."""
    out = Vector((-.80, -.60, 0))
    q = math.atan2(out.y / 38.2, out.x / 43.2)
    parts = []
    for z in (62, 74, 86):
        at = Vector((CENTER[0] + (42.4 + .085 * (z - 52)) * math.cos(q), CENTER[1] + (37.4 + .085 * (z - 52)) * math.sin(q), z))
        parts += [pin("Sleeve button", at, at + out * 2.6, 4.6, M["gold"], n=36, bevel=1.1)]
    return parts


def signet(M, glove, a, b, share, out):
    """A gold band fitted to the gloved finger between a and b, with an oval navy face and a small gold star."""
    d = (b - a).normalized()
    c = a.lerp(b, share)
    out = (out - d * out.dot(d)).normalized()
    side = d.cross(out)

    def skin(q):
        """The glove's distance from the bone at an angle around it."""
        way = out * math.cos(q) + side * math.sin(q)
        hit, where, *_ = glove.ray_cast((c + way * 30) * MM, -way)
        return (where / MM - c).length if hit else 10.
    n = 48
    raw = [skin(2 * math.pi * i / n) for i in range(n)]
    fit = [sum(raw[(i + k) % n] for k in range(-4, 5)) / 9 - .1 for i in range(n)]
    path, wide = [], []
    for i in range(n):
        q = 2 * math.pi * i / n
        path.append(c + (out * math.cos(q) + side * math.sin(q)) * fit[i])
        wide.append(1.5 + 1.5 * max(0., math.cos(q)) ** 3)  # shoulders widen toward the face
    verts = []
    for p, w in zip(path, wide):
        up = (p - c).normalized()
        verts.append([tuple(p + d * x * w + up * z) for x, z in ((-1, -.3), (-1, .7), (-.55, 1.25), (.55, 1.25), (1, .7), (1, -.3))])
    band = loft("Signet band", verts + verts[:1], M["gold"], sharp=0)
    # The face clears the leather swelling under it.
    rise = fit[0]
    for k in (0., 2.5, 4.9):
        for t in (2 * math.pi * i / 16 for i in range(16)):
            q = c + (d * math.cos(t) * 1.18 + side * math.sin(t)) * k
            hit, where, *_ = glove.ray_cast((q + out * (fit[0] + 3.4)) * MM, -out)
            rise = max(rise, (where / MM - c).dot(out)) if hit else rise
    top = c + out * max(fit[0] + .4, rise - 1.4)

    def oval(k, rise):
        return [tuple(top + out * rise + (d * math.cos(t) * 1.18 + side * math.sin(t)) * k) for t in (2 * math.pi * i / 48 for i in range(48))]
    head = loft("Signet head", [oval(4.6, -.6), oval(5.6, .8), oval(6.1, 1.7), oval(6.0, 2.3), oval(5.3, 2.5), oval(4.9, 2.1)], M["gold"], sharp=40)
    face = loft("Signet face", [oval(4.9, 1.6), oval(4.9, 2.15), oval(4.5, 2.25)], M["navy"], sharp=40)
    star = [pin("Signet star", top + out * 2.2 - w * 2.6, top + out * 2.2 + w * 2.6, .5, M["gold"], n=8, bevel=0) for w in (d * math.cos(t) + side * math.sin(t) for t in (0, math.pi / 3, 2 * math.pi / 3))]
    return [band, head, face] + star


def hold(o, arm, bone):
    bpy.context.view_layer.update()
    p = arm.pose.bones[bone]
    o.parent, o.parent_type, o.parent_bone = arm, "BONE", bone
    o.matrix_parent_inverse = (p.bone.matrix_local @ Matrix.Translation((0, p.bone.length, 0))).inverted()


def dress(arm, M, left):
    """Adds the cuff, link and sleeve to a hand rig."""
    # The left link is turned toward the player's eye.
    out = Vector((-.35, .937, 0)) if left else Vector((-.62, -.78, 0))
    parts = [cuff(M), sleeve(M, left)] + cufflink(M, out) + buttons(M)
    for o in parts:
        hold(o, arm, "forearm")
    return parts


def ring_on(arm, glove):
    """Fits the signet ring to the thumb as it is bent now. Call it again after every new pose."""
    for o in [o for o in arm.children if o.name.startswith("Signet")]:
        bpy.data.meshes.remove(o.data)
    M = {k: bpy.data.materials[n] for k, n in (("gold", "Gold"), ("navy", "Navy enamel"))}
    bpy.context.view_layer.update()
    p = arm.pose.bones["thumb2"]
    turned = p.matrix.to_3x3() @ p.bone.matrix_local.to_3x3().inverted()
    worn = signet(M, glove.evaluated_get(bpy.context.evaluated_depsgraph_get()), p.head / MM, p.tail / MM, SHARE, turned @ Vector(SIGNET))
    for o in worn:
        o.parent = arm
    return worn


SHARE = .78  # how far along the thumb's middle bone the ring sits
SIGNET = (.55, .45, .52)  # its face in the base hand, turned toward the player
