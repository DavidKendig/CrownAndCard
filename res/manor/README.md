# Manor art

SPDX-License-Identifier: CC-BY-NC-SA-4.0

Surfaces, furniture, machines, signs and pictures for Dodriec Manor (GAME_DESIGN.md §4.2 and §5.9), already snapped to the game's palette and stored at the size they have in the house: 64 pixels per meter for walls, floors, carpets and the largest pictures (40 for the croquet lines), 80 to 96 for most furniture and pictures, and 128 to 160 for table tops, machines and small things seen up close.

| Files | Made by | From |
|---|---|---|
| Surfaces (`damask.png`, `marble.png`, `books.png`…) and pictures (`portrait-*`, `sign-*`, `bar-front.png`…) | `python tools/manor/import_art.py` | The game's own art in `res/`, and the masters in `art-source/manor/` |
| Casino table tops with a layout of their own (`table-blackjack.png`, `table-craps.png`, `table-roulette.png`…) | The importer too | The same |
| The other card, round and mahjong table tops (`table-<game>.png`) and `chessboard.png` | `python tools/manor/compose_tables.py`, run after `compose_felts.py` | The game's felts, cards and mahjong tiles, and `art-source/manor/tables/round-top.png` |

`import_art.py name …` makes just those pieces. Both need Python with Pillow and numpy.

In the game, `src/art/WorldTextures.hx` lists the surfaces and the meters one repeat covers, which must match the importer's. `src/art/DecalArt.hx` loads the pictures by file name. On small custom maps, with eight lights or fewer, the names in its `FIRST` list keep their older look, from `res/materials/` or drawn in code. All other names use the paintings here.
