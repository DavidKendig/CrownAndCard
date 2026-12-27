# SPDX-License-Identifier: AGPL-3.0-or-later
"""What every weapon shares: the player's eye, the lights, and a stage that seats the gloved hands on a rigged gun."""
import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import hands  # noqa: E402
import look  # noqa: E402
from kit import MM  # noqa: E402

HAND = Path(__file__).resolve().parents[2] / "art-source" / "weapons" / "hand-base.blend"

# The player's eye and where it looks, in gun millimeters. FOCAL is in game pixels.
# A weapon that sits elsewhere sets its own EYE and LOOK in its moves.
EYE, LOOK, ROLL, FOCAL = (-104, -215, 140), (-38, 800, 48), -6., 560.
SHOULDER = (0, -60, -20)  # what carry turns the gun around


def ease(t):
    t = max(0., min(1., t))
    return t * t * (3 - 2 * t)


def carry(offset=(0, 0, 0), pitch=0., yaw=0., roll=0., around=SHOULDER):
    """The whole gun and both hands, turned around the shoulder."""
    c = Vector(around)
    r = Matrix.Rotation(math.radians(yaw), 4, "Z") @ Matrix.Rotation(math.radians(pitch), 4, "X") @ Matrix.Rotation(math.radians(roll), 4, "Y")
    return Matrix.Translation((Vector(offset) + c) * MM) @ r @ Matrix.Translation(-c * MM)


def track(keys, t):
    """The value at t between (time, value) keys. Values are numbers, vectors, palm frames or finger shapes."""
    if t <= keys[0][0]:
        return keys[0][1]
    for (a, u), (b, v) in zip(keys, keys[1:]):
        if t <= b:
            return mix(u, v, (t - a) / (b - a))
    return keys[-1][1]


def mix(u, v, t):
    """Eases from u to v. A switch (True, False or None) changes at the end."""
    k = ease(t)
    if u is None or v is None or isinstance(u, bool):
        return v if t >= 1 else u
    if isinstance(u, dict):
        return {n: mix(u[n], v[n], t) for n in u}
    if isinstance(u, Matrix):
        return u.lerp(v, k)
    if isinstance(u, Vector):
        return u.lerp(v, k)
    if isinstance(u, tuple) and isinstance(u[0], Vector):
        return u[0].lerp(v[0], k), u[1].slerp(v[1], k)
    if isinstance(u, tuple):
        return tuple(mix(x, y, t) for x, y in zip(u, v))
    return u + (v - u) * k


def between(poses, keys, i, rest):
    """Pose i of a reload: poses sit at the frame numbers in keys, and the rig moves between them.

    rest holds the value of every part that a pose may leave out."""
    if i in keys:
        return {**rest, **poses[keys.index(i)]}
    j = next(n for n, key in enumerate(keys) if key > i)
    a, b = {**rest, **poses[j - 1]}, {**rest, **poses[j]}
    t = (i - keys[j - 1]) / (keys[j] - keys[j - 1])
    return {k: mix(a[k], b[k], t) for k in a}


class Stage:
    """The gun and the hands in an open blend file. Each weapon's moves add show, ready, fire and the reload."""

    def __init__(self, rig):
        o = bpy.data.objects
        self.gun, self.right, self.left = o[rig], o["Right hand rig"], o["Left hand rig"]
        self.brass = o.get("Spent case")
        self.lamp = o.get("Muzzle light")

    def seat(self, body, right, trigger, left, fingers):
        """Moves the gun to body and puts both palms on it: a hands.frame in gun millimeters and a finger shape each."""
        self.gun.matrix_world = body
        for arm, where, shape in ((self.right, right, trigger), (self.left, left, fingers)):
            hands.pose(arm, shape)
            hands.seat(arm, where, left=arm is self.left, world=body)
            hands.settle(arm)

    def eject(self, body, case):
        """Shows the spent case at (millimeters, spin in degrees), or hides it."""
        if self.brass:
            self.brass.hide_render = self.brass.hide_viewport = case is None
            if case is not None:
                where, spin = case
                self.brass.matrix_world = body @ Matrix.Translation(Vector(where) * MM) @ Matrix.Rotation(math.radians(spin), 4, (.35, .2, .9)) @ Matrix.Rotation(math.radians(-35), 4, "Z")

    def flare(self, body, where, power):
        """The shot lights the gun from where, in gun millimeters."""
        if self.lamp:
            self.lamp.data.energy = power
            self.lamp.matrix_world = body @ Matrix.Translation(Vector(where) * MM)


def setup(moves):
    """Builds the weapon, the hands, a spent case and the light of the shot."""
    arm, M = moves.build()
    H = hands.materials()
    hands.make(HAND, H)
    hands.make(HAND, H, left=True)
    moves.spent(M).name = "Spent case"
    d = bpy.data.lights.new("Muzzle light", "POINT")
    d.shadow_soft_size, d.color, d.energy = .03, (1., .56, .20), 0.
    bpy.context.scene.collection.objects.link(bpy.data.objects.new("Muzzle light", d))
    stage = moves.Stage()
    stage.ready()
    return stage


def eye(width=640, height=360, extra=(0, 0, 0, 0), k=3, where=EYE, at=LOOK, roll=ROLL, focal=FOCAL):
    """The game's view, widened by extra (left, right, top, bottom) game pixels and rendered k times larger."""
    s = bpy.context.scene
    l, r, t, b = extra
    w, h = width + l + r, height + t + b
    cam = look.camera(Vector(where) * MM, Vector(at) * MM, roll=roll)
    cam.data.sensor_fit, cam.data.sensor_width = "HORIZONTAL", 36
    cam.data.lens = focal * 36 / w
    cam.data.shift_x, cam.data.shift_y = (r - l) / 2 / w, (t - b) / 2 / w
    s.render.resolution_x, s.render.resolution_y = w * k, h * k
    return cam


def spot(point, body=None):
    """Where a point on the gun (millimeters) falls in the picture, in pixels from its top left corner."""
    from bpy_extras.object_utils import world_to_camera_view
    s = bpy.context.scene
    v = world_to_camera_view(s, s.camera, (body or carry()) @ (Vector(point) * MM))
    k = s.render.resolution_x, s.render.resolution_y
    return v.x * k[0], (1 - v.y) * k[1]


def light(power=1., spare=("Barrel", "Flash hider", "Wrench flat"), shift=(0, 0, 0)):
    """A soft window from the upper left, a warm lamp behind the right shoulder and a cool edge from ahead.

    spare names the bright parts that the edge light would glare on. shift moves all lights, in millimeters."""
    d = Vector(shift) * MM

    def area(name, where, *rest):
        return look.area(name, Vector(where) + d, Vector((0, .15, 0)) + d, *rest)
    area("Window", (-.75, -.25, .85), (.9, .6), 17 * power, (.93, .96, 1.))
    area("Overhead", (.10, .35, 1.1), (.35, 1.2), 15 * power, (1., .97, .92))
    area("Lamp", (.9, -.45, .45), (.5, .7), 9 * power, (1., .82, .60))
    edge = area("Edge", (-.35, 1.5, .35), (.7, .4), 9 * power, (.75, .85, 1.))
    # It would glare on the bare barrel and glint blue along the seams of the gloves.
    spared = bpy.data.collections.new("Out of the edge light")
    for o in bpy.data.objects:
        if o.type == "MESH" and (o.name.endswith(" glove") or o.name.startswith(spare)):
            spared.objects.link(o)
    edge.light_linking.receiver_collection = spared
    for o in spared.collection_objects:
        o.light_linking.link_state = "EXCLUDE"
    area("Floor", (-.5, .2, -.8), (1., 1.), 2.6 * power, (1., .80, .58))
