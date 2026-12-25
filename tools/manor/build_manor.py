# SPDX-License-Identifier: AGPL-3.0-or-later
"""Draws the new Dodriec Manor (GAME_DESIGN.md §4.1) and writes res/maps/manor.json.

    python tools/manor/build_manor.py

The plan follows the owner's sketch, north up, in 1 m cells: x east, y north.
This script is the first draft's source. Once the map is edited in Haxen,
edit it there: running this again replaces res/maps/manor.json.
"""
import json
import math
import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[2]
W, H = 98, 75
UPPER = 4.5   # upper storey's floor
LOWER = 4.1   # ceilings under it
TALL = 9.0    # two-story rooms
CELLAR = -4.0

ground = [["#"] * W for _ in range(H)]
upper = [["#"] * W for _ in range(H)]
cellar = [["#"] * W for _ in range(H)]


def fill(plan, key, x0, y0, x1, y1):
    for y in range(y0, y1):
        for x in range(x0, x1):
            plan[y][x] = key


# --- Rooms ------------------------------------------------------------------

sectors = []


def sector(key, name, ceil, floor_tex, ceil_tex, wall_tex, upper_tex, shade, floor=0.0, **extra):
    sectors.append(dict(key=key, name=name, floorZ=floor, ceilZ=ceil, floorTex=floor_tex, ceilTex=ceil_tex,
                        wallTex=wall_tex, upperTex=upper_tex, shade=shade, **extra))


sector("F", "Entrance Hall", TALL, "creamFloor", "creamCoffer", "creamWall", "creamUpper", 8, visibility=.22)
sector("B", "Ballroom Casino", TALL, "casinoCarpet", "coffer", "damask", "damaskUpper", 13, visibility=.24)
sector("V", "Conservatory", TALL, "slate", "glass", "glass", "glass", 10, visibility=.2, innerTex="facade", edgeTex="iron")
sector("v", "Conservatory", LOWER, "slate", "planksUpper", "glass", "glass", 11, visibility=.2, innerTex="facade")
sector("P", "Private Party", 4.5, "partyFloor", "partyCeiling", "partyWall", "partyWall", 11, visibility=.35)
sector("K", "Kitchen", 4.0, "tileFloor", "creamStone", "tileWall", "tileWall", 11, visibility=.35)
sector("s", "Cellar Stairs", 4.0, "slate", "creamStone", "tileWall", "tileWall", 13, floor=CELLAR, visibility=.4)
sector("S", "Saloon", 4.5, "parquet", "planksUpper", "planks", "planksUpper", 14, visibility=.35)
sector("W", "Women's Bathroom", 3.4, "tileFloor", "creamStone", "tileWall", "tileWall", 10, visibility=.4)
sector("M", "Men's Bathroom", 3.4, "tileFloor", "creamStone", "tileWall", "tileWall", 10, visibility=.4)
sector("H", "Main Corridor", LOWER, "marble", "coffer", "damask", "damaskUpper", 13, visibility=.32)
sector("Y", "Security", 3.6, "parquet", "creamStone", "green", "greenUpper", 12, visibility=.4)
sector("1", "Spare Room (west)", LOWER, "parquet", "creamCoffer", "damask", "damaskUpper", 12, visibility=.35)
sector("2", "Spare Room (east)", LOWER, "parquet", "creamCoffer", "green", "greenUpper", 12, visibility=.35)
sector("L", "Library", TALL, "parquet", "coffer", "books", "books", 14, visibility=.27, edgeTex="tableWood")
sector("l", "Library", LOWER, "parquet", "planksUpper", "books", "books", 15, visibility=.27)
sector("i", "Library Lift", TALL, "slate", "coffer", "planks", "planksUpper", 13, visibility=.35, edgeTex="tableWood")
sector("G", "Dining Hall", 6.0, "parquet", "coffer", "green", "greenUpper", 13, visibility=.28)
sector("T", "Target Range", 4.5, "sand", "planksUpper", "brick", "brick", 13, visibility=.25)
sector("O", "Garden Pavilion", 4.2, "slate", "planksUpper", "open", "open", 12, visibility=.22, innerTex="facade")
sector("D", "Doorway", 3.0, "greenMarble", "planksUpper", "planks", "planksUpper", 13)
sector("A", "Archway", 3.6, "greenMarble", "planksUpper", "planks", "planksUpper", 13)
sector("U", "Portrait Gallery", 8.5, "carpet", "creamCoffer", "damask", "damaskUpper", 13, floor=UPPER, visibility=.32)
sector("a", "Library Gallery", TALL, "parquet", "coffer", "books", "books", 14, floor=UPPER, visibility=.27, edgeTex="tableWood")
sector("c", "Conservatory Balcony", TALL, "slate", "glass", "glass", "glass", 10, floor=UPPER, visibility=.2, innerTex="facade", edgeTex="iron")
sector("d", "Upper Doorway", UPPER + 3.0, "greenMarble", "planksUpper", "planks", "planksUpper", 13, floor=UPPER)
sector("C", "Wine Cellar", -.6, "slate", "brick", "brick", "brick", 16, floor=CELLAR, visibility=.4)

# South front: the casino, the hall and the conservatory.
fill(ground, "B", 1, 1, 39, 24)
fill(ground, "F", 40, 1, 66, 24)
for y in range(11, 24):  # the hall's square corners outside the round wall are solid
    for x in range(40, 66):
        nx, ny = max(x - 53, 53 - x - 1, 0), y - 11
        if nx * nx + ny * ny >= 13 * 13 and not 49 <= x < 57:
            ground[y][x] = "#"
fill(ground, "V", 67, 1, 97, 21)
fill(ground, "v", 67, 21, 97, 24)
# West: private party, kitchen, saloon.
fill(ground, "P", 1, 25, 13, 35)
fill(ground, "K", 14, 25, 24, 47)
fill(ground, "s", 14, 26, 16, 34)
fill(ground, "S", 25, 25, 39, 47)
# Middle.
fill(ground, "W", 40, 25, 44, 32)
fill(ground, "M", 45, 25, 49, 32)
fill(ground, "H", 50, 25, 56, 62)
fill(ground, "H", 40, 33, 67, 37)
fill(ground, "Y", 57, 25, 67, 32)
fill(ground, "1", 40, 38, 49, 47)
fill(ground, "2", 57, 38, 67, 51)
# Library, with its gallery on all sides but the south-west.
fill(ground, "L", 68, 25, 97, 51)
for x0, y0, x1, y1 in ((71, 25, 97, 28), (94, 25, 97, 51), (68, 48, 97, 51), (68, 33, 71, 51)):
    fill(ground, "l", x0, y0, x1, y1)
    fill(upper, "a", x0, y0, x1, y1)
fill(ground, "i", 68, 25, 71, 28)
# North.
fill(ground, "G", 14, 48, 49, 62)
fill(ground, "T", 57, 52, 97, 62)
fill(ground, "O", 43, 63, 63, 73)
# Upstairs: from the hall's landing to the library's gallery and the conservatory's balcony.
fill(upper, "U", 50, 25, 56, 37)
fill(upper, "U", 56, 33, 67, 37)
fill(upper, "c", 67, 21, 97, 24)
# Below the kitchen.
fill(cellar, "C", 14, 34, 16, 36)
fill(cellar, "C", 3, 36, 24, 47)

# --- Doors --------------------------------------------------------------------

props, fixtures, guests, lights, chandeliers, decals = [], [], [], [], [], []


def box(x0, y0, x1, y1, top, tex, base=0.0, side=None, **extra):
    p = dict(x0=round(min(x0, x1), 3), y0=round(min(y0, y1), 3), x1=round(max(x0, x1), 3), y1=round(max(y0, y1), 3),
             baseZ=round(base, 3), height=round(top, 3), topTex=tex, sideTex=side or tex, solid=True)
    p.update(extra)
    props.append(p)


def detail(*args, **kw):
    box(*args, solid=False, **kw)


def decal(art, x, y, z, w, h, facing, flat=False):
    d = dict(art=art, x=round(x, 3), y=round(y, 3), z=round(z, 3), w=w, h=h, facing=facing)
    if flat:
        d["flat"] = True
    decals.append(d)


def doorway(x0, y0, x1, y1, floor=0.0, height=3.0, plan=None, key="D", leaves=True, trim="tableWood"):
    """An opening through a 1 m wall, with a casing on both faces and its doors standing open in the reveal."""
    fill(plan if plan is not None else ground, key, x0, y0, x1, y1)
    top = floor + height
    along_x = y1 - y0 == 1  # the wall runs east-west
    for near, far in ((0, 1), (1, 0)):
        if along_x:
            face = y0 if near == 0 else y1
            out = face - .07 if near == 0 else face + .07
            detail(x0 - .2, face, x0, out, top + .2, trim, base=floor)
            detail(x1, face, x1 + .2, out, top + .2, trim, base=floor)
            detail(x0, face, x1, out, top + .2, trim, base=top)
            detail(x0 - .28, face, x1 + .28, out + (.04 if near else -.04), top + .3, "brass", base=top + .2)
        else:
            face = x0 if near == 0 else x1
            out = face - .07 if near == 0 else face + .07
            detail(face, y0 - .2, out, y0, top + .2, trim, base=floor)
            detail(face, y1, out, y1 + .2, top + .2, trim, base=floor)
            detail(face, y0, out, y1, top + .2, trim, base=top)
            detail(face, y0 - .28, out + (.04 if near else -.04), y1 + .28, top + .3, "brass", base=top + .2)
    if leaves:
        if along_x:
            decal("door", x0 + .04, y0 + .5, floor, .98, height - .02, 0)
            decal("door", x1 - .04, y0 + .5, floor, .98, height - .02, 180)
        else:
            decal("door", x0 + .5, y0 + .04, floor, .98, height - .02, 90)
            decal("door", x0 + .5, y1 - .04, floor, .98, height - .02, 270)


def sign(text, x, y, z, facing):
    decal("sign:" + text, x, y, z, 1.7, .34, facing)


doorway(39, 4, 40, 6)                       # hall - casino
doorway(66, 4, 67, 6)                       # hall - conservatory
doorway(52, 24, 54, 25)                     # lower door: hall - corridor
doorway(52, 24, 54, 25, UPPER, plan=upper, key="d")  # upper door
doorway(6, 24, 8, 25)                       # casino - private party
doorway(19, 24, 21, 25)                     # casino - kitchen
doorway(31, 24, 37, 25, height=3.6, key="A", leaves=False)  # archway: casino - saloon
doorway(32, 47, 38, 48, height=3.6, key="A", leaves=False)  # archway: saloon - dining hall
doorway(24, 42, 25, 44)                     # kitchen - saloon
doorway(39, 33, 40, 37, height=3.6, key="A", leaves=False)  # saloon - corridor
doorway(67, 33, 68, 37, height=3.6, key="A", leaves=False)  # corridor - library
doorway(67, 34, 68, 36, UPPER, plan=upper, key="d")  # portrait gallery - library gallery
doorway(82, 24, 84, 25, UPPER, plan=upper, key="d")  # library gallery - conservatory balcony
doorway(42, 32, 43, 33, height=2.4)         # women's
doorway(46, 32, 47, 33, height=2.4)         # men's
doorway(61, 32, 62, 33, height=2.4)         # security
doorway(49, 42, 50, 44)                     # spare room (west)
doorway(56, 44, 57, 46)                     # spare room (east)
doorway(49, 53, 50, 55)                     # corridor - dining hall
doorway(56, 56, 57, 58)                     # corridor - range
doorway(51, 62, 55, 63, height=3.4)         # corridor - pavilion

for text, x, y, z, facing in (
    ("BALLROOM CASINO", 40.08, 5, 3.45, 0), ("CONSERVATORY", 65.92, 5, 3.45, 180),
    ("ENTRANCE HALL", 38.92, 5, 3.45, 180), ("ENTRANCE HALL", 67.08, 5, 3.45, 0),
    ("PRIVATE PARTY", 7, 23.92, 3.45, 270), ("KITCHEN", 20, 23.92, 3.45, 270), ("SALOON", 34, 23.92, 4.05, 270),
    ("DINING HALL", 35, 46.92, 4.02, 270), ("ENTRANCE HALL", 53, 25.08, 3.45, 90),
    ("WOMEN", 42.5, 33.08, 2.8, 90), ("MEN", 46.5, 33.08, 2.8, 90), ("SECURITY", 61.5, 33.08, 2.8, 90),
    ("SALOON", 40.08, 35, 3.7, 0), ("LIBRARY", 66.92, 35, 3.7, 180),
    ("SPARE ROOM", 50.08, 43, 3.45, 0), ("SPARE ROOM", 55.92, 45, 3.45, 180),
    ("DINING HALL", 50.08, 54, 3.45, 0), ("TARGET RANGE", 55.92, 57, 3.45, 180), ("GARDEN PAVILION", 53, 61.92, 3.72, 270),
    ("LIBRARY GALLERY", 66.92, 35, UPPER + 3.35, 180), ("CONSERVATORY", 83, 25.08, UPPER + 3.35, 90),
):
    sign(text, x, y, z, facing)


# --- Lighting -------------------------------------------------------------------

def light(x, y, z, radius, power):
    lights.append(dict(x=round(x, 2), y=round(y, 2), z=z, radius=radius, power=power))


def chandelier(x, y, z, width, radius, power):
    chandeliers.append(dict(x=x, y=y, z=z, width=width))
    light(x, y, z + .4, radius, power)


def sconces(points, z, radius, power):
    """Brass wall lamps: (x, y, facing) on a wall."""
    for x, y, facing in points:
        dx, dy = math.cos(math.radians(facing)), math.sin(math.radians(facing))
        def part(out, half, low, high, tex):
            detail(x + dx * out - half, y + dy * out - half, x + dx * out + half, y + dy * out + half, z + high, tex, base=z + low)
        part(.03, .06, -.2, .08, "brass")
        detail(min(x, x + dx * .2) - .015, min(y, y + dy * .2) - .015, max(x, x + dx * .2) + .015, max(y, y + dy * .2) + .015, z - .04, "brass", base=z - .07)
        part(.2, .045, -.07, .02, "brass")
        part(.2, .06, .02, .26, "flame")
        part(.2, .075, .26, .29, "brass")
        light(x + dx * .5, y + dy * .5, z + .3, radius, power)


# --- Furniture --------------------------------------------------------------------

def column(x, y, base, top, radius, shaft="pillarMarble", trim="creamStone"):
    box(x - radius, y - radius, x + radius, y + radius, top, trim, base=base, side=shaft, kind="column", collisionRadius=radius)


def balustrade(x0, y0, x1, y1, z, rail="creamStone", posts="creamStone"):
    """A run of balusters along the longer side, `z` its floor."""
    box(x0, y0, x1, y1, z + 1.02, rail, base=z, side=posts, kind="balustrade")


def ironrail(x0, y0, x1, y1, z):
    box(x0, y0, x1, y1, z + 1.02, "banisterWood", base=z, side="iron", kind="ironRail")


def chair(x, y, facing, name="Chair", z=None):
    g = dict(name=name, x=round(x, 2), y=round(y, 2), facing=facing, art="party_chair")
    if z:
        g["z"] = z
    guests.append(g)


def guest(name, x, y, facing, art, **extra):
    guests.append(dict(name=name, x=x, y=y, facing=facing, art=art, **extra))


def pedestal(x, y, art, facing, height=1.1, half=.42, base=0.0, tex="creamStone"):
    box(x - half - .08, y - half - .08, x + half + .08, y + half + .08, base + .16, tex, base=base)
    box(x - half, y - half, x + half, y + half, base + height - .12, tex, base=base + .16)
    box(x - half - .07, y - half - .07, x + half + .07, y + half + .07, base + height, tex, base=base + height - .12)
    if art:
        guest("Statue", x, y, facing, art, z=round(base + height, 2))


def lantern(x, y, z, radius=8, power=8, post=0.0):
    """A square brass lantern; `post` puts it on a pole of that height."""
    if post:
        box(x - .05, y - .05, x + .05, y + .05, z + post, "iron", base=z)
        detail(x - .14, y - .14, x + .14, y + .14, z + .12, "iron", base=z)
        z += post
    detail(x - .17, y - .17, x + .17, y + .17, z + .06, "brass", base=z)
    detail(x - .09, y - .09, x + .09, y + .09, z + .44, "flame", base=z + .06)
    for dx in (-.15, .15):
        for dy in (-.15, .15):
            detail(x + dx - .02, y + dy - .02, x + dx + .02, y + dy + .02, z + .5, "brass", base=z + .06)
    detail(x - .2, y - .2, x + .2, y + .2, z + .56, "brass", base=z + .5)
    detail(x - .08, y - .08, x + .08, y + .08, z + .68, "brass", base=z + .56)
    light(x, y, z + .5, radius, power)


def bench(x0, y0, x1, y1, tex="banisterWood", z=0.0):
    box(x0, y0, x1, y1, z + .46, tex, base=z + .36)
    if x1 - x0 > y1 - y0:
        for x in (x0 + .1, x1 - .2):
            detail(x, y0 + .05, x + .1, y1 - .05, z + .36, "iron", base=z)
    else:
        for y in (y0 + .1, y1 - .2):
            detail(x0 + .05, y, x1 - .05, y + .1, z + .36, "iron", base=z)


# Seats around a station, as (dx, dy, facing) with the guests' side south.
STATIONS = {
    "blackjack": (2.4, 1.2, 5), "baccarat": (4.2, 1.6, 7), "three-card-poker": (2.4, 1.2, 4), "roulette": (2.8, 1.575, 4),
    "craps": (3.7, 1.7, 0), "holdem": (2.8, 1.4, 4), "stud": (2.8, 1.4, 4), "draw": (2.4, 1.35, 3), "chemin-de-fer": (4.2, 1.6, 7),
    "chuck-a-luck": (2.4, 1.2, 4),
}


def table(game, x, y, facing=270, seated=(), dealer="female_staff", chairs=True):
    """A game station with chairs on its guests' side and a dealer opposite. `seated` guests take the first chairs."""
    fixtures.append(dict(type="gameTable", game=game, x=x, y=y, facing=facing))
    t = math.radians(facing + 90)

    def put(dx, dy, look, art, name):
        guests.append(dict(name=name, x=round(x + dx * math.cos(t) - dy * math.sin(t), 2), y=round(y + dx * math.sin(t) + dy * math.cos(t), 2),
                           facing=(look + facing + 90) % 360, art=art))

    if game in STATIONS:
        w, d, count = STATIONS[game]
        for i in range(count if chairs else 0):
            dx = (i - (count - 1) / 2) * (w - .3) / max(1, count - 1)
            art = seated[i] if i < len(seated) else None
            put(dx, -d / 2 - .45, 90, art or "party_chair", "Seated guest" if art else "Chair")
        if dealer:
            put(0, d / 2 + .5, 270, dealer, "Dealer")
    elif chairs:  # four-handed and round tables: a chair on each side
        reach = {"liars-dice": 1.3}.get(game, 1.12)
        for i, (dx, dy, look) in enumerate(((0, -reach, 90), (reach, 0, 180), (0, reach, 270), (-reach, 0, 0))):
            art = seated[i] if i < len(seated) else None
            put(dx, dy, look, art or "party_chair", "Seated guest" if art else "Chair")


LADY, GENT = "female_guest_seated", "male_guest_seated"

# --- The Entrance Hall: twin curved stairs, after the owner's reference ---------------

fixtures += [
    dict(type="frontDoors", x=53, y=1),
    dict(type="frontDesk", x=53, y=6.7),
    dict(type="fountain", x=53, y=12.6),
    dict(type="curvedStairs", x=53, y=11),
]
guest("Mr. Quill (front desk)", 53, 7.8, 270, "hooded_keeper")
decal("medallion", 53, 12.6, .012, 15, 15, 90, flat=True)
detail(51.3, 1.02, 54.7, 5.95, .014, "carpet")
for side in (-1, 1):
    # At the stairs' feet: statues on plinths beside the balustrade, lanterns by the wall.
    x = 53 + side * 9.3
    pedestal(x, 10.3, "statue_lady" if side < 0 else "statue_gentleman", 270, height=1.35)
    lantern(53 + side * 12.55, 10.45, 0, 9, 9, post=2.1)
    # More of the collection along the walls.
    pedestal(53 + side * 12.2, 2.2, "statue_keeper", 0 if side < 0 else 180, height=.9)
    decal("weapons-shield", 53 + side * 12.94, 8.2, 3.6, 2.4, 2.4, 0 if side < 0 else 180)
    decal("weapons-spears", 53 + side * 12.94, 2.4, 4.0, 2.2, 2.6, 0 if side < 0 else 180)
    # Trophies follow the round wall above the stairs.
    for angle, art, z, size in ((24, "weapons-spears", 5.0, 2.5), (43, "weapons-shield", 5.9, 2.6), (62, "weapons-spears", 6.5, 2.3)):
        a = math.radians(angle if side > 0 else 180 - angle)
        r = 12.9
        decal(art, 53 + r * math.cos(a), 11 + r * math.sin(a), z, size, size, math.degrees(a) + 180)
    # The passage under the landing: relief panels and columns either side of the lower door.
    decal("relief", 53 + side * 2.35, 23.94, .75, 1.9, 2.0, 270)
    column(53 + side * 1.45, 20.75, 0, 4.1, .2, shaft="greenMarble")
    column(53 + side * 2.75, 20.45, 0, 4.1, .2, shaft="greenMarble")
    # Upstairs, dark columns frame the upper door, with lamps on the balustrade.
    column(53 + side * 1.55, 23.68, UPPER, TALL, .2, shaft="greenMarble")
    column(53 + side * 3.0, 23.5, UPPER, TALL, .2, shaft="greenMarble")
    lantern(53 + side * 2.6, 20.23, UPPER + 1.1, 9, 8)
    # Wall sconces by the side doors.
sconces([(40, 7, 0), (40, 3, 0), (66, 7, 180), (66, 3, 180)], 2.3, 6, 6)
for side in (-1, 1):
    decal("skylight", 53 + side * 2.3, 23.95, 7.0, 1.4, 1.8, 270)
decal("skylight", 53, 23.95, UPPER + 3.3, 1.8, 1.1, 270)
chandelier(53, 12.6, 6.6, 3.6, 15, 10)
chandelier(53, 4.4, 6.6, 2.8, 12, 9)
light(53, 21.8, 3.2, 6, 4)
light(53, 21.6, 7.9, 9, 7)
light(44, 17, 6.8, 9, 6)
light(62, 17, 6.8, 9, 6)

# --- The Ballroom Casino ----------------------------------------------------------------

# An aisle from the hall runs west along y 3 - 7; three rows of tables stand north of it.
table("craps", 34.6, 9.6, dealer="male_staff")
table("roulette", 28.2, 9.6, seated=(LADY, None, GENT))
table("blackjack", 21.8, 9.6, seated=(None, GENT, None, LADY))
table("baccarat", 15.2, 9.6, seated=(GENT, LADY))
table("three-card-poker", 8.6, 9.6)
table("holdem", 34.6, 14.8, seated=(GENT, None, LADY), dealer="male_staff")
table("stud", 28.2, 14.8, dealer="male_staff")
table("draw", 21.8, 14.8, seated=(None, LADY))
table("chemin-de-fer", 15.2, 14.8, seated=(None, None, GENT), dealer="male_staff")
table("liars-dice", 8.6, 14.8, seated=(GENT,))
table("chuck-a-luck", 21.8, 20)
table("mahjong", 15.2, 19.8, seated=(LADY, None, GENT))
table("riichi", 8.6, 19.8)
table("big-six", 2.1, 8.2, facing=0, chairs=False)
guest("Big Six attendant", 2.05, 9.9, 0, "male_staff")
table("slots", 32.5, 1.45, facing=90, chairs=False)
table("video-poker", 22.5, 1.45, facing=90, chairs=False)
for x in range(29, 37):
    column(x + .0, 2.35, 0, .62, .17, shaft="brass", trim="leather")
for x in range(20, 26):
    column(x + .0, 2.35, 0, .62, .17, shaft="brass", trim="leather")
# The Counting House cage and the bandstand.
box(8, 1.0, 16, 2.2, 1.1, "greenMarble", side="tableWood")
detail(8, 2.05, 16, 2.2, 2.7, "brass", base=1.1, kind="ironRail")
detail(7.9, 1.0, 16.1, 2.3, 2.85, "tableWood", base=2.7)
decal("sign:CASHIER", 12, 2.36, 2.95, 1.7, .34, 90)
guest("Cashier", 12, 1.35, 90, "female_staff")
box(1, 12.4, 4.4, 18.6, .4, "parquet", side="tableWood", walkable=True)
box(1, 12.0, 4.8, 12.4, .2, "tableWood", walkable=True)
box(4.4, 12.4, 4.8, 18.6, .2, "tableWood", walkable=True)
box(1.4, 15.8, 3.0, 17.8, 1.35, "tableWood", base=.4)     # upright piano
detail(3.0, 16.0, 3.3, 17.6, 1.12, "ivory", base=1.02, side="tableWood")
guest("Pianist", 3.8, 16.8, 180, GENT, z=.4)
guest("Singer", 3.6, 14.4, 0, "female_guest", z=.4)
decal("curtain", 1.06, 15.5, .4, 6.2, 4.6, 0)
for y in (6.9, 21.6):
    for x in (5.4, 11.9, 18.5, 25.0, 31.4):
        column(x, y, 0, TALL, .32)
for x in (8, 20, 32):
    for y in (5.2, 12.4, 19.4):
        chandelier(x, y, 6.2, 3, 12, 10)
sconces([(39, 9.5, 180), (39, 15, 180), (39, 21, 180), (1, 22, 0), (1, 5, 0)] + [(x, 24, 270) for x in (4, 10, 16, 24, 29)], 2.4, 5, 5)
for x, art in ((12.7, "portrait-1"), (26.5, "portrait-2"), (16.5, "portrait-4")):
    decal(art, x, 23.94, 3.4, 1.5, 2.0, 270)
guest("Strolling gentleman", 10, 5, 0, "male_guest_walk", walkTo=dict(x=30, y=5))
guest("Strolling lady", 27, 22.6, 180, "female_guest_walk", walkTo=dict(x=10, y=22.6))
guest("Colonel", 32.9, 8.1, 70, "masked_guest")
guest("Dice player", 34.9, 8.1, 90, "female_guest")
guest("Dice player", 36.2, 8.2, 110, "masked_guest")
guest("Slots player", 31, 2.7, 270, "masked_guest")
guest("Dancer", 33.6, 19.4, 0, "masked_guest")
guest("Dancer", 34.4, 19.4, 180, "female_guest")
guest("Waiter", 26.5, 12.2, 200, "male_staff")

# --- Private Party ------------------------------------------------------------------------

fixtures.append(dict(type="privateTable", x=7, y=31))
chair(7, 29.3, 90, "Empty chair")
guest("Private Party lady", 5, 29.3, 90, LADY)
guest("Private Party gentleman", 9, 29.3, 90, GENT)
guest("Private Party member", 5, 32.7, 270, GENT)
guest("Private Party hostess", 9, 32.7, 270, LADY)
for x, art, name in ((5.2, "security_black", "Private Party security - Black guard"), (8.8, "security_white", "Private Party security - white guard")):
    guest(name, x, 23.3, 270, art, turns=True)
    box(x - .25, 23.05, x + .25, 23.55, 1.9, "tableWood", hidden=True)
chandelier(7, 31, 3.3, 2, 8, 10)
light(7, 26.8, 3.6, 5, 6)

# --- Kitchen and cellar --------------------------------------------------------------------

box(22.9, 26.2, 24, 33.6, .92, "enamel", side="iron")                 # ranges along the east wall
for i in range(5):
    detail(23.05, 26.5 + i * 1.45, 23.85, 27.5 + i * 1.45, .95, "iron", base=.92)
box(22.7, 26.0, 24, 33.8, 2.75, "copper", base=2.15, solid=False)     # hood
detail(23.3, 28, 24, 31.8, 4.0, "copper", base=2.75)
box(18.4, 29, 20.6, 39, .92, "enamel", side="banisterWood")           # preparation table
for y in range(30, 39, 2):
    detail(19.1, y - .2, 19.7, y + .2, 1.12, "copper", base=.92)
box(14, 37, 14.8, 46, .92, "enamel", side="tableWood")                # sinks and counter
detail(14.1, 40.2, 14.7, 41.6, .94, "iron", base=.92)
box(14, 37, 14.4, 46, 2.5, "banisterWood", base=1.6, solid=False)
box(16.2, 46.1, 22.8, 47, 2.4, "banisterWood")                        # larder shelves
box(22.9, 35.2, 24, 38.4, 2.2, "enamel")                              # cold store
guest("Cook", 21.7, 30, 0, "male_staff")
guest("Kitchen maid", 17.6, 35, 0, "female_staff")
light(19.5, 28.5, 3.4, 8, 8)
light(19.5, 35.5, 3.4, 8, 8)
light(19.5, 42.5, 3.4, 8, 8)
# Down to the cellar: 21 treads north from the kitchen's south end, then the cellar floor.
for i in range(21):
    y = 26 + i * 8 / 22
    box(14, y, 16, y + 8 / 22, -(i + 1) * 4 / 22, "slate", base=CELLAR, side="brick", walkable=True, kind="stair")
ironrail(16, 26.0, 16.12, 34.1, 0)
ironrail(14, 34.0, 16.12, 34.12, 0)
for x in (6, 10, 14, 18):                                              # wine racks and barrels
    box(x, 40, x + .7, 45.2, CELLAR + 2.4, "banisterWood", base=CELLAR, side="tableWood")
for i in range(4):
    x = 4.0 + i * 1.5
    box(x, 36.2, x + 1.1, 37.4, CELLAR + 1.1, "banisterWood", base=CELLAR, side="planks")
light(15, 35, CELLAR + 2.6, 7, 9)
light(20, 41, CELLAR + 2.8, 8, 9)
light(12.4, 41, CELLAR + 2.8, 7, 8)
light(5, 40, CELLAR + 2.8, 7, 8)

# --- Saloon ----------------------------------------------------------------------------------

box(28, 25, 28.75, 40, 1.05, "planks", side="tableWood")
detail(27.9, 25, 28.95, 40.1, 1.12, "banisterWood", base=1.05)
detail(28.8, 25, 28.9, 40, .22, "brass", base=.16)
for i in range(9):
    column(29.5, 26.2 + i * 1.55, 0, .76, .19, shaft="brass", trim="leather")
box(25, 26, 25.5, 40, 1.0, "tableWood")
for i in range(4):
    decal("backbar", 25.06, 27.75 + i * 3.5, 1.0, 3.4, 2.5, 0)
guest("Otto (bartender)", 26.7, 32.5, 0, "male_staff")
guest("Bar regular", 29.5, 28.4, 180, "masked_guest")
guest("Bar regular", 29.5, 34.2, 200, "female_guest")
table("go-fish", 36.7, 28, seated=(LADY,))
table("solitaire", 33, 29.6)
table("slapjack", 36.7, 31.4)
table("war", 33, 40.6, seated=(GENT, None))
table("rat-screw", 36.7, 39.4)
table("durak", 36.7, 43.2, seated=(None, None, GENT))
box(30.6, 45.6, 32.0, 46.9, 1.3, "tableWood")                          # saloon piano
for x, y in ((29.5, 27.2), (29.5, 32.4), (29.5, 37.6), (35.4, 29.8), (35.4, 35), (35.4, 41.4)):
    light(x, y, 3.6, 7, 8)
decal("portrait-3", 38.94, 41.2, 2.4, 1.2, 1.6, 180)

# --- Bathrooms and security ----------------------------------------------------------------------

for x0, mirrored in ((40, False), (45, True)):
    for i in range(3):   # stalls along the south wall
        x = x0 + i * 1.34
        detail(x + 1.28, 25, x + 1.34, 26.7, 2.2, "enamel", base=.15)
        detail(x + .05, 26.64, x + .32, 26.7, 2.2, "enamel", base=.15)
        detail(x + 1.05, 26.64, x + 1.28, 26.7, 2.2, "enamel", base=.15)
        box(x + .42, 25.1, x + .9, 25.75, .44, "enamel")
        detail(x + .42, 25.0, x + .9, 25.2, 1.0, "enamel", base=.44)
    side = x0 + 3.45 if mirrored else x0
    box(side, 28.2, side + .55, 30.8, .86, "greenMarble", side="enamel")
    for i in range(3):
        detail(side + .12, 28.4 + i * .85, side + .43, 28.95 + i * .85, .88, "enamel", base=.86)
    decal("mirror", x0 + 3.95 if mirrored else x0 + .05, 29.5, 1.2, 2.4, 1.1, 180 if mirrored else 0)
    light(x0 + 2, 27.5, 3.0, 5, 8)
    light(x0 + 2, 30.4, 3.0, 5, 7)
box(59, 27.4, 62.4, 28.4, .78, "leather", side="tableWood")
box(66.3, 26, 67, 31, 2.2, "tableWood")                                 # key and gun cabinets
box(57, 25, 57.6, 29, 2.0, "iron")                                      # lockers
decal("keyboard", 62.5, 25.06, 1.3, 2.6, 1.4, 90)
guest("Head of security", 60.7, 26.6, 90, "security_black", turns=True)
light(62, 28.5, 3.2, 8, 9)

# --- Corridors, upstairs gallery and the spare rooms ---------------------------------------------------

for y in (28, 35, 42, 49, 56):
    chandelier(53, y, 3.05, 1.1, 7.5, 9)
for x in (42.5, 47, 59, 63.8):
    light(x, 35, 3.4, 6, 8)
detail(51.4, 25, 54.6, 62, .012, "carpet")
for i, (x, y, facing) in enumerate(((50.06, 29, 0), (55.94, 29, 180), (50.06, 39.8, 0), (55.94, 40, 180), (50.06, 49, 0), (55.94, 50, 180), (50.06, 58.6, 0))):
    decal("portrait-%d" % (i % 5 + 1), x, y, 1.45, 1.1, 1.5, facing)
for i, (x, y, facing) in enumerate(((50.06, 27.5, 0), (50.06, 31, 0), (50.06, 34.8, 0), (55.94, 27.5, 180), (55.94, 31, 180), (53, 36.94, 270), (58.5, 36.94, 270), (62.5, 36.94, 270), (60, 33.06, 90), (64, 33.06, 90))):
    decal("portrait-%d" % (i % 5 + 1), x, y, UPPER + 1.4, 1.5, 2.0, facing)
for x, y in ((53, 28), (53, 34.5), (59, 35), (64.4, 35)):
    chandelier(x, y, UPPER + 2.6, 1.4, 7.5, 10)
bench(52, 31.6, 54, 32.1, "leather", z=UPPER)
light(44.5, 42.5, 3.2, 8, 9)
light(62, 42, 3.2, 8, 9)
light(62, 47.5, 3.2, 7, 8)
pedestal(54.9, 60.6, "statue_keeper", 225, height=.8)
pedestal(51.1, 60.6, "statue_lady", 315, height=.8)
guest("Pemberton", 54.8, 36.4, 200, "male_staff", turns=True)
guest("Corridor guest", 51.5, 47, 90, "female_guest_walk", walkTo=dict(x=51.5, y=58))

# --- Library --------------------------------------------------------------------------------------------------

fixtures.append(dict(type="lift", x=69.5, y=26.5))
box(68, 27.86, 68.2, 28, 2.4, "iron", side="iron", kind="ironRail")
for z in (0, UPPER):                                                    # lift cage posts
    for x, y in ((68.08, 27.92), (70.92, 27.92), (70.92, 25.08)):
        detail(x - .06, y - .06, x + .06, y + .06, z + (3.9 if z == 0 else 4.4), "iron", base=z)
for x, y, name, seated in ((77.2, 31.6, "bridge", (LADY, None, GENT)), (77.2, 37.6, "euchre", ()), (77.2, 43.8, "spades", (GENT,)),
                           (87.6, 31.6, "hearts", ()), (87.6, 37.6, "canasta", (None, LADY)), (87.6, 43.8, "gin-rummy", ())):
    detail(x - 1.9, y - 1.9, x + 1.9, y + 1.9, .014, "carpet")
    table(name, x, y, seated=seated)
    light(x, y, 3.2, 6, 10)
for y in (29.6, 34.6, 39.6, 44.4):                                       # freestanding stacks down the middle
    box(82.05, y, 82.75, y + 2.6, 2.5, "tableWood", side="books", kind="bookcase")
for y in (33, 41):
    chandelier(82.4, y, 6.4, 3, 13, 9)
box(91.6, 28.8, 92.8, 30.0, 1.3, "banisterWood", kind="globe", collisionRadius=.6)
for x in (72.5, 78, 86.5, 92):
    light(x, 26.5, 3.4, 5, 8)
    light(x, 49.5, 3.4, 5, 8)
for y in (32, 39, 45):
    light(95.5, y, 3.4, 5, 8)
for y in (40, 45):
    light(69.5, y, 3.4, 5, 8)
light(69.4, 30.4, 5.5, 8, 8)
for x, y in ((75, 26.6), (88, 26.6), (75, 49.4), (88, 49.4), (95.4, 32), (95.4, 43), (69.6, 36), (69.6, 45)):
    light(x, y, UPPER + 3, 7, 8)
# Gallery balustrades (the lift's gate covers the gap at x 71).
balustrade(71, 27.86, 94, 28.0, UPPER, "banisterWood", "banisterWood")
balustrade(94, 27.86, 94.14, 48.14, UPPER, "banisterWood", "banisterWood")
balustrade(70.86, 48, 94.14, 48.14, UPPER, "banisterWood", "banisterWood")
balustrade(70.86, 33, 71, 48.14, UPPER, "banisterWood", "banisterWood")
balustrade(68, 33, 71, 33.14, UPPER, "banisterWood", "banisterWood")
for x, y in ((71.1, 28.1), (77, 28.1), (83, 28.1), (89, 28.1), (93.9, 28.1), (93.9, 34.5), (93.9, 41), (93.9, 47.9), (88, 47.9), (82, 47.9), (76, 47.9), (71.1, 47.9), (71.1, 42), (71.1, 37.2)):
    column(x, y, 0, LOWER, .16, shaft="planksUpper", trim="banisterWood")
guest("Prof. Oyelaran", 81.2, 36.4, 0, "masked_guest")
guest("Reader", 90.8, 47, 90, "female_guest")
guest("Gallery visitor", 85, 26, 270, "female_guest_walk", z=UPPER, walkTo=dict(x=92, y=26))

# --- Conservatory: garden games -------------------------------------------------------------------------------

# Croquet: a 13 x 9 m court with six hoops and a peg.
box(71, 2, 84, 11, .035, "lawn", side="hedge", solid=False)
decal("lawn-lines", 77.5, 6.5, .04, 12.4, 8.4, 90, flat=True)
for x, y in ((73.4, 4), (73.4, 9), (81.6, 4), (81.6, 9), (75.4, 6.5), (79.6, 6.5)):
    for dx in (-.16, .16):
        detail(x + dx - .018, y - .018, x + dx + .018, y + .018, .42, "enamel")
    detail(x - .178, y - .018, x + .178, y + .018, .44, "enamel", base=.4)
detail(77.47, 6.47, 77.53, 6.53, .6, "flame")
for i, tex in enumerate(("velvet", "glass", "flame", "iron")):
    detail(76 + i * .5, 7.4 + (i % 2) * .5, 76.1 + i * .5, 7.5 + (i % 2) * .5, .14, "enamel" if tex == "glass" else tex, base=.04)
# Giant chess: 0.75 m squares.
decal("chessboard", 90.5, 6, .02, 7, 7, 90, flat=True)
fixtures.append(dict(type="gardenChess", x=90.5, y=6))
# Boules on gravel, inside a low curb.
box(71, 12.4, 84, 15.9, .02, "gravel", solid=False)
for a in ((70.9, 12.3, 84.1, 12.4), (70.9, 15.9, 84.1, 16.0), (70.9, 12.4, 71, 15.9), (84, 12.4, 84.1, 15.9)):
    detail(*a, .12, "banisterWood")
for x, y in ((79.5, 14.4), (80.1, 13.6), (81.2, 14.9), (80.6, 14.2)):
    detail(x, y, x + .1, y + .1, .12, "iron", base=.02)
detail(80.4, 14.0, 80.45, 14.05, .07, "flame", base=.02)
# Shuffleboard, 12 x 1.85 m.
decal("shuffleboard", 77.5, 18.2, .02, 12, 1.85, 90, flat=True)
# Nine-pin skittles alley, 10 x 1.5 m.
box(86, 11.4, 96, 12.9, .03, "parquet", side="tableWood", solid=False)
for x, y in ((94.6, 12.15), (94.85, 11.9), (94.85, 12.4), (95.1, 11.65), (95.1, 12.15), (95.1, 12.65), (95.35, 11.9), (95.35, 12.4), (95.6, 12.15)):
    detail(x - .05, y - .05, x + .05, y + .05, .36, "ivory", base=.03)
box(95.95, 11.3, 96.1, 13.0, .7, "tableWood")
# Quoits and hoopla.
for x, y in ((92.5, 15.4), (93.6, 16.4), (92.5, 17.4)):
    detail(x - .35, y - .35, x + .35, y + .35, .06, "banisterWood")
    detail(x - .03, y - .03, x + .03, y + .03, .55, "brass", base=.06)
box(86.6, 14.9, 86.75, 17.9, .5, "banisterWood")
# Benches, planting and the balcony.
for y in (6.5, 14.2):
    bench(68.0, y, 68.5, y + 1.6)
bench(85.0, 5.0, 85.5, 6.8)
bench(76, 20.2, 78, 20.7)
bench(87, 19.6, 89, 20.1)
for x, y, kind in ((67.7, 2, "palm"), (67.7, 9.3, "fern"), (67.7, 11.6, "palm"), (67.7, 19.4, "palm"), (84.9, 2, "palm"), (84.9, 9.8, "fern"), (96.2, 1.8, "palm"),
                   (96.2, 10, "palm"), (85, 15.5, "fern"), (85, 18.8, "palm"), (96.2, 19.6, "palm"), (72, 20.4, "fern"), (81.6, 20.4, "palm"), (91.4, 20.2, "fern"),
                   (68, 23.2, "fern"), (96.2, 23.2, "fern")):
    fixtures.append(dict(type=kind, x=x, y=y))
for x in (70, 76, 82, 88, 94):
    column(x, 21.15, 0, LOWER, .13, shaft="iron", trim="iron")
ironrail(67, 21.0, 97, 21.12, UPPER)
for x, y in ((70, 7), (77.5, 4), (77.5, 9.4), (85, 7), (91, 6), (77.5, 14.2), (77.5, 18.3), (91, 13), (90, 17.5), (69.4, 15.6)):
    light(x, y, 5.4, 9, 6)
for x, y in ((69.2, 3.2), (85.2, 12.2), (85.2, 3.4), (69.2, 17.4), (95.9, 14.4)):
    lantern(x, y, 0, 7, 7, post=2.3)
for x in (71, 78, 85, 92):
    light(x, 22.6, 3.5, 5, 8)
    light(x, 22.6, UPPER + 2.8, 6, 6)
for x in (74, 90):                                                       # tea tables under the balcony
    box(x - .45, 22.35, x + .45, 23.25, .74, "ivory", side="iron", kind="roundTable", collisionRadius=.45)
    chair(x - 1, 22.8, 0)
    chair(x + 1, 22.8, 180)
guest("Croquet player", 74.6, 5.4, 40, "masked_guest")
guest("Croquet player", 79.8, 8.4, 200, "female_guest")
guest("Chess player", 90.5, 1.6, 90, "female_guest")
guest("Boules player", 72.4, 13.8, 0, "masked_guest")
guest("Conservatory guest", 70.1, 19.8, 270, "male_guest_walk", walkTo=dict(x=70.1, y=8))

# --- Dining hall -----------------------------------------------------------------------------------------------------

for y in (52.3, 57.7):
    box(20, y - .75, 43, y + .75, .78, "ivory", base=.7, side="ivory")
    detail(20.0, y - .76, 43.0, y + .76, .72, "velvet", base=.34)
    for x in range(21, 43, 3):
        detail(x - .08, y - .5, x + .08, y + .5, .7, "tableWood")
    for i in range(12):
        x = 21.3 + i * 1.85
        seated = {1: LADY, 6: GENT}.get(i) if y < 55 else {4: GENT, 9: LADY}.get(i)
        guests.append(dict(name="Diner" if seated else "Chair", x=round(x, 2), y=y - 1.2, facing=90, art=seated or "party_chair"))
        guests.append(dict(name="Chair", x=round(x, 2), y=y + 1.2, facing=270, art="party_chair"))
        detail(x - .16, y - .62, x + .16, y - .3, .795, "enamel", base=.78)
        detail(x - .16, y + .3, x + .16, y + .62, .795, "enamel", base=.78)
    chair(19.4, y, 0)
    chair(43.6, y, 180)
    for x in (24, 31.5, 39):
        detail(x - .05, y - .05, x + .05, y + .05, 1.15, "brass", base=.78)
        detail(x - .3, y - .03, x + .3, y + .03, 1.18, "brass", base=1.12)
        for dx in (-.28, 0, .28):
            detail(x + dx - .02, y - .02, x + dx + .02, y + .02, 1.42, "ivory", base=1.18)
            detail(x + dx - .02, y - .025, x + dx + .02, y + .025, 1.5, "flame", base=1.42)
        light(x, y, 1.7, 4.5, 5)
for x in (20, 31.5, 43):
    chandelier(x, 55, 4.1, 2.4, 10, 9)
box(14, 53, 15, 57, 2.2, "ivory", side="ivory")                          # fireplace
detail(14.98, 53.8, 15.02, 56.2, 1.5, "iron")
detail(14.99, 54.3, 15.05, 55.7, .6, "flame", base=.1)
detail(14, 52.8, 15.25, 57.2, 2.35, "ivory", base=2.2)
decal("portrait-5", 14.06, 55, 2.6, 2.1, 2.8, 0)
light(16, 55, 1.2, 6, 8)
for x in (17, 26, 42):                                                   # sideboards
    box(x, 48, x + 3, 48.6, .95, "greenMarble", side="tableWood")
for x in (17, 23, 29, 35, 41, 47):
    decal("window", x, 61.94, 1.2, 1.8, 3.6, 270)
sconces([(x, 48, 90) for x in (24, 30.6, 40)] + [(x, 62, 270) for x in (20, 26, 38, 44)], 2.4, 5, 5)
guest("Dining staff", 45.8, 55, 180, "female_staff")

# --- Target range ---------------------------------------------------------------------------------------------------------

box(57, 52, 65, 62, .012, "parquet", solid=False)
box(64.4, 52, 65, 60.6, 1.0, "banisterWood", side="tableWood")            # firing counter; a gate at the north end
for i in range(5):
    y = 52.95 + i * 1.75
    if i:
        box(62.6, y - .93, 65, y - .87, 2.1, "tableWood")
    fixtures.append(dict(type="target", x=94.4, y=round(y, 2)))
    detail(64.5, y - .3, 64.9, y + .3, 1.03, "leather", base=1.0)
    light(94, y, 3.2, 5, 8)
box(62.6, 60.55, 65, 60.61, 2.1, "tableWood")
for i, top in enumerate((.8, 1.6, 2.4)):
    box(95.2 + i * .6, 52, 95.8 + i * .6, 62, top, "sand")
box(57, 58.8, 57.5, 61.8, 2.1, "tableWood", side="planks")
bench(58.2, 52.2, 61.2, 52.7, "leather")
for x in (60, 68, 76, 85):
    light(x, 57, 3.6, 9, 9)
guest("Range officer", 61.5, 60.9, 250, "male_staff")
guest("Marksman", 63.7, 54.7, 0, "masked_guest")

# --- Garden pavilion --------------------------------------------------------------------------------------------------------

for x in (43.25, 47.8, 51.0, 55.0, 58.2, 62.75):
    column(x, 72.75, 0, 4.2, .2, trim="facade", shaft="facade")
for y in (63.4, 66.4, 69.6):
    column(43.25, y, 0, 4.2, .2, trim="facade", shaft="facade")
    column(62.75, y, 0, 4.2, .2, trim="facade", shaft="facade")
balustrade(43.0, 63, 43.14, 73, 0)
balustrade(62.86, 63, 63, 73, 0)
balustrade(43, 72.86, 51, 73, 0)
balustrade(55, 72.86, 63, 73, 0)
decal("garden-gate", 53, 72.98, 0, 4, 2.9, 270)
for x, y in ((46, 66), (46, 70), (49.4, 68), (56.6, 68), (60, 66), (60, 70)):
    box(x - .5, y - .5, x + .5, y + .5, .74, "ivory", side="iron", kind="roundTable", collisionRadius=.5)
    chair(x - 1.05, y, 0)
    chair(x + 1.05, y, 180)
    chair(x, y - 1.05, 90)
for x, y in ((46.6, 68), (53, 65.4), (53, 70.4), (59.6, 68)):
    detail(x - .02, y - .02, x + .02, y + .02, 4.2, "iron", base=3.2)
    lantern(x, y, 2.6, 8, 9)
for x, y in ((44.2, 64.2), (61.8, 64.2), (44.2, 71.8), (61.8, 71.8)):
    fixtures.append(dict(type="fern", x=x, y=y))
guest("Smoker", 57.8, 71.6, 90, "masked_guest")
guest("Pavilion guest", 48.2, 71.4, 100, "female_guest")

# --- Write ------------------------------------------------------------------------------------------------------------------------


def rows(plan):
    return ["".join(plan[y]) for y in reversed(range(H))]


def compact(items):
    return "[\n" + ",\n".join("\t\t" + json.dumps(i, separators=(", ", ": ")) for i in items) + "\n\t]"


used = set("".join(rows(ground) + rows(upper) + rows(cellar)))
missing = [s["key"] for s in sectors if s["key"] not in used]
assert not missing, "rooms never drawn: %s" % missing
out = ROOT / "res" / "maps" / "manor.json"
parts = [
    '"format": "crown-and-card-map"', '"version": 2', '"name": "Dodriec Manor"',
    '"start": {"x": 53, "y": 4, "facing": 90}',
    '"rows": ' + compact(rows(ground)),
    '"storeys": [\n\t\t{"name": "Upper Floor", "rows": %s},\n\t\t{"name": "Cellar", "rows": %s}\n\t]' % (compact(rows(upper)), compact(rows(cellar))),
] + ['"%s": %s' % (k, compact(v)) for k, v in (("sectors", sectors), ("fixtures", fixtures), ("props", props), ("guests", guests),
                                               ("lights", lights), ("chandeliers", chandeliers), ("decals", decals))]
out.write_text("{\n\t" + ",\n\t".join(parts) + "\n}\n", encoding="utf-8", newline="\n")
print("%s: %d x %d m, %d rooms, %d props, %d fixtures, %d guests and chairs, %d lights, %d pictures"
      % (out.relative_to(ROOT), W, H, len(sectors), len(props), len(fixtures), len(guests), len(lights), len(decals)))
print("decal art:", sorted({d["art"] for d in decals}))
