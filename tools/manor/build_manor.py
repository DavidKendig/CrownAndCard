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
THIRD = 9.0   # the third floor
ATTIC = 12.4  # and its ceilings
SECRET_WALLS = "clear"  # glass for trying the secret rooms out; "solid" hides them for players

ground = [["#"] * W for _ in range(H)]
upper = [["#"] * W for _ in range(H)]
third = [["#"] * W for _ in range(H)]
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


# The Entrance Hall keeps the first manor's colors: deep red damask over dark paneling, navy and ivory marble.
sector("F", "Entrance Hall", TALL, "marble", "coffer", "damask", "damaskUpper", 8, visibility=.22)
sector("B", "Ballroom Casino", TALL, "casinoCarpet", "coffer", "damask", "damaskUpper", 10, visibility=.24)
sector("V", "Conservatory", TALL, "slate", "glass", "glass", "glass", 10, visibility=.2, innerTex="facade", edgeTex="iron")
sector("v", "Conservatory", LOWER, "slate", "plankCeiling", "glass", "glass", 11, visibility=.2, innerTex="facade")
sector("P", "Private Party", 4.5, "partyFloor", "partyCeiling", "partyWall", "partyWall", 11, visibility=.35)
sector("K", "Kitchen", 4.0, "kitchenTile", "tinCeiling", "tileWall", "tileUpper", 11, visibility=.35)
sector("s", "Cellar Stairs", 4.0, "slate", "tinCeiling", "tileWall", "tileUpper", 11, floor=CELLAR, visibility=.4)
sector("S", "Saloon", LOWER, "parquet", "plankCeiling", "planks", "planksUpper", 10, visibility=.35)
sector("W", "Women's Bathroom", 3.5, "bathroomTile", "tinCeiling", "tileWall", "tileUpper", 10, visibility=.4)
sector("M", "Men's Bathroom", 3.5, "bathroomTile", "tinCeiling", "tileWall", "tileUpper", 10, visibility=.4)
sector("H", "Main Corridor", LOWER, "marble", "coffer", "damask", "damaskUpper", 11, visibility=.32)
sector("Y", "Security", 3.6, "parquet", "tinCeiling", "green", "greenUpper", 12, visibility=.4)
sector("1", "Spare Room (west)", LOWER, "parquet", "coffer", "damask", "damaskUpper", 11, visibility=.35)
sector("2", "Spare Room (east)", LOWER, "parquet", "coffer", "green", "greenUpper", 11, visibility=.35)
sector("L", "Library", TALL, "parquet", "coffer", "books", "books", 10, visibility=.27, edgeTex="fascia")
sector("l", "Library", LOWER, "parquet", "plankCeiling", "books", "booksUpper", 11, visibility=.27)
sector("i", "Library Lift", TALL, "slate", "coffer", "planks", "planksUpper", 12, visibility=.35, edgeTex="fascia")
sector("G", "Dining Hall", 6.0, "parquet", "coffer", "green", "greenUpper", 11, visibility=.28)
sector("T", "Target Range", 4.5, "sand", "plankCeiling", "brick", "brick", 11, visibility=.25)
sector("O", "Garden Pavilion", 4.2, "slate", "plankCeiling", "open", "open", 12, visibility=.22, innerTex="facade")
# Doorways, one kind for each height of door.
sector("D", "Doorway", 3.0, "navyMarble", "plankCeiling", "planks", "planksUpper", 12, visibility=.3)
sector("e", "Low Doorway", 2.4, "navyMarble", "plankCeiling", "planks", "planksUpper", 12, visibility=.3)
sector("g", "Garden Doorway", 3.4, "navyMarble", "plankCeiling", "planks", "planksUpper", 12, visibility=.3)
sector("E", "Double Doorway", 4.4, "navyMarble", "plankCeiling", "planks", "planksUpper", 12, visibility=.3)
sector("A", "Archway", 3.6, "navyMarble", "plankCeiling", "planks", "planksUpper", 12, visibility=.3)
sector("U", "Portrait Gallery", 8.5, "carpet", "coffer", "damask", "damaskUpper", 12, floor=UPPER, visibility=.32)
sector("a", "Library Gallery", TALL, "parquet", "coffer", "books", "booksHigh", 10, floor=UPPER, visibility=.27, edgeTex="fascia")
sector("c", "Conservatory Balcony", TALL, "slate", "glass", "glass", "glass", 10, floor=UPPER, visibility=.2, innerTex="facade", edgeTex="iron")
sector("d", "Upper Doorway", UPPER + 3.0, "navyMarble", "plankCeiling", "planks", "planksUpper", 12, floor=UPPER, visibility=.3)
# The second floor's offices and conference rooms.
sector("h", "Second Floor Hall", 8.5, "carpet", "coffer", "damask", "damaskUpper", 12, floor=UPPER, visibility=.32)
sector("Q", "Stair Hall", 8.5, "carpet", "coffer", "damask", "damaskUpper", 12, floor=UPPER, visibility=.32)
sector("j", "Secretary's Office", 8.5, "parquet", "coffer", "damask", "damaskUpper", 11, floor=UPPER, visibility=.35)
sector("m", "Manager's Office", 8.5, "parquet", "coffer", "planks", "planksUpper", 11, floor=UPPER, visibility=.35)
sector("n", "Accounts Office", 8.5, "parquet", "plankCeiling", "green", "greenUpper", 11, floor=UPPER, visibility=.35)
sector("o", "Records Office", 8.5, "parquet", "plankCeiling", "books", "booksUpper", 11, floor=UPPER, visibility=.35)
sector("p", "Conference Room", 8.5, "parquet", "coffer", "planks", "planksUpper", 11, floor=UPPER, visibility=.32)
sector("r", "Board Room", 8.5, "parquet", "partyCeiling", "damask", "damaskUpper", 11, floor=UPPER, visibility=.32)
sector("t", "Meeting Room", 8.5, "parquet", "coffer", "green", "greenUpper", 11, floor=UPPER, visibility=.35)
sector("k", "Women's Bathroom", 8.0, "bathroomTile", "tinCeiling", "tileWall", "tileUpper", 10, floor=UPPER, visibility=.4)
sector("4", "Men's Bathroom", 8.0, "bathroomTile", "tinCeiling", "tileWall", "tileUpper", 10, floor=UPPER, visibility=.4)
# Between floors: the dumbwaiter's shaft runs from the cellar up; the elevator and the back stairs join the second and third floors.
sector("w", "Dumbwaiter", 12.0, "slate", "plankCeiling", "planks", "planksUpper", 13, floor=CELLAR, visibility=.4)
sector("u", "Elevator", ATTIC, "slate", "coffer", "planks", "planksUpper", 12, floor=UPPER, visibility=.35, edgeTex="fascia")
sector("z", "Back Stairs", ATTIC, "carpet", "coffer", "damask", "damaskUpper", 11, floor=UPPER, visibility=.3, edgeTex="fascia")
# The third floor's bedrooms: the master's, and six for guests. Each has a bathroom of its own.
sector("N", "Third Floor Hall", ATTIC, "carpet", "coffer", "damask", "damaskUpper", 12, floor=THIRD, visibility=.32, edgeTex="fascia")
sector("q", "Bedroom Doorway", THIRD + 2.6, "navyMarble", "plankCeiling", "planks", "planksUpper", 12, floor=THIRD, visibility=.3)
sector("b", "Guest Bathroom", THIRD + 3, "bathroomTile", "tinCeiling", "tileWall", "tileUpper", 10, floor=THIRD, visibility=.4)
sector("x", "Master Bathroom", ATTIC, "bathroomTile", "tinCeiling", "tileWall", "tileUpper", 10, floor=THIRD, visibility=.35)
for key, name, wall, ceiling in (("9", "Master Bedroom", "damask", "partyCeiling"), ("3", "Ruby Bedroom", "damask", "coffer"), ("5", "Topaz Bedroom", "planks", "tinCeiling"),
                                 ("6", "Emerald Bedroom", "green", "coffer"), ("7", "Sapphire Bedroom", "planks", "coffer"), ("8", "Garnet Bedroom", "damask", "coffer"),
                                 ("y", "Onyx Bedroom", "green", "tinCeiling")):
    sector(key, name, ATTIC, "parquet", ceiling, wall, wall + "Upper", 11, floor=THIRD, visibility=.35)
# The secret rooms take their surfaces from what's in them (world.SecretRooms).
sector("I", "Secret Room, 2nd Floor", 8.5, "planks", "plankCeiling", "planks", "planksUpper", 11, floor=UPPER, visibility=.35)
sector("J", "Secret Room, 3rd Floor", ATTIC, "planks", "plankCeiling", "planks", "planksUpper", 11, floor=THIRD, visibility=.35)
sector("C", "Wine Cellar", -.6, "basementFloor", "basementCeiling", "basementWall", "basementWall", 14, floor=CELLAR, visibility=.4)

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
# The rest of the second floor lies over the kitchen, the saloon, the spare rooms and security, clear of the two-story rooms and the dining hall.
fill(upper, "h", 25, 33, 50, 37)
fill(upper, "h", 25, 37, 28, 47)
fill(upper, "Q", 50, 37, 56, 52)
fill(upper, "Q", 47, 42, 50, 47)
for key, x0, y0, x1, y1 in (("j", 25, 25, 32, 32), ("k", 33, 25, 36, 32), ("4", 37, 25, 40, 32), ("m", 41, 25, 49, 32), ("n", 40, 38, 46, 47), ("o", 14, 25, 24, 35),
                            ("p", 29, 38, 39, 47), ("r", 57, 38, 67, 51), ("t", 57, 25, 67, 32), ("I", 14, 36, 24, 45)):
    fill(upper, key, x0, y0, x1, y1)
fill(upper, "u", 47, 38, 50, 41)
fill(upper, "z", 50, 52, 56, 62)
# The third floor.
fill(third, "N", 50, 25, 56, 52)
fill(third, "N", 25, 33, 50, 37)
fill(third, "N", 25, 37, 28, 47)
fill(third, "N", 47, 42, 50, 47)
for key, x0, y0, x1, y1 in (("3", 25, 25, 36, 32), ("5", 37, 25, 49, 32), ("6", 29, 38, 39, 47), ("7", 40, 38, 46, 43), ("8", 14, 25, 24, 35), ("9", 57, 25, 67, 35),
                            ("y", 57, 42, 67, 51), ("J", 14, 36, 24, 45)):
    fill(third, key, x0, y0, x1, y1)
# Bathrooms, cut out of the corners of the guest rooms: 3 x 3 m each inside their own walls.
for x0, y0, x1, y1, bx, by in ((32, 25, 36, 29, 33, 25), (37, 25, 41, 29, 37, 25), (14, 25, 18, 29, 14, 25), (35, 43, 39, 47, 36, 44), (63, 47, 67, 51, 64, 48)):
    fill(third, "#", x0, y0, x1, y1)
    fill(third, "b", bx, by, bx + 3, by + 3)
fill(third, "b", 40, 44, 46, 47)
fill(third, "x", 57, 36, 67, 41)
# Below the kitchen.
fill(cellar, "C", 14, 34, 16, 36)
fill(cellar, "C", 3, 36, 24, 47)
# The dumbwaiter's shaft takes the kitchen's northeast corner on every floor, walled in to the west and the east.
for plan in (ground, upper, third, cellar):
    fill(plan, "#", 21, 45, 25, 47)
fill(cellar, "w", 22, 45, 24, 47)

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


OFF = .012  # how far a picture stands off the box it covers


def front(art, x, y, z, w, h, facing):
    """A painted front on a box face at (x, y)."""
    a = math.radians(facing)
    decal(art, x + OFF * math.cos(a), y + OFF * math.sin(a), z, w, h, facing)


def fronts(art, x0, y0, x1, y1, z, h, facing, count):
    """`count` copies of a front side by side along a face from (x0, y0) to (x1, y1)."""
    for i in range(count):
        t = (i + .5) / count
        front(art, x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, z, round((abs(x1 - x0) + abs(y1 - y0)) / count, 4), h, facing)


def doorway(x0, y0, x1, y1, floor=0.0, height=3.0, plan=None, key="D", leaves=True, trim="tableWood", faces=((0, 1), (1, 0))):
    """An opening through a 1 m wall, with a casing on both faces (`faces`: the west or south one, the east or north one) and its doors standing open in the reveal."""
    fill(plan if plan is not None else ground, key, x0, y0, x1, y1)
    top = floor + height
    along_x = y1 - y0 == 1  # the wall runs east-west
    for near, far in faces:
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
            hinges = ((x0 + .04, y0 + .5, 0), (x1 - .04, y0 + .5, 180))
        else:
            hinges = ((x0 + .5, y0 + .04, 90), (x0 + .5, y1 - .04, 270))
        # A pair of leaves mirror each other; a single door has one.
        for i, (x, y, facing) in enumerate(hinges[:1 if max(x1 - x0, y1 - y0) == 1 else 2]):
            decal("door-low" if height < 2.8 else "door-high" if height > 3.2 else "door", x, y, floor, -.98 if i else .98, height - .02, facing)


def double_doors(x0, y0, x1, y1, into, height=4.4, jamb=.5, ajar=70):
    """Grand double doors through a 1 m wall that runs north-south: carved jambs, a heavy cornice, and a pair of
    leaves standing ajar into the room on the `into` side (1 east, -1 west), so they show from both rooms."""
    fill(ground, "E", x0, y0, x1, y1)
    for a, b in ((y0 - .12, y0 + jamb), (y1 - jamb, y1 + .12)):
        box(x0 - .07, a, x1 + .07, b, height, "tableWood", side="flutedWood")
        box(x0 - .1, a - .03, x1 + .1, b + .03, .32, "tableWood")               # plinth
        detail(x0 - .1, a - .03, x1 + .1, b + .03, height, "tableWood", base=height - .22)   # capital
        detail(x0 - .11, a - .04, x1 + .11, b + .04, height - .22, "brass", base=height - .26)
    for face, out in ((x0, -1), (x1, 1)):
        detail(face, y0 - .12, face + out * .1, y1 + .12, height + .3, "tableWood", base=height)
        detail(face, y0 - .22, face + out * .17, y1 + .22, height + .4, "brass", base=height + .3)
    face, wide, thick = x1 if into > 0 else x0, (y1 - y0) / 2 - jamb - .015, .07
    for side in (-1, 1):
        # Hinged at the jamb, on the face toward the room, and turned `ajar` degrees from shut.
        hx, hy = face + into * .12, (y0 + y1) / 2 + side * wide
        t = math.radians(ajar)
        tx, ty = into * math.sin(t), -side * math.cos(t)       # along the leaf, from its hinge to its handle
        nx, ny = -ty, tx                                       # out of one of its faces
        mx, my, tall = hx + tx * wide / 2, hy + ty * wide / 2, round(height - .04, 3)
        for s in (1, -1):
            # The picture has its handle on the right, which is the hinge's end of this face for s = 1.
            facing = round(math.degrees(math.atan2(s * ny, s * nx)) % 360, 2)
            decal("door", mx + s * nx * thick / 2, my + s * ny * thick / 2, .02, -s * round(wide, 3), tall, facing)
            # The edges: the hinge's and the handle's.
            decal("table-wood", mx + s * tx * wide / 2, my + s * ty * wide / 2, .02, thick, tall, round(math.degrees(math.atan2(s * ty, s * tx)) % 360, 2))
        n = 6
        for i in range(n):   # nobody walks through a leaf
            cx, cy = hx + tx * wide * (i + .5) / n, hy + ty * wide * (i + .5) / n
            rx, ry = abs(tx) * wide / n / 2 + abs(nx) * thick / 2, abs(ty) * wide / n / 2 + abs(ny) * thick / 2
            box(cx - rx, cy - ry, cx + rx, cy + ry, tall, "tableWood", hidden=True)


def sign(text, x, y, z, facing):
    decal("sign:" + text, x, y, z, 1.7, .34, facing)


double_doors(39, 3, 40, 7, -1)              # hall - casino
double_doors(66, 3, 67, 7, 1)               # hall - conservatory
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
doorway(42, 32, 43, 33, height=2.4, key="e")  # women's
doorway(46, 32, 47, 33, height=2.4, key="e")  # men's
doorway(61, 32, 62, 33, height=2.4, key="e")  # security
doorway(49, 42, 50, 44)                     # spare room (west)
doorway(56, 44, 57, 46)                     # spare room (east)
doorway(49, 53, 50, 55)                     # corridor - dining hall
doorway(56, 56, 57, 58)                     # corridor - range
doorway(51, 62, 55, 63, height=3.4, key="g")  # corridor - pavilion
for spot in ((28, 32, 30, 33), (44, 32, 46, 33), (24, 33, 25, 35), (42, 37, 44, 38), (33, 37, 35, 38), (56, 44, 57, 46), (61, 32, 63, 33), (34, 32, 35, 33), (38, 32, 39, 33)):
    doorway(*spot, UPPER, plan=upper, key="d")   # secretary, manager, records, accounts, conference, board room, meeting room, women's, men's
for spot in ((29, 32, 31, 33), (43, 32, 45, 33), (24, 33, 25, 35), (42, 37, 44, 38), (33, 37, 35, 38), (56, 29, 57, 31), (56, 47, 57, 49),   # Ruby, Topaz, Garnet, Sapphire, Emerald, the master's, Onyx
             (34, 28, 35, 29), (38, 28, 39, 29), (15, 28, 16, 29), (41, 43, 42, 44), (37, 43, 38, 44), (63, 35, 65, 36), (65, 47, 66, 48)):   # and their bathrooms, in the same order
    doorway(*spot, THIRD, 2.6, plan=third, key="q")
# The dumbwaiter's hatches, cased on the hall's side only: the other one shows in the secret rooms.
doorway(24, 45, 25, 47, UPPER, plan=upper, key="d", leaves=False, faces=((1, 0),))
doorway(24, 45, 25, 47, THIRD, 2.6, plan=third, key="q", leaves=False, faces=((1, 0),))

for text, x, y, z, facing in (
    ("BALLROOM CASINO", 40.03, 5, 4.86, 0), ("CONSERVATORY", 65.97, 5, 4.86, 180),
    ("ENTRANCE HALL", 38.97, 5, 4.86, 180), ("ENTRANCE HALL", 67.03, 5, 4.86, 0),
    ("PRIVATE PARTY", 7, 23.92, 3.45, 270), ("KITCHEN", 20, 23.92, 3.45, 270), ("SALOON", 34, 23.92, 4.05, 270),
    ("DINING HALL", 35, 46.87, 3.7, 270), ("ENTRANCE HALL", 53, 25.08, 3.45, 90),
    ("WOMEN", 42.5, 33.08, 2.8, 90), ("MEN", 46.5, 33.08, 2.8, 90), ("SECURITY", 61.5, 33.08, 2.8, 90),
    ("SALOON", 40.13, 35, 3.7, 0), ("LIBRARY", 66.87, 35, 3.7, 180),
    ("SPARE ROOM", 50.08, 43, 3.45, 0), ("SPARE ROOM", 55.92, 45, 3.45, 180),
    ("DINING HALL", 50.08, 54, 3.45, 0), ("TARGET RANGE", 55.92, 57, 3.45, 180), ("GARDEN PAVILION", 53, 61.92, 3.72, 270),
    ("LIBRARY GALLERY", 66.92, 35, UPPER + 3.35, 180), ("SECOND FLOOR", 68.08, 35, UPPER + 3.35, 0),
    ("SECRETARY", 29, 33.08, UPPER + 3.35, 90), ("WOMEN", 34.5, 33.08, UPPER + 3.35, 90), ("MEN", 38.5, 33.08, UPPER + 3.35, 90), ("MANAGER", 45, 33.08, UPPER + 3.35, 90), ("RECORDS", 25.08, 34, UPPER + 3.35, 0),
    ("ACCOUNTS", 43, 36.92, UPPER + 3.35, 270), ("CONFERENCE ROOM", 34, 36.92, UPPER + 3.35, 270), ("BOARD ROOM", 55.92, 45, UPPER + 3.35, 180), ("MEETING ROOM", 62, 33.08, UPPER + 3.35, 90),
    ("ELEVATOR", 50.07, 39.5, UPPER + 3.1, 0), ("ELEVATOR", 50.07, 39.5, THIRD + 2.9, 0), ("BEDROOMS", 54.5, 51.92, UPPER + 3.0, 270),
    ("DUMBWAITER", 23, 44.93, 2.5, 270), ("DUMBWAITER", 23, 44.93, CELLAR + 2.4, 270), ("DUMBWAITER", 25.08, 46, UPPER + 3.35, 0), ("DUMBWAITER", 25.08, 46, THIRD + 2.95, 0),
    ("RUBY", 30, 33.08, THIRD + 2.95, 90), ("TOPAZ", 44, 33.08, THIRD + 2.95, 90), ("GARNET", 25.08, 34, THIRD + 2.95, 0),
    ("SAPPHIRE", 43, 36.92, THIRD + 2.95, 270), ("EMERALD", 34, 36.92, THIRD + 2.95, 270),
    ("MASTER BEDROOM", 55.92, 30, THIRD + 2.95, 180), ("ONYX", 55.92, 48, THIRD + 2.95, 180), ("CONSERVATORY", 83, 25.08, UPPER + 3.35, 90),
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

def column(x, y, base, top, radius, shaft="pillarMarble", trim="ivory"):
    box(x - radius, y - radius, x + radius, y + radius, top, trim, base=base, side=shaft, kind="column", collisionRadius=radius)


def stool(x, y, height, radius):
    column(x, y, 0, height, radius, shaft="brass", trim="leather")
    decal("stool-seat", x, y, height + .004, 2 * radius, 2 * radius, 90, flat=True)


def balustrade(x0, y0, x1, y1, z, rail="ivory", posts="ivory"):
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


def patron(role, x, y, facing, art, **extra):
    """The art is a preview. The game casts this role once per visit."""
    guest(role, x, y, facing, art, randomGuest=True, **extra)


def pedestal(x, y, art, facing, height=1.1, half=.42, base=0.0, tex="ivory"):
    box(x - half - .08, y - half - .08, x + half + .08, y + half + .08, base + .16, tex, base=base)
    box(x - half, y - half, x + half, y + half, base + height - .12, tex, base=base + .16)
    box(x - half - .07, y - half - .07, x + half + .07, y + half + .07, base + height, tex, base=base + height - .12)
    if art:
        guest("Statue", x, y, facing, art, z=round(base + height, 2))


def ball(x, y, z, r, tex):
    detail(x - r, y - r, x + r, y + r, z + 2 * r, tex, base=z, kind="ball")


def lantern(x, y, z, radius=8, power=8, post=0.0):
    """A square brass lantern; `post` puts it on a pole of that height."""
    if post:
        box(x - .05, y - .05, x + .05, y + .05, z + post, "iron", base=z)
        detail(x - .14, y - .14, x + .14, y + .14, z + .12, "iron", base=z)
        z += post
    detail(x - .17, y - .17, x + .17, y + .17, z + .06, "brass", base=z)
    detail(x - .09, y - .09, x + .09, y + .09, z + .44, "lampGlass", base=z + .06)
    for dx in (-.15, .15):
        for dy in (-.15, .15):
            detail(x + dx - .02, y + dy - .02, x + dx + .02, y + dy + .02, z + .5, "brass", base=z + .06)
    detail(x - .2, y - .2, x + .2, y + .2, z + .56, "brass", base=z + .5)
    detail(x - .08, y - .08, x + .08, y + .08, z + .68, "brass", base=z + .56)
    light(x, y, z + .5, radius, power)


def bench(x0, y0, x1, y1, tex="tableWood", z=0.0):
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
    "craps": (3.7, 1.7, 0), "holdem": (2.8, 1.575, 4), "stud": (2.8, 1.575, 4), "draw": (2.4, 1.35, 3), "chemin-de-fer": (4.2, 1.6, 7),
    "chuck-a-luck": (2.4, 1.2, 4),
}
# Games at square tables that don't take four: the guests' side first, then the one across.
PLAYERS = {"solitaire": 1, "war": 2, "gin-rummy": 2, "durak": 2, "canasta": 2}


def table(game, x, y, facing=270, seated=(), dealer="female_staff", chairs=True):
    """A game station with chairs on its guests' side and a dealer opposite. `seated` guests take the first chairs."""
    fixtures.append(dict(type="gameTable", game=game, x=x, y=y, facing=facing))
    t = math.radians(facing + 90)

    def put(dx, dy, look, art, name):
        place = patron if art.endswith("_seated") else guest
        place(name, round(x + dx * math.cos(t) - dy * math.sin(t), 2), round(y + dx * math.sin(t) + dy * math.cos(t), 2),
              (look + facing + 90) % 360, art)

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
            if i % 2 == 1 and PLAYERS.get(game, 4) < 4 or i == 2 and PLAYERS.get(game, 4) < 2:
                continue
            art = seated[i] if i < len(seated) else None
            put(dx, dy, look, art or "party_chair", "Seated guest" if art else "Chair")


def window(x, y, facing):
    """A tall window in an outside wall: the middle of the wall's inner face, and the way into the room."""
    fixtures.append(dict(type="window", x=x, y=y, facing=facing))

# --- The Entrance Hall: twin curved stairs, after the owner's reference ---------------

fixtures += [
    dict(type="frontDoors", x=53, y=1),
    dict(type="frontDrive", x=53, y=1),     # laid out in src/world/FrontDrive.hx
    dict(type="frontDesk", x=53, y=6.7),
    dict(type="fountain", x=53, y=12.6),
    dict(type="curvedStairs", x=53, y=11),
]
guest("Mr. Quill (front desk)", 53, 7.8, 270, "hooded_keeper")
decal("medallion", 53, 12.6, .012, 15, 15, 90, flat=True)
decal("hall-runner", 53, 3.5, .014, 3.4, 4.9, 90, flat=True)
for side in (-1, 1):
    # At the stairs' feet: statues on plinths beside the balustrade, lanterns by the wall.
    x = 53 + side * 9.3
    pedestal(x, 10.3, "statue_lady" if side < 0 else "statue_gentleman", 270, height=1.35)
    lantern(53 + side * 12.55, 10.45, 0, 9, 9, post=2.1)
    # More of the collection along the walls.
    pedestal(53 + side * 12.2, 2.2, "statue_keeper", 0 if side < 0 else 180, height=.9)
    # Trophies over the double doors, either side of the sign.
    decal("weapons-shield", 53 + side * 12.94, 7.5, 5.1, 2.4, 2.4, 0 if side < 0 else 180)
    decal("weapons-spears", 53 + side * 12.94, 2.5, 5.1, 2.4, 2.4, 0 if side < 0 else 180)
    # Trophies follow the round wall above the stairs.
    for angle, art, z, size in ((24, "weapons-spears", 5.0, 2.5), (43, "weapons-shield", 5.9, 2.6), (62, "weapons-spears", 6.95, 1.9)):
        a = math.radians(angle if side > 0 else 180 - angle)
        r = 12.9
        decal(art, 53 + r * math.cos(a), 11 + r * math.sin(a), z, size, size, math.degrees(a) + 180)
    # The passage under the landing: relief panels and columns either side of the lower door.
    decal("relief", 53 + side * 2.35, 23.94, 1.12, 1.9, 2.0, 270)
    column(53 + side * 1.45, 20.75, 0, 4.1, .2)
    column(53 + side * 2.75, 20.45, 0, 4.1, .2)
    # Upstairs, columns frame the upper door, with lamps on the balustrade.
    column(53 + side * 1.55, 23.68, UPPER, TALL, .2)
    column(53 + side * 3.0, 23.5, UPPER, TALL, .2)
    lantern(53 + side * 2.783, 20.104, UPPER + 1.24, 9, 8)
# Sconces on the double doors' jambs.
sconces([(40.07, 6.81, 0), (40.07, 3.19, 0), (65.93, 6.81, 180), (65.93, 3.19, 180)], 2.3, 6, 6)
for side in (-1, 1):
    decal("skylight", 53 + side * 2.3, 23.95, 6.9, 1.0, 1.8, 270)
decal("fanlight", 53, 23.95, UPPER + 3.35, 1.8, 1.1, 270)
chandelier(53, 12.6, 6.2, 3.6, 15, 10)
chandelier(53, 4.4, 6.6, 2.8, 12, 9)
light(53, 21.8, 3.2, 6, 4)
light(53, 21.6, 7.9, 9, 7)
light(44, 17, 6.8, 9, 6)
light(62, 17, 6.8, 9, 6)

# --- The Ballroom Casino ----------------------------------------------------------------

# An aisle from the hall runs west along y 3 - 7; three rows of tables stand north of it.
# The row nearest the machines stands clear of the people playing them.
table("craps", 33.8, 9.6, dealer="staff_m1")
table("roulette", 28.0, 9.6, seated=("lady_butterfly_red_seated", None, "gent_spade_seated"), dealer="staff_f1")
table("blackjack", 21.8, 9.6, seated=("gent_tiger_seated", "gent_lion_seated", None, "lady_sun_green_seated"), dealer="staff_f2")
table("baccarat", 15.2, 9.6, seated=("gent_devil_seated", "lady_swan_blue_seated"), dealer="staff_f3")
table("three-card-poker", 8.6, 9.6, seated=("lady_midnight_indigo_seated", None, "gent_solar_seated"), dealer="staff_f4")
table("holdem", 33.8, 14.8, seated=("gent_owl_seated", None, "lady_harlequin_yellow_seated"), dealer="staff_m2")
table("stud", 28.0, 14.8, seated=("gent_sunburst_seated", "lady_peacock_green_seated"), dealer="staff_m3")
table("draw", 21.8, 14.8, seated=("gent_club_seated", "lady_plume_violet_seated"), dealer="staff_f5")
table("chemin-de-fer", 15.2, 14.8, seated=(None, None, "gent_falcon_seated", None, "lady_seashell_blue_seated"), dealer="staff_m4")
table("liars-dice", 8.6, 14.8, seated=("gent_crown_seated", "lady_kingfisher_blue_seated"))
table("chuck-a-luck", 21.8, 20, seated=(None, "lady_marigold_orange_seated"), dealer="staff_f6")
table("mahjong", 15.2, 19.8, seated=("lady_fox_orange_seated", None, "gent_skull_seated"))
table("riichi", 8.6, 19.8, seated=("gent_jaguar_seated", "lady_jade_orange_seated"))
table("big-six", 2.1, 6.9, facing=0, chairs=False)
guest("Big Six attendant", 2.05, 8.6, 0, "staff_m5")
# The slot machines line the wall between the double doors and the cashier's cage. The others stand clear of the window sills behind them.
SLOTS = 11.4
table("slots", 38.55, SLOTS, facing=180, chairs=False)
table("video-poker", 21, 1.9, facing=90, chairs=False)
for i in range(8):
    stool(37.65, SLOTS - 3.5 + i, .62, .17)
for i in range(6):
    stool(18.5 + i, 2.8, .62, .17)
# Tall windows look out on the storm along both outside walls.
for x in range(3, 36, 4):
    window(x, 1, 90)
for y in (4, 10, 21):
    window(1, y, 0)
# The Counting House cage fills the corner between the hall and the saloon, facing west. Its staff door is in the south end,
# with open floor between it and the slot machines.
COUNTER, CAGE = 37.55, 17.6  # the counter's face, and the cage's south end
GATE = COUNTER + .55         # from here to the wall
box(COUNTER, CAGE, GATE, 24, 1.1, "navyMarble", side="tableWood")
fronts("cashier-front", COUNTER, CAGE, COUNTER, 24, 0, 1.1, 180, 4)
detail(COUNTER, CAGE, COUNTER + .15, 24, 2.7, "brass", base=1.1, kind="ironRail")
detail(COUNTER + .15, CAGE, GATE, CAGE + .15, 2.7, "brass", base=1.1, kind="ironRail")
detail(COUNTER - .1, CAGE - .1, 39, 24, 3.1, "tableWood", base=2.7)
sign("CASHIER", COUNTER - .12, 20.8, 2.73, 180)
box(GATE, CAGE + .03, 39, CAGE + .1, 2.7, "tableWood")   # the staff door, shut: nobody but the clerk goes inside
for y, facing in ((CAGE + .03, 270), (CAGE + .1, 90)):   # hinged at the hall's wall, its handle by the counter
    front("door-low", (GATE + 39) / 2, y, .02, round((39 - GATE - .04) * (-1 if facing == 270 else 1), 3), 2.36, facing)
guest("Cashier", 38.55, 20.8, 180, "staff_f7")
light(38.4, 20.8, 2.3, 4.5, 6)
box(1, 12.4, 4.4, 18.6, .4, "parquet", side="tableWood", walkable=True)
box(4.4, 14.6, 4.8, 16.4, .2, "tableWood", walkable=True)
fronts("stage-front", 4.4, 12.4, 4.4, 18.6, 0, .4, 0, 3)
for y, facing in ((12.4, 270), (18.6, 90)):
    fronts("stage-side", 1, y, 4.4, y, 0, .4, facing, 2)
box(1.12, 15.8, 1.78, 17.8, 1.65, "tableWood", base=.4)    # upright piano
front("piano-casino", 1.78, 16.8, .4, 2.0, 1.25, 0)
front("piano-side", 1.45, 15.8, .4, .66, 1.25, 270)
front("piano-side", 1.45, 17.8, .4, -.66, 1.25, 90)
guest("Pianist", 2.5, 16.8, 180, "male_guest_seated", z=.4)
guest("Singer", 3.6, 14.4, 0, "female_guest", z=.4)
decal("curtain", 1.06, 15.5, .4, 6.2, 4.6, 0)
for y in (6.9, 21.6):
    for x in (5.4, 11.9, 18.5, 25.0, 31.4):
        column(x, y, 0, TALL, .32)
for x in (8, 20, 32):
    for y in (5.2, 12.4, 19.4):
        chandelier(x, y, 6.2, 3, 12, 10)
sconces([(39, 9.5, 180), (39, 14.5, 180), (1, 11.75, 0), (1, 19.25, 0)] + [(x, 1, 90) for x in (5, 9, 13, 17, 25, 29, 33)] + [(x, 24, 270) for x in (4, 10, 16, 24, 29)],
        2.4, 5, 5)
for x, art in ((12.7, "portrait-1"), (26.5, "portrait-2"), (16.5, "portrait-4")):
    decal(art, x, 23.94, 3.4, 1.5, 2.0, 270)
patron("Strolling guest", 10, 5, 0, "gent_falcon_walk", walkTo=dict(x=30, y=5))
patron("Strolling guest", 32, 6.3, 180, "lady_crane_blue_walk", walkTo=dict(x=12, y=6.3))
patron("Strolling guest", 9, 12.1, 0, "lady_cardinal_red_walk", walkTo=dict(x=22, y=12.1))
patron("Strolling guest", 28, 17.45, 180, "lady_flame_red_walk", walkTo=dict(x=9, y=17.45))
patron("Strolling guest", 27, 22.6, 180, "lady_swan_indigo_walk", walkTo=dict(x=10, y=22.6))
guest("Colonel", 32.1, 8.1, 70, "gent_crown")
patron("Dice player", 34.1, 8.1, 90, "lady_pearl_yellow")
patron("Dice player", 35.4, 8.2, 110, "gent_diamond")
patron("Slots player", 37.3, SLOTS - 1.5, 0, "gent_bat")
patron("Slots player", 37.15, SLOTS + 1.5, 0, "lady_sunray_yellow")
patron("Dancer", 33.6, 19.4, 0, "gent_dragon")
patron("Dancer", 34.4, 19.4, 180, "lady_star_red")
guest("Waiter", 26.5, 12.2, 200, "staff_m6")

# --- Private Party ------------------------------------------------------------------------

fixtures.append(dict(type="privateTable", x=7, y=31))
chair(7, 29.3, 90, "Empty chair")
patron("Private Party guest", 5, 29.3, 90, "lady_rose_indigo_seated")
patron("Private Party guest", 9, 29.3, 90, "gent_dragon_seated")
patron("Private Party member", 5, 32.7, 270, "gent_diamond_seated")
patron("Private Party host", 9, 32.7, 270, "lady_ruby_red_seated")
for x, art, name in ((5.2, "security_black", "Private Party security - Black guard"), (8.8, "security_white", "Private Party security - white guard")):
    guest(name, x, 23.3, 270, art, turns=True)
    box(x - .25, 23.05, x + .25, 23.55, 1.9, "tableWood", hidden=True)
# Closed until multiplayer is finished (world.Level.MULTIPLAYER_OPEN): a velvet rope between the guards.
fixtures.append(dict(type="velvetRope", x=7, y=23.4))
chandelier(7, 31, 2.95, 2, 8, 10)
light(7, 26.8, 3.6, 5, 6)

# --- Kitchen and cellar --------------------------------------------------------------------

box(22.9, 26.2, 24, 33.6, .92, "iron")                                # ranges along the east wall
fronts("kitchen-range", 22.9, 26.2, 22.9, 33.6, 0, .92, 180, 7)
for i in range(7):
    decal("range-top", 23.42, 26.2 + 7.4 / 7 * (i + .5), .926, .8, 1.0, 0, flat=True)
box(22.7, 26.0, 24, 33.8, 2.75, "copper", base=2.15, solid=False)     # hood
fronts("kitchen-hood", 22.7, 26.0, 22.7, 33.8, 2.15, .6, 180, 2)
for y, facing in ((26.0, 270), (33.8, 90)):
    front("kitchen-hood-end", 23.35, y, 2.15, 1.3, .6, facing)
detail(23.3, 28, 24, 31.8, 4.0, "copper", base=2.75)
box(18.4, 29, 20.6, 39, .92, "ivory", side="enamel")                  # preparation table
for x, facing in ((18.4, 180), (20.6, 0)):
    fronts("kitchen-base", x, 29, x, 39, 0, .92, facing, 3)
for y, facing in ((29, 270), (39, 90)):
    front("kitchen-base-2", 19.5, y, 0, 2.2, .92, facing)
for x, y, facing in ((19.0, 35.4, 0), (20.0, 32.4, 180)):
    decal("kitchen-counter-food", x, y, .926, 2.4, .8, facing, flat=True)
for x, y in ((19.5, 29.7), (19.2, 30.3), (19.9, 37.4), (19.4, 38.2)):
    detail(x - .2, y - .2, x + .2, y + .2, 1.16, "copper", base=.92, kind="pot")
box(14, 37, 14.8, 46, .92, "ivory", side="enamel")                    # sinks and counter
fronts("kitchen-base", 14.8, 37, 14.8, 46, 0, .92, 0, 3)
for y, facing in ((37, 270), (46, 90)):
    front("kitchen-base-end", 14.4, y, 0, .8, .92, facing)
decal("kitchen-sink", 14.4, 40.9, .926, 2.05, .784, 180, flat=True)
decal("kitchen-counter-food", 14.4, 44.3, .926, 2.4, .8, 180, flat=True)
box(14, 37, 14.4, 46, 2.5, "enamel", base=1.6, solid=False)
fronts("kitchen-cupboards", 14.4, 37, 14.4, 46, 1.6, .9, 0, 3)
for y, facing in ((37, 270), (46, 90)):
    front("kitchen-cupboard-end", 14.2, y, 1.6, .4, .9, facing)
box(16.2, 46.1, 19.5, 47, 2.2, "tableWood")                           # larder shelves
front("kitchen-shelves", 17.85, 46.1, 0, 3.3, 2.2, 270)
fixtures.append(dict(type="dumbwaiter", x=23, y=46))                  # in the northeast corner, down to the cellar and up to both floors
box(22.9, 35.2, 24, 38.4, 2.2, "enamel")                              # cold store
fronts("kitchen-freezer", 22.9, 35.2, 22.9, 38.4, 0, 2.2, 180, 2)
for y, facing in ((35.2, 270), (38.4, 90)):
    front("freezer-side", 23.45, y, 0, 1.1, 2.2, facing)
guest("Cook", 21.7, 30, 0, "staff_m7")
guest("Kitchen maid", 17.6, 35, 0, "staff_f8")
light(19.5, 28.5, 3.4, 8, 8)
light(19.5, 35.5, 3.4, 8, 8)
light(19.5, 42.5, 3.4, 8, 8)
# Down to the cellar: 21 treads north from the kitchen's south end, then the cellar floor.
for i in range(21):
    y = 26 + i * 8 / 22
    box(14, y, 16, y + 8 / 22, -(i + 1) * 4 / 22, "slate", base=CELLAR, side="slate", walkable=True, kind="stair")
ironrail(16, 26.0, 16.12, 34.1, 0)
detail(14, 26, 14.02, 34, 3.0, "tileWall", base=0, shade=-2)           # the kitchen's wall carries on above the stairs, as bright as beside them
ironrail(14, 34.0, 16.12, 34.12, 0)
for x in (6, 10, 14, 18):                                              # wine racks and barrels
    box(x, 40, x + .7, 45.2, CELLAR + 2.4, "tableWood", base=CELLAR)
    for face, facing in ((x, 180), (x + .7, 0)):
        fronts("wine-rack", face, 40, face, 45.2, CELLAR, 2.4, facing, 2)
    for y, facing in ((40, 270), (45.2, 90)):
        front("bookcase-end", x + .35, y, CELLAR, .7, 2.4, facing)
for i in range(4):
    x = 4.0 + i * 1.5
    box(x, 36.2, x + 1.1, 37.4, CELLAR + 1.1, "tableWood", base=CELLAR)
    front("barrel-end", x + .55, 37.4, CELLAR, 1.1, 1.1, 90)
light(15, 35, CELLAR + 2.6, 7, 9)
light(20, 41, CELLAR + 2.8, 8, 9)
light(12.4, 41, CELLAR + 2.8, 7, 8)
light(5, 40, CELLAR + 2.8, 7, 8)

# --- Saloon ----------------------------------------------------------------------------------

box(28, 25, 28.75, 40, 1.05, "tableWood")
fronts("bar-front", 28.75, 25, 28.75, 40, 0, 1.05, 0, 5)
fronts("bar-cabinet", 28, 25, 28, 40, 0, 1.05, 180, 4)
front("bar-end", 28.375, 40, 0, .75, 1.05, 90)
detail(27.9, 25, 28.95, 40.1, 1.12, "tableWood", base=1.05)
detail(28.8, 25, 28.9, 40, .22, "brass", base=.16)
for i in range(9):
    stool(29.5, 26.2 + i * 1.55, .76, .19)
box(25, 26, 25.5, 40, 1.0, "navyMarble", side="tableWood")
fronts("bar-cabinet", 25.5, 26, 25.5, 40, 0, 1.0, 0, 4)
front("bar-end-low", 25.25, 40, 0, .5, 1.0, 90)
for i in range(4):
    decal("backbar-%d" % (i % 2 + 1), 25.06, 27.75 + i * 3.5, 1.0, 3.5, 2.5, 0)
guest("Otto (bartender)", 26.7, 32.5, 0, "male_staff")
guest("Saloon attendant", 31.6, 31.5, 90, "staff_m8", stops=[
    dict(x=31.6, y=37.38, facing=270, seconds=12, sits=True),
    dict(x=31.6, y=31.5, facing=180, seconds=5),
])
patron("Bar regular", 29.5, 28.4, 180, "gent_skull")
patron("Bar regular", 29.5, 34.72, 200, "lady_fox_blue")
patron("Saloon guest", 30.3, 33.1, 165, "gent_starburst")
patron("Saloon guest", 30.2, 38, 190, "lady_dragonfly_green")
table("go-fish", 36.7, 28, seated=("lady_star_blue_seated",))
table("solitaire", 33, 29.6)
table("slapjack", 36.7, 31.4, seated=("gent_serpent_seated", None, "lady_lotus_violet_seated"))
table("war", 33, 40.6, seated=("gent_bat_seated", None))
table("rat-screw", 36.7, 39.4)
table("durak", 36.7, 43.2, seated=(None, None, "gent_lion_seated"))
box(30.2, 46.35, 31.6, 47, 1.3, "tableWood")                           # saloon piano
front("piano-saloon", 30.9, 46.35, 0, 1.4, 1.3, 270)
front("piano-side", 30.2, 46.675, 0, .65, 1.3, 180)
front("piano-side", 31.6, 46.675, 0, -.65, 1.3, 0)
for x, y in ((29.5, 27.2), (29.5, 32.4), (29.5, 37.6), (35.4, 29.8), (35.4, 35), (35.4, 41.4)):
    light(x, y, 3.6, 7, 8)
decal("portrait-3", 38.94, 41.2, 1.25, 1.2, 1.6, 180)

# --- Bathrooms and security ----------------------------------------------------------------------

def washroom(x0, wide, mirrored, z=0, stalls=3, pitch=1.34):
    """Cubicles along the south wall, the middle one or the last one standing open, and a washstand under a mirror on one side."""
    for i in range(stalls):
        x = x0 + i * pitch
        end, standing = pitch - .06, i == 1
        detail(x + end, 25, x + pitch, 26.7, z + 2.2, "tableWood", base=z + .15)
        front("cubicle-side", x + end, 25.85, z + .15, 1.7, 2.05, 180)
        front("cubicle-side", x + pitch, 25.85, z + .15, 1.7, 2.05, 0)
        detail(x, 26.64, x + .32, 26.7, z + 2.2, "tableWood", base=z + .15, side="flutedWood")
        detail(x + 1.05, 26.64, x + end, 26.7, z + 2.2, "tableWood", base=z + .15, side="flutedWood")
        if standing:
            detail(x + .3, 25.9, x + .33, 26.63, z + 2.15, "tableWood", base=z + .15)
            front("cubicle-door", x + .33, 26.265, z + .15, .73, 2.0, 0)
        else:
            box(x + .32, 26.65, x + 1.05, 26.69, z + 2.15, "tableWood", base=z + .15)
            front("cubicle-door", x + .685, 26.69, z + .15, .73, 2.0, 90)
        box(x + .42, 25, x + .9, 25.7, z + 1.0, "enamel", base=z, hidden=True)
        decal("toilet", x + .66, 25.45, z, .48, 1.0, 90)
        if standing:   # the one in the open cubicle has a body behind its picture
            detail(x + .45, 25, x + .87, 25.43, z + 1.0, "enamel", base=z + .52)
            detail(x + .52, 25, x + .8, 25.42, z + .4, "enamel", base=z)
    side = x0 + wide - .55 if mirrored else x0
    box(side, 28.2, side + .55, 30.8, z + .86, "navyMarble", base=z, side="enamel")
    decal("washstand-top", side + .275, 29.5, z + .866, 2.6, .55, 0 if mirrored else 180, flat=True)
    front("washstand-front", side if mirrored else side + .55, 29.5, z, 2.6, .86, 180 if mirrored else 0)
    for y, facing in ((28.2, 270), (30.8, 90)):
        front("washstand-end", side + .275, y, z, .55, .86, facing)
    decal("mirror", x0 + wide - .05 if mirrored else x0 + .05, 29.5, z + 1.2, 2.4, 1.1, 180 if mirrored else 0)
    light(x0 + wide / 2, 27.5, z + 3.0, 5, 8)
    light(x0 + wide / 2, 30.4, z + 3.0, 5, 7)


washroom(40, 4, False)
washroom(45, 4, True)
box(59, 27.4, 62.4, 28.4, .78, "tableWood")
decal("security-desk-top", 60.7, 27.9, .786, 3.4, 1.0, 90, flat=True)
for y, facing in ((27.4, 270), (28.4, 90)):
    front("security-desk-front", 60.7, y, 0, 3.4, .78, facing)
for x, facing in ((59, 180), (62.4, 0)):
    front("security-desk-end", x, 27.9, 0, 1.0, .78, facing)
box(66.3, 26, 67, 31, 2.2, "tableWood")                                 # gun cabinet
front("gun-cabinet", 66.3, 28.5, 0, 5.0, 2.2, 180)
box(57, 25, 57.6, 29, 2.0, "iron")                                      # lockers
front("lockers", 57.6, 27, 0, 4.0, 2.0, 0)
front("locker-side", 57.3, 29, 0, .6, 2.0, 90)
box(64.0, 25, 65.8, 25.5, .95, "tableWood")                             # the watchman's screens and recorder
front("security-vhs", 64.9, 25.5, .5, .9, .3, 90)
decal("security-monitors", 64.9, 25.06, 1.1, 2.1, 1.4, 90)
decal("keyboard", 62.5, 25.06, 1.3, 2.6, 1.4, 90)
guest("Head of security", 60.7, 26.6, 90, "security_black", turns=True)
light(62, 28.5, 3.2, 8, 9)

# --- Corridors, upstairs gallery and the spare rooms ---------------------------------------------------

for y in (28, 35, 42, 49, 56):
    chandelier(53, y, 3.05, 1.1, 7.5, 9)
for x in (42.5, 47, 59, 63.8):
    light(x, 35, 3.4, 6, 8)
for i in range(6):
    decal("runner", 53, 25 + 37 / 6 * (i + .5), .012, 3.2, round(37 / 6, 4), 90, flat=True)
for i, (x, y, facing) in enumerate(((50.06, 29, 0), (55.94, 29, 180), (50.06, 39.8, 0), (55.94, 40, 180), (50.06, 49, 0), (55.94, 50, 180), (50.06, 58.6, 0))):
    decal("portrait-%d" % (2, 4, 6, 8, 1, 3, 7)[i], x, y, 1.45, 1.1, 1.47, facing)
for i, (x, y, facing) in enumerate(((50.06, 27.5, 0), (50.06, 31, 0), (55.94, 27.5, 180), (55.94, 31, 180), (58.5, 36.94, 270), (62.5, 36.94, 270), (59.6, 33.06, 90), (64.4, 33.06, 90))):
    decal("portrait-%d" % (10, 9, 7, 6, 1, 2, 4, 9)[i], x, y, UPPER + 1.15, 1.3, 1.73, facing)
for x, y in ((53, 28), (53, 34.5), (59, 35), (64.4, 35)):
    chandelier(x, y, UPPER + 2.6, 1.4, 7.5, 10)
bench(52, 31.6, 54, 32.1, "leather", z=UPPER)
decal("bench-top-2", 53, 31.85, UPPER + .466, 2, .5, 90, flat=True)
light(44.5, 42.5, 3.2, 8, 9)
light(62, 42, 3.2, 8, 9)
light(62, 47.5, 3.2, 7, 8)
# Claude Van Darn has the west spare room to himself: from his chair, facing the door, round the room and back.
guest("Claude Van Darn", 41.78, 43, 0, "legionnaire", stops=[
    dict(x=41.4, y=43, facing=0, seconds=24, sits=True),
    dict(x=42.6, y=40.2, facing=0, seconds=0),
    dict(x=46.4, y=40.2, facing=135, seconds=8),
    dict(x=46.4, y=45.8, facing=225, seconds=8),
    dict(x=42.6, y=45.8, facing=180, seconds=0),
])
pedestal(55.45, 60.6, "statue_keeper", 225, height=.8)
pedestal(50.55, 60.6, "statue_lady", 315, height=.8)
guest("Pemberton", 54.8, 36.4, 200, "male_staff", turns=True)
patron("Corridor guest", 51.5, 47, 90, "lady_ruby_green_walk", walkTo=dict(x=51.5, y=58))
patron("Corridor guest", 54.5, 58, 270, "gent_bolt_walk", walkTo=dict(x=54.5, y=47))

# --- Library --------------------------------------------------------------------------------------------------

fixtures.append(dict(type="lift", x=69.5, y=26.5))
box(68, 27.86, 68.2, 28, 2.4, "iron", side="iron", kind="ironRail")
for x, y, z, top in ((68.08, 27.92, 0, 8.9), (70.92, 27.92, 0, LOWER), (70.92, 25.08, 0, LOWER), (70.92, 27.92, UPPER, 8.9), (70.92, 25.08, UPPER, 8.9)):
    detail(x - .06, y - .06, x + .06, y + .06, top, "iron", base=z)      # lift cage posts; the gallery passes between two of them
for x, y, name, seated in ((77.2, 31.6, "bridge", ("lady_pearl_green_seated", None, "gent_crown_seated")), (77.2, 37.6, "euchre", ("lady_laurel_green_seated",)), (77.2, 43.8, "spades", ("gent_spade_seated",)),
                           (87.6, 31.6, "hearts", ("lady_lightning_indigo_seated", None, "gent_heart_seated")), (87.6, 37.6, "canasta", (None, None, "lady_sun_violet_seated")), (87.6, 43.8, "gin-rummy", ("gent_crescent_seated",))):
    decal("rug", x, y, .014, 3.8, 3.8, 90, flat=True)
    table(name, x, y, seated=seated)
    light(x, y, 3.2, 6, 10)
for y in (29.6, 34.6, 39.6, 44.4):                                       # freestanding stacks down the middle
    box(82.05, y, 82.75, y + 2.6, 2.5, "tableWood", kind="bookcase")
    front("bookcase", 82.05, y + 1.3, 0, 2.6, 2.5, 180)
    front("bookcase", 82.75, y + 1.3, 0, 2.6, 2.5, 0)
    front("bookcase-end", 82.4, y, 0, .7, 2.5, 270)
    front("bookcase-end", 82.4, y + 2.6, 0, .7, 2.5, 90)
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
    column(x, y, 0, LOWER, .16, shaft="flutedWood", trim="banisterWood")
guest("Prof. Oyelaran", 81.2, 36.4, 0, "masked_guest")
guest("Library attendant", 90.8, 33, 90, "staff_f8", stops=[
    dict(x=90.8, y=42.38, facing=270, seconds=12, sits=True),
    dict(x=90.8, y=33, facing=180, seconds=6),
])
patron("Reader", 90.8, 47, 90, "lady_butterfly_violet")
patron("Library guest", 73.5, 34, 90, "gent_leaf_walk", walkTo=dict(x=73.5, y=45))
patron("Gallery visitor", 73, 26, 0, "gent_rose", z=UPPER, stops=[
    dict(x=81.38, y=26, facing=180, seconds=12, sits=True),
    dict(x=73, y=26, facing=90, seconds=4),
])
patron("Gallery visitor", 85, 26, 0, "lady_plume_red", z=UPPER, stops=[
    dict(x=92.38, y=26, facing=180, seconds=12, sits=True),
    dict(x=85, y=26, facing=90, seconds=4),
])
patron("Library guest", 94.5, 34, 90, "gent_dragon", stops=[
    dict(x=94.5, y=42.38, facing=270, seconds=12, sits=True),
    dict(x=94.5, y=34, facing=180, seconds=4),
])
patron("Gallery visitor", 75, 49.5, 0, "lady_orchid_violet", z=UPPER, stops=[
    dict(x=84.38, y=49.5, facing=180, seconds=12, sits=True),
    dict(x=75, y=49.5, facing=270, seconds=4),
])
patron("Gallery visitor", 87, 49.5, 0, "gent_raven", z=UPPER, stops=[
    dict(x=92.38, y=49.5, facing=180, seconds=12, sits=True),
    dict(x=87, y=49.5, facing=270, seconds=4),
])

# --- Conservatory: garden games -------------------------------------------------------------------------------

# Croquet: a 13 x 9 m court with six hoops and a peg.
box(71, 2, 84, 11, .035, "lawn", side="hedge", solid=False)
decal("lawn-lines", 77.5, 6.5, .04, 12.4, 8.4, 90, flat=True)
for x, y in ((73.4, 4), (73.4, 9), (81.6, 4), (81.6, 9), (75.4, 6.5), (79.6, 6.5)):
    for dx in (-.16, .16):
        detail(x + dx - .018, y - .018, x + dx + .018, y + .018, .42, "enamel")
    detail(x - .178, y - .018, x + .178, y + .018, .44, "enamel", base=.4)
detail(77.47, 6.47, 77.53, 6.53, .6, "banisterWood")
for i, tex in enumerate(("leather", "navyMarble", "brass", "iron")):
    ball(76.05 + i * .5, 7.45 + (i % 2) * .5, .036, .05, tex)
# Giant chess: 0.75 m squares.
decal("chessboard", 90.5, 6, .02, 7, 7, 90, flat=True)
fixtures.append(dict(type="gardenChess", x=90.5, y=6))
# Boules on gravel, inside a low curb.
box(71, 12.4, 84, 15.9, .02, "gravel", solid=False)
for a in ((70.9, 12.3, 84.1, 12.4), (70.9, 15.9, 84.1, 16.0), (70.9, 12.4, 71, 15.9), (84, 12.4, 84.1, 15.9)):
    detail(*a, .12, "tableWood")
for x, y in ((79.5, 14.4), (80.1, 13.6), (81.2, 14.9), (80.6, 14.2)):
    ball(x, y, .02, .05, "iron")
ball(80.4, 14.0, .02, .025, "leather")
# Shuffleboard, 12 x 1.85 m.
decal("shuffleboard", 77.5, 18.2, .02, 12, 1.85, 90, flat=True)
# Nine-pin skittles alley, 10 x 1.5 m.
box(86, 11.4, 96, 12.9, .03, "tableWood", solid=False)
for x, y in ((94.6, 12.15), (94.85, 11.9), (94.85, 12.4), (95.1, 11.65), (95.1, 12.15), (95.1, 12.65), (95.35, 11.9), (95.35, 12.4), (95.6, 12.15)):
    detail(x - .055, y - .055, x + .055, y + .055, .41, "ivory", base=.03, kind="skittle")
box(95.95, 11.3, 96.1, 13.0, .7, "tableWood")
# Quoits and hoopla.
for x, y in ((92.5, 15.4), (93.6, 16.4), (92.5, 17.4)):
    detail(x - .35, y - .35, x + .35, y + .35, .06, "tableWood")
    decal("quoits-board", x, y, .066, .7, .7, 90, flat=True)
    detail(x - .03, y - .03, x + .03, y + .03, .55, "brass", base=.06)
box(86.6, 14.9, 86.75, 17.9, .5, "tableWood")
# Benches, planting and the balcony.
for y in (7.0, 14.2):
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
    decal("tea-table", x, 22.8, .747, .87, .87, 180 if x > 80 else 0, flat=True)
    chair(x - 1, 22.8, 0)
    chair(x + 1, 22.8, 180)
patron("Croquet player", 74.6, 5.4, 40, "gent_lion")
patron("Croquet player", 79.8, 8.4, 200, "lady_harlequin_orange")
patron("Chess player", 90.5, 1.6, 90, "lady_sun_blue")
patron("Boules player", 72.4, 13.8, 0, "gent_owl")
patron("Conservatory guest", 70.1, 19.8, 270, "gent_devil_walk", walkTo=dict(x=70.1, y=8))

# --- Dining hall -----------------------------------------------------------------------------------------------------

for y in (52.3, 57.7):
    box(20, y - .75, 43, y + .75, .78, "linen", base=.7)
    detail(20.0, y - .76, 43.0, y + .76, .72, "velvet", base=.03)
    for x in range(21, 43, 3):
        detail(x - .08, y - .5, x + .08, y + .5, .7, "tableWood")
    for i in range(12):
        x = 21.3 + i * 1.85
        seated = ({1: "lady_fox_red_seated", 6: "gent_falcon_seated", 10: "gent_emerald_seated"} if y < 55
                  else {4: "gent_owl_seated", 9: "lady_plume_orange_seated"}).get(i)
        if seated:
            patron("Diner", round(x, 2), y - 1.2, 90, seated)
        else:
            guest("Chair", round(x, 2), y - 1.2, 90, "party_chair")
        guests.append(dict(name="Chair", x=round(x, 2), y=y + 1.2, facing=270, art="party_chair"))
        decal("place-setting", x, y - .49, .787, .62, .42, 90, flat=True)
        decal("place-setting", x, y + .49, .787, .62, .42, 270, flat=True)
    chair(19.4, y, 0)
    chair(43.6, y, 180)
    for x in (24, 31.5, 39):
        detail(x - .32, y - .1, x + .32, y + .1, 1.51, "brass", base=.78, side="ivory", kind="candelabra")
        light(x, y, 1.7, 4.5, 5)
for x in (20, 31.5, 43):
    chandelier(x, 55, 4.1, 2.4, 10, 9)
box(14, 53, 15, 57, 2.2, "ivory", side="ivory")                          # fireplace
front("fireplace", 15, 55, 0, 4.0, 2.2, 0)
detail(15, 53.3, 15.7, 56.7, .05, "navyMarble")
detail(14, 52.8, 15.25, 57.2, 2.35, "ivory", base=2.2)
decal("portrait-5", 14.06, 55, 3.0, 2.1, 2.8, 0)
light(16, 55, 1.2, 6, 8)
for x in (17, 26, 42):                                                   # sideboards
    box(x, 48, x + 3, 48.6, .95, "navyMarble", side="tableWood")
    front("sideboard", x + 1.5, 48.6, 0, 3.0, .95, 90)
for x in (17, 23, 29, 35, 41, 47):
    decal("window", x, 61.94, 1.2, 1.8, 3.6, 270)
sconces([(x, 48, 90) for x in (24, 30.6, 40)] + [(x, 62, 270) for x in (20, 26, 38, 44)], 2.4, 5, 5)
guest("Dining staff", 45.8, 55, 180, "staff_f3")
patron("Dining guest", 26, 55, 0, "gent_phoenix", stops=[
    dict(x=39.38, y=55, facing=180, seconds=12, sits=True),
    dict(x=26, y=55, facing=90, seconds=4),
])
patron("Dining guest", 17.8, 51, 90, "gent_spade", stops=[
    dict(x=17.8, y=59.38, facing=270, seconds=12, sits=True),
    dict(x=17.8, y=51, facing=0, seconds=4),
])
patron("Dining guest", 27, 60.45, 0, "lady_amber_violet", stops=[
    dict(x=37.38, y=60.45, facing=180, seconds=12, sits=True),
    dict(x=27, y=60.45, facing=90, seconds=4),
])

# --- Target range ---------------------------------------------------------------------------------------------------------

box(57, 52, 65, 62, .012, "parquet", solid=False)
box(64.4, 52, 65, 60.6, 1.0, "tableWood")                                 # firing counter; a gate at the north end
for i, (y0, y1) in enumerate(((52, 53.77), (53.83, 55.52), (55.58, 57.27), (57.33, 59.02), (59.08, 60.55))):   # one panel to a lane
    front("firing-counter-end" if i == 4 else "firing-counter", 64.4, (y0 + y1) / 2, .03, round(y1 - y0, 2), .97, 180)
for i in range(5):
    y = 52.95 + i * 1.75
    if i:
        box(62.6, y - .93, 65.02, y - .87, 2.1, "tableWood", side="planks")
    fixtures.append(dict(type="target", x=94.4, y=round(y, 2)))
    detail(64.5, y - .3, 64.9, y + .3, 1.03, "leather", base=1.0)
    decal("counter-pad", 64.7, y, 1.036, .4, .6, 90, flat=True)
    light(94, y, 3.2, 5, 8)
box(62.6, 60.55, 65.02, 60.61, 2.1, "tableWood", side="planks")
for i, top in enumerate((.8, 1.6, 2.4)):
    box(95.2 + i * .6, 52, 95.8 + i * .6, 62, top, "sandbags")
box(57, 58.8, 57.5, 61.8, 2.1, "tableWood")
front("rifle-rack", 57.5, 60.3, 0, 3.0, 2.1, 0)
bench(58.2, 52.2, 61.2, 52.7, "leather")
decal("bench-top", 59.7, 52.45, .466, 3, .5, 90, flat=True)
for x in (60, 68, 76, 85):
    light(x, 57, 3.6, 9, 9)
guest("Range officer", 61.5, 60.9, 250, "staff_m8")
patron("Range guest", 63.7, 54.7, 0, "gent_spade")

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
    decal("tea-table", x, y, .747, .97, .97, (x * 90 + y * 45) % 360 // 90 * 90, flat=True)
    chair(x - 1.05, y, 0)
    chair(x + 1.05, y, 180)
    chair(x, y - 1.05, 90)
for x, y in ((46.6, 68), (53, 65.4), (53, 70.4), (59.6, 68)):
    detail(x - .02, y - .02, x + .02, y + .02, 4.2, "iron", base=3.2)
    lantern(x, y, 2.6, 8, 9)
for x, y in ((44.2, 64.2), (61.8, 64.2), (44.2, 71.8), (61.8, 71.8)):
    fixtures.append(dict(type="fern", x=x, y=y))
patron("Smoker", 57.8, 71.6, 90, "gent_bat")
patron("Pavilion guest", 48.2, 71.4, 100, "lady_rose_yellow")
patron("Pavilion guest", 47.3, 71.4, 40, "gent_wave")
patron("Pavilion guest", 48, 64.2, 0, "gent_wing_walk", walkTo=dict(x=57, y=64.2))
patron("Pavilion guest", 50, 71.6, 0, "lady_camellia_red", stops=[
    dict(x=56.38, y=71.6, facing=180, seconds=12, sits=True),
    dict(x=50, y=71.6, facing=90, seconds=4),
])

# --- The second and third floors: furniture -------------------------------------------------------------

def turned(x, y, facing):
    """Maps (across, ahead) from a piece of furniture at (x, y) that faces `facing` to the map."""
    dx, dy = round(math.cos(math.radians(facing))), round(math.sin(math.radians(facing)))
    return lambda a, b: (x - a * dy + b * dx, y + a * dx + b * dy)


def block(at, a0, b0, a1, b1, top, tex, base, **extra):
    """A box given by its corners across and ahead of a piece of furniture."""
    box(*at(a0, b0), *at(a1, b1), top, tex, base=base, **extra)


def lamp(at, a, b, z, radius=5, power=6):
    """A brass table lamp standing on something at height `z`."""
    block(at, a - .08, b - .08, a + .08, b + .08, z + .04, "brass", z, solid=False)
    block(at, a - .02, b - .02, a + .02, b + .02, z + .3, "brass", z + .04, solid=False)
    block(at, a - .12, b - .12, a + .12, b + .12, z + .5, "lampGlass", z + .3, solid=False)
    x, y = at(a, b)
    light(x, y, z + .7, radius, power)


def desk(x, y, facing, z, wide=2.2, seat=True):
    """A desk whose carved front faces a visitor; its chair, drawers, open ledger and lamp are on the other side."""
    at, w = turned(x, y, facing), wide / 2
    block(at, -w, -.48, w, .48, z + .76, "tableWood", z)
    block(at, -w - .05, -.53, w + .05, .53, z + .81, "tableWood", z + .76)
    for art, a, b, width, turn in (("desk-end", -w / 2, .48, w, 0), ("desk-end", w / 2, .48, w, 0), ("sideboard", 0, -.48, wide, 180),
                                   ("security-desk-end", -w, 0, .96, 270), ("security-desk-end", w, 0, .96, 90)):
        front(art, *at(a, b), z, width, .76, (facing + turn) % 360)
    decal("counter-pad", *at(0, -.12), z + .814, .66, 1.1, (facing + 90) % 360, flat=True)
    decal("register", *at(0, -.12), z + .818, .7, .45, facing, flat=True)
    block(at, w - .5, -.35, w - .24, 0, z + .87, "ivory", z + .81, solid=False)     # papers
    lamp(at, -w + .3, .2, z + .81)
    if seat:
        chair(*at(0, -.98), facing, "Desk chair", z)


def bookcase(x, y, facing, z, count=1):
    """`count` bookcases side by side with their backs at (x, y)."""
    at, w = turned(x, y, facing), 1.3 * count
    block(at, -w, 0, w, .36, z + 2.5, "tableWood", z, kind="bookcase")
    for i in range(count):
        front("bookcase", *at(-w + 2.6 * (i + .5), .36), z, 2.6, 2.5, facing)
    front("bookcase-end", *at(-w, .18), z, .36, 2.5, (facing - 90) % 360)
    front("bookcase-end", *at(w, .18), z, .36, 2.5, (facing + 90) % 360)


def hearth(x, y, facing, z):
    """A fireplace with its back at (x, y)."""
    at = turned(x, y, facing)
    block(at, -2, 0, 2, .5, z + 2.2, "ivory", z)
    front("fireplace", *at(0, .5), z, 4.0, 2.2, facing)
    block(at, -1.7, .5, 1.7, 1.1, z + .05, "navyMarble", z, solid=False)
    block(at, -2.15, 0, 2.15, .65, z + 2.35, "ivory", z + 2.2, solid=False)
    light(*at(0, 1.4), z + 1.2, 6, 8)


def sideboard(x, y, facing, z, wide=3.0, glass=False):
    """A sideboard with its back at (x, y), with a mirror over it if `glass`."""
    at, w = turned(x, y, facing), wide / 2
    block(at, -w, 0, w, .55, z + .95, "navyMarble", z, side="tableWood")
    front("sideboard", *at(0, .55), z, wide, .95, facing)
    if glass:
        decal("mirror", *at(0, .06), z + 1.25, 1.9, .87, facing)


def world_map(x, y, facing, z):
    """The map of the world in a frame."""
    at = turned(x, y, facing)
    block(at, -1.6, 0, 1.6, .05, z + 1.6, "tableWood", z, solid=False)
    front("globe-map", *at(0, .05), z + .09, 3.02, 1.42, facing)


def meeting_table(x0, y0, x1, y1, z, seats, heads=True):
    """A long table with `seats` chairs down each side, a blotter before each, lamps and papers down the middle."""
    along = x1 - x0 > y1 - y0
    facing = 270 if along else 0
    x, y = (x0 + x1) / 2, (y0 + y1) / 2
    at, w, d = turned(x, y, facing), max(x1 - x0, y1 - y0) / 2, min(x1 - x0, y1 - y0) / 2
    block(at, -w, -d, w, d, z + .8, "tableWood", z + .72)
    block(at, -w + .06, -d + .06, w - .06, d - .06, z + .72, "banisterWood", z + .62, solid=False)
    n = max(2, round(w))
    for i in range(n):
        a = -w + .8 + (2 * w - 1.6) * i / (n - 1)
        block(at, a - .12, -d * .55, a + .12, d * .55, z + .62, "tableWood", z + .06, solid=False)
        block(at, a - .2, -d * .7, a + .2, d * .7, z + .06, "tableWood", z, solid=False)
    for i in range(seats):
        a = -w + 2 * w * (i + .5) / seats
        for s in (-1, 1):
            look = facing if s < 0 else (facing + 180) % 360
            chair(*at(a, s * (d + .42)), look, z=z)
            decal("counter-pad", *at(a, s * (d - .28)), z + .804, .36, .54, (look + 90) % 360, flat=True)
            if (i + s) % 3:
                block(at, a - .11, s * (d - .28) - .15, a + .11, s * (d - .28) + .15, z + .812, "ivory", z + .8, solid=False)
    if heads:
        for s in (-1, 1):
            chair(*at(s * (w + .45), 0), (facing - 90 * s) % 360, z=z)
    for a in ((-w * .5, w * .5) if w > 2 else (0,)):
        lamp(at, a, 0, z + .8, 5, 6)


def tea_table(x, y, z, facing=0):
    """A small round table set for tea, with two chairs across it."""
    box(x - .45, y - .45, x + .45, y + .45, z + .74, "ivory", base=z, side="iron", kind="roundTable", collisionRadius=.45)
    decal("tea-table", x, y, z + .747, .87, .87, 0, flat=True)
    at = turned(x, y, facing)
    chair(*at(0, -1), facing, z=z)
    chair(*at(0, 1), (facing + 180) % 360, z=z)


def settee(x0, y0, x1, y1, z):
    bench(x0, y0, x1, y1, "leather", z=z)
    along = x1 - x0 > y1 - y0
    decal("bench-top-2" if max(x1 - x0, y1 - y0) < 2.5 else "bench-top", (x0 + x1) / 2, (y0 + y1) / 2, z + .466, round(max(x1 - x0, y1 - y0), 3), .5, 90 if along else 0, flat=True)


def portraits(z, *spots):
    for n, x, y, facing in spots:
        decal("portrait-%d" % n, x, y, z, 1.2, 1.6, facing)


def side(x, y, facing):
    """Where a picture hangs on a wall whose inner face is at (x, y)."""
    at = turned(x, y, facing)
    return (*at(0, .06), facing)


# --- The second floor: the hall, offices and conference rooms ----------------------------------------------

# The Portrait Gallery runs on into the hall: an arm west to the dumbwaiter and the offices, and north to the elevator and the back stairs.
for x, y in ((29, 35), (35.5, 35), (42, 35), (47.6, 35), (26.5, 40.5), (26.5, 45.4), (53, 40.4), (53, 46.5)):
    chandelier(x, y, UPPER + 2.6, 1.4, 7.5, 10)
portraits(UPPER + 1.15, (3, *side(31.4, 37, 270)), (5, *side(39, 37, 270)), (7, *side(33, 33, 90)), (1, *side(41, 33, 90)), (2, *side(56, 39.6, 180)), (10, *side(56, 42.2, 180)),
          (6, *side(56, 48.8, 180)), (4, *side(50, 49.4, 0)), (9, *side(28, 44.4, 180)), (8, *side(26.5, 47, 270)))
settee(28.6, 36.4, 30.6, 36.9, UPPER)
settee(55.4, 40, 55.9, 42, UPPER)
# A corner to wait in, beside the elevator.
settee(47.1, 43.5, 47.6, 45.5, UPPER)
tea_table(49.1, 44.5, UPPER, 90)
portraits(UPPER + 1.15, (3, *side(47, 44.5, 0)))
fixtures += [dict(type="fern", x=47.6, y=46.4, z=UPPER), dict(type="fern", x=47.6, y=42.6, z=UPPER), dict(type="palm", x=25.55, y=36.4, z=UPPER), dict(type="fern", x=50.6, y=51.4, z=UPPER)]
light(48.4, 44.5, UPPER + 2.9, 5, 8)

# The elevator to the third floor. The library's lift only serves the first two.
fixtures.append(dict(type="lift", x=48.5, y=39.5, z=UPPER))
for z, top, trim in ((UPPER, 8.5, UPPER + 2.7), (THIRD, ATTIC, THIRD + 2.7)):
    detail(49.9, 38, 50.02, 41, top, "tableWood", base=trim)
    detail(49.9, 38, 50.06, 41, trim + .06, "brass", base=trim)
    for y in (38, 40.8):
        detail(49.9, y, 50.04, y + .2, trim, "flutedWood", base=z)
    light(48.5, 39.5, z + 2.9, 5, 9)

# Secretary's Office.
desk(28.5, 28.3, 90, UPPER, seat=False)
guest("Secretary", 28.5, 27.3, 90, "staff_f2", z=UPPER)
decal("rug", 28.5, 29, UPPER + .014, 4.4, 3.4, 90, flat=True)
bookcase(28.5, 25, 90, UPPER, 2)
settee(31.4, 28, 31.9, 30, UPPER)
sideboard(25, 28.6, 0, UPPER, 2.6, glass=True)
portraits(UPPER + 1.2, (6, *side(32, 29, 180)), (2, *side(26.5, 32, 270)))
chandelier(28.5, 29, UPPER + 2.6, 1.2, 7.5, 10)
# Bathrooms, over the ground floor's saloon.
washroom(33, 3, False, UPPER, stalls=2, pitch=1.5)
washroom(37, 3, True, UPPER, stalls=2, pitch=1.5)
# Manager's Office: a desk before the fire, with chairs for two visitors.
hearth(45, 25, 90, UPPER)
desk(45, 28.2, 90, UPPER, 2.6)
decal("rug", 45, 28.8, UPPER + .014, 5, 3.8, 90, flat=True)
for x in (44.2, 45.8):
    chair(x, 29.5, 270, z=UPPER)
bookcase(41, 28.6, 0, UPPER)
box(41.4, 25.4, 42.6, 26.6, UPPER + 1.3, "banisterWood", base=UPPER, kind="globe", collisionRadius=.6)
sideboard(49, 28.6, 180, UPPER, 2.8)
decal("weapons-shield", 48.94, 28.6, UPPER + 1.3, 2.0, 2.0, 180)
portraits(UPPER + 2.36, (5, *side(45, 25, 90)))
portraits(UPPER + 1.2, (3, *side(42.6, 32, 270)), (7, *side(47.6, 32, 270)))
chandelier(45, 29, UPPER + 2.7, 1.4, 7.5, 10)
fixtures.append(dict(type="palm", x=48.4, y=25.6, z=UPPER))
# Accounts Office: four desks either side of the way in, the ledgers and the safe.
for x in (41.35, 44.65):
    for y in (41.2, 44.4):
        desk(x, y, 270, UPPER, 2.1, seat=(x, y) != (44.65, 41.2))
guest("Accountant", 44.65, 42.25, 270, "staff_m5", z=UPPER)
bookcase(41.6, 47, 270, UPPER)
at = turned(44.2, 46.96, 270)                                            # the safe: a brass-bound door with a wheel
block(at, -.6, 0, .6, .85, UPPER + 1.5, "iron", UPPER)
for a, b0, b1, low, high, tex in ((.54, .85, .89, .08, 1.42, "brass"), (.5, .89, .92, .12, 1.38, "iron"), (.08, .92, 1.0, .7, .86, "brass"), (.24, .95, .98, .76, .8, "brass"), (.02, .95, .98, .54, 1.02, "brass")):
    block(at, -a, b0, a, b1, UPPER + high, tex, UPPER + low, solid=False)
decal("keyboard", 45.96, 45.9, UPPER + 1.3, 1.4, .75, 180)
for x in (41.35, 44.65):
    light(x, 40, UPPER + 3, 5, 6)
chandelier(43, 42.8, UPPER + 2.6, 1.2, 7.5, 10)
portraits(UPPER + 1.2, (8, *side(40, 39.2, 0)), (10, *side(46, 39.2, 180)))
# Records Office: ledgers on every wall and in two rows of stacks.
for x in (17, 19.8):
    for y in (26.6, 29.2):
        box(x - .35, y, x + .35, y + 2.6, UPPER + 2.5, "tableWood", base=UPPER, kind="bookcase")
        front("bookcase", x - .35, y + 1.3, UPPER, 2.6, 2.5, 180)
        front("bookcase", x + .35, y + 1.3, UPPER, 2.6, 2.5, 0)
    for y, facing in ((26.6, 270), (31.8, 90)):
        front("bookcase-end", x, y, UPPER, .7, 2.5, facing)
desk(22, 28.2, 90, UPPER, 2.1, seat=False)
guest("Archivist", 22, 27.2, 90, "staff_f4", z=UPPER)
decal("rug", 16.6, 33.4, UPPER + .014, 2.8, 2.4, 90, flat=True)
tea_table(16.6, 33.4, UPPER)
for x, y in ((15.3, 29), (18.4, 29), (22, 30.4), (16.6, 33.4)):
    light(x, y, UPPER + 3, 6, 8)
chandelier(21.6, 33.2, UPPER + 2.6, 1.2, 7.5, 10)
# Conference Room.
meeting_table(30.8, 41.6, 37.2, 43.4, UPPER, 5)
decal("rug", 32.3, 42.5, UPPER + .014, 3.4, 4.2, 90, flat=True)
decal("rug", 35.7, 42.5, UPPER + .014, 3.4, 4.2, 90, flat=True)
world_map(29, 42.5, 0, UPPER + 1.15)
bookcase(39, 42.5, 180, UPPER, 2)
sideboard(34, 47, 270, UPPER, 3, glass=True)
portraits(UPPER + 1.2, (1, *side(31, 47, 270)), (6, *side(37, 47, 270)), (4, *side(37.2, 38, 90)))
for x in (32.2, 35.8):
    chandelier(x, 42.5, UPPER + 2.7, 1.4, 7.5, 10)
for x, y in ((29.6, 38.6), (38.4, 46.4), (29.6, 46.4)):
    fixtures.append(dict(type="palm", x=x, y=y, z=UPPER))
# Board Room: the long table runs up to the fire, under the founder's portrait.
meeting_table(61, 40.4, 63, 47.4, UPPER, 6)
for y in (41.6, 46.2):
    decal("rug", 62, y, UPPER + .014, 4.6, 4.6, 90, flat=True)
hearth(62, 51, 270, UPPER)
portraits(UPPER + 2.36, (5, *side(62, 51, 270)))
sideboard(67, 44, 180, UPPER, 3, glass=True)
bookcase(67, 40.5, 180, UPPER)
bookcase(67, 47.8, 180, UPPER)
portraits(UPPER + 1.2, (2, *side(57, 41, 0)), (7, *side(57, 48.6, 0)), (3, *side(62, 38, 90)), (8, *side(58.8, 38, 90)), (9, *side(65.2, 38, 90)))
for y in (42, 46):
    chandelier(62, y, UPPER + 2.7, 1.8, 8, 10)
pedestal(58, 50.2, "statue_gentleman", 315, height=.9, base=UPPER)
pedestal(66, 50.2, "statue_lady", 225, height=.9, base=UPPER)
fixtures += [dict(type="palm", x=57.6, y=38.6, z=UPPER), dict(type="palm", x=66.4, y=38.6, z=UPPER)]
# Meeting Room: a smaller table and somewhere to sit.
meeting_table(59.6, 27.3, 63.2, 28.7, UPPER, 3, heads=False)
decal("rug", 61.4, 28, UPPER + .014, 5, 3.6, 90, flat=True)
sideboard(61.4, 25, 90, UPPER, 3, glass=True)
bookcase(57, 28, 0, UPPER)
settee(66.4, 27, 66.9, 29, UPPER)
portraits(UPPER + 1.2, (10, *side(67, 28, 180)), (1, *side(59, 32, 270)), (4, *side(65.2, 32, 270)))
chandelier(61.4, 28, UPPER + 2.7, 1.4, 7.5, 10)
light(65, 29.6, UPPER + 3, 6, 7)
fixtures += [dict(type="fern", x=66.4, y=25.6, z=UPPER), dict(type="fern", x=57.6, y=31.4, z=UPPER)]

# --- The back stairs ------------------------------------------------------------------------------------------

# From the back of the house up toward the front: 20 steps along the east wall, from a landing under the great window to the third floor's hall.
STEPS, TREAD = 20, .36
FOOT = 52 + STEPS * TREAD
for i in range(STEPS):
    y1 = FOOT - i * TREAD
    y0, top, low = y1 - TREAD, UPPER + (i + 1) * (THIRD - UPPER) / STEPS, UPPER + i * (THIRD - UPPER) / STEPS
    box(53, y0, 56, y1, top, "banisterWood", base=UPPER, side="planks", walkable=True, kind="stair")
    detail(53.55, y0, 55.45, y1 + .012, top + .008, "carpet", base=top)                 # the runner, over each tread and down its riser
    detail(53.55, y1, 55.45, y1 + .012, top, "carpet", base=low)
    detail(53.5, y1 - .02, 55.5, y1 + .03, low + .03, "brass", base=low)                # a rod holds it in each corner
    # Balusters and a rail that climbs with the steps, on the open side.
    detail(53.03, y0 + .15, 53.09, y0 + .21, top + .72, "banisterWood", base=top)
    detail(53.0, y0 - .02, 53.12, y1 + .02, top + .95, "banisterWood", base=top + .72)
for x, y, z in ((53.06, FOOT + .08, UPPER), (53.06, 51.92, THIRD)):                      # newel posts
    detail(x - .1, y - .1, x + .1, y + .1, z + 1.12, "banisterWood", base=z)
    ball(x, y, z + 1.12, .09, "brass")
balustrade(50, 51.86, 53, 52, THIRD, "banisterWood", "banisterWood")
decal("window", 53, 61.94, UPPER + 1.5, 2.8, 5.6, 270)
for x in (50.9, 55.1):
    decal("window", x, 61.94, UPPER + 1.5, 1.4, 2.8, 270)
sconces([(50, 54, 0), (50, 58.6, 0)], UPPER + 2.2, 6, 6)
sconces([(56, 53.2, 180)], THIRD + 1.7, 6, 6)
sconces([(56, 57, 180)], UPPER + 3.4, 6, 6)
chandelier(52.6, 57, THIRD + .6, 1.8, 10, 10)
light(53, 60.6, UPPER + 3.2, 6, 7)
portraits(UPPER + 1.15, (6, *side(50, 56.2, 0)))
# The flight's tall end closes off the hall below it.
detail(53, 51.94, 56, 52, UPPER + 4, "tableWood", base=UPPER + 3.88)
portraits(UPPER + 1.0, (5, 54.5, 51.92, 270))
fixtures.append(dict(type="palm", x=50.6, y=61.4, z=UPPER))

# --- The third floor: bedrooms ----------------------------------------------------------------------------------

for x, y in ((29, 35), (35.5, 35), (42, 35), (47.6, 35), (26.5, 40.5), (26.5, 45.4), (53, 28), (53, 34), (53, 40.4), (53, 47)):
    chandelier(x, y, THIRD + 2.35, 1.1, 7.5, 10)
portraits(THIRD + 1.15, (2, *side(31.4, 37, 270)), (8, *side(39, 37, 270)), (4, *side(33, 33, 90)), (10, *side(37, 33, 90)), (6, *side(41, 33, 90)), (9, *side(56, 34, 180)),
          (1, *side(56, 38.6, 180)), (3, *side(56, 43, 180)), (1, *side(50, 28, 0)), (7, *side(50, 49.4, 0)), (10, *side(28, 44.4, 180)), (5, *side(53, 25, 90)))
settee(28.6, 36.4, 30.6, 36.9, THIRD)
settee(52, 25.1, 54, 25.6, THIRD)
settee(55.4, 40, 55.9, 42, THIRD)
settee(47.1, 43.5, 47.6, 45.5, THIRD)
tea_table(49.1, 44.5, THIRD, 90)
light(48.4, 44.5, THIRD + 2.7, 5, 8)
decal("window", 48.5, 46.94, THIRD + .4, 1.4, 2.8, 270)
decal("window", 26.5, 46.94, THIRD + .4, 1.4, 2.8, 270)
for x in (50.9, 55.1):
    decal("window", x, 25.06, THIRD + .4, 1.4, 2.8, 90)
fixtures += [dict(type="fern", x=47.6, y=46.4, z=THIRD), dict(type="fern", x=47.6, y=42.6, z=THIRD), dict(type="palm", x=25.55, y=36.4, z=THIRD), dict(type="palm", x=50.6, y=51.2, z=THIRD)]


def bedroom(bed, wardrobe, dresser, windows, pictures=(), seat=None, light_at=None, stands=(-1, 1)):
    """A bed with its headboard to the north, night tables, a wardrobe, a dresser under a mirror, and the storm outside."""
    x, y = bed
    fixtures.append(dict(type="fourPosterBed", x=x, y=y, z=THIRD))
    decal("rug", x, y - 1.7, THIRD + .014, 3.6, 2.4, 90, flat=True)
    settee(x - .9, y - 1.95, x + .9, y - 1.45, THIRD)
    for s in (-1, 1):
        if s not in stands:
            continue
        at = turned(x + s * 1.55, y + 1.27, 270)
        block(at, -.26, 0, .26, .46, THIRD + .62, "tableWood", THIRD)
        block(at, -.29, 0, .29, .49, THIRD + .66, "navyMarble", THIRD + .62, solid=False)
        front("security-desk-end", *at(0, .46), THIRD + .06, .5, .5, 270)
        lamp(at, 0, .22, THIRD + .66, 4, 6)
    at = turned(*wardrobe)
    block(at, -.95, 0, .95, .62, THIRD + 2.3, "tableWood", THIRD)
    block(at, -1.01, 0, 1.01, .68, THIRD + 2.42, "tableWood", THIRD + 2.3, solid=False)
    for s in (-1, 1):
        front("door", *at(s * .475, .62), THIRD + .08, -s * .95, 2.2, wardrobe[2])
    sideboard(*dresser, THIRD, 2.2, glass=True)
    for wx, wy, facing in windows:
        decal("window", *side(wx, wy, facing)[:2], THIRD + .4, 1.4, 2.8, facing)
    portraits(THIRD + 1.15, *[(n, *side(*spot)) for n, *spot in pictures])
    if seat:
        tea_table(*seat, THIRD)
    lx, ly = light_at or (x, y - 2)
    chandelier(lx, ly, THIRD + 2.35, 1.1, 7.5, 9)


def toilet(x, y, facing, z):
    """One with its back at (x, y)."""
    at = turned(x, y, facing)
    block(at, -.24, 0, .24, .7, z + 1.0, "enamel", z, hidden=True)
    x, y = at(0, .43)
    detail(x - .21, y - .21, x + .21, y + .21, z + .42, "enamel", base=z, kind="column")       # the bowl on its foot, and the seat
    block(at, -.2, .2, .2, .64, z + .45, "banisterWood", z + .42, solid=False)
    block(at, -.19, .16, .19, .2, z + .84, "banisterWood", z + .45, solid=False)              # its lid, up
    block(at, -.12, 0, .12, .24, z + .42, "enamel", z + .2, solid=False)
    block(at, -.22, 0, .22, .16, z + .98, "enamel", z + .42, solid=False)                      # the cistern
    block(at, -.24, 0, .24, .19, z + 1.02, "ivory", z + .98, solid=False)
    block(at, .1, .16, .2, .19, z + .9, "brass", z + .87, solid=False)


def washstand(x, y, facing, z):
    """A small one with a single basin under a mirror, its back at (x, y)."""
    at, w = turned(x, y, facing), .4335
    block(at, -w, 0, w, .55, z + .86, "navyMarble", z, side="enamel")
    decal("washstand-top-1", *at(0, .275), z + .866, .867, .55, (facing + 180) % 360, flat=True)
    front("washstand-front-1", *at(0, .55), z, .867, .86, facing)
    for s in (-1, 1):
        front("washstand-end", *at(s * w, .275), z, .55, .86, (facing + 90 * s) % 360)
    decal("mirror", *at(0, .05), z + 1.2, 1.1, .85, facing)


def bathtub(x, y, facing, z, wide=1.7, deep=.8):
    """An enamel tub on brass feet with its long side at (x, y), a mixer tap at one end and a towel over the rim."""
    at, w, t = turned(x, y, facing), wide / 2, .07
    block(at, -w, 0, w, deep, z + .62, "enamel", z, hidden=True)
    for a0, b0, a1, b1 in ((-w, 0, w, t), (-w, deep - t, w, deep), (-w, t, -w + t, deep - t), (w - t, t, w, deep - t)):
        block(at, a0, b0, a1, b1, z + .58, "enamel", z + .12, solid=False)
    for a0, b0, a1, b1 in ((-w - .03, 0, w + .03, t + .02), (-w - .03, deep - t - .02, w + .03, deep + .03), (-w - .03, t, -w + t + .02, deep - t), (w - t - .02, t, w + .03, deep - t)):
        block(at, a0, b0, a1, b1, z + .62, "ivory", z + .58, solid=False)
    block(at, -w + t, t, w - t, deep - t, z + .2, "enamel", z + .14, solid=False)
    block(at, -.03, deep / 2 - .03, .03, deep / 2 + .03, z + .206, "brass", z + .2, solid=False)
    for a in (-w + .12, w - .22):
        for b in (.06, deep - .16):
            block(at, a, b, a + .1, b + .1, z + .12, "brass", z, solid=False)
    # The tap stands on the rim at one end, with a handle to each side.
    block(at, w - .06, deep / 2 - .03, w, deep / 2 + .03, z + .88, "brass", z + .62, solid=False)
    block(at, w - .24, deep / 2 - .025, w - .06, deep / 2 + .025, z + .88, "brass", z + .83, solid=False)
    for b in (deep / 2 - .17, deep / 2 + .11):
        block(at, w - .06, b, w, b + .06, z + .72, "brass", z + .62, solid=False)
    block(at, -w + .25, deep - t - .03, -w + .7, deep + .045, z + .635, "linen", z + .625, solid=False)
    block(at, -w + .25, deep + .032, -w + .7, deep + .045, z + .635, "linen", z + .25, solid=False)
    block(at, -.5, deep + .15, .5, deep + .75, z + .02, "linen", z, solid=False)     # a mat to step out on


def towels(x, y, facing, z):
    """Open shelves of folded towels, their back at (x, y)."""
    at = turned(x, y, facing)
    block(at, -.5, 0, .5, .38, z + 1.8, "enamel", z, hidden=True)
    for a in (-.5, .46):
        block(at, a, 0, a + .04, .38, z + 1.8, "tableWood", z, solid=False)
    block(at, -.46, 0, .46, .03, z + 1.8, "tableWood", z, solid=False)
    for i in range(5):
        low = z + .08 + i * .42
        block(at, -.46, .03, .46, .38, low + .03, "tableWood", low, solid=False)
        if i < 4:
            for j, a in enumerate((-.4, .04)):
                block(at, a, .06, a + .36, .34, low + .03 + (.26, .18, .22)[(i + j) % 3], "linen" if (i + j) % 2 else "enamel", low + .03, solid=False)


def small_bath(x, y, facing, outside=True):
    """A 3 x 3 m bathroom: (x, y) is the middle of the wall across from its door, `facing` the way to the door."""
    at = turned(x, y, facing)
    bathtub(*at(-.4, 0), facing, THIRD)
    toilet(*at(1.5, 1.75), (facing - 90) % 360, THIRD)
    washstand(*at(-1.5, 1.9), (facing + 90) % 360, THIRD)
    if outside:
        decal("window", *at(-.4, .06), THIRD + .95, .95, 1.9, facing)
    light(*at(0, 1.2), THIRD + 2.6, 4.5, 9)
    light(*at(-.7, 1.9), THIRD + 2.1, 3, 5)


# The master bedroom, over the front of the house: a fire, somewhere to sit by it, and its own bathroom through the double doors.
bedroom((60, 33.7), (57, 26.8, 0), (57, 33, 0), ((59.6, 25, 90), (62, 25, 90), (64.4, 25, 90), (67, 33, 180)), ((5, 66, 35, 270),), light_at=(61.4, 28.6))
hearth(67, 29.2, 180, THIRD)
tea_table(64.2, 29.2, THIRD, 90)
decal("rug", 64.2, 29.2, THIRD + .014, 3.4, 3.4, 90, flat=True)
settee(60.6, 25.2, 63.4, 25.7, THIRD)
fixtures.append(dict(type="palm", x=66.3, y=25.7, z=THIRD))
# Its bathroom: a wide tub on a marble step under the lamps, two washstands, towels, and the toilet behind a screen.
box(60.2, 39.2, 63.8, 41, THIRD + .14, "navyMarble", base=THIRD, side="ivory", walkable=True)
bathtub(62, 41, 270, THIRD + .14, 2.2, 1.0)
for x in (60, 61.6):
    washstand(x, 36, 90, THIRD)
towels(58.2, 36, 90, THIRD)
box(57, 39.0, 58.7, 39.08, THIRD + 2.1, "tableWood", base=THIRD)
for y, facing in ((39.0, 270), (39.08, 90)):
    front("cubicle-side", 57.85, y, THIRD + .05, 1.7, 2.05, facing)
toilet(57, 40.1, 0, THIRD)
decal("window", 66.94, 38.4, THIRD + .4, 1.4, 2.8, 180)
settee(66.4, 39.4, 66.9, 40.8, THIRD)
fixtures += [dict(type="palm", x=66.4, y=36.7, z=THIRD), dict(type="fern", x=59.5, y=40.5, z=THIRD), dict(type="fern", x=64.6, y=40.5, z=THIRD)]
sconces([(59.2, 36, 90), (62.4, 36, 90), (60.6, 41, 270), (63.4, 41, 270)], THIRD + 1.9, 5, 6)
light(62, 38.4, THIRD + 2.9, 7, 9)
light(58, 40, THIRD + 2.6, 4, 7)

# The guest rooms. Their names are on their doors.
bedroom((26.32, 30.7), (36, 30.5, 180), (32, 27, 180), ((26.6, 25, 90), (28.8, 25, 90)), ((2, 25, 27.4, 0), (7, 33.9, 32, 270)), light_at=(28.6, 28.4), stands=(1,))              # Ruby
small_bath(34.5, 25, 90)
light(34.4, 30.6, THIRD + 2.8, 5, 8)
bedroom((47.74, 30.7), (37, 30.6, 0), (41, 26.9, 0), ((43.2, 25, 90), (45.4, 25, 90), (47.6, 25, 90)), ((6, 41.6, 32, 270), (4, 39.2, 32, 270), (1, 49, 27.4, 180)), (45.6, 27.2), (44.6, 28.6), (-1,))   # Topaz
small_bath(38.5, 25, 90)
light(39.4, 30.6, THIRD + 2.8, 5, 8)
bedroom((17, 33.7), (20.9, 35, 270), (20.7, 25, 90), ((14, 30.6, 0), (18.75, 25, 90), (22.9, 25, 90)), ((7, 24, 29, 180),), (21.4, 28.6), (18.9, 30))                              # Garnet
small_bath(15.5, 25, 90)
bedroom((44, 41.7), (40, 39.4, 0), (46, 39.2, 180), (), ((9, 45, 38, 90),), light_at=(42.4, 40.4))                                                                                # Sapphire
bathtub(42.6, 47, 270, THIRD)                                            # its bathroom is wider than the others
decal("window", 42.6, 46.94, THIRD + .95, .95, 1.9, 270)
toilet(46, 45.4, 180, THIRD)
washstand(40, 45.6, 0, THIRD)
towels(44.9, 47, 270, THIRD)
light(41.6, 45.4, THIRD + 2.6, 4.5, 9)
light(44.6, 45.4, THIRD + 2.6, 4.5, 9)
bedroom((32, 45.7), (29, 41.2, 0), (39, 40.6, 180), ((34.25, 47, 270),), ((8, 37.4, 38, 90), (1, 31, 38, 90), (3, 29, 44.2, 0)), (36, 40.6), (33.6, 41.4))                         # Emerald
small_bath(37.5, 47, 270)
bedroom((60, 49.7), (60, 42, 90), (64, 42, 90), ((67, 44.6, 180), (62.25, 51, 270)), ((2, 57, 45, 0),), (64.6, 44.8), (60.6, 45.6))                                                # Onyx
small_bath(65.5, 51, 270)

# --- Write ------------------------------------------------------------------------------------------------------------------------


def rows(plan):
    return ["".join(plan[y]) for y in reversed(range(H))]


def compact(items):
    return "[\n" + ",\n".join("\t\t" + json.dumps(i, separators=(", ", ": ")) for i in items) + "\n\t]"


used = set("".join(rows(ground) + rows(upper) + rows(third) + rows(cellar)))
missing = [s["key"] for s in sectors if s["key"] not in used]
assert not missing, "rooms never drawn: %s" % missing
out = ROOT / "res" / "maps" / "manor.json"
parts = [
    '"format": "crown-and-card-map"', '"version": 3', '"name": "Dodriec Manor"',
    '"start": {"x": 53, "y": 4, "facing": 90}',
    '"rows": ' + compact(rows(ground)),
    '"storeys": [\n\t\t{"name": "Second Floor", "rows": %s},\n\t\t{"name": "Third Floor", "rows": %s},\n\t\t{"name": "Cellar", "rows": %s}\n\t]'
    % (compact(rows(upper)), compact(rows(third)), compact(rows(cellar))),
    # What's in each secret room: "blank", or any other type in src/world/SecretRooms.hx.
    '"secretRooms": ' + compact([dict(name="Secret Room, 2nd Floor", key="I", type="blank", wall=dict(x0=24, y0=39, x1=25, y1=42)),
                                 dict(name="Secret Room, 3rd Floor", key="J", type="blank", wall=dict(x0=24, y0=39, x1=25, y1=42))]),
    '"secretWalls": "%s"' % SECRET_WALLS,
] + ['"%s": %s' % (k, compact(v)) for k, v in (("sectors", sectors), ("fixtures", fixtures), ("props", props), ("guests", guests),
                                               ("lights", lights), ("chandeliers", chandeliers), ("decals", decals))]
out.write_text("{\n\t" + ",\n\t".join(parts) + "\n}\n", encoding="utf-8", newline="\n")
print("%s: %d x %d m, %d rooms, %d props, %d fixtures, %d guests and chairs, %d lights, %d pictures"
      % (out.relative_to(ROOT), W, H, len(sectors), len(props), len(fixtures), len(guests), len(lights), len(decals)))
print("decal art:", sorted({d["art"] for d in decals}))
