# SPDX-License-Identifier: AGPL-3.0-or-later
"""Small modeling helpers for the weapon scripts. Runs inside Blender. Meters; +Y is the muzzle, +X the right side, +Z up."""
import math

import bpy
from mathutils import Matrix, Vector

MM = .001


def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def scale(points):
    return [(a * MM, b * MM) for a, b in points]


def smooth(points, n=8):
    """A Catmull-Rom curve through the points."""
    p = [points[0]] + list(points) + [points[-1]]
    out = []
    for i in range(1, len(p) - 2):
        for k in range(n):
            t = k / n
            out.append(tuple(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)
                             for a, b, c, d in zip(p[i - 1], p[i], p[i + 1], p[i + 2])))
    return out + [tuple(points[-1])]


def at(points, t):
    """The point a share t of the way along a polyline."""
    size = [math.dist(a, b) for a, b in zip(points, points[1:])]
    left = t * sum(size)
    for a, b, s in zip(points, points[1:], size):
        if left <= s:
            k = left / s if s else 0
            return tuple(x + (y - x) * k for x, y in zip(a, b))
        left -= s
    return tuple(points[-1])


def add(name, verts, faces, mat, bevel=0., segments=3, sharp=34, angle=30):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([tuple(v) for v in verts], [], faces)
    mesh.validate()
    import bmesh
    b = bmesh.new()
    b.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(b, faces=b.faces)
    b.to_mesh(mesh)
    b.free()
    mesh.materials.append(mat)
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    o = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(o)
    if bevel:
        soften(o, bevel, segments, angle)
    elif sharp:
        mesh.set_sharp_from_angle(angle=math.radians(sharp))
    return o


def soften(o, width, segments=3, angle=30):
    m = o.modifiers.new("Bevel", "BEVEL")
    m.width, m.segments, m.limit_method, m.angle_limit = width * MM, segments, "ANGLE", math.radians(angle)
    m.miter_outer = "MITER_ARC"
    m.use_clamp_overlap = True
    w = o.modifiers.new("Normals", "WEIGHTED_NORMAL")
    w.keep_sharp = False


def extrude(name, poly, a, b, axis, mat, **k):
    """A polygon pushed from a to b (millimeters). Axis X takes (y, z) points, Y takes (x, z), Z takes (x, y)."""
    n = len(poly)
    place = {"X": lambda p, d: (d, p[0], p[1]), "Y": lambda p, d: (p[0], d, p[1]), "Z": lambda p, d: (p[0], p[1], d)}[axis]
    verts = [place(p, d * MM) for d in (a, b) for p in scale(poly)]
    faces = [list(range(n)), list(range(n, 2 * n))[::-1]] + [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)]
    return add(name, verts, faces, mat, **k)


def box(name, x, y, z, mat, bevel=.5, **k):
    return extrude(name, [(x[0], y[0]), (x[1], y[0]), (x[1], y[1]), (x[0], y[1])], z[0], z[1], "Z", mat, bevel=bevel, **k)


def lathe(name, profile, mat, center=(0, 0), n=72, caps=True, sharp=34, **k):
    """(y, radius) pairs in millimeters turned around a line along Y through (x, z)."""
    verts, faces = [], []
    for y, r in profile:
        for i in range(n):
            a = 2 * math.pi * i / n
            verts.append(((center[0] + r * math.cos(a)) * MM, y * MM, (center[1] + r * math.sin(a)) * MM))
    for j in range(len(profile) - 1):
        for i in range(n):
            faces.append([j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i])
    if caps:
        faces += [list(range(n)), list(range((len(profile) - 1) * n, len(profile) * n))[::-1]]
    return add(name, verts, faces, mat, sharp=sharp, **k)


def turn(o, axis, origin, degrees):
    """Rotates the mesh itself around a line through origin (millimeters)."""
    c = Vector(origin) * MM
    o.data.transform(Matrix.Translation(c) @ Matrix.Rotation(math.radians(degrees), 4, axis) @ Matrix.Translation(-c))
    return o


def pin(name, start, end, r, mat, n=28, bevel=.4, r2=None, **k):
    """A cylinder or cone between two points in millimeters."""
    a, b = Vector(start), Vector(end)
    d = (b - a).normalized()
    u = d.orthogonal().normalized()
    v = d.cross(u)
    verts = []
    for c, q in ((a, r), (b, r if r2 is None else r2)):
        verts += [(c + (u * math.cos(t) + v * math.sin(t)) * q) * MM for t in (2 * math.pi * i / n for i in range(n))]
    faces = [list(range(n)), list(range(n, 2 * n))[::-1]] + [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)]
    return add(name, verts, faces, mat, bevel=bevel, **k)


def tube(name, points, r, mat, n=12, closed=False, squash=1.):
    """A round wire through 3D points in millimeters."""
    p = [Vector(q) for q in points]
    verts, faces = [], []
    side = None
    for i, c in enumerate(p):
        ahead = p[(i + 1) % len(p)] if closed or i + 1 < len(p) else c
        back = p[i - 1] if closed or i > 0 else c
        d = (ahead - back).normalized()
        side = d.orthogonal().normalized() if side is None else (side - d * side.dot(d)).normalized()
        up = d.cross(side)
        verts += [(c + (side * math.cos(t) + up * math.sin(t) * squash) * r) * MM for t in (2 * math.pi * k / n for k in range(n))]
    for i in range(len(p) if closed else len(p) - 1):
        j = (i + 1) % len(p)
        faces += [[i * n + k, i * n + (k + 1) % n, j * n + (k + 1) % n, j * n + k] for k in range(n)]
    if not closed:
        faces += [list(range(n)), list(range((len(p) - 1) * n, len(p) * n))[::-1]]
    return add(name, verts, faces, mat, sharp=60)


def loft(name, sections, mat, **k):
    """Skins matching rings of 3D points in millimeters."""
    n = len(sections[0])
    verts = [Vector(p) * MM for s in sections for p in s]
    faces = [[j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i] for j in range(len(sections) - 1) for i in range(n)]
    faces += [list(range(n)), list(range((len(sections) - 1) * n, len(sections) * n))[::-1]]
    return add(name, verts, faces, mat, **k)


def between(back, front, wide, power, rows=40, n=64, crown=None):
    """Rings that span two (y, z) edge curves. wide and power are functions of the share down the part."""
    out = []
    for j in range(rows + 1):
        t = j / rows
        a, b = at(back, t), at(front, t)
        e, w = power(t), wide(t)
        ring = []
        for i in range(n):
            q = 2 * math.pi * i / n
            c, s = math.cos(q), math.sin(q)
            u = math.copysign(abs(c) ** (2 / e), c)
            x = math.copysign(abs(s) ** (2 / e), s) * (w if crown is None else w + crown(t, (u + 1) / 2))
            ring.append((x, a[0] + (b[0] - a[0]) * (u + 1) / 2, a[1] + (b[1] - a[1]) * (u + 1) / 2))
        out.append(ring)
    return out


def hull(name, points, mat, **k):
    import bmesh
    b = bmesh.new()
    for p in points:
        b.verts.new(Vector(p) * MM)
    r = bmesh.ops.convex_hull(b, input=b.verts)
    bmesh.ops.delete(b, geom=list({v for v in r["geom_interior"] if isinstance(v, bmesh.types.BMVert)}), context="VERTS")
    bmesh.ops.dissolve_limit(b, angle_limit=math.radians(2), verts=b.verts, edges=b.edges)
    b.verts.index_update()
    verts, faces = [v.co.copy() for v in b.verts], [[v.index for v in f.verts] for f in b.faces]
    b.free()
    return add(name, verts, faces, mat, **k)


def cut(o, cutters, keep=False):
    """Subtracts closed meshes and keeps the result as plain geometry under the existing bevel."""
    for c in cutters:
        for m in list(c.modifiers):
            c.modifiers.remove(m)
        m = o.modifiers.new("Cut", "BOOLEAN")
        m.object, m.operation, m.solver = c, "DIFFERENCE", "EXACT"
        while o.modifiers[0] != m:
            bpy.context.view_layer.objects.active = o
            with bpy.context.temp_override(object=o):
                bpy.ops.object.modifier_move_to_index(modifier=m.name, index=0)
        with bpy.context.temp_override(object=o, active_object=o, selected_objects=[o]):
            bpy.ops.object.modifier_apply(modifier=m.name)
        if not keep:
            bpy.data.objects.remove(c, do_unlink=True)
    o.data.polygons.foreach_set("use_smooth", [True] * len(o.data.polygons))
    if not any(m.type == "BEVEL" for m in o.modifiers):
        o.data.set_sharp_from_angle(angle=math.radians(34))
    return o


# Materials

def _node(tree, kind, inputs=None, **props):
    n = tree.nodes.new(kind)
    for k, v in props.items():
        setattr(n, k, v)
    for k, v in (inputs or {}).items():
        n.inputs[k].default_value = v
    return n


def material(name, color, rough=.5, metal=0., bare=None, wear=0., grain=(900., .12), mottle=.18, coat=0., emit=None, sheen=0., bump2=None):
    """A Principled surface: fine grain, uneven roughness, and bright bare metal on worn edges."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    t = m.node_tree
    p = next(n for n in t.nodes if n.type == "BSDF_PRINCIPLED")
    link = t.links.new
    p.inputs["Metallic"].default_value = metal
    p.inputs["Coat Weight"].default_value = coat
    p.inputs["Sheen Weight"].default_value = sheen
    where = _node(t, "ShaderNodeTexCoord").outputs["Object"]
    big = _node(t, "ShaderNodeTexNoise", {"Scale": 38., "Detail": 6., "Roughness": .62})
    fine = _node(t, "ShaderNodeTexNoise", {"Scale": grain[0], "Detail": 3.})
    link(where, big.inputs["Vector"])
    link(where, fine.inputs["Vector"])
    tone = _node(t, "ShaderNodeMapRange", {"From Min": .3, "From Max": .7, "To Min": 1 - mottle, "To Max": 1 + mottle})
    link(big.outputs["Fac"], tone.inputs["Value"])
    mix = _node(t, "ShaderNodeVectorMath", operation="SCALE")
    mix.inputs[0].default_value = color[:3]
    link(tone.outputs["Result"], mix.inputs["Scale"])
    base = mix.outputs["Vector"]
    ruff = _node(t, "ShaderNodeMapRange", {"From Min": .3, "From Max": .7, "To Min": rough - .09, "To Max": rough + .09})
    link(big.outputs["Fac"], ruff.inputs["Value"])
    roughness = ruff.outputs["Result"]
    if bare:
        edge = _node(t, "ShaderNodeBevel", {"Radius": .0011}, samples=6)
        geo = _node(t, "ShaderNodeNewGeometry")
        dot = _node(t, "ShaderNodeVectorMath", operation="DOT_PRODUCT")
        link(edge.outputs["Normal"], dot.inputs[0])
        link(geo.outputs["True Normal"], dot.inputs[1])
        scratch = _node(t, "ShaderNodeTexNoise", {"Scale": 160., "Detail": 8., "Roughness": .75})
        link(where, scratch.inputs["Vector"])
        amount = _node(t, "ShaderNodeMapRange", {"From Min": .992, "From Max": .86, "To Min": 0., "To Max": wear})
        link(dot.outputs["Value"], amount.inputs["Value"])
        patch = _node(t, "ShaderNodeMapRange", {"From Min": .36, "From Max": .60, "To Min": .16, "To Max": 1.})
        link(scratch.outputs["Fac"], patch.inputs["Value"])
        worn = _node(t, "ShaderNodeMath", operation="MULTIPLY", use_clamp=True)
        link(amount.outputs["Result"], worn.inputs[0])
        link(patch.outputs["Result"], worn.inputs[1])
        blend = _node(t, "ShaderNodeMix", data_type="RGBA")
        blend.inputs[7].default_value = (*bare, 1)
        link(worn.outputs["Value"], blend.inputs[0])
        link(base, blend.inputs[6])
        base = blend.outputs[2]
    link(base, p.inputs["Base Color"])
    link(roughness, p.inputs["Roughness"])
    bump = _node(t, "ShaderNodeBump", {"Strength": grain[1], "Distance": .0002})
    link(fine.outputs["Fac"], bump.inputs["Height"])
    last = bump
    if bump2 == "checker":
        # Raised diamonds inside the faces painted with the "panel" attribute.
        waves = []
        for degrees in (32, -32):
            turned = _node(t, "ShaderNodeMapping")
            turned.inputs["Rotation"].default_value = (math.radians(degrees), 0, 0)
            link(where, turned.inputs["Vector"])
            w = _node(t, "ShaderNodeTexWave", {"Scale": 200., "Distortion": 0.}, bands_direction="Y")
            link(turned.outputs["Vector"], w.inputs["Vector"])
            waves.append(w)
        both = _node(t, "ShaderNodeMath", operation="MULTIPLY")
        for i, w in enumerate(waves):
            link(w.outputs["Fac"], both.inputs[i])
        mask = _node(t, "ShaderNodeAttribute", attribute_name="panel")
        inside = _node(t, "ShaderNodeMath", operation="MULTIPLY")
        link(both.outputs["Value"], inside.inputs[0])
        link(mask.outputs["Fac"], inside.inputs[1])
        extra = _node(t, "ShaderNodeBump", {"Strength": .9, "Distance": .0009})
        link(inside.outputs["Value"], extra.inputs["Height"])
        link(bump.outputs["Normal"], extra.inputs["Normal"])
        last = extra
    elif bump2 == "weave":
        height = None
        for direction in ("X", "Z"):
            w = _node(t, "ShaderNodeTexWave", {"Scale": 330., "Distortion": .6}, bands_direction=direction)
            link(where, w.inputs["Vector"])
            if height is None:
                height = w.outputs["Fac"]
            else:
                s = _node(t, "ShaderNodeMath", operation="ADD")
                link(height, s.inputs[0])
                link(w.outputs["Fac"], s.inputs[1])
                height = s.outputs["Value"]
        extra = _node(t, "ShaderNodeBump", {"Strength": .22, "Distance": .0003})
        link(height, extra.inputs["Height"])
        link(bump.outputs["Normal"], extra.inputs["Normal"])
        last = extra
    link(last.outputs["Normal"], p.inputs["Normal"])
    if emit:
        p.inputs["Emission Color"].default_value = (*emit[0], 1)
        p.inputs["Emission Strength"].default_value = emit[1]
    return m
