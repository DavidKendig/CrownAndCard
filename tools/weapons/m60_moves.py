# SPDX-License-Identifier: AGPL-3.0-or-later
"""The M60 in the guest's hands: how it is held, fired and loaded with a fresh belt."""
import math

import bpy
from mathutils import Matrix, Vector

import m60
import scene
from guns import GUNS
from hands import frame
from kit import MM
from m16a4_moves import FLAT, GRIP, HOLD, OPEN, SAFE
from m60 import AT_REST, HINGE, slide
from scene import carry

GUN = GUNS["m60"]
MUZZLE = (0, m60.Y(207), 0)
SIDE = dict(center=(.2400, -.025), wide=1.13, tall=520)  # the rack menu's picture: y and z and its width in meters, and its height in pixels
VIEW = dict(where=(-120, -330, 170), at=(-30, 800, 60))
# The resting hold: x, y, z in millimeters, then pitch, yaw and roll. It is high and leans to the right, so that the belt
# and the bandoleer show above the screen's lower edge.
HELD = (0, -30, 28, -1.2, 0, 16)
AIM = dict(where=(0, -330, 85.1), at=(0, 678, 82.8), roll=0, focal=820.)  # the blade's tip on the crosshair, level with the notch
GLASS = ()
MOCKUP = dict(eye=(1.20, 1.10, .38), at=(0, .285, -.02), lens=46), dict(eye=(-.86, .84, .33), at=(0, .26, -.03))  # the gun is longer than the rifle these pictures were set up for
DOWN = 105.  # the carrying handle lies on the right
FIRED = 2  # the first tracer hides under the cover and the next in the bandoleer, so the belt can loop while it fires

# Finger shapes, as in m16a4_moves. The forearm is wider than a rifle's: the fingers reach flat under it, then bend up its side.
WIDE = dict(HOLD, palm=(-6, 23), thumb1=(23.7, -18.3), thumb2=(-8, 0), thumb3=(-5.5, 0), index1=(-3, -2), index2=(6, 0), index3=(33, 0), middle1=(13, 0), middle2=(50, 0), middle3=(16, 0),
            ring1=(20, 0), ring2=(56, 0), ring3=(10, 0), pinky1=(28, 4), pinky2=(56, 0), pinky3=(12, 0))
PINCH = dict(OPEN, palm=(40, -5), thumb1=(14, -14), thumb2=(30, 0), thumb3=(24, 0), index1=(42, 3), index2=(60, 0), index3=(6, 0), middle1=(66, 0), middle2=(8, 0), middle3=(4, 0),
             ring1=(68, -2), ring2=(8, 0), ring3=(4, 0), pinky1=(70, -5), pinky2=(12, 0), pinky3=(6, 0))
CLASP = dict(OPEN, palm=(-50, 7), thumb1=(-.6, -30), thumb2=(50, 0), thumb3=(26, 0), index1=(16, 3), index2=(52, 0), index3=(40, 0), middle1=(20, 0), middle2=(60, 0), middle3=(34, 0),
             ring1=(36, -2), ring2=(68, 0), ring3=(6, 0), pinky1=(50, -5), pinky2=(76, 0), pinky3=(6, 0))
OFFER = dict(OPEN, palm=(-28, -25), thumb1=(2, -8), thumb2=(52, 0), thumb3=(44, 0), index1=(20, 3), index2=(45, 0), index3=(34, 0), middle1=(18, 0), middle2=(45, 0), middle3=(36, 0),
             ring1=(12, -2), ring2=(42, 0), ring3=(36, 0), pinky1=(8, -5), pinky2=(48, 0), pinky3=(38, 0))
HOOK = dict(OPEN, palm=(-30, 23), thumb1=(-14, -3), thumb2=(34, 0), thumb3=(10, 0), index1=(69, 3), index2=(3, 0), index3=(24, 0), middle1=(66, 0), middle2=(8, 0), middle3=(44, 0),
            ring1=(28, -2), ring2=(62, 0), ring3=(4, 0), pinky1=(51, -5), pinky2=(16, 0), pinky3=(20, 0))
PALM = dict(FLAT, palm=(30, 7), thumb1=(-14, 14), thumb2=(4, 0), thumb3=(4, 0), index1=(6, 10), index2=(12, 0), index3=(10, 0), middle1=(8, 3), middle2=(13, 0), middle3=(10, 0),
            ring1=(8, -5), ring2=(14, 0), ring3=(10, 0), pinky1=(2, -13), pinky2=(14, 0), pinky3=(10, 0))
CLAW = dict(OPEN, palm=(50, -1), thumb1=(19, 23), thumb2=(50, 0), thumb3=(10, 0), index1=(66, 3), index2=(98, 0), index3=(54, 0), middle1=(69, 0), middle2=(102, 0), middle3=(60, 0),
            ring1=(63, -2), ring2=(102, 0), ring3=(45, 0), pinky1=(75, -5), pinky2=(102, 0), pinky3=(60, 0))

# Where each palm sits on the gun, in its millimeters, the way its fingers point, and the way it faces.
RIGHT = frame((18.4, -28, -92), (.694, .720, .016), (-.704, .683, -.195))
GUARD = frame((-15.4, 257.4, -72.3), (.806, .582, .110), (-.046, -.124, .991))
HANDLE = frame((66.9, 64.9, -11), (-.041, .969, -.245), (-.023, -.246, -.969))
BAG = frame((-88.5, 42, -71), (.031, .899, .437), (.999, -.038, .006))  # around the empty bandoleer
LAY = frame((-88, 22, 6), (.26, .96, .08), (.04, -.08, 1.))  # under the belt, just off the tray's left edge
# These three ride on the cover, and are given as if it were shut.
TAIL = frame((-5, -151.8, 41), (.959, -.207, -.194), (-.197, .007, -.980))
EDGE = frame((-48.2, -12, 19.9), (.349, .089, .933), (.935, .029, -.353))
LID = frame((-9.8, 10.3, 56.6), (.855, .516, -.050), (-.023, -.059, -.998))


def build():
    arm, M = m60.build()
    # One loose link flies with every case.
    o = m60.link(M, "Spent link")
    o.hide_render = o.hide_viewport = True
    return arm, M


def spent(M):
    return m60.cartridge(M, (0, -25, 0), bullet=False)


def on_cover(where, degrees):
    """A palm's frame on the shut cover, after the cover has turned open by degrees."""
    q = Matrix.Rotation(math.radians(-degrees), 3, "X")
    c = Vector((0, *HINGE))
    return q @ (where[0] - c) + c, q.to_quaternion() @ where[1]


def moved(where, x=0, y=0, z=0):
    return where[0] + Vector((x, y, z)), where[1]


def strung(left, hung):
    """The belt's path over an open left hand, from its loose end to the mouth of the bandoleer, which hung has shifted.

    It has as many points as AT_REST, so that show can blend one into the other."""
    grip, q = left
    up = q @ Vector((0, 1, 0))
    # The rounds stay parallel to the bore, so the belt crosses the palm at a slant.
    across = Vector((-1, 0, up.x / up.z)).normalized()
    top = [grip + Vector((0, 14, 0)) + across * a + up * h for a, h in ((-74, -10), (-61, 1), (-47, 9), (-31, 13.6), (-14, 14.8), (2, 14.8), (18, 13.8), (32, 9.6), (42, 0))]
    a, b = top[-1], Vector((-84, m60.BASE + m60.CENTER, -30)) + Vector(hung)
    out = a + across * 9 - Vector((0, 0, 26))
    # A slack curve hangs from the hand into the bag.
    sag = 14 + .10 * (b - a).length
    line = [out.lerp(b, t) - Vector((0, 0, sag * 4 * t * (1 - t))) for t in (0, .2, .4, .6, .8, 1)]
    return top + line + [b - Vector((0, 0, 40))]


class Stage(scene.Stage):
    def __init__(self):
        super().__init__("M60 rig")
        self.loose = bpy.data.objects["Spent link"]
        self.bag = [o for o in self.gun.children if o.parent_bone == "bandoleer"]
        # The flash would turn patches of the cloth brown.
        spared = bpy.data.collections.get("Out of the flash") or bpy.data.collections.new("Out of the flash")
        for o in bpy.data.objects:
            if (o in self.bag or "leeve" in o.name) and o.name not in spared.objects:
                spared.objects.link(o)
        if self.lamp:
            self.lamp.light_linking.receiver_collection = spared
            for o in spared.collection_objects:
                o.light_linking.link_state = "EXCLUDE"

    def show(self, body=None, left=GUARD, fingers=WIDE, trigger=GRIP, right=RIGHT, bolt=150., cocking=0., press=0., cover=0., latch=0., ride=False,
             load=1., phase=0., fired=FIRED, bag=((0, 0, 0), 0., 1.), case=None, chain=None, lit=0.):
        """ride: the left palm is given on the shut cover and turns with it.
        load: None is no belt, 0 a belt lying on the left hand, .5 its end in the tray, 1 the belt at rest.
        bag: the bandoleer's shift, its swing in degrees and how full it is. None leaves it off."""
        body = body or carry(HELD[:3], *HELD[3:])
        if ride:
            left = on_cover(left, cover)
        self.seat(body, right, trigger, left, fingers)
        slide(self.gun, "bolt", (0, -bolt, 0))
        slide(self.gun, "operating_rod", (0, -bolt, 0))
        slide(self.gun, "cocking_handle", (0, -cocking, 0))
        slide(self.gun, "trigger", axis="X", degrees=-14 * press)
        slide(self.gun, "cover", axis="X", degrees=-cover)
        slide(self.gun, "latch", axis="X", degrees=latch)
        slide(self.gun, "carrying_handle", axis="Y", degrees=DOWN)
        for o in self.bag:
            o.hide_render = o.hide_viewport = bag is None
        if bag:
            self.hang(*bag)
        path = AT_REST
        if load is None:
            path = None
        elif load < 1:
            held = strung(left, bag[0])
            tray = min(1, load * 2)
            path = [Vector(p) for p in AT_REST]
            path = [p.lerp(q, max(tray if i < 3 else 0, load * 2 - 1)) for i, (p, q) in enumerate(zip(held, path))]
        m60.belt(self.gun, path, phase, fired)
        self.eject(body, case)
        self.loose.hide_render = self.loose.hide_viewport = chain is None
        if chain is not None:
            brass, self.brass = self.brass, self.loose
            self.eject(body, chain)
            self.brass = brass
        self.flare(body, (-26, m60.Y(180), 34), lit)
        bpy.context.view_layer.update()

    def hang(self, shift, swing, full):
        """Moves the bandoleer off its hanger. An empty one lies flat against it."""
        p = self.gun.pose.bones["bandoleer"]
        rest, plate = p.bone.matrix_local, Vector((-52.4, 47, -12)) * MM
        m = Matrix.Translation(Vector(shift) * MM + plate) @ Matrix.Rotation(math.radians(swing), 4, "Y") @ Matrix.Diagonal((.42 + .58 * full, 1, 1, 1)) @ Matrix.Translation(-plate)
        p.matrix_basis = rest.inverted() @ m @ rest

    def aimed(self):
        """What a pose along the sights starts from. The cover and the stock would mirror the lamps ahead, so those are dimmed."""
        for name, power in (("Overhead", 6.), ("Edge", 1.5)):
            if name in bpy.data.objects:
                bpy.data.objects[name].data.energy = power
        return AIMED

    def ready(self, aim=False):
        self.show(**self.aimed() if aim else {})

    def side(self):
        """Lying flat for its portrait, unloaded, with the sight folded."""
        self.show(Matrix(), load=None, bag=None)
        slide(self.gun, "sight", axis="X", degrees=-90)

    def fire(self, i, aim=False):
        """Four frames: the flash as the bolt slams home, the bolt back with the case flying, the belt a round further, settling."""
        push, rise, bolt, phase, case, chain, lit = (
            (9, .25, 8, 0., None, None, 34.),
            (24, .75, 140, .6, ((66, 60, 46), 130), ((99, 47, 28), 60), 0.),
            (14, .50, 150, 1., ((130, 84, 88), 250), ((140, 34, 34), 170), 0.),
            (5, .20, 150, 1., ((214, 100, 84), 400), ((196, 22, 14), 290), 0.))[i]
        x, y, z, pitch, yaw, roll = (0,) * 6 if aim else HELD
        body = carry((x, y - push, z + push * .10), pitch + rise, yaw, roll - rise * .5)
        self.show(**(self.aimed() if aim else {}) | dict(body=body, bolt=bolt, phase=phase % 1, case=case, chain=chain, lit=lit, press=1.))

    def empty(self, aim=False):
        self.show(**self.aimed() if aim else {}, **BARE)


# Behind the sights, the fingers reach farther around the forearm and lie flatter, or the receiver would hide the whole hand.
AIMED = dict(body=carry(), left=moved(GUARD, 16, -30, 6),
             fingers=dict(WIDE, middle1=(20, 0), middle2=(40, 0), middle3=(14, 0), ring1=(26, 0), ring2=(48, 0), ring3=(14, 0), pinky1=(34, 4), pinky2=(46, 0), pinky3=(16, 0)))
LIMP = (0, 0, 0), 0., 0.  # an empty bandoleer on the hanger
BARE = dict(bolt=0., load=None, bag=LIMP)
REST = dict(left=GUARD, fingers=WIDE, right=RIGHT, trigger=SAFE, bolt=150., cocking=0., cover=0., latch=0., ride=False, load=1., bag=((0, 0, 0), 0., 1.))


def pose(body, **more):
    """Body is x, y, z in millimeters, then pitch, yaw and roll in degrees."""
    return {**REST, "body": carry(body[:3], *body[3:]), **more}


def moments():
    """(frame, name, pose) on the 3.6 second clock. Those without a name are only passed through."""
    dry = dict(load=None, bag=LIMP)
    steady, ahead = dict(WIDE, palm=(14, 23)), moved(GUARD, -6, 34)  # slides forward to make room for the right hand
    under = frame((-172, 12, -26), (.36, .86, .36), (.16, -.42, .90))
    return [
        (0, "empty", pose(HELD, trigger=GRIP, **BARE)),
        (2, "", pose((-18, 30, 22, 6, 3, -18), left=moved(GUARD, -3, 17), right=moved(HANDLE, 28, -22, 26), trigger=dict(OPEN, palm=(40, -5)), **BARE)),
        (4, "hook", pose((-34, 64, 28, 8, 4, -32), left=ahead, fingers=steady, right=HANDLE, trigger=CLAW, **BARE)),
        (5, "rack", pose((-34, 42, 30, 11, 4, -36), left=ahead, fingers=steady, right=moved(HANDLE, 0, -150), trigger=CLAW, cocking=150., **dry)),
        (7, "", pose((4, 80, 18, 3, 15, -16), left=moved(GUARD, -52, -70, -46), fingers=dict(OPEN, palm=(10, 15)), **dry)),
        (9, "latch", pose((12, 140, 4, -4, 24, -6), left=TAIL, ride=True, fingers=PINCH, latch=30., **dry)),
        (11, "throw", pose((16, 138, -8, 0, 25, -9), left=TAIL, ride=True, fingers=dict(PINCH, palm=(46, 19), index2=(70, 0), index3=(30, 0), middle2=(40, 0), middle3=(40, 0), ring2=(44, 0), ring3=(36, 0), pinky2=(44, 0), pinky3=(30, 0)), latch=20., cover=31., **dry)),
        (13, "open", pose((20, 128, 2, 11, 25, -12), left=frame((-132, -26, 66), (.42, .66, .62), (.80, -.1, -.5)), fingers=dict(OPEN, palm=(-14, 23)), cover=88., **dry)),
        (15, "grab", pose((20, 118, 4, 13, 24, -10), left=BAG, fingers=CLASP, cover=86., **dry)),
        (17, "", pose((20, 122, 2, 12, 24, -9), left=moved(BAG, -78, -14, -170), fingers=CLASP, cover=86., load=None, bag=((-78, -14, -170), -12., 0.))),
        (18, "", pose((20, 121, 4, 12, 24, -9), left=moved(under, -22, -8, -74), fingers=OFFER, cover=86., load=0., bag=((-56, -8, -136), 4., 1.))),
        (19, "fresh", pose((20, 120, 6, 13, 24, -9), left=under, fingers=OFFER, cover=86., load=0., bag=((-34, 0, -62), 10., 1.))),
        (21, "hang", pose((20, 120, 2, 12, 24, -10), left=frame((-146, 18, 34), (.34, .90, .26), (.10, -.28, .96)), fingers=OFFER, cover=86., load=0.)),
        (23, "over", pose((20, 120, 2, 12, 24, -11), left=moved(LAY, -8, 0, 32), fingers=OFFER, cover=86., load=0.)),
        (25, "lay", pose((20, 121, -4, 11, 24, -12), left=LAY, fingers=OFFER, cover=86., load=.5)),
        (26, "free", pose((20, 120, 0, 12, 23, -12), left=moved(LAY, -52, -32, -4), fingers=dict(OPEN, palm=(-34, -25)), cover=86.)),
        (27, "", pose((20, 119, 1, 12, 23, -12), left=frame((-116, 26, 84), (.22, .38, .90), (.92, .10, -.27)), fingers=dict(OPEN, palm=(-20, 10)), cover=86.)),
        (28, "reach", pose((20, 118, 2, 12, 22, -12), left=EDGE, ride=True, fingers=HOOK, cover=86.)),
        (30, "pull", pose((20, 122, 0, 8, 21, -12), left=EDGE, ride=True, fingers=HOOK, cover=42.)),
        (31, "raise", pose((18, 124, 2, 7, 20, -12), left=moved(LID, -40, -16, 92), fingers=dict(PALM, palm=(42, 15)), cover=7., latch=12.)),
        (32, "smack", pose((18, 124, -2, 6, 20, -13), left=LID, ride=True, fingers=PALM)),
        (33, "drive", pose((18, 120, -28, 1, 20, -17), left=LID, ride=True, fingers=PALM)),
        (34, "rebound", pose((14, 110, 6, 7, 17, -9), left=moved(LID, -46, 0, 52), fingers=dict(PALM, palm=(42, 11)))),
        (35, "", pose((9, 74, 8, 5, 12, -2), left=frame((-124, 150, 0), (.30, .84, .45), (.86, -.22, .30)), fingers=dict(OPEN, palm=(-10, 10)))),
        (36, "return", pose((4, 40, 8, 3, 6, 6), left=moved(GUARD, -48, -22, -56), fingers=dict(OPEN, palm=(-2, 23)))),
        (39, "ready", pose(HELD, trigger=GRIP)),
    ]


def stills():
    """(name, pose) in order."""
    return [(name, p) for _, name, p in moments() if name]


KEYS = tuple(at for at, name, _ in moments() if name)


def transition(i):
    """Pose the rig at any frame."""
    all_ = moments()
    keys, poses = [at for at, *_ in all_], [p for *_, p in all_]
    j = next(n for n, at in enumerate(keys) if at >= i)
    if i not in keys and not (poses[j - 1]["ride"] and poses[j]["ride"]):
        for p in poses[j - 1:j + 1]:
            if p["ride"]:
                p.update(left=on_cover(p["left"], p["cover"]), ride=False)
    return scene.between(poses, keys, i, {})
