# SPDX-License-Identifier: AGPL-3.0-or-later
"""The guest's gloved hands: a bone rig for Blender Studio's CC0 realistic hand (Dan Ulrich), inside a dress glove.

The base hand is a right hand hanging down: fingers to -Z, thumb to +X, palm to +Y.
"""
import math

import bmesh
import bpy
from mathutils import Matrix, Vector

import glove
import sleeve
from kit import MM, lathe, material

# Joint centers in the base hand's (x, z), millimeters. Depth is measured from the mesh.
JOINTS = dict(
    thumb=((21, -30), (52, -56), (72, -84), (90, -108)),
    index=((29, -92), (41, -136), (48.5, -163), (55, -188)),
    middle=((9, -95), (12.5, -141), (15.5, -173), (19, -203)),
    ring=((-11, -95), (-14, -138.5), (-14, -166), (-12, -191)),
    pinky=((-29, -95), (-42, -129.5), (-48, -150), (-51, -165)))


def materials():
    return dict(
        glove=glove.leather(),
        skin=skin(),
        pearl=material("Glove button", (.72, .70, .64), .18, 0., None, 0., (300., .03), .06, coat=1.),
        **sleeve.materials())


def base(path):
    with bpy.data.libraries.load(str(path)) as (a, b):
        b.objects = [n for n in a.objects if n.replace(" ", "") == "Hand-Realistic"]
    o = b.objects[0]
    bpy.context.scene.collection.objects.link(o)
    o.parent, o.location = None, (0, 0, 0)
    bpy.context.view_layer.update()
    deps = bpy.context.evaluated_depsgraph_get()
    mesh = bpy.data.meshes.new_from_object(o.evaluated_get(deps))
    bpy.data.objects.remove(o)
    mesh.name = "Glove"
    return mesh


def joints(hand):
    """Every finger's joint centers, halfway through the hand."""
    def deep(x, z):
        ok1, a, *_ = hand.ray_cast(Vector((x * MM, -.2, z * MM)), Vector((0, 1, 0)))
        ok2, b, *_ = hand.ray_cast(Vector((x * MM, .2, z * MM)), Vector((0, -1, 0)))
        return (a.y + b.y) / 2 if ok1 and ok2 else 0.
    spots = {f: [Vector((x * MM, deep(x, z), z * MM)) for x, z in js] for f, js in JOINTS.items()}
    for js in spots.values():
        if js[3].y == 0:
            js[3].y = js[2].y + (js[2].y - js[1].y)
    return spots


def make(path, M, left=False):
    """Returns (armature, parts). Both keep their rest shape at the base hand's place."""
    mesh = base(path)
    name = "Left" if left else "Right"
    hand = bpy.data.objects.new(name + " glove", mesh)
    bpy.context.scene.collection.objects.link(hand)
    bpy.context.view_layer.update()
    spots = joints(hand)
    data = bpy.data.armatures.new(name + " hand rig")
    arm = bpy.data.objects.new(name + " hand rig", data)
    bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    e = data.edit_bones.new("forearm")
    e.head, e.tail = Vector((-.004, -.004, .075)), Vector((0, -.004, -.006))
    palm = data.edit_bones.new("palm")
    palm.head, palm.tail = e.tail, Vector((.002, -.003, -.085))
    palm.parent = e
    for f, js in spots.items():
        last = palm
        for i in range(3):
            b = data.edit_bones.new(f"{f}{i + 1}")
            b.head, b.tail, b.parent = js[i], js[i + 1], last
            last = b
    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.data.objects.remove(hand)
    a, b = spots["thumb"][1], spots["thumb"][2]
    band = a.lerp(b, sleeve.SHARE) / MM, (b - a).normalized()
    hand, shape = glove.sew(name + " glove", mesh, spots, M, arm, None if left else band)
    parts = [hand, wrist(name + " wrist", mesh, M, arm), button(M, arm, shape)]
    bpy.data.meshes.remove(mesh)
    return arm, parts + sleeve.dress(arm, M, left)


def skin():
    """Bare skin, for what the glove's vent shows."""
    m = material("Wrist skin", (.55, .32, .22), .5, 0., None, 0., (900., .25), .10)
    p = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    p.inputs["Subsurface Weight"].default_value, p.inputs["Subsurface Scale"].default_value = .35, .004
    p.inputs["Subsurface Radius"].default_value = 1., .35, .2
    return m


def wrist(name, base, M, arm):
    """The bare wrist inside the glove's hem and the cuff."""
    b = bmesh.new()
    b.from_mesh(base)
    bmesh.ops.delete(b, geom=[f for f in b.faces if not -.012 < f.calc_center_median().z < .04], context="FACES")
    mesh = bpy.data.meshes.new(name)
    b.to_mesh(mesh)
    b.free()
    # It narrows under the glove, where the palm moves against the forearm, and inside the cuff.
    for v in mesh.vertices:
        k = 1 - .25 * max(0., min(1., (.010 - v.co.z) / .020)) - .10 * max(0., min(1., (v.co.z - .022) / .01))
        v.co.x, v.co.y = v.co.x * k, v.co.y * k
    mesh.materials.clear()
    mesh.materials.append(M["skin"])
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    o = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(o)
    m = o.modifiers.new("Skin", "SUBSURF")
    m.levels = m.render_levels = 2
    sleeve.hold(o, arm, "forearm")
    return o


def button(M, arm, shape):
    """A small pearl button that closes the vent."""
    c = Vector(shape.drop(glove.VENT[0], 7.5, True))
    out = Vector((0, 1, .03)).normalized()
    o = lathe("Glove button", [(0, 0), (0, 3.5), (.5, 4.0), (1.3, 4.0), (1.7, 3.5), (1.55, 2.8), (1.25, 2.2), (1.2, 0)], M["pearl"], n=40, caps=False, sharp=0)
    o.data.transform(Matrix.Translation((c + out * .1) * MM) @ Vector((0, 1, 0)).rotation_difference(out).to_matrix().to_4x4())
    sleeve.hold(o, arm, "forearm")
    return o


def settle(arm):
    """Call after posing: folds the glove's leather to suit the pose, then fits the ring over it."""
    o = next(o for o in arm.children if o.name.endswith(" glove"))
    glove.settle(o)
    if o.name.startswith("Right"):
        sleeve.ring_on(arm, o)


def bend(arm, name, curl=0., spread=0., twist=0.):
    """Curl closes toward the palm, spread leans toward the thumb, twist rolls along the bone. Degrees."""
    p = arm.pose.bones[name]
    r = p.bone.matrix_local.to_3x3()
    d = (p.bone.tail_local - p.bone.head_local).normalized()
    palm = Vector((0, 1, 0))
    if name.startswith("thumb"):
        palm = Vector((-.55, .80, -.25)).normalized()
    a = d.cross(palm).normalized()
    n = a.cross(d)
    q = Matrix.Rotation(math.radians(curl), 3, a) @ Matrix.Rotation(math.radians(spread), 3, n) @ Matrix.Rotation(math.radians(twist), 3, d)
    p.matrix_basis = (r.inverted() @ q @ r).to_4x4()


def pose(arm, shape):
    for name, v in shape.items():
        bend(arm, name, *(v if isinstance(v, tuple) else (v,)))


def frame(grip, fingers, palm):
    """The palm's center (millimeters) and the turn that points the fingers and faces the palm the given ways."""
    f = Vector(fingers).normalized()
    p = Vector(palm)
    p = (p - f * p.dot(f)).normalized()
    z, y = -f, p
    return Vector(grip), Matrix((y.cross(z), y, z)).transposed().to_quaternion()


def seat(arm, where, left=False, world=None):
    grip, turned = where
    m = turned.to_matrix().to_4x4()
    if left:
        m = m @ Matrix.Scale(-1, 4, (1, 0, 0))
    center = Vector((2, 11, -62)) * MM  # the hollow of the palm in the base hand
    m = Matrix.Translation(grip * MM) @ m @ Matrix.Translation(-center)
    # The palm stays put when the wrist bends, and the forearm swings instead.
    p = arm.pose.bones["palm"]
    m = m @ (p.bone.matrix_local @ p.matrix_basis @ p.bone.matrix_local.inverted()).inverted()
    arm.matrix_world = m if world is None else world @ m
