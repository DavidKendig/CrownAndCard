# SPDX-License-Identifier: AGPL-3.0-or-later
"""Studio lights, cameras and Cycles settings shared by the weapon renders."""
import math

import bpy
from mathutils import Vector


def studio(samples=96, size=(1920, 1080), clear=False, strength=1.):
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    prefs = bpy.context.preferences.addons["cycles"].preferences
    for kind in ("OPTIX", "CUDA", "HIP", "ONEAPI", "METAL"):
        try:
            prefs.compute_device_type = kind
        except TypeError:
            continue
        prefs.get_devices()
        if any(d.type == kind for d in prefs.devices):
            for d in prefs.devices:
                d.use = d.type == kind
            s.cycles.device = "GPU"
            break
    s.cycles.samples = samples
    s.cycles.use_denoising = True
    s.cycles.max_bounces = 6
    s.render.resolution_x, s.render.resolution_y = size
    s.render.film_transparent = clear
    s.view_settings.view_transform = "AgX"
    s.view_settings.look = "AgX - Medium High Contrast"
    w = bpy.data.worlds.new("Studio")
    s.world = w
    w.use_nodes = True
    b = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
    b.inputs["Color"].default_value = (.34, .37, .42, 1)
    b.inputs["Strength"].default_value = .35 * strength
    return s


def area(name, where, target, size, power, color=(1, 1, 1)):
    d = bpy.data.lights.new(name, "AREA")
    d.shape, d.size, d.size_y, d.energy, d.color = "RECTANGLE", size[0], size[1], power, color
    o = bpy.data.objects.new(name, d)
    bpy.context.scene.collection.objects.link(o)
    o.location = where
    o.rotation_euler = (Vector(target) - Vector(where)).to_track_quat("-Z", "Y").to_euler()
    return o


def camera(where, target, lens=70, ortho=None, roll=0.):
    s = bpy.context.scene
    o = s.camera or bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    if o.name not in s.collection.objects:
        s.collection.objects.link(o)
    s.camera = o
    o.location = where
    q = (Vector(target) - Vector(where)).to_track_quat("-Z", "Y")
    o.rotation_euler = q.to_euler()
    if roll:
        o.rotation_euler.rotate_axis("Z", math.radians(roll))
    o.data.clip_start = .002
    if ortho:
        o.data.type, o.data.ortho_scale = "ORTHO", ortho
    else:
        o.data.type, o.data.lens = "PERSP", lens
    return o


PARTS = {"Navy wool": (0, 0, 1), "Ivory glove": (1, 1, 0), "Wrist skin": (1, 1, 0), "Glove button": (1, 1, 0), "Shirt cuff": (1, 1, 1), "Coated lens": (0, 1, 1), "Red fiber": (1, 0, 0),
         "Cartridge brass": (1, 0, 1), "Bullet jacket": (1, 0, 1), "Gold": (1, 0, 1), "Navy enamel": (0, 0, 1), "Red paint": (1, 0, 0), "Tracer tip": (1, 0, 0), "Sight dot": (1, 1, 1),
         # sprites.OWN names the ramps for these on each weapon.
         "Olive canvas": (0, 1, 0), "Smoked magazine": (0, 1, 0)}


def flat():
    """Switches to plain colors that name each part, for the masks sprites.py reads. Everything else is black."""
    s = bpy.context.scene
    s.render.engine = "BLENDER_WORKBENCH"
    s.display.shading.light, s.display.shading.color_type = "FLAT", "MATERIAL"
    s.display.render_aa = "OFF"
    s.view_settings.view_transform, s.view_settings.look = "Standard", "None"
    s.render.film_transparent = True
    for m in bpy.data.materials:
        m.diffuse_color = (*PARTS.get(m.name, (0, 0, 0)), 1)


def shoot(path, size=None):
    s = bpy.context.scene
    if size:
        s.render.resolution_x, s.render.resolution_y = size
    s.render.image_settings.file_format = "PNG"
    s.render.image_settings.color_mode = "RGBA" if s.render.film_transparent else "RGB"
    s.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)
