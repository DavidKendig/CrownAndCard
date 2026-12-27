# SPDX-License-Identifier: AGPL-3.0-or-later
"""Renders a weapon's HD frames with Cycles. sprites.py turns them into the game's art.

    blender --background --factory-startup --python tools/weapons/render.py -- weapon job [first last]

Jobs: save builds the model. stills draws the reload's key poses. hold, reload, masks, aim and side draw what sprites.py
needs, into bin/weapons. mockup draws the two studio pictures.
"""
import importlib
import shutil
import sys
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import guns  # noqa: E402
import look  # noqa: E402
import scene  # noqa: E402
from guns import LARGE  # noqa: E402

PLAYER = ("Glove", "Wrist", "Cuff", "Sleeve", "Right", "Left", "Signet")


def hide(*names):
    for o in bpy.data.objects:
        if any(o.name.startswith(n) for n in names):
            o.hide_render = True


def main():
    name, job, *span = sys.argv[sys.argv.index("--") + 1:]
    gun, moves, span = guns.GUNS[name], importlib.import_module(name + "_moves"), [int(v) for v in span]
    blend, out, stills = gun.folder / (name + ".blend"), guns.HD / name, gun.folder / "reload-stills"
    view = getattr(moves, "VIEW", {})  # where the eye is, when the weapon doesn't use the shared one
    if job == "save":
        scene.setup(moves)
        blend.parent.mkdir(parents=True, exist_ok=True)
        bpy.context.preferences.filepaths.save_version = 0  # no backup beside it
        bpy.ops.wm.save_as_mainfile(filepath=str(blend), compress=True)
        return
    bpy.ops.wm.open_mainfile(filepath=str(blend))
    stage = moves.Stage()
    out.mkdir(parents=True, exist_ok=True)
    held = dict(ready=stage.ready, empty=getattr(stage, "empty", None), **{f"fire{i}": lambda i=i, **k: stage.fire(i, **k) for i in range(4)})

    def light(power=1.):
        scene.light(power, **getattr(moves, "LIGHT", {}))
    if job == "masks":
        look.flat()
        first, last = span or (0, len(gun.shots) + gun.frames)
        for i in range(first, last):
            k = i - len(gun.shots)
            scene.eye(extra=gun.view if k < 0 else guns.RELOAD, k=LARGE, **view)
            if k < 0:
                held[gun.shots[i]]()
            else:
                stage.show(**moves.transition(k))
            look.shoot(out / f"{gun.shots[i] if k < 0 else f'reload{k:02d}'}-mask.png")
        if not span and not gun.scoped:
            sights(gun, moves, held, out, "-mask")
    elif job == "hold":
        look.studio(40, clear=True)
        light()
        scene.eye(extra=gun.view, k=LARGE, **view)
        stage.ready()
        print("MUZZLE", [round(v / LARGE, 1) for v in scene.spot(moves.MUZZLE)])
        for shot in gun.shots[slice(*span)] if span else gun.shots:
            held[shot]()
            look.shoot(out / f"{shot}.png")
    elif job == "reload":
        look.studio(40, clear=True)
        light()
        scene.eye(extra=guns.RELOAD, k=LARGE, **view)
        keys = {key: stills / f"{n:02d}-{still}.png" for n, (key, (still, _)) in enumerate(zip(moves.KEYS, moves.stills()), 1)}
        for i in range(*(span or (0, gun.frames))):
            dest = out / f"reload{i:02d}.png"
            if i in keys and keys[i].exists() and keys[i].stat().st_mtime >= blend.stat().st_mtime:
                shutil.copyfile(keys[i], dest)
                continue
            stage.show(**moves.transition(i))
            look.shoot(dest)
    elif job == "stills":
        look.studio(128, clear=True)
        light()
        scene.eye(extra=guns.RELOAD, k=LARGE, **view)
        poses = moves.stills()
        for i in range(*(span or (0, len(poses)))):
            stage.show(**poses[i][1])
            look.shoot(stills / f"{i + 1:02d}-{poses[i][0]}.png")
    elif job == "aim":
        look.studio(64, clear=True)
        light(1.1)
        if gun.scoped:
            hide("Spent", *PLAYER, *moves.aim(stage))
            look.shoot(out / "aim.png")
        else:
            sights(gun, moves, held, out)
    elif job == "side":
        stage.side()
        hide(*PLAYER, "Spent")
        y, z = moves.SIDE["center"]
        look.studio(48, (1920, moves.SIDE.get("tall", 576)), clear=True)
        look.area("Key", (1.1, y - .5, 1.3), (0, y, 0), (.7, .4), 60, (1, .96, .9))
        look.area("Fill", (1.4, y + .6, .1), (0, y, 0), (1.4, 1.), 12, (.82, .9, 1))
        look.area("Rim", (-.5, y + .1, 1.2), (0, y, 0), (1.6, .4), 30)
        look.camera((3, y, z), (0, y, z), ortho=moves.SIDE["wide"])
        look.shoot(out / "side.png")
    elif job == "mockup":
        for which in span or (0, 1):
            mockup(which, moves, stage, light, gun.folder)


def sights(gun, moves, held, out, suffix=""):
    """The weapon raised to the eye, with its front sight on the crosshair."""
    scene.eye(extra=guns.RELOAD, k=LARGE, **moves.AIM)
    hide(*getattr(moves, "GLASS", ()))
    for shot in gun.shots:
        held[shot](aim=True)
        look.shoot(out / f"aim-{shot}{suffix}.png")


def mockup(which, moves, stage, light, folder):
    """0: the weapon alone. 1: the hands on it, seen from the front left."""
    look.studio(128, (1920, 1080))
    w = bpy.context.scene.world
    b = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    b.inputs["Color"].default_value, b.inputs["Strength"].default_value = (.030, .034, .040, 1), 1.
    hero = dict(eye=(1.02, .98, .34), at=(0, .275, -.02), lens=47)
    hands = dict(eye=(-.86, .72, .33), at=(0, .14, -.03), lens=50)
    shot = (hero, hands)[which] | getattr(moves, "MOCKUP", ({}, {}))[which]
    gone = {}
    stage.ready()  # first, since a pose may rebuild an object
    if which == 0:
        gone = {o: o.hide_render for o in bpy.data.objects if o.name.startswith((*PLAYER, "Spent", "Muzzle"))}
        lamps = [look.area("Key", (1.3, -.2, 1.3), (0, .2, 0), (1., .7), 62, (1, .95, .88)), look.area("Fill", (1.2, 1.5, .4), (0, .2, 0), (1.2, 1.), 26, (.78, .88, 1)),
                 look.area("Rim", (-.9, .2, 1.0), (0, .2, 0), (1.6, .4), 55, (1., .97, .93))]
        for o in gone:
            o.hide_render = True
    else:
        light(1.25)
        lamps = [look.area("Rim", (.9, .5, .9), (0, .2, 0), (1.2, .4), 30, (1., .97, .93))]
    cam = look.camera(shot["eye"], shot["at"], lens=shot["lens"])
    cam.data.dof.use_dof, cam.data.dof.focus_distance, cam.data.dof.aperture_fstop = True, (cam.location - Vector((0, .15, .02))).length, shot.get("fstop", 9.)
    look.shoot(folder / ("mockup-hero.png" if which == 0 else "mockup-hands.png"))
    for o, was in gone.items():
        o.hide_render = was
    for o in lamps:
        bpy.data.objects.remove(o)


main()
