# Maps

SPDX-License-Identifier: CC-BY-NC-SA-4.0

`manor.json` is Dodriec Manor, the game's built-in map. It was first drawn by `tools/manor/build_manor.py` from the owner's floor plan; running that script again replaces it. Custom maps made in Haxen (see the [main README](../../README.md)) use the same format and live in `%LOCALAPPDATA%\CrownAndCard\maps\<name>.json`.

A map is versioned JSON. `world.MapData` in `src/world/MapData.hx` reads and checks it, for the game and for Haxen. Everything is in meters: x runs east from the map's west edge, y north from its south edge, and z up **from the ground floor**, whichever floor a thing is on. Angles are in degrees: 0 is east, 90 north, 180 west, 270 south.

A field that's missing takes the default given here. Fields that aren't in this list are ignored, and Haxen drops them when it saves.

| Field | What it holds |
|---|---|
| `format`, `version` | Always `"crown-and-card-map"`, and `3` (see [Older maps](#older-maps)) |
| `name` | The map's name, which is also its file name: 1-40 letters, digits, spaces, dashes or underscores, with no space at either end. `manor` is reserved |
| `rows` | The ground floor's plan, one character per 1 m cell, **north row first**. `#` is solid wall; any other character is a room key. Every row has the same width, and a map is at most 128 × 128 cells |
| `storeys` | Optional. The other floors of the house, above or below, in any order: `name` ("Storey"), `rows` the same size as the map's own, using the same room keys, and optional `z`, only for a floor with no rooms: how high it is. See [Floors](#floors) |
| `sectors` | The rooms. See [Rooms](#rooms) |
| `props` | Boxes and shapes: furniture, pillars, steps. See [Props](#props) |
| `decals` | Optional. Flat pictures on walls, floors and furniture. See [Pictures](#pictures) |
| `fixtures` | Set pieces with their own art and use. See [Fixtures](#fixtures) |
| `start` | The player start: `x` (1.5), `y` (1.5), `facing` (90), and optional `z` (0), the height of the floor there |
| `guests` | Characters. See [Guests](#guests) |
| `lights` | Point lights: `x` (0), `y` (0), `z` (3), `radius` (6), `power` (8). See [Light](#light) |
| `secretRooms`, `secretWalls` | Optional. See [Secret rooms](#secret-rooms) |
| `chandeliers` | Candle chandelier sprites, which give no light of their own: `x` (0), `y` (0), `z` (3), `width` (1.5; the height is three quarters of it) |

## Floors

`rows` is the ground floor. Each entry of `storeys` is another plan laid over the same cells. A plan holds no height: each room's own `floorZ` and `ceilZ` say how high it sits, measured from the ground floor.

- `#` in `rows` is wall, and in a storey it means *no room on this floor here*. What's above or below shows instead. A 9 m hall next to two floors of rooms is drawn once, in `rows`, with `#` over it upstairs.
- To see down from a gallery or a stairwell, leave its cells out (`#`) and give the room below a ceiling as high as the upper one's.
- Rooms on different floors must not fill the same space in a cell. The check warns about each pair that does.
- A floor's height in Haxen is the one most of its cells have. A floor with no rooms yet has it in `z`, which the game doesn't need.
- Upstairs, guests, fixtures and the start need `z`, the height of the floor they're on. Props have `baseZ` and `height`, and lights, chandeliers and pictures their `z`.
- Players step up at most 0.26 m at a time and need 1.75 m of headroom. Stairs are walkable props or a fixture.

A hall with a cellar room under one end (it still needs stairs):

```json
{
	"format": "crown-and-card-map",
	"version": 3,
	"name": "Two floors",
	"rows": [
		"########",
		"#hhhhhh#",
		"#hhhhhh#",
		"########"
	],
	"storeys": [{
		"name": "Cellar",
		"rows": [
			"########",
			"#cc#####",
			"#cc#####",
			"########"
		]
	}],
	"sectors": [
		{"key": "h", "name": "Hall", "floorZ": 0, "ceilZ": 3.5, "wallTex": "damask"},
		{"key": "c", "name": "Cellar", "floorZ": -3.6, "ceilZ": -0.6, "floorTex": "basementFloor", "ceilTex": "basementCeiling", "wallTex": "basementWall", "upperTex": "basementWall"}
	],
	"start": {"x": 5, "y": 2, "facing": 90},
	"lights": [{"x": 5, "y": 2, "z": 3}, {"x": 2, "y": 2, "z": -1}]
}
```

## Rooms

| Field | What it holds |
|---|---|
| `key` | One character, anything but `#`. No two rooms share one |
| `name` | "Room" when missing |
| `floorZ`, `ceilZ` | Heights above the ground floor (0 and 3). The ceiling must be more than 1.8 m above the floor |
| `floorTex`, `ceilTex`, `wallTex` | `parquet`, `coffer` and `damask` when missing |
| `upperTex` | Walls more than 3 m above the floor (`damaskUpper`) |
| `shade` | 0 brightest to 31 black (8) |
| `visibility` | Optional. Shade added per meter of distance, 0.55 when unset: lower for big rooms |
| `innerTex` | Optional, for glazed and open rooms: the walls shared with the rest of the house |
| `edgeTex` | Optional. The front of a gallery or floor seen from this room; `upperTex` when unset |

Three textures make a room something else:

- **`glass` as `wallTex`** glazes the outside walls, on a low stone curb with brass bars.
- **`glass` as `ceilTex`** makes a glass roof.
- **`open` as `wallTex`** leaves out the outside walls, for a pavilion. Such a room can have `open` as its `upperTex` too, unless it looks onto the edge of an upper floor. Anywhere else `open` is an error.

## Props

| Field | What it holds |
|---|---|
| `x0`, `y0`, `x1`, `y1` | The box's southwest and northeast corners (0, 0, 1, 1) |
| `height` | The height of its **top** (1), from the ground floor |
| `baseZ` | Optional. The height of its underside (0) |
| `topTex`, `sideTex` | `tableWood` when missing |
| `solid` | Optional. `false` lets people walk through it |
| `walkable` | Optional. People can stand on top |
| `hidden` | Optional. Blocks people but isn't drawn |
| `collisionRadius` | Optional. What blocks people is a circle of this radius around the middle, not the box. Haxen keeps it half as wide as a column or round table, and 0.48 for a globe, when the prop changes size, and drops it for other shapes |
| `shade` | Optional. Darker than the room by this many steps, or lighter below 0 |
| `kind` | Optional. A shape or a painted front instead of a plain box |

The kinds (`MapData.KINDS`):

- **Shapes in the prop's textures:** `column` (`topTex` is its base and capital, `sideTex` its shaft; under 1 m tall it's a stool), `balustrade`, `ironRail`, `roundTable` and `candelabra` use both. `candle`, `dish`, `pot`, `ball` and `skittle` use `sideTex`.
- **Shapes with textures of their own:** `globe` (always 0.96 m across), `flame`, `galleryDeck` (an open steel grating) and `salonTable` (a round cocktail table).
- **Boxes with a painted side or top:** `kitchenRange` and `kitchenFreezer` (east side), `kitchenShelves`, `libraryShelf`, `securityMonitors`, `securityVhs` and `basementBoiler` (south side), `libraryShelfDouble` (north and south sides), `kitchenCounter` and `kitchenSink` (top).
- **Pictures as tall as the box, facing south:** `bathroomSink`, `bathroomToilet` and `bathroomRoll`.
- **Hide the box** (`hidden`) of a `salonTable` and of the bathroom pictures, so only the art shows.
- **Only in maps with more than 8 lights:** `candle`, `dish` and `flame`. Other maps draw them as boxes.
- **Labels:** any other `kind` draws as a plain box. The manor has `stair` and `bookcase`.

## Pictures

| Field | What it holds |
|---|---|
| `art` | The name of a file in `res/manor/`, without `.png`. `sign:DINING HALL` is the door sign `sign-dining-hall.png`, and `backbar` is an older name for `backbar-1`. A name the game has no picture for is skipped, with a warning |
| `x`, `y`, `z` | The middle of its bottom edge on a wall, or its center when it lies flat (0, 0, 0) |
| `w`, `h` | Width and height (1, 1). A negative `w` mirrors it |
| `facing` | The way a wall picture looks, or the way a flat one's top points (270) |
| `flat` | Optional. `true` lays it face up, on a floor or a table top |

Keep a picture about 0.01 m off what it's on, and flat ones that overlap a few millimeters apart.

The picture `window` counts as a window when it hangs on an outside wall of the ground floor, facing straight into the room: lightning shines in through it, and the rain is louder beside it. Hung within 0.07 m of a wall 1 m thick, with open ground or an open-sided room behind that, it's see-through: the wall is open behind its glass. Its glass is only painted elsewhere, and where another floor lies over or under that part of the room, where the glass would reach above the ceiling, on a panel, by the front doors, where a glass or open-sided room meets the end of the wall, or where it would share a meter of wall with another window.

## Fixtures

Each has a `type` and its anchor `x`, `y`, and:

- `z` is the height of the floor it stands on (0), for fixtures on other floors.
- `game` is for a `gameTable`: which game.
- `facing` (270) is for a `gameTable`, the way the guests' side faces, and for a `window`, the way into the room. Both turn in quarters. Everything else keeps the way it faces in the manor.

| Type | What it is, and where its anchor is |
|---|---|
| `frontDoors` | The way out of the game, in a south wall. Anchor: the middle of the wall line |
| `frontDrive` | The way to the house, outside the grid: gates, an avenue and a circular drive round a cherub fountain, with cars, limousines and a van people can walk into, 60 × 60 m in all. The front doors open onto it by themselves, and the way out of the game moves to its gates. Anchor: the same as the front doors' |
| `frontDesk` | Checking in (saving). Anchor: its middle; the player stands south of it. Place a guest with the `hooded_keeper` art 1.1 m north of it |
| `fountain` | Three tiers of marble. Anchor: its center |
| `grandStairs` | Twenty steps up to a 3.6 m landing, roped off. Anchor: the middle of the bottom step; they climb north |
| `curvedStairs` | Two flights round a 26 m circle to a 4.5 m landing in the north. Anchor: the circle's center, 13 m south of the hall's north wall |
| `basementStairs` | Nineteen steps, 3 m wide, down 3.6 m to the north. Anchor: the middle of the top edge. The cells they cover need a room with its floor 3.6 m lower |
| `lift` | Runs from its own floor to the highest room beside its east side. It opens east, and at the bottom also north if there's a room on that side. Anchor: the middle of its 2.6 m platform |
| `dumbwaiter` | A car people ride in, in a shaft 2 × 2 m: a room of its own as tall as the ride, painted on the lowest floor. It stops at every room right against the shaft's south or east side, with a hatch 2.1 m high, also at the back of a doorway 1 m deep. The opening has to be 2 m wide, with 1 m clear of furniture in front of it. It starts at its own floor. Hatches into secret rooms aren't in its list of floors: riders open one by stepping up to the paneling that hides it. The shaft needs wall on its west and north sides. Anchor: the middle of the shaft, on whole meters |
| `gameTable` | One game at its real size. Anchor: its center |
| `cardTable`, `rouletteTable` | Tables that open a menu of every game. Anchor: the center |
| `privateTable` | The multiplayer table (closed until multiplayer is finished); the player's seat is 1.7 m south of the center, where an empty chair belongs. Anchor: its center |
| `fourPosterBed` | A king-size bed, 2.44 × 2.56 m, with its headboard to the north. Anchor: its center |
| `gardenChess` | Knee-high pieces for a board of 0.75 m squares (draw the board as a flat picture), with an unfinished game to play on. White stands in the south. The pieces taken walk to rows up to 4.1 m east and west of the center, where the floor is level and free. The nearest guest within 5.2 m plays the other side. Anchor: the board's center |
| `target` | An archery target facing west. Anchor: the middle of its stand |
| `palm`, `fern` | Potted plants. Anchor: the center |
| `velvetRope` | A velvet rope on brass posts, 2.4 m wide from west to east, that closes a doorway; walking up to it says so. Anchor: its middle |
| `window` | A tall window, 2 m wide, onto the grounds and the storm. Anchor: the middle of an outside wall's inner face, on a whole meter |

- **Games** (`src/world/GameTables.hx`): `blackjack`, `baccarat`, `three-card-poker`, `roulette`, `craps`, `holdem`, `stud`, `draw`, `chemin-de-fer`, `liars-dice`, `chuck-a-luck`, `big-six`, `slots`, `video-poker`, `mahjong`, `riichi`, `euchre`, `hearts`, `spades`, `bridge`, `canasta`, `gin-rummy`, `go-fish`, `slapjack`, `war`, `rat-screw`, `durak` and `solitaire`. Any other is an error. One with `play: null` there would only say that it isn't ready; there are none now.
- **Windows** need a room at least 6 m high with solid walls, a floor no more than 1 m below the ground, and open ground behind the wall. They go in the ground floor's walls only, and can't overlap each other or the front doors. One that doesn't fit isn't shown, and the check says why.
- Front doors in the map's southernmost wall (`y` 1, `x` on a whole meter) bring four windows of their own, 4 and 7 m to either side, where the room is high enough for them.

- **The front drive** needs `frontDoors` at the same `x` and `y`, on the ground floor, in the map's southernmost wall (`y` 1, `x` on a whole meter). The 4 m of wall round them have to be `#` on every floor, with 4 m of open hall right behind them that's at ground level, at least 6.8 m high, and not glass or open. No other room within 30 m of the doors may reach the map's southern edge: leave a row of `#`. A map can have one. When it doesn't fit, it's left out, the doors stay a picture, and the check says why. In the south the drive takes the place of the ground the storm would show there: lawns, railings and trees.

## Secret rooms

A room nobody is meant to find, whose contents can be swapped. Paint it like any other room, with wall all round, and put a `dumbwaiter` beside it as the way in. The dumbwaiter also has to stop at an ordinary room on the same floor: riders get off there, or find the secret hatch while the car stands there. Then list it in `secretRooms`:

| Field | What it holds |
|---|---|
| `name` | What the room is called, in place of its own name ("Secret Room") |
| `key` | The room's key in `sectors`. Its size and heights come from there |
| `type` | What's in it (`blank`): `blank`, `study`, or another of `SecretRooms.TYPES` in `src/world/SecretRooms.hx`. The type brings the room's surfaces, furniture, lights and pictures |
| `wall` | `{x0, y0, x1, y1}`: the cells of wall between it and a hall beside it, which can become glass. They have to be `#` on its floor, with no room from another floor rising through them |

`secretWalls` is for all of them:

- **`"clear"`** puts glass in those walls that people see through and walk through, to try the rooms out. In the walkthrough (F4), N next to one swaps its type.
- **`"solid"`** (also when it's missing) leaves them as ordinary walls. **Set this for a map players get.**

To add a type, add an entry to `SecretRooms.TYPES`. It has to keep the glass wall and the hatches clear (`SecretSpace` says where they are); the tests try every type in both of the manor's secret rooms. Haxen and the game list it from there.

## Guests

| Field | What it holds |
|---|---|
| `name` | "Guest" when missing |
| `randomGuest` | Optional. In the built-in manor, `true` assigns a new guest on each load. The map's `art` remains the editor preview and determines whether the guest sits. Custom maps keep their selected art. |
| `x`, `y`, `facing` | Where they stand and look (0, 0, 0) |
| `z` | Optional. The height of the floor, for guests on other floors or on pedestals (0) |
| `art` | A character sheet (`masked_guest`): `masked_guest`, `female_guest`, `male_staff`, `female_staff`, `male_guest_seated`, `female_guest_seated`, `male_guest_walk`, `female_guest_walk`, `hooded_keeper`, `player`, `security_black`, `security_white`, `chef`, `bartender`, `salon-singer`, `legionnaire`, `legionnaire_seated`, `legionnaire_walk`, `party_chair` (an empty chair), `statue_lady`, `statue_gentleman` or `statue_keeper` |
| `turns` | Optional. Turns to face the player |
| `spins` | Optional. Turns slowly in place. `turns` wins when both are set |
| `walkTo` | Optional. `{x, y}`: walks there and back, over and over |
| `stops` | Optional for `legionnaire` and standing [masquerade guests](../sprites/POSES.md). Each stop has `x`, `y`, `facing` (0), `seconds` to stay (0 only passes by), and `sits` if there's a chair to sit on. The game adds the chair |

Without `turns`, `spins`, `walkTo` or `stops`, a guest always faces `facing`.

## Light

- **More than 8 lights:** each surface's light is worked out when the map loads, from every light it can see, and the map uses the painted surfaces in `res/manor/`.
- **8 lights or fewer:** the lights are live, and the map keeps the look of the first manor: `res/materials/` and surfaces drawn in code. Names the first manor didn't have use the painting.

Textures are listed in `MapData.TEXTURES`. The names in `MapData.OLD_TEXTURES` are second names for other surfaces, kept so older maps load.

**The storm** is there when the map has a way to see it: a front drive, a window (the fixture, the ones beside the front doors, or a `window` picture), glass walls or a glass roof, or an open side. Lightning gets in by at most 12 openings (a row of windows is one); the check names the rooms left out.

## Older maps

The game and Haxen read every earlier version, and Haxen saves them as version 3. Earlier releases can't open version 3 files, and a version newer than 3 is refused.

| Version | From | How it's read |
|---|---|---|
| 1 | 0.26.001 to 0.26.004, and 0.26.005's maps with one floor | Read as it is |
| 2 with `storeys` | 0.26.012 | Read as it is; fixtures and the start are at height 0 |
| 2 with `floors` | 0.26.005 | Turned into storeys, below |

In 0.26.005's `floors`, each floor had a `level`, a `name`, an `elevation` and `rows`. Rooms and everything placed on a floor were measured from its elevation, and things named their floor with `floor` (its level).

- Each floor becomes a storey with its name and plan, and its elevation as `z` if it has no rooms. Rooms, props, lights, chandeliers, guests, fixtures and the start are raised by their floor's elevation.
- A room painted on floors at different heights becomes one room for each height, with new keys for the copies.
- `.` cells, which were open to the floor below, become `#`. So does a `.` in any older map without `storeys`, unless a room has that key.
- Anything on a floor the map doesn't have goes on the ground floor.

## Checking a map

Haxen's Problems panel and the game run the same check. A map with errors can be saved, but the game won't play it: it opens Dodriec Manor instead and says why. Warnings (no front desk, no lights, a guest in a wall, a window that won't show) don't stop it. The launcher keeps maps up to 2 MB.
