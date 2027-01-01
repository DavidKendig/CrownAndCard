# SPDX-License-Identifier: AGPL-3.0-or-later
"""
Draws an empty sheet for each vehicle in the drive (src/world/Vehicles.hx), to paint a skin over.

    python tools/manor/vehicle_sheets.py             art-source/vehicles/<id>-template.png
    python tools/manor/vehicle_sheets.py --test DIR  sheets with letters and arrows on every view, to see where they end up

A finished skin goes in res/vehicles/<id>.png, and the next build of the game wears it. Needs Haxe on the PATH, and Pillow.
"""
import argparse
import json
import subprocess
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent.parent
DENSITY = 200  # pixels to a meter: a little finer than the game shows them at 720 lines
BACK, BODY, SEAM, WORDS = (24, 28, 40), (168, 168, 174), (128, 128, 136), (226, 200, 140)
MARKS = {"glass": (74, 92, 116), "trim": (96, 98, 106), "seam": (112, 112, 120), "grille": (44, 46, 52), "lamp": (226, 226, 214), "tail": (150, 72, 72), "chrome": (206, 210, 218)}
NOSE = {"left": "nose to the left", "right": "nose to the right", "top": "nose to the left", "holdFloor": "front to the left", "holdTop": "front to the left"}
TINTS = [(200, 90, 80), (90, 150, 210), (210, 180, 80), (110, 180, 110), (170, 110, 190), (120, 190, 190), (210, 140, 90), (150, 150, 220), (190, 190, 120), (220, 130, 170), (130, 170, 140), (170, 170, 170)]


def font(size):
    try:
        return ImageFont.truetype("arialbd.ttf", size)
    except OSError:
        return ImageFont.load_default(size)


def sheet(v, test):
    w, h = round(v["size"]["w"] * DENSITY), round(v["size"]["h"] * DENSITY)
    im = Image.new("RGB", (w, h), BACK)
    d = ImageDraw.Draw(im)
    body = Image.new("L", im.size)
    names = [a["name"] for a in v["views"]]
    for p in v["pieces"]:
        at = [(u * w, t * h) for u, t in p["at"]]
        d.polygon(at, fill=TINTS[names.index(p["view"])] if test else BODY, outline=None if test else SEAM)
        ImageDraw.Draw(body).polygon(at, fill=255)
    # The marks end where the body does.
    views, over = {a["name"]: a for a in v["views"]}, im.copy()
    # The tire's edge is dark in the game, too.
    x, y, wide = (views["wheel"][k] * DENSITY for k in "xyw")
    ImageDraw.Draw(over).ellipse((x, y, x + wide, y + wide), outline=MARKS["grille"], width=round(wide / 2 * .34))
    for g in v["marks"]:
        a = views[g["view"]]
        ImageDraw.Draw(over).polygon([((a["x"] + p["x"]) * DENSITY, (a["y"] + p["y"]) * DENSITY) for p in g["points"]], fill=MARKS[g["kind"]])
    im.paste(over, mask=body)
    for a in v["views"]:
        x, y, vw, vh = (a[k] * DENSITY for k in "xywh")
        d.rectangle((x - 1, y - 1, x + vw + 1, y + vh + 1), outline=(70, 76, 96))
        d.text((x, y - 3), a["label"] + (f" ({NOSE[a['name']]})" if a["name"] in NOSE else ""), WORDS, font(13), anchor="ls")
        if test:
            size = min(vw / len(a["name"]) * 1.4, vh * .5)
            d.text((x + vw / 2, y + vh * .62), a["name"], (0, 0, 0), font(int(size)), anchor="mm")
            d.text((x + vw * .2, y + vh * .62), "<", (255, 255, 255), font(int(size)), anchor="mm")
    return im


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--test", type=Path)
    a = ap.parse_args()
    said = subprocess.run("haxe -cp src -cp tools/manor -main VehicleSheets --interp", cwd=ROOT, shell=True, check=True, capture_output=True, text=True).stdout
    folder = a.test or ROOT / "art-source/vehicles"
    folder.mkdir(parents=True, exist_ok=True)
    for v in json.loads(said):
        im = sheet(v, a.test is not None)
        path = folder / f"{v['id']}{'' if a.test else '-template'}.png"
        im.save(path, optimize=True)
        print(path, *im.size, "x".join(str(m) for m in v["meters"]), "m")
