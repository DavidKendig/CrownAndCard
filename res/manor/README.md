# Manor art

SPDX-License-Identifier: CC-BY-NC-SA-4.0

Surfaces, table tops, signs and pictures for the new Dodriec Manor (GAME_DESIGN.md §4). `python tools/manor/build_manor_art.py` draws every file here at 64 pixels per meter, from shapes and noise with a fixed seed. The portraits, the marble relief and the slot machine reuse the game's own character and cabinet art.

The game snaps every pixel to its palette when it loads these files. `src/art/WorldTextures.hx` maps the wall and floor textures to room textures, and `src/art/DecalArt.hx` loads the pictures, signs (`sign-*.png`) and table tops (`table-*.png`).
