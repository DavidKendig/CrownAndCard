# SPDX-License-Identifier: AGPL-3.0-or-later
"""Turns painted masters into the manor's surfaces and pictures (res/manor/*.png).

    python tools/manor/import_art.py [name ...]

Sources are the game's own art under res/ and the masters in art-source/manor/.
Every piece is listed with its real size in the house, in meters: that and its
pixels per meter give the size it's stored at. The spans of surfaces must match
art.WorldTextures. compose_tables.py lays out the card tables.
"""
import os
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

from art_tools import OUT, adjust, crop, load, nine_slice, on_palette, reduce, save, tile_mirrored

MARBLE = ("skin", "rose")   # ramps that turn pale stone and cream paint pink
PAPER = MARBLE + ("flame",)   # and the one that turns them orange
ATLAS, CELL = "shared/bed-surface-atlas", 1254 / 4


def cell(col, row, inset=3):
    return crop(load(ATLAS), (col * CELL + inset + 1, row * CELL + inset + 1, (col + 1) * CELL - inset, (row + 1) * CELL - inset))


def part(path, *box):
    return lambda: crop(load(path), box)


def blend_wrap(im, across=0, down=0):
    """Crossfades opposite edges over some pixels, for patches that weren't painted to repeat."""
    a = np.asarray(im.convert("RGBA")).astype(float)
    for axis, n in ((1, across), (0, down)):
        if n:
            a = np.moveaxis(a, axis, 0)
            t = (np.arange(n) + .5)[:, None, None] / n
            a = np.concatenate([a[:n] * t + a[-n:] * (1 - t), a[n:-n]])
            a = np.moveaxis(a, 0, axis)
    return Image.fromarray(a.round().astype(np.uint8), "RGBA")


def tiled(im, across, down):
    a = np.asarray(im)
    return Image.fromarray(np.tile(a, (down, across, 1)))


# --- Pieces cut or put together from the game's existing art ------------------------------


def damask_cloth():
    """One full repeat of the bed hangings' burgundy and gold damask."""
    return crop(cell(0, 0), (60, 50, 60 + 182, 50 + 203))


def masonry(row):
    """A row of the cellar's painted stone, stacked twice (the second time half a width along) to fill a wall."""
    strip = blend_wrap(crop(load("shared/basement-materials"), (0, row * 384 + 6, 1024, (row + 1) * 384 - 6)), 90, 40)
    a = np.asarray(strip)
    return Image.fromarray(np.concatenate([a, np.roll(a, a.shape[1] // 2, 1)]))


def cellar_ceiling():
    """One stretch of the cellar's beams, which repeat every 767 pixels, with its reflection below so the slanting ones join."""
    strip = blend_wrap(crop(load("shared/basement-materials"), (6, 2 * 384 + 6, 6 + 767 + 24, 3 * 384 - 6)), 24)
    a = np.asarray(strip)
    return Image.fromarray(np.concatenate([a, a[::-1]]))


SCALE = 256  # pixels per meter while putting carpets together


def field(w, h):
    """Damask carpet w x h meters, in whole repeats of about 0.8 m."""
    nx, ny = max(1, round(w / .8)), max(1, round(h / .89))
    return reduce(tiled(damask_cloth(), nx, ny), round(w * SCALE), round(h * SCALE))


def runner():
    """A strip of the long corridor runner: damask between two gilt bands, joining top to bottom."""
    w, h, band = 3.2, 37 / 6, .3
    out = field(w, h)
    strip = crop(cell(2, 3), (0, 152, 225, 306)).rotate(90, expand=True)
    n = round(h / (band * strip.height / strip.width))
    edge = reduce(tiled(strip, 1, n), round(band * SCALE), round(h * SCALE), (False, True))
    out.paste(edge, (0, 0))
    out.paste(edge.transpose(Image.FLIP_LEFT_RIGHT), (out.width - edge.width, 0))
    return out


def rug(w, h, border=.42):
    """A whole carpet with the gilt border and corners of the bed hangings' framed panel."""
    frame = cell(2, 2)
    out = field(w, h)
    c, t = 62, round(border * SCALE)
    framed = nine_slice(frame, out.width, out.height, c, t)
    mask = Image.new("L", out.size, 255)
    # The frame's lines and corners stay; the damask shows inside them.
    inner = round(border * .52 * SCALE)
    mask.paste(0, (inner, inner, out.width - inner, out.height - inner))
    for x in (0, out.width - t):
        for y in (0, out.height - t):
            mask.paste(255, (x, y, x + t, y + t))
    out.paste(framed, (0, 0), mask)
    return out


def welcome_desk():
    """The front desk's three panels with a second pair of side panels, so nothing is stretched."""
    im = load("foyer/welcome-desk.png")
    left, middle, right = (im.crop(b) for b in ((0, 0, 640, 724), (640, 0, 1532, 724), (1532, 0, 2172, 724)))
    pieces = [left, left, middle, right, right]
    out = Image.new("RGBA", (sum(p.width for p in pieces), 724))
    x = 0
    for p in pieces:
        out.paste(p, (x, 0))
        x += p.width
    return out


def door_high():
    """The door with its plain bottom board twice, for taller openings."""
    im = load("foyer/grand-doors.png").crop((103, 352, 507, 1530))
    board = im.crop((0, 1066, 404, 1178))
    out = Image.new("RGBA", (404, 1178 + board.height))
    out.paste(im, (0, 0))
    out.paste(board, (0, 1178))
    return out


def without(im, *spans, fade=24):
    """A picture with some stretches of its width taken out and the joins blended."""
    a = np.asarray(im).astype(float)
    t = (np.arange(fade) + .5)[None, :, None] / fade
    for left, right in sorted(spans, reverse=True):
        join = a[:, left:left + fade] * (1 - t) + a[:, right:right + fade] * t
        a = np.concatenate([a[:, :left], join, a[:, right + fade:]], 1)
    return Image.fromarray(a.round().astype(np.uint8), "RGBA")


def firing_counter():
    """The counter's front as wide as one lane: two nail heads' worth of plain panel comes out on each side of the plaque."""
    return without(load("furniture2/firing-counter"), (264, 458), (950, 1144))


def firing_counter_end():
    """The last lane is narrower, so a little more comes out."""
    return without(load("furniture2/firing-counter"), (264, 518), (950, 1204))


def bookcase():
    """Two bays of the painted shelves. A stretch of books comes out of each, so the rest keep their shape."""
    return tiled(without(load("shared/library-bookshelf"), (560, 893)), 2, 1)


def lawn_lines():
    """The croquet lawn's painted boundary and corner arcs, on nothing else."""
    w, h, s, white = 496, 336, 4, (226, 230, 216, 255)
    im = Image.new("RGBA", (w * s, h * s), white[:3] + (0,))
    d = ImageDraw.Draw(im)
    d.rectangle((2 * s, 2 * s, (w - 3) * s, (h - 3) * s), outline=white, width=3 * s)
    for cx in (3, w - 3):
        for cy in (3, h - 3):
            d.ellipse([v * s for v in (cx - 32, cy - 32, cx + 32, cy + 32)], outline=white, width=2 * s)
    return im


# --- Surfaces: key in art.WorldTextures -> (source, meters across, meters down, pixels per meter, options) ---

SURFACES = {
    # The Entrance Hall, corridor and casino, in the first manor's deep red, navy and ivory.
    "marble": ("materials/manor-floor.png", 2, 2, 64, dict(avoid=MARBLE)),
    "navyMarble": ("materials/navy-marble", 2, 2, 64, {}),
    "ivory": ("materials/ivory-marble.png", 2, 2, 64, dict(avoid=PAPER + ("wood",))),
    "pillarMarble": ("materials/pillar-marble.png", 1.25, 2.5, 64, dict(avoid=MARBLE)),
    "stairMarble": ("materials/stair-marble.png", 2, 2, 64, dict(avoid=MARBLE)),
    "damask": ("materials/manor-wall.png", 2, 3, 64, {}),
    "damaskUpper": (part("materials/manor-wall.png", 40, 110, 40 + 702, 110 + 624), 1.371, 1.219, 64, {}),
    "coffer": ("materials/ceiling-coffer.png", 2, 2, 64, {}),
    "carpet": (damask_cloth, .8, .892, 80, {}),
    "casinoCarpet": ("shared/bedroom-carpet", 3, 3, 64, {}),
    "parquet": ("pilot/parquet", 2, 2, 64, {}),
    # The other rooms' walls and ceilings.
    "green": ("pilot/green-wall", 3, 3, 64, {}),
    "greenUpper": (part("pilot/green-wall", 0, 0, 1254, 508), 3, 1.215, 64, {}),
    "partyFloor": ("materials/party-floor.png", 3, 3, 64, dict(avoid=MARBLE)),
    "partyWall": (part("materials/party-wall.png", 0, 0, 1332, 887), 6, 4.5, 64, {}),
    "partyCeiling": ("materials/party-ceiling.png", 6, 6, 64, {}),
    "planks": ("walls/saloon-wall", 3, 3, 64, {}),
    "planksUpper": (part("walls/saloon-wall", 0, 0, 1, .5), 3, 1.5, 64, {}),
    "plankCeiling": ("walls/plank-ceiling", 2, 2, 64, {}),
    "tinCeiling": ("walls/tin-ceiling", 2, 2, 64, dict(avoid=MARBLE)),
    "tileWall": ("walls/tile-wall", 3, 3, 64, dict(avoid=MARBLE)),
    "tileUpper": (part("walls/tile-wall", 0, 0, 1, .5), 3, 1.5, 64, dict(avoid=MARBLE)),
    "kitchenTile": ("shared/kitchen-floor-tile", 2, 2, 64, dict(avoid=MARBLE)),
    "bathroomTile": ("shared/bathroom-floor-tile", 2, 2, 64, dict(avoid=MARBLE)),
    "brick": ("walls/brick", 3, 3, 64, {}),
    "facade": ("walls/facade", 3, 3, 64, dict(avoid=MARBLE)),
    "books": ("shared/library-bookshelf", 2.25, 3, 64, {}),
    "booksUpper": (lambda: crop(cell(1, 1), (0, 60, 307, 260)), 1.5, 1, 64, {}),
    "booksHigh": (lambda: cell(1, 1), 1.5, 1.5, 64, {}),
    "basementWall": (lambda: masonry(0), 4, 3, 64, dict(gain=1.35)),
    "basementFloor": (lambda: masonry(1), 4, 3, 64, dict(gain=1.35)),
    "basementCeiling": (cellar_ceiling, 3, 3, 64, {}),
    # Outdoors and the garden games.
    "lawn": ("materials/lawn", 4, 4, 64, {}),
    "sand": ("materials/sand", 4, 4, 64, dict(avoid=PAPER + ("gold", "olive", "ivory", "felt", "stone"))),
    "sandbags": ("extras2/sandbags", 3, 3, 64, dict(avoid=MARBLE)),
    "gravel": ("materials/courtyard-gravel.png", 2, 2, 64, {}),
    "slate": ("materials/courtyard-slate.png", 2, 2, 64, {}),
    "hedge": ("materials/courtyard-hedge.png", 2, 2, 64, {}),
    "soil": (part("materials/courtyard-gravel.png", 200, 200, 800, 800), 1, 1, 64, dict(gain=.62, tint=(1.15, .95, .8))),
    "planterCeramic": ("materials/planter-ceramic.png", 1, 1, 64, {}),
    # Furniture and metalwork.
    "tableWood": (lambda: tile_mirrored(cell(3, 1).rotate(90)), 1, 1, 64, {}),
    "tableApron": (lambda: crop(cell(2, 1), (0, 84, 307, 208)), .6, .24, 96, {}),
    "fascia": (lambda: crop(cell(0, 3), (0, 4, 307, 250)), .5, .4, 96, {}),
    "flutedWood": (lambda: crop(cell(0, 2), (4, 4, 108, 300)), .35, 1, 96, {}),
    "banisterWood": ("materials/banister-wood.png", 1, 1, 96, {}),
    "brass": ("extras1/brass-plate", 1, 1, 64, dict(avoid=PAPER + ("wood", "olive", "hair", "stone"))),
    "brassBar": ("extras1/brass-bar", .64, .08, 160, dict(avoid=("flame",))),
    "iron": ("materials/courtyard-iron.png", 1, 1, 64, dict(gain=1.45)),
    "copper": ("extras1/copper", 1, 1, 64, {}),
    "leather": ("extras1/leather", 1, 1, 64, {}),
    "linen": ("materials/linen", 1, 1, 64, dict(avoid=MARBLE)),
    "enamel": ("materials/enamel", 1, 1, 64, dict(avoid=MARBLE)),
    "velvet": (lambda: cell(3, 0), .8, .8, 64, {}),
    "crapsRubber": ("materials/craps-rubber", 1.04, .26, 128, {}),
    "flame": ("materials/lamp-glass", .12, .24, 128, {}),
    "lampGlass": ("materials/lamp-glass", .18, .38, 128, {}),
}


def lettered(text):
    """A door sign: gilt capitals on the blank plate, cut to look like the painted ones."""
    im = load("signs/sign-blank")
    font = ImageFont.truetype("georgiab.ttf", 250)
    box = font.getbbox(text)
    mask = Image.new("L", (box[2] - box[0] + 40, box[3] - box[1] + 40))
    ImageDraw.Draw(mask).text((20 - box[0], 20 - box[1]), text, fill=255, font=font)
    # As tall as the painted signs' letters, or as wide as the plate leaves room for.
    w = min(1740, round(mask.width * 225 / mask.height))
    mask = mask.resize((w, 225), Image.LANCZOS)
    x, y = (im.width - w) // 2, (im.height - 225) // 2
    bevel = mask.filter(ImageFilter.MaxFilter(9))
    for shift, color, shape in ((10, (24, 4, 6), bevel), (4, (92, 46, 12), bevel)):
        im.paste(color, (x + shift, y + shift), shape)
    fade = np.linspace(0, 1, 225)[:, None, None]
    gilt = np.repeat(np.array([[[246, 205, 122]]]) * (1 - fade) + np.array([[[196, 128, 46]]]) * fade, w, 1)
    im.paste(Image.fromarray(gilt.round().astype(np.uint8), "RGB"), (x, y), mask)
    return im


# Surfaces that join on one side only, or not at all.
WRAP = {"damask": (1, 0), "green": (1, 0), "partyWall": (1, 0), "planks": (1, 0), "tileWall": (1, 0), "books": (1, 0), "tableApron": (1, 0), "fascia": (1, 0),
        "crapsRubber": (1, 0), "flame": (0, 0), "lampGlass": (0, 0), "booksUpper": (1, 0), "booksHigh": (1, 0),
        "brassBar": (1, 0)}

# --- Pictures: file name -> (source, meters wide, meters high, pixels per meter, options) --------------------

DOOR = part("foyer/grand-doors.png", 103, 352, 507, 1530)
SIGNS = ("ballroom-casino", "cashier", "conservatory", "dining-hall", "entrance-hall", "garden-pavilion", "kitchen", "library", "library-gallery", "men",
         "private-party", "saloon", "security", "spare-room", "target-range", "women")
# Signs without a painted master, lettered here: the second and third floors.
LETTERED = ("accounts", "bedrooms", "board-room", "conference-room", "dumbwaiter", "elevator", "emerald", "garnet", "manager", "master-bedroom",
            "meeting-room", "onyx", "records", "ruby", "sapphire", "second-floor", "secretary", "topaz")

PICTURES = {
    # The Entrance Hall.
    "front-doors": ("foyer/grand-doors.png", 4.53, 6.8, 64, dict(avoid=MARBLE)),
    "welcome-desk": (welcome_desk, 4.4, .98, 128, {}),
    "desk-end": (part("foyer/welcome-desk.png", 640, 0, 1532, 724), 1.2, .98, 128, {}),
    "desk-back": ("extras2/desk-back", 4.4, .98, 128, {}),
    "register": ("fittings/register", .7, .45, 160, dict(avoid=PAPER)),
    "medallion": ("pilot/medallion", 15, 15, 64, dict(avoid=MARBLE)),
    "hall-runner": (lambda: rug(3.4, 4.9), 3.4, 4.9, 64, {}),
    "runner": (runner, 3.2, 37 / 6, 64, dict(wrap=(0, 1))),
    "weapons-shield": ("pilot/weapons-shield", 2.4, 2.4, 80, {}),
    "weapons-spears": ("fittings/weapons-spears", 2.4, 2.4, 80, {}),
    "relief": ("fittings/relief", 1.9, 2, 80, dict(avoid=MARBLE)),
    "skylight": ("fittings/skylight", 1, 1.8, 80, {}),
    "fanlight": ("fittings/fanlight", 1.8, 1.1, 80, {}),
    # Doors and signs everywhere.
    "door": (DOOR, .98, 2.98, 96, {}),
    "door-low": (part("foyer/grand-doors.png", 103, 352, 507, 1418), .98, 2.38, 96, {}),
    "door-high": (door_high, .98, 3.38, 96, {}),
    # Casino and saloon.
    "curtain": ("fittings/curtain", 6.2, 4.6, 64, {}),
    "stage-front": ("furniture1/stage-front", 2.067, .4, 96, dict(wrap=(1, 0))),
    "stage-side": (part("furniture1/stage-front", 0, 0, .8, 1), 1.7, .4, 96, dict(wrap=(1, 0))),
    "cashier-front": ("furniture1/cashier-front", 1.6, 1.1, 96, {}),
    "piano-casino": ("furniture1/piano-casino", 2, 1.25, 96, dict(avoid=PAPER)),
    "piano-saloon": ("furniture1/piano-saloon", 1.4, 1.3, 96, {}),
    "piano-side": ("extras2/piano-side", .65, 1.3, 96, {}),
    "stool-seat": ("extras1/stool-seat", .38, .38, 128, {}),
    "bench-top": ("extras1/bench-top", 3, .5, 96, dict(wrap=(1, 0))),
    "bench-top-2": (part("extras1/bench-top", 0, 0, 2 / 3, 1), 2, .5, 96, dict(wrap=(1, 0))),
    "bar-front": ("furniture1/bar-front", 3, 1.05, 96, {}),
    "bar-end": ("extras3/bar-end", .75, 1.05, 96, {}),
    "bar-end-low": (lambda: nine_slice(load("extras3/bar-end"), 500, 1000, 200, 145), .5, 1, 96, {}),
    "bar-cabinet": ("furniture1/bar-cabinet", 3.5, 1, 96, {}),
    "backbar-1": ("fittings/backbar-1", 3.5, 2.5, 96, {}),
    "backbar-2": ("fittings/backbar-2", 3.5, 2.5, 96, {}),
    "machine-slots-1": ("furniture1/machine-slots-1", 1, 1.88, 160, {}),
    "machine-slots-2": ("furniture1/machine-slots-2", 1, 1.88, 160, {}),
    "machine-slots-3": ("furniture1/machine-slots-3", 1, 1.88, 160, {}),
    "machine-side": ("extras3/machine-side", .76, 1.88, 96, {}),
    "machine-poker": ("furniture1/machine-poker", 1, 1.88, 160, {}),
    # Casino layouts (the card tables are compose_tables.py's).
    "table-blackjack": ("materials/blackjack-table.png", 2.4, 1.2, 160, {}),
    "table-roulette": ("tabletops/roulette.png", 2.8, 1.575, 160, {}),
    "table-holdem": ("tabletops/holdem.png", 2.8, 1.575, 160, {}),
    "table-draw": ("tabletops/draw.png", 2.4, 1.35, 160, {}),
    "table-baccarat": ("tables/table-baccarat", 4.2, 1.6, 160, {}),
    "table-chemin-de-fer": ("tables/table-chemin-de-fer", 4.2, 1.6, 160, {}),
    "table-three-card-poker": ("tables/table-three-card", 2.4, 1.2, 160, {}),
    "table-stud": ("tables/table-stud", 2.8, 1.575, 160, {}),
    "table-chuck-a-luck": ("tables/table-chuck", 2.4, 1.2, 160, dict(avoid=PAPER)),
    "table-craps": ("tables/table-craps", 3.42, 1.42, 160, {}),
    "table-big-six": ("tables/table-big-six", 2.1, 2.1, 160, dict(avoid=PAPER)),
    "big-six-layout": ("tables/big-six-layout", 2.6, .7, 160, dict(avoid=PAPER)),
    # Library, dining hall and lift.
    "rug": ("shared/bed-coverlet-top", 3.8, 3.8, 64, {}),
    "bookcase": (bookcase, 2.6, 2.5, 80, {}),
    "bookcase-end": ("furniture1/bookcase-end", .7, 2.5, 80, {}),
    "globe-map": ("furniture1/globe-map", 3.02, 1.51, 85, dict(wrap=(1, 0), avoid=PAPER)),
    "lift-floor": ("furniture1/lift-floor", 2.44, 2.44, 96, {}),
    "sideboard": ("furniture1/sideboard", 3, .95, 96, {}),
    "fireplace": ("furniture1/fireplace", 4, 2.2, 80, dict(avoid=("skin",))),
    "place-setting": ("furniture1/place-setting", .62, .42, 128, dict(avoid=MARBLE)),
    "window": ("fittings/window", 1.8, 3.6, 64, {}),
    # Kitchen and cellar.
    "kitchen-range": (part("shared/kitchen-range", 0, 0, 1, .955), 1.05, .92, 128, {}),
    "range-top": ("furniture2/range-top", .8, 1, 96, {}),
    "kitchen-sink": (part("shared/kitchen-sink", .14, 0, .995, .98), 2.05, .784, 128, dict(avoid=MARBLE)),
    "kitchen-counter-food": ("shared/kitchen-counter-food", 2.4, .8, 128, dict(avoid=MARBLE)),
    "kitchen-shelves": ("shared/kitchen-shelves", 3.3, 2.2, 80, dict(avoid=MARBLE)),
    "kitchen-freezer": (part("shared/kitchen-freezer", .012, .008, .988, .992), 1.6, 2.2, 80, dict(avoid=MARBLE)),
    "freezer-side": ("extras2/freezer-side", 1.1, 2.2, 80, dict(avoid=MARBLE)),
    "kitchen-hood": ("extras1/kitchen-hood", 3.9, .6, 96, dict(wrap=(1, 0))),
    "kitchen-hood-end": (part("extras1/kitchen-hood", 0, 0, 1 / 3, 1), 1.3, .6, 96, {}),
    "kitchen-cupboards": ("furniture2/kitchen-cupboards", 3, .9, 96, dict(avoid=MARBLE)),
    "kitchen-cupboard-end": (lambda: nine_slice(load("extras2/kitchen-base-end"), 570, 1282, 170, 170), .4, .9, 96, dict(avoid=MARBLE)),
    "kitchen-base": ("furniture2/kitchen-base", 3, .92, 96, dict(avoid=MARBLE)),
    "kitchen-base-2": (part("furniture2/kitchen-base", 0, 0, 2 / 3, 1), 2.2, .92, 96, dict(avoid=MARBLE)),
    "kitchen-base-end": ("extras2/kitchen-base-end", .8, .92, 96, dict(avoid=MARBLE)),
    "wine-rack": ("furniture2/wine-rack", 2.6, 2.4, 64, dict(gain=1.15)),
    "barrel-end": ("furniture2/barrel-end", 1.1, 1.1, 80, {}),
    # Security and bathrooms.
    "gun-cabinet": ("furniture2/gun-cabinet", 5, 2.2, 80, {}),
    "lockers": ("furniture2/lockers", 4, 2, 80, {}),
    "locker-side": ("extras2/locker-side", .6, 2, 80, {}),
    "keyboard": ("fittings/keyboard", 2.6, 1.4, 80, {}),
    "security-desk-top": ("furniture2/security-desk-top", 3.4, 1, 128, dict(avoid=PAPER)),
    "security-desk-front": ("furniture2/security-desk-front", 3.4, .78, 96, {}),
    "security-desk-end": ("extras2/security-desk-end", 1, .78, 96, {}),
    "security-monitors": ("shared/security-monitors", 2.1, 1.4, 96, {}),
    "security-vhs": ("shared/security-vhs", .9, .3, 128, {}),
    "washstand-top": ("furniture2/washstand-top", 2.6, .55, 128, {}),
    "washstand-front": ("furniture2/washstand-front", 2.6, .86, 96, dict(avoid=MARBLE)),
    "washstand-top-1": (part("furniture2/washstand-top", 1 / 3, 0, 2 / 3, 1), .867, .55, 128, {}),
    "washstand-front-1": (part("furniture2/washstand-front", 1 / 3, 0, 2 / 3, 1), .867, .86, 96, dict(avoid=MARBLE)),
    "washstand-end": ("extras2/washstand-end", .55, .86, 96, dict(avoid=MARBLE)),
    "cubicle-door": ("furniture2/cubicle-door", .73, 2, 96, {}),
    "cubicle-side": ("furniture2/cubicle-side", 1.7, 2.05, 80, {}),
    "toilet": ("furniture2/toilet", .48, 1, 128, dict(avoid=MARBLE)),
    "mirror": ("fittings/mirror", 2.4, 1.1, 96, {}),
    # Range and garden.
    "target": ("fittings/target", 1.2, 1.2, 96, dict(avoid=PAPER)),
    "target-back": ("extras3/target-back", 1.2, 1.2, 96, {}),
    "bow-rack": ("furniture2/bow-rack", 3, 2.1, 80, {}),
    "firing-counter": (firing_counter, 1.69, .97, 96, {}),
    "firing-counter-end": (firing_counter_end, 1.47, .97, 96, {}),
    "counter-pad": ("extras1/counter-pad", .4, .6, 128, {}),
    "shuffleboard": ("tables/shuffleboard", 12, 1.85, 64, {}),
    "lawn-lines": (lawn_lines, 12.4, 8.4, 40, {}),
    "quoits-board": ("furniture2/quoits-board", .7, .7, 96, dict(gain=.8, avoid=("gold",))),
    "tea-table": ("furniture2/tea-table", 1, 1, 128, dict(avoid=("skin",))),
    "puddle": ("extras2/puddle", .9, 1.35, 96, {}),
    "garden-gate": ("fittings/garden-gate", 4, 2.9, 64, {}),
}
for name in SIGNS:
    PICTURES["sign-" + name] = ("signs/sign-" + name, 1.7, .34, 128, {})
for name in LETTERED:
    PICTURES["sign-" + name] = (lambda text=name.replace("-", " ").upper(): lettered(text), 1.7, .34, 128, {})
for i in range(1, 11):
    PICTURES["portrait-%d" % i] = ("portraits/portrait-%d" % i, 1.2, 1.6, 96, {})


def kebab(key):
    return "".join("-" + c.lower() if c.isupper() else c for c in key)


def make(name, spec, wrap):
    source, w, h, density, options = spec
    im = source() if callable(source) else load(source)
    if "gain" in options or "tint" in options:
        im = adjust(im, options.get("gain", 1), 1, options.get("tint"))
    im = reduce(im, max(1, round(w * density)), max(1, round(h * density)), options.get("wrap", wrap))
    return save(on_palette(im, options.get("avoid", ())), name)


def job(args):
    """One piece in a worker process; returns its name if the master isn't there."""
    name, table, key, wrap = args
    try:
        make(name, (SURFACES if table == "surface" else PICTURES)[key], wrap)
    except FileNotFoundError:
        return name
    return None


def main(wanted):
    jobs = [(kebab(k), "surface", k, tuple(bool(v) for v in WRAP.get(k, (1, 1)))) for k in SURFACES]
    jobs += [(k, "picture", k, (False, False)) for k in PICTURES]
    if wanted:
        jobs = [j for j in jobs if j[0] in wanted or j[2] in wanted]
    with ProcessPoolExecutor(max_workers=min(10, os.cpu_count() or 1)) as pool:
        missing = [name for name in pool.map(job, jobs) if name]
    print("%d pieces written to %s" % (len(jobs) - len(missing), OUT))
    if missing:
        print("no master yet for: " + ", ".join(missing))


if __name__ == "__main__":
    main(sys.argv[1:])
