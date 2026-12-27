# SPDX-License-Identifier: AGPL-3.0-or-later
"""The M9 in the guest's hands: a two-handed standing grip with the thumbs forward, its recoil and its reload."""
import math

import bpy
from mathutils import Matrix, Vector

import m9
import scene
from guns import GUNS
from hands import frame
from kit import MM
from m16a4 import slide
from scene import carry

GUN = GUNS["m9"]
build = m9.build
MUZZLE = (0, m9.MUZZLE, 0)
SIDE = dict(center=(.0800, -.0545), wide=.23, tall=1294)  # the rack menu's picture: y and z and its width in meters, and its height in pixels, of 1920 across
VIEW = dict(where=(-165, -600, 175), at=(81.9, 800, -90.4), roll=-6., focal=880.)
AIM = dict(where=(0, -330, 11.44), at=(0, 171, 13.27), roll=0, focal=1300.)  # over the rear sight to the blade's top
MOCKUP = dict(eye=(.57, .40, .17), at=(0, .084, -.047), lens=80), dict(eye=(-.58, .46, .14), at=(0, .03, -.055), lens=60)  # much closer than to a rifle
GLASS = ()
LIGHT = dict(spare=())  # the bare barrel is half the picture, and only the edge light shows how round it is
WRISTS = (0, -100, -70)  # what the recoil turns the pistol around

# Finger shapes, as in m16a4_moves. The grips were fitted so the leather just meets the pistol and the other glove.
HIGH = dict(palm=(-34, 6), thumb1=(21.3, -6.7, -14.1), thumb2=(8.6, 0), thumb3=(2.4, 0),
            index1=(19.8, 3.1), index2=(4.8, 0), index3=(51.3, 0),
            middle1=(39.3, 7.1), middle2=(45, 0), middle3=(63.1, 0),
            ring1=(43.4, -.6), ring2=(40.5, 0), ring3=(44.1, 0),
            pinky1=(41.6, -12.5), pinky2=(31, 0), pinky3=(48.1, 0))
SAFE = dict(HIGH, index1=(15.8, 4), index2=(6, 0), index3=(4, 0))  # finger off the trigger, along the frame
PRESS = dict(SAFE, thumb1=(20.8, -1.8, -14.6), thumb2=(38.7, 0), thumb3=(-8.9, 0))  # thumb on the magazine release
WRAP = dict(palm=(-12.2, -8.3), thumb1=(15.7, 7, 14.3), thumb2=(-2.7, 0), thumb3=(-5.2, 0),
            index1=(58.8, 8.5), index2=(35.8, 0), index3=(7.1, 0),
            middle1=(57.3, 4.3), middle2=(28.7, 0), middle3=(10.7, 0),
            ring1=(54.9, .5), ring2=(32.8, 0), ring3=(6, 0),
            pinky1=(56.8, -6.9), pinky2=(43.3, 0), pinky3=(-2.1, 0))
CLUTCH = dict(palm=(-23.9, 3.7), thumb1=(39.8, 6, -3.1), thumb2=(-8.1, 0), thumb3=(-5.3, 0),
              index1=(45.4, 10.2), index2=(-3.6, 0), index3=(-3.9, 0),
              middle1=(51.9, 12.1), middle2=(41.5, 0), middle3=(43, 0),
              ring1=(77.2, -5.4), ring2=(54.4, 0), ring3=(20.1, 0),
              pinky1=(92.7, -12.2), pinky2=(72.1, 0), pinky3=(11.2, 0))
FEED = dict(palm=(-36.1, .8), thumb1=(-12.5, 1.9, -.7), thumb2=(60, 0), thumb3=(61.6, 0),
            index1=(24, 12), index2=(58.1, 0), index3=(52.3, 0),
            middle1=(57.8, 13.3), middle2=(63.2, 0), middle3=(3.3, 0),
            ring1=(67.3, 7.7), ring2=(39.2, 0), ring3=(42, 0),
            pinky1=(74.6, 3.6), pinky2=(18, 0), pinky3=(13.3, 0))
FLAT = dict(palm=(-52.2, 8.2), thumb1=(-15, 5.3, .4), thumb2=(-4.1, 0), thumb3=(3.9, 0),
            index1=(-2.2, 9), index2=(3.1, 0), index3=(2.5, 0),
            middle1=(-6.2, 4.3), middle2=(-2.2, 0), middle3=(4.4, 0),
            ring1=(.6, -5.6), ring2=(5.5, 0), ring3=(4.1, 0),
            pinky1=(3.7, -12), pinky2=(3.3, 0), pinky3=(3.3, 0))
CLAW = dict(palm=(-15.2, 26.2), thumb1=(12, -5, 4), thumb2=(25, 0), thumb3=(22, 0),
            index1=(40.4, 13.2), index2=(80.2, 0), index3=(-2.1, 0),
            middle1=(44.5, 2.4), middle2=(51.5, 0), middle3=(56.2, 0),
            ring1=(45.4, -2.1), ring2=(36.6, 0), ring3=(44.3, 0),
            pinky1=(16, -12.8), pinky2=(18, 0), pinky3=(10, 0))
OPEN = dict(palm=(-16, 0), thumb1=(6, 8, 6), thumb2=(8, 0), thumb3=(8, 0),
            index1=(24, 8), index2=(24, 0), index3=(12, 0),
            middle1=(28, 2), middle2=(24, 0), middle3=(12, 0),
            ring1=(30, -4), ring2=(26, 0), ring3=(12, 0),
            pinky1=(31, -11), pinky2=(28, 0), pinky3=(8, 0))
SIGHTING = dict(trigger=dict(HIGH, palm=(-28, 27)), fingers=dict(WRAP, palm=(-23, 27)))  # elbows down, out of the eye's way

# Where each palm sits on the pistol, in its millimeters, the way its fingers point, and the way it faces.
RIGHT = frame((9.7, -34.5, -74.9), (.388, .922, -.021), (-.903, .375, -.212))
LEFT = frame((-34.5, 5.7, -94.4), (.178, .968, -.176), (.925, -.104, .366))
HELD = frame((5.9, 6.3, -140.5), (.193, .796, .573), (.011, -.586, .81))  # on a magazine in its place
LOW = frame((13.5, 10, -135.8), (.219, .894, .39), (-.091, -.379, .921))  # lower on it, clear of the grip as it goes in
HEEL = frame((-7.2, 31.4, -164.1), (.102, .984, -.147), (.427, .091, .9))  # its heel on the base of a magazine that stands PROUD
TOP = frame((-37.5, -28.5, -13.9), (.24, .756, .608), (.895, .071, -.441))  # over the slide, locked back

DOWN, PROUD = Vector(m9.DOWN), 14.
BASE = Vector((0, 8, -128))


def spent(M):
    return m9.fuse(m9.cartridge(M, (0, -12, 0), bullet=False))


def matrix(where):
    """A palm's frame as a matrix, in millimeters."""
    return Matrix.Translation(where[0]) @ where[1].to_matrix().to_4x4()


def moved(where, x=0, y=0, z=0, pitch=0, yaw=0, roll=0, around=None):
    """A palm's frame, turned around a point (the palm itself, unless named) and shifted."""
    c = around or where[0]
    q = (Matrix.Rotation(math.radians(yaw), 3, "Z") @ Matrix.Rotation(math.radians(pitch), 3, "X") @ Matrix.Rotation(math.radians(roll), 3, "Y")).to_quaternion()
    return q @ (where[0] - c) + c + Vector((x, y, z)), q @ where[1]


class Stage(scene.Stage):
    def __init__(self):
        super().__init__("M9 rig")
        # The flash is so close that it would turn the navy sleeves brown.
        if self.lamp and not self.lamp.light_linking.receiver_collection:
            spared = bpy.data.collections.new("Out of the flash")
            for o in bpy.data.objects:
                if o.type == "MESH" and o.name.startswith("Sleeve"):
                    spared.objects.link(o)
            self.lamp.light_linking.receiver_collection = spared
            for o in spared.collection_objects:
                o.light_linking.link_state = "EXCLUDE"

    def show(self, body=None, left=LEFT, fingers=WRAP, trigger=HIGH, right=RIGHT, back=0., cocked=m9.COCKED, press=0., stop=0., release=0., mag=0., rounds=True, case=None, lit=0.):
        """back is how far the slide is open, in millimeters. The barrel, the spring and the hammer follow it.

        mag: how far the magazine stands out of its well, or "hand" when the left hand carries it, or its place as a matrix."""
        body = body or carry()
        self.seat(body, right, trigger, left, fingers)
        drop = min(1., back / 6)
        slide(self.gun, "slide", (0, -back, 0))
        slide(self.gun, "barrel", (0, -3 * drop, -3 * drop), "X", .7 * drop)
        m9.squeeze(self.gun, back)
        slide(self.gun, "hammer", axis="X", degrees=60 if back > 12 else cocked)
        slide(self.gun, "trigger", axis="X", degrees=-(15 * press or (6 if cocked else 0)))
        slide(self.gun, "slide_stop", axis="X", degrees=-m9.STOP * stop)
        slide(self.gun, "mag_release", (1.8 * release, 0, 0))
        self.feed(mag, left)
        for o in self.gun.children:
            if o.name.startswith(("Case", "Bullet", "Follower")):
                o.hide_render = o.hide_viewport = rounds == o.name.startswith("Follower")
        self.eject(body, case)
        self.flare(body, (-20, m9.MUZZLE + 14, 24), lit)
        bpy.context.view_layer.update()

    def feed(self, mag, left):
        if mag == "hand":
            mag = matrix(left) @ matrix(HELD).inverted()
        elif not isinstance(mag, Matrix):
            mag = Matrix.Translation(DOWN * mag)
        p = self.gun.pose.bones["magazine"]
        rest = p.bone.matrix_local
        p.matrix_basis = rest.inverted() @ Matrix.LocRotScale(mag.translation * MM, mag.to_quaternion(), None) @ rest

    def ready(self, aim=False):
        self.show(**SIGHTING if aim else {})

    def side(self):
        """Lying flat for its portrait, uncocked."""
        self.show(Matrix(), cocked=0.)

    def empty(self, aim=False):
        self.show(back=m9.LOCKED, stop=1., rounds=False, **SIGHTING if aim else {})

    def fire(self, i, aim=False):
        """Four frames: the flash as the slide starts back, the slide at the rear, the slide going home, and settling."""
        push, lift, rise, back, case, lit = (
            (4, 1, .9, 6, None, 5.),
            (17, 6, 6.2, 50, ((34, 38, 34), 130), 0.),
            (11, 4, 3.9, 15, ((86, 30, 84), 290), 0.),
            (4, 1, 1.2, 0, ((150, 12, 92), 470), 0.))[i]
        k = .6 if aim else 1.
        self.show(carry((0, -push, lift * k), pitch=rise * k, roll=-rise * .25 * k, around=WRISTS), back=back, case=case, lit=lit, press=1., **SIGHTING if aim else {})


REST = dict(left=LEFT, fingers=WRAP, trigger=SAFE, back=m9.LOCKED, stop=1., release=0., mag=0., rounds=True)


def pose(body, **more):
    """Body is x, y, z in millimeters, then pitch, yaw and roll in degrees."""
    return {**REST, "body": carry(body[:3], *body[3:]), **more}


def carried(x=0, y=0, z=0, pitch=0, yaw=0, roll=0, out=0.):
    """The left hand with a fresh magazine that has moved out along its well, then by x, y, z, and turned around its base."""
    return dict(left=moved((HELD[0] + DOWN * out, HELD[1]), x, y, z, pitch, yaw, roll, BASE + DOWN * out), fingers=CLUTCH, mag="hand")


def safe(curl, spread, shape=SAFE):
    """The right hand off the trigger, with its wrist bent so that the elbow stays low while the pistol turns."""
    return dict(shape, palm=(curl, spread))


def keyed():
    """The stills, but for where the falling magazine is."""
    gone = dict(rounds=False)
    shut = dict(back=0., stop=0.)
    work, over = safe(-36, 27), safe(-19, 25)
    return [
        ("empty", pose((0, 0, 0, 0, 0, 0), trigger=HIGH, **gone)),
        ("reach", pose((0, -8, 22, 5, 3, 7), left=moved(LEFT, -26, -12, -16), fingers=dict(OPEN, thumb1=(-6, 14, 8)), trigger=safe(-34, 8, PRESS), **gone)),
        ("press", pose((-2, -16, 42, 8, 6, 12), left=moved(LEFT, -78, -32, -70, yaw=-8), fingers=OPEN, trigger=safe(-34, 12, PRESS), release=1., mag=3., **gone)),
        ("drop", pose((-8, -36, 94, 11, 14, 30), left=moved(LEFT, -150, -100, -300), fingers=OPEN, trigger=safe(-34, 19), **gone)),
        ("fresh", pose((-10, -42, 110, 10, 20, 41), trigger=work, **carried(-62, -34, -64, 26, 0, -8, out=130))),
        ("align", pose((-10, -42, 111, 8, 21, 43), trigger=work, **carried(out=112))),
        ("insert", pose((-10, -42, 115, 8, 21, 42), left=(LOW[0] + DOWN * 52, LOW[1]), fingers=FEED, trigger=work, mag=52.)),
        ("push", pose((-10, -42, 118, 8, 21, 41), left=HEEL, fingers=dict(FLAT, index1=(10, 6), middle1=(8, 2), ring1=(10, -5)), trigger=work, mag=PROUD)),
        ("cock", pose((-8, -40, 105, 6, 21, 45), left=moved(HEEL, -46, -10, -96, roll=10), fingers=FLAT, trigger=work, mag=PROUD)),
        ("smack", pose((-10, -41, 109, 7, 21, 43), left=HEEL, fingers=FLAT, trigger=work, mag=PROUD)),
        ("drive", pose((2, -40, 126, 10, 20, 38), left=moved(HEEL, *(-DOWN * PROUD)), fingers=FLAT, trigger=work)),
        ("rebound", pose((0, -40, 118, 8, 20, 35), left=moved(HEEL, -88, -30, -36, yaw=6), fingers=dict(OPEN, palm=(-30, 6)), trigger=work)),
        ("over", pose((4, -40, 94, 4, 30, 24), left=moved(TOP, -26, -22, 6), fingers=dict(OPEN, palm=(-14, 20), thumb1=(6, 0, 5), thumb2=(18, 0), thumb3=(16, 0), ring1=(22, -4)), trigger=over)),
        ("pinch", pose((4, -38, 96, 4, 33, 21), left=TOP, fingers=CLAW, trigger=over)),
        ("pull", pose((4, -47, 96, 6, 33, 21), left=moved(TOP, 0, -5), fingers=CLAW, trigger=over, back=m9.LOCKED + 5)),
        ("slam", pose((8, -28, 86, -4, 28, 18), left=moved(TOP, -8, -38, 22), fingers=dict(CLAW, thumb1=(2, -4, 4), thumb2=(15, 0), thumb3=(14, 0), index1=(26, 12), middle1=(28, 2), ring1=(30, -4), pinky1=(20, -12), pinky2=(20, 0), pinky3=(10, 0)), trigger=over, **shut)),
        ("off", pose((6, -26, 72, 2, 20, 16), left=moved(TOP, -98, -36, -26, yaw=16), fingers=dict(OPEN, palm=(-14, 16)), trigger=safe(-24, 18), **shut)),
        ("return", pose((2, -16, 40, 3, 8, 9), left=moved(LEFT, -66, -22, -4, yaw=12), fingers=OPEN, trigger=safe(-31, 12), **shut)),
        ("wrap", pose((0, -3, 7, 1, 1, 2), left=moved(LEFT, -13, -3, -4), fingers=dict(OPEN, index1=(46, 8), middle1=(46, 3), ring1=(45, 0), pinky1=(46, -8)), trigger=safe(-34, 7), **shut)),
        ("ready", pose((0, 0, 0, 0, 0, 0), trigger=HIGH, **shut)),
    ]


# Frame numbers on the 1.68 second clock.
KEYS = (0, 2, 3, 6, 7, 9, 10, 11, 13, 14, 15, 16, 18, 19, 20, 21, 22, 24, 26, 27)
FREE, STEP = 105., .060  # millimeters of the well that guide the empty magazine, and seconds a frame


def fallen(t, bodies):
    """The empty magazine t seconds after its release: guided by the well at first, then falling and tumbling in the open."""
    drop = 300 * t + 4905 * t * t
    if drop <= FREE:
        return drop + 3
    # It leaves the well with its speed, wherever the pistol goes then.
    out = (math.sqrt(300 ** 2 + 4 * 4905 * FREE) - 300) / 9810
    a, b = bodies(out), bodies(t)
    s = t - out
    left = Matrix.Translation(a.translation / MM) @ a.to_quaternion().to_matrix().to_4x4() @ Matrix.Translation(DOWN * (FREE + 3))
    way = a.to_3x3() @ DOWN * (300 + 9810 * out)
    gone = Matrix.Translation(way * s - Vector((0, 0, 4905 * s * s))) @ left @ Matrix.Translation(BASE) @ Matrix.Rotation(math.radians(130 * s), 4, "X") @ Matrix.Translation(-BASE)
    return (Matrix.Translation(b.translation / MM) @ b.to_quaternion().to_matrix().to_4x4()).inverted() @ gone


def falling(i, poses):
    """Where the empty magazine is at frame i, as the pistol moves on without it."""
    def body(t):
        f = KEYS[2] + t / STEP
        j = min(max(k for k, key in enumerate(KEYS) if key <= f), len(KEYS) - 2)
        return scene.mix(poses[j]["body"], poses[j + 1]["body"], (f - KEYS[j]) / (KEYS[j + 1] - KEYS[j]))
    return fallen((i - KEYS[2]) * STEP, body)


def stills():
    """(name, pose) in order."""
    out = keyed()
    out[3][1]["mag"] = falling(KEYS[3], [p for _, p in out])
    return out


def transition(i):
    """Pose the rig between stills. The empty magazine falls by itself, and the fresh one rides in the left hand."""
    names, poses = zip(*stills())
    at = dict(zip(names, KEYS))
    steady = [{**p, "mag": 0.} for p in poses]
    out = scene.between(steady, KEYS, i, {})
    if at["press"] < i < at["fresh"]:
        out["mag"] = falling(i, poses)
    elif i in KEYS:
        out["mag"] = poses[KEYS.index(i)]["mag"]
    elif at["fresh"] < i < at["align"]:
        out["mag"] = "hand"
    elif at["push"] < i < at["cock"]:
        out["mag"] = PROUD
    out["rounds"] = i >= at["fresh"]
    return out
