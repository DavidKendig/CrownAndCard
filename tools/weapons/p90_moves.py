# SPDX-License-Identifier: AGPL-3.0-or-later
"""The P90 in the guest's hands: how it is held, fired and reloaded."""
import math

import bpy
from mathutils import Matrix, Vector

import p90
import scene
from guns import GUNS
from hands import frame
from kit import MM
from m16a4 import slide
from m16a4_moves import FLAT, OPEN
from p90 import AXIS
from scene import carry

GUN = GUNS["p90"]
build = p90.build
MUZZLE = (0, 208, 0)
SIDE = dict(center=(-.042, 0), wide=.54, tall=780)
VIEW = dict(where=(-185, -350, 205), at=(126, 800, -36), roll=-6., focal=550.)  # high and far to the left, to look down on the magazine
AIM = dict(where=(0, -200, AXIS), at=(0, 300, AXIS), roll=0, focal=1330.)  # the window is 93 pixels wide
GLASS = ("Eye lens", "Front lens")
MOCKUP = dict(eye=(.74, .54, .31), at=(0, -.036, -.008), lens=64), dict(eye=(-.62, .50, .27), at=(0, .066, -.014), lens=59)

# Finger shapes: (curl, spread) for each joint, in degrees, fitted so that the leather just meets the weapon.
GRIP = dict(palm=(-14, 24), thumb1=(68, -5), thumb2=(-10, 0), thumb3=(36, 0),
            index1=(18, -9), index2=(12, 0), index3=(53, 0),
            middle1=(50, 14), middle2=(41, 0), middle3=(48, 0),
            ring1=(65, 12), ring2=(31, 0), ring3=(40, 0),
            pinky1=(86, 14), pinky2=(12, 0), pinky3=(40, 0))
SAFE = dict(GRIP, index1=(.5, -20), index2=(0, 0), index3=(0, 0))  # finger off the trigger, along the frame
HOLD = dict(palm=(3, 22), thumb1=(-8, 14), thumb2=(-9, 0), thumb3=(-14, 0),
            index1=(53, -4), index2=(48, 0), index3=(59, 0),
            middle1=(62, -7), middle2=(46, 0), middle3=(32, 0),
            ring1=(82, -5), ring2=(16, 0), ring3=(36, 0),
            pinky1=(98, 0), pinky2=(9, 0), pinky3=(10, 0))
CLUTCH = dict(palm=(30, 8), thumb1=(-12, -2), thumb2=(56, 0), thumb3=(56, 0),
              index1=(17, 11), index2=(43, 0), index3=(21, 0),
              middle1=(6, 3), middle2=(60, 0), middle3=(17, 0),
              ring1=(15, -5), ring2=(24, 0), ring3=(42, 0),
              pinky1=(11, -17), pinky2=(22, 0), pinky3=(43, 0))
SLAP = dict(FLAT, palm=(20, 6), thumb1=(-12, 4), thumb2=(-4, 0), thumb3=(-3, 0),
            index1=(-6, 4), index2=(3, 0), index3=(3, 0), middle1=(-4, -2), middle2=(6, 0), middle3=(6, 0),
            ring1=(0, -8), ring2=(8, 0), ring3=(8, 0), pinky1=(4, -15), pinky2=(9, 0), pinky3=(8, 0))
HOOK = dict(palm=(-4, 25), thumb1=(-24, 18), thumb2=(40, 0), thumb3=(4, 0),
            index1=(23, 9), index2=(67, 0), index3=(34, 0),
            middle1=(22, -4), middle2=(84, 0), middle3=(8, 0),
            ring1=(42, 0), ring2=(75, 0), ring3=(12, 0),
            pinky1=(50, -4), pinky2=(75, 0), pinky3=(22, 0))
LOOSE = dict(HOOK, thumb1=(-20, 20), thumb2=(20, 0), index1=(16, 6), index2=(34, 0), index3=(16, 0), middle1=(20, 0), middle2=(38, 0), middle3=(18, 0),
             ring1=(26, -3), ring2=(40, 0), ring3=(18, 0), pinky1=(30, -8), pinky2=(40, 0), pinky3=(18, 0))
# The right palm on the thumbhole grip, with its thumb through the hole. The left palm on the front guard, with its fingers
# around the front, behind the hand stop.
RIGHT = frame((33, -36, -58), (.02, .92, -.38), (-1, .04, -.10))
GUARD = frame((-34, 101.5, -84.4), (.579, .810, -.091), (.816, -.575, .064))
HANDLE = frame((-92.2, 135, -20.2), (.412, .833, .371), (.901, -.313, -.299))  # two fingertips in front of the left charging handle
# These two ride on the magazine, and are given as if it were in its place.
PINCH = frame((-59.5, -92.9, 68), (.984, .102, .144), (.147, -.028, -.989))  # over its rear end, a thumb and two fingers on the latch
PALM = frame((-26.9, -84.5, 48.1), (.983, .064, .174), (.173, .026, -.985))  # flat on its rear end

HOOKS = Vector((0, 135, 20))  # what the magazine turns on
PROUD = -2.6  # degrees that its rear end stands up before the palm drives it home


def spent(M):
    return p90.cartridge(M, (0, -14, 0), bullet=False)[0]


def turn(pitch=0, yaw=0, roll=0):
    return Matrix.Rotation(math.radians(yaw), 4, "Z") @ Matrix.Rotation(math.radians(pitch), 4, "X") @ Matrix.Rotation(math.radians(roll), 4, "Y")


def seated(y=0, z=0, tilt=0):
    """The magazine's place on its way in or out: tilted around its hooks, then moved."""
    return Matrix.Translation(HOOKS + Vector((0, y, z))) @ turn(tilt) @ Matrix.Translation(-HOOKS)


def free(x, y, z, pitch, yaw, roll):
    """The magazine's place while the hand carries it: turned around its rear end, then moved."""
    c = Vector((0, -90, 30))
    return Matrix.Translation(c + Vector((x, y, z))) @ turn(pitch, yaw, roll) @ Matrix.Translation(-c)


def moved(where, x=0, y=0, z=0, pitch=0, yaw=0, roll=0):
    """A palm's frame, turned on the spot and shifted."""
    return where[0] + Vector((x, y, z)), turn(pitch, yaw, roll).to_quaternion() @ where[1]


def riding(where, mag):
    return mag @ where[0], mag.to_quaternion() @ where[1]


class Stage(scene.Stage):
    def __init__(self):
        super().__init__("P90 rig")

    def show(self, body=None, left=GUARD, fingers=HOLD, trigger=GRIP, ride=False, bolt=0., mag=Matrix(), press=0., handle=0., latch=0., feed=0., case=None, lit=0., rounds=True):
        """mag is the magazine's place, in millimeters. ride: the left palm is given on the resting magazine and moves with it."""
        body = body or carry()
        self.seat(body, RIGHT, trigger, riding(left, mag) if ride else left, fingers)
        slide(self.gun, "bolt", (0, -bolt, 0))
        slide(self.gun, "charging_handle", (0, -handle, 0))
        slide(self.gun, "trigger", (0, -6 * press, 0))
        slide(self.gun, "latch", (0, -8 * latch, 0))
        slide(self.gun, "rounds", (0, -feed, 0))
        p = self.gun.pose.bones["magazine"]
        rest = p.bone.matrix_local
        p.matrix_basis = rest.inverted() @ Matrix.LocRotScale(mag.translation * MM, mag.to_quaternion(), None) @ rest
        p90.load(self.gun, rounds)
        self.eject(body, case)
        self.flare(body, (-46, 236, 8), lit)
        bpy.context.view_layer.update()

    def aimed(self):
        """The magazine would mirror the lamps ahead when the eye looks along it, so those are dimmed. Returns the hold."""
        for name, power in (("Overhead", 7.), ("Edge", 1.5)):
            if name in bpy.data.objects:
                bpy.data.objects[name].data.energy = power
        return dict(body=carry())

    def ready(self, aim=False):
        self.show(**self.aimed() if aim else {})

    def side(self):
        """Lying flat for its portrait. The ring is made anew for every pose, so it has to be hidden here."""
        self.show(Matrix())
        for o in self.right.children:
            if o.name.startswith("Signet"):
                o.hide_render = True

    def empty(self, aim=False):
        self.show(**self.aimed() if aim else {}, rounds=False)

    def fire(self, i, aim=False):
        """Four frames: the flash, the bolt back with the case falling out below, the bolt going home, and settling.

        At 900 rounds a minute the first two alternate every 33 milliseconds, so they differ little."""
        push, lift, rise, bolt, feed, case, lit = (
            (3, .3, .15, 6, 0., None, .15),
            (7, 1., .45, 45, 2.5, ((0, -122, -118), 60), 0.),
            (4, .6, .25, 14, 1., ((3, -128, -190), 200), 0.),
            (1, .2, .1, 0, 0., ((6, -134, -290), 330), 0.))[i]
        if aim:
            self.aimed()
            lift, rise, lit = lift * .6, rise * .6, lit * 13  # from behind, only the insides catch the light
        self.show(carry((0, -push, lift), pitch=rise, roll=-rise * .5), bolt=bolt, feed=feed, case=case, lit=lit, press=1.)


REST = dict(left=GUARD, fingers=HOLD, trigger=SAFE, ride=False, bolt=0., mag=Matrix(), handle=0., latch=0., rounds=True)


def pose(body, **more):
    """Body is x, y, z in millimeters, then pitch, yaw and roll in degrees."""
    return {**REST, "body": carry(body[:3], *body[3:]), **more}


def wrist(shape, curl, spread):
    return dict(shape, palm=(curl, spread))


def moments():
    """(frame, name, pose) on the 2.08 second clock. Those without a name are only passed through."""
    gone = dict(rounds=False)
    grab = dict(left=PINCH, fingers=CLUTCH, ride=True)
    flat = dict(left=PALM, fingers=SLAP, ride=True)
    return [
        (0, "empty", pose((0, 0, 0, 0, 0, 0), trigger=GRIP, **gone)),
        (1, "", pose((-10, 36, 20, 7, 6, 5), left=frame((-134, 34, -28), (.66, .68, .30), (.74, -.26, -.50)), fingers=wrist(OPEN, 14, 12), **gone)),
        (2, "lift", pose((-22, 80, 40, 14, 13, 10), left=frame((-112, -34, 58), (.84, .14, .50), (.50, .10, -.86)), fingers=wrist(OPEN, 18, 0), **gone)),
        (3, "", pose((-34, 118, 54, 20, 20, 15), left=moved(PINCH, -16, 6, 30, roll=-8), fingers=dict(CLUTCH, palm=(26, 4), thumb1=(-14, 6), thumb2=(34, 0), thumb3=(30, 0), index1=(12, 10), index2=(30, 0), middle2=(42, 0), ring3=(26, 0)), **gone)),
        (4, "squeeze", pose((-44, 150, 66, 24, 25, 19), latch=1., **grab, **gone)),
        (5, "tip", pose((-44, 146, 74, 27, 25, 18), latch=1., mag=seated(tilt=-7), **grab, **gone)),
        (7, "draw", pose((-42, 140, 66, 28, 22, 16), mag=seated(-118, 6, -7), **grab, **gone)),
        (8, "", pose((-42, 146, 62, 26, 20, 13), mag=free(-22, -158, 34, -6, -4, -6), **grab, **gone)),
        (9, "off", pose((-42, 150, 62, 25, 19, 10), mag=free(-96, -178, 0, 4, -12, -18), left=PINCH, fingers=wrist(CLUTCH, 28, -10), ride=True, **gone)),
        (10, "", pose((-43, 152, 64, 25, 18, 8), mag=free(-128, -236, -104, 8, -24, -24), left=PINCH, fingers=wrist(CLUTCH, 24, -16), ride=True, **gone)),
        (11, "bare", pose((-44, 154, 66, 25, 18, 6), mag=free(-250, -160, -310, 24, -26, -24), left=PINCH, fingers=wrist(CLUTCH, 16, -20), ride=True)),
        (13, "fresh", pose((-44, 154, 64, 23, 20, 9), mag=free(-146, -112, -30, 27, -27, -16), left=PINCH, fingers=wrist(CLUTCH, 8, -16), ride=True)),
        (14, "", pose((-44, 152, 62, 23, 21, 11), mag=free(-76, -128, 4, 10, -14, -8), left=PINCH, fingers=wrist(CLUTCH, 22, -6), ride=True)),
        (15, "feed", pose((-44, 150, 60, 23, 22, 14), mag=seated(-122, 8, -8), **grab)),
        (16, "seat", pose((-44, 158, 60, 21, 22, 15), mag=seated(tilt=-7), **grab)),
        (17, "lower", pose((-44, 152, 54, 18, 22, 15), mag=seated(tilt=PROUD), **grab)),
        (19, "raise", pose((-42, 150, 56, 18, 21, 16), mag=seated(tilt=PROUD), left=moved(PALM, -18, 8, 84, roll=-14), fingers=wrist(SLAP, 5, 2), ride=True)),
        (20, "smack", pose((-42, 150, 54, 17, 21, 16), mag=seated(tilt=PROUD), **flat)),
        (21, "drive", pose((-40, 146, 24, 8, 21, 13), left=PALM, fingers=wrist(SLAP, 14, 6), ride=True)),
        (22, "rebound", pose((-38, 140, 56, 15, 20, 12), left=moved(PALM, -26, 14, 60, roll=-10), fingers=wrist(SLAP, 14, 4), ride=True)),
        (23, "", pose((-32, 134, 60, 15, 24, 14), left=frame((-126, 40, 62), (.66, .60, .45), (.72, -.30, -.62)), fingers=wrist(LOOSE, 4, 18))),
        (24, "hook", pose((-28, 124, 56, 12, 28, 18), left=HANDLE, fingers=HOOK)),
        (26, "rack", pose((-26, 112, 60, 17, 29, 21), left=moved(HANDLE, 0, -60), fingers=HOOK, handle=60., bolt=45.)),
        (27, "snap", pose((-24, 112, 46, 9, 22, 14), left=moved(HANDLE, -27, -102, -8), fingers=LOOSE)),
        (28, "", pose((-18, 82, 32, 7, 11, 9), left=frame((-124, 66, -72), (.46, .84, .22), (.86, -.48, -.10)), fingers=wrist(OPEN, -6, 22))),
        (29, "return", pose((-10, 50, 20, 5, 7, 5), left=moved(GUARD, -40, -12, -20), fingers=wrist(OPEN, -5, 22))),
        (31, "ready", pose((0, 0, 0, 0, 0, 0), trigger=GRIP)),
    ]


def stills():
    """(name, pose) in order."""
    return [(name, p) for _, name, p in moments() if name]


KEYS = tuple(at for at, name, _ in moments() if name)


def transition(i):
    """Pose the rig at any frame. The magazines are exchanged while the hand is out of view."""
    all_ = moments()
    keys, poses = [at for at, *_ in all_], [p for *_, p in all_]
    j = next(n for n, at in enumerate(keys) if at >= i)
    if i not in keys and not (poses[j - 1]["ride"] and poses[j]["ride"]):
        for p in poses[j - 1:j + 1]:
            if p["ride"]:
                p.update(left=riding(p["left"], p["mag"]), ride=False)
    out = scene.between(poses, keys, i, {})
    if i < 4:
        out["latch"] = 0.
    return out
