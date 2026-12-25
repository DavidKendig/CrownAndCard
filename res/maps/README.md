# Maps

SPDX-License-Identifier: CC-BY-NC-SA-4.0

`manor.json` is Dodriec Manor, the game's built-in map. It was first drawn by `tools/manor/build_manor.py` from the owner's floor plan; running that script again replaces it. `manor-original.json` is the first manor, kept as it was. Play it with the launcher's MAP button or `?map=manor-original`. Custom maps made in Haxen (see the main README) use the same format and live in `%LOCALAPPDATA%\CrownAndCard\maps\<name>.json`.

A map is versioned JSON (`world.MapData` in `src/world/MapData.hx` reads and checks it):

| Field | What it holds |
|---|---|
| `format`, `version` | Always `"crown-and-card-map"`, and `2` (version 1 files still load) |
| `name` | The map's name, which is also its file name: 1-40 letters, digits, spaces, dashes or underscores. `manor` and `manor-original` are reserved. |
| `rows` | The floor plan, one character per 1 m cell, **north row first**. `#` is solid wall; any other character is a room key. |
| `sectors` | The rooms: `key`, `name`, `floorZ`, `ceilZ` (meters), `floorTex`, `ceilTex`, `wallTex`, `upperTex` (walls above 3 m), `shade` (0 brightest to 31 black), and optional `visibility` (shade added per meter of distance, 0.55 when unset), `innerTex` (glazed and open rooms: the walls shared with the house) and `edgeTex` (the front of a gallery seen from this room) |
| `storeys` | Optional. Further floors of the house: `name`, and `rows` the same size as the map's own, using the same room keys. `#` means no room on that storey |
| `decals` | Optional. Flat pictures: `art` (see `src/art/DecalArt.hx`; `sign:NAME` is a door sign), `x y z` (the middle of the bottom edge on a wall, or the center on a floor), `w h`, `facing`, and `flat` for floor pictures |
| `props` | Boxes: `x0 y0 x1 y1` (meters, +x east, +y north), `baseZ`, `height` (top), `topTex`, `sideTex`, and optional `solid`, `walkable` (stand on top), `hidden` (collision only) |
| `fixtures` | Set pieces by `type` and anchor `x y`: `frontDoors`, `frontDesk`, `fountain`, `grandStairs`, `curvedStairs`, `lift`, `cardTable`, `gameTable`, `rouletteTable`, `privateTable`, `gardenChess`, `target`, `palm` and `fern` (see `src/world/Fixtures.hx` for footprints). A `gameTable` also has `game` (see `src/world/GameTables.hx`) and optional `facing` for the guests' side (270, south, when unset) |
| `start` | The player start: `x`, `y`, `facing` (degrees: 0 east, 90 north) |
| `guests` | Characters: `name`, `x`, `y`, `facing`, `art` (a sprite sheet name), and optional `turns` (turns to face the player), `spins` (turns slowly in place) `walkTo {x, y}`, and `z` (floor height, for guests upstairs or on pedestals). With neither `turns` nor `spins`, a guest always faces `facing` |
| `lights` | Point lights: `x`, `y`, `z`, `radius`, `power` |
| `chandeliers` | Candle chandelier sprites: `x`, `y`, `z`, `width` |

Textures are listed in `MapData.TEXTURES`. `open` as a wall texture draws nothing, for rooms open to the garden.
