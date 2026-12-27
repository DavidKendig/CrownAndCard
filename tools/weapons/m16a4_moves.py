# SPDX-License-Identifier: AGPL-3.0-or-later
"""The M16A4 in the guest's hands: how it is held, fired and reloaded.

The reload runs through seventeen key poses: empty rifle, magazine out, magazine in, and an open palm smacked on the
bolt catch. render.py draws each one as an HD still, and transition fills in the frames between them.
"""
import math

import bpy
from mathutils import Matrix, Vector

import look
import m16a4
import scene
from guns import GUNS
from hands import frame
from kit import MM
from m16a4 import AXIS, Y, slide
from scene import carry

GUN = GUNS["m16a4"]
build = m16a4.build
MUZZLE = (0, Y(1836), 0)
SIDE = dict(center=(.2094, -.036), wide=1.06)  # the camera of the rack menu's picture: y and z, and its width, in meters

# Finger shapes: (curl, spread) for each joint, in degrees. The grips were fitted so the leather just meets the rifle.
GRIP = dict(palm=(-46, 24), thumb1=(55, -12), thumb2=(-12, 0), thumb3=(-10, 0),
            index1=(58, 7), index2=(-5, 0), index3=(48, 0),
            middle1=(78, 8), middle2=(8, 0), middle3=(72, 0),
            ring1=(83, 8), ring2=(4, 0), ring3=(74, 0),
            pinky1=(100, 10), pinky2=(0, 0), pinky3=(56, 0))
SAFE = dict(GRIP, index1=(46, 4), index2=(-4, 0), index3=(0, 0))  # finger off the trigger
CLEAR = dict(SAFE, thumb1=(64, -8), thumb2=(2, 0), thumb3=(40, 0))  # thumb down the grip, out of the left palm's way
HOLD = dict(palm=(0, 0), thumb1=(15, -8), thumb2=(10, 0), thumb3=(16, 0),
            index1=(26, -2), index2=(52, 0), index3=(30, 0),
            middle1=(30, 0), middle2=(54, 0), middle3=(32, 0),
            ring1=(32, 0), ring2=(54, 0), ring3=(32, 0),
            pinky1=(34, 4), pinky2=(50, 0), pinky3=(30, 0))
OPEN = dict(palm=(0, 0), thumb1=(4, 6), thumb2=(6, 0), thumb3=(6, 0),
            index1=(12, 3), index2=(18, 0), index3=(12, 0),
            middle1=(14, 0), middle2=(20, 0), middle3=(12, 0),
            ring1=(17, -2), ring2=(22, 0), ring3=(12, 0),
            pinky1=(20, -5), pinky2=(22, 0), pinky3=(12, 0))
CLUTCH = dict(palm=(-14, 0), thumb1=(-20, -16), thumb2=(-4, 0), thumb3=(4, 0),
              index1=(78, 0), index2=(81, 0), index3=(26, 0),
              middle1=(86, 0), middle2=(73, 0), middle3=(22, 0),
              ring1=(86, 0), ring2=(71, 0), ring3=(22, 0),
              pinky1=(86, 4), pinky2=(74, 0), pinky3=(20, 0))
FLAT = dict(palm=(-46, 6), thumb1=(-20, 2), thumb2=(-6, 0), thumb3=(4, 0),
            index1=(-3, 12), index2=(2, 0), index3=(2, 0),
            middle1=(-3, 3), middle2=(5, 0), middle3=(4, 0),
            ring1=(0, -7), ring2=(4, 0), ring3=(4, 0),
            pinky1=(4, -17), pinky2=(2, 0), pinky3=(2, 0))
SPLAY = dict(FLAT, palm=(-16, 0), thumb1=(-16, 26), thumb2=(-6, 0), thumb3=(-8, 0),
             index1=(-2, 13), index2=(4, 0), index3=(2, 0),
             middle1=(-3, 3), middle2=(4, 0), middle3=(2, 0),
             ring1=(-2, -8), ring2=(5, 0), ring3=(2, 0),
             pinky1=(0, -20), pinky2=(6, 0), pinky3=(3, 0))
LOOSE = dict(SPLAY, palm=(-30, 0), index1=(4, 11), index2=(9, 0), middle1=(4, 3), middle2=(10, 0),
             ring1=(6, -7), ring2=(11, 0), pinky1=(8, -16), pinky2=(12, 0))

# Where each palm sits on the rifle, in its millimeters, the way its fingers point, and the way it faces.
RIGHT = frame((14.8, -5.4, -62), (.694, .720, .016), (-.704, .683, -.195))
GUARD = frame((-15, 322, -37), (.74, .52, .24), (.16, -.10, 1.))
NEAR = frame((-62, 250, -105), (.42, .82, .30), (.80, -.10, .60))
MAG = frame((-20.8, 167.8, -118.1), (.176, .931, .320), (.984, -.166, -.057))
# The palm on the bolt catch, and on its way there and back.
CATCH = frame((-26.5, 112, 6), (.02, .43, .90), (1, -.03, 0))
COCKED = frame((-128, 150, -76), (-.34, .46, .82), (.42, .90, .05))
SWUNG = frame((-76, 122, -34), (-.18, .54, .82), (.88, .47, 0))


def spent(M):
    return m16a4.cartridge(M, (0, -22, 0), bullet=False)[0]


class Stage(scene.Stage):
    def __init__(self):
        super().__init__("M16A4 rig")

    def show(self, body=None, left=GUARD, fingers=HOLD, trigger=GRIP, bolt=0., mag=((0, 0, 0), 0.), press=0., case=None, lit=0., catch=0., cover=172., rounds=True, latch=0.):
        body = body or carry()
        self.seat(body, RIGHT, trigger, left, fingers)
        slide(self.gun, "bolt", (0, -bolt, 0))
        slide(self.gun, "magazine", mag[0], "X", mag[1])
        slide(self.gun, "trigger", axis="X", degrees=-14 * press)
        slide(self.gun, "selector", axis="X", degrees=90)  # up: SEMI
        slide(self.gun, "dust_cover", axis="Y", degrees=cover)
        slide(self.gun, "mag_release", (-1.6 * catch, 0, 0))
        slide(self.gun, "bolt_catch", axis="Y", degrees=-9 * latch)  # its paddle stands out while it holds the bolt
        for o in self.gun.children:
            if o.name.startswith(("Case", "Bullet", "Follower")):
                o.hide_render = o.hide_viewport = rounds == o.name.startswith("Follower")
        self.eject(body, case)
        self.flare(body, (-26, Y(1850), 34), lit)
        bpy.context.view_layer.update()

    def ready(self):
        self.show()

    def side(self):
        """Lying flat for its portrait, with the dust cover shut."""
        self.show(Matrix(), cover=0.)

    def fire(self, i):
        """Four frames: the flash with the bolt unlocking, the bolt at the rear, the bolt going home, and settling."""
        push, rise, bolt, case, lit = (
            (6, .35, 34, ((30, Y(850), 40), 10), 34.),
            (15, 1.25, 92, ((62, Y(860), 126), 130), 0.),
            (9, .8, 38, ((118, Y(905), 172), 250), 0.),
            (3, .25, 0, ((196, Y(930), 178), 400), 0.))[i]
        self.show(carry((0, -push, push * .12), pitch=rise, roll=-rise * .5), bolt=bolt, case=case, lit=lit, press=1.)


def held(x=0, y=0, z=0, tilt=0):
    """The left hand on a magazine moved by x, y, z millimeters and tilted by degrees."""
    turned = Matrix.Rotation(math.radians(tilt), 3, "X").to_quaternion() @ MAG[1]
    return dict(left=(MAG[0] + Vector((x, y, z)), turned), fingers=CLUTCH, mag=((x, y, z), tilt))


def pose(body, left=GUARD, fingers=HOLD, trigger=SAFE, locked=True, **more):
    """locked holds the bolt at the rear, as it stays after the last round."""
    return dict(body=carry(body[:3], *body[3:]), left=left, fingers=fingers, trigger=trigger, bolt=88. if locked else 0., latch=1. if locked else 0., **more)


def stills():
    """(name, pose) in order. Body is x, y, z in millimeters, then pitch, yaw and roll in degrees."""
    return [
        ("empty", pose((0, 0, 0, 0, 0, 0), trigger=GRIP, rounds=False)),
        ("lift", pose((-6, 16, 46, 7, 3, 20), frame((-72, 226, -112), (.36, .84, .32), (.86, -.05, .45)), OPEN, rounds=False)),
        ("grab", pose((-10, 24, 68, 10, 5, 33), rounds=False, catch=1., **held())),
        ("pull", pose((-10, 22, 74, 12, 5, 34), rounds=False, catch=1., **held(-8, 10, -95, -5))),
        ("away", pose((-8, 20, 70, 11, 5, 36), rounds=False, **held(-74, -20, -252, -16))),
        ("fresh", pose((-6, 20, 66, 10, 6, 36), **held(-92, 14, -120, -24))),
        ("align", pose((-6, 24, 66, 11, 6, 34), **held(-3, 10, -70, -4))),
        ("seat", pose((-8, 24, 79, 11.5, 7, 32), **held())),
        ("release", pose((4, 23, 66, 10, 11, 31), frame((-84, 146, -104), (-.10, .78, .62), (.90, .42, .10)), dict(OPEN, palm=(-14, 0)))),
        ("cock", pose((16, 22, 52, 9, 18, 32), COCKED, SPLAY, CLEAR)),
        ("swing", pose((14, 22, 52, 9, 18, 33), SWUNG, dict(FLAT, palm=(-36, 2), thumb1=(-18, 12)), CLEAR)),
        ("smack", pose((12, 22, 51, 9, 19, 32), CATCH, FLAT, CLEAR)),
        ("drive", pose((34, 25, 46, 8, 17, 36), CATCH, FLAT, CLEAR, locked=False)),
        ("rebound", pose((18, 22, 52, 9, 16, 32), frame((-62, 122, -24), (-.14, .56, .82), (.92, .40, 0)), dict(LOOSE, thumb1=(-18, 10)), CLEAR, locked=False)),
        ("lower", pose((8, 18, 48, 8, 11, 26), frame((-92, 176, -84), (.02, .80, .60), (.96, .10, .22)), dict(LOOSE, palm=(-14, 0)), locked=False)),
        ("return", pose((-2, 14, 40, 6, 6, 18), NEAR, OPEN, locked=False)),
        ("ready", pose((0, 0, 0, 0, 0, 0), trigger=GRIP, locked=False)),
    ]


# Frame numbers on the 1.92 second clock. Allow time to find the magazine
# and get back on target, but keep the palm strike and recoil one beat apart.
KEYS = (0, 2, 5, 7, 9, 12, 14, 16, 18, 20, 21, 22, 23, 24, 26, 28, 31)


def transition(i):
    """Pose the rig between stills. Exchange magazines only when below the view."""
    out = scene.between([p for _, p in stills()], KEYS, i, dict(catch=0., rounds=True, mag=((0, 0, 0), 0)))
    if i not in KEYS:
        out["rounds"] = i > KEYS[4]
    return out


def aim(stage):
    """The eye behind the optic. The glass comes out, and sprites.py clears the opening. Returns what to hide."""
    s = bpy.context.scene
    s.render.resolution_x, s.render.resolution_y = 432 * 3, 360 * 3
    cam = look.camera(Vector((0, -64, AXIS)) * MM, Vector((0, 100, AXIS)) * MM)
    cam.data.sensor_fit, cam.data.sensor_width = "HORIZONTAL", 36
    cam.data.lens = 112 * (64 - 18) / 13.6 * 36 / 432
    cam.data.dof.use_dof, cam.data.dof.focus_distance, cam.data.dof.aperture_fstop = True, .052, 20.
    return "Eye lens", "Front lens", "Front cell"
