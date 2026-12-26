# Seated tabletop art

SPDX-License-Identifier: CC-BY-NC-SA-4.0

640 × 360 PNG surfaces, one for each seated game. The first eight below were generated with the built-in image_gen tool and reduced for the game's internal pixel grid. Original masters and exact prompts are in `art-source/tabletops/`. Rebuild with `node tools/build_tabletops.cjs` (requires Sharp).

| File | Use |
| --- | --- |
| holdem.png | Texas Hold'em: green felt, four suits |
| draw.png | Five-card draw: wine felt, Art Deco corners |
| spades.png | Spades: navy felt, brass spades |
| go-fish.png | Go Fish: teal felt, engraved fish |
| slapjack.png | Slapjack: oxblood felt, lightning corners |
| war.png | War: plum felt, opposed crowns |
| solitaire.png | Klondike: forest felt, ivy |
| mahjong.png | Classic and Riichi Mahjong: jade felt, bamboo inlay |
| bridge.png | Bridge: spruce felt, a suit in each corner |
| hearts.png | Hearts: claret felt, a heart in each corner |
| euchre.png | Euchre: indigo felt, plum leather rail |
| canasta.png | Canasta: peacock felt, ivy, a crown over the title at both sides |
| gin-rummy.png | Gin Rummy: cordovan felt, Art Deco corners |
| rat-screw.png | Egyptian Rat Screw: violet felt, ebony rail, Art Deco corners |
| durak.png | Durak: loden felt, crowns in the corners |
| craps.png | Craps: bottle-green felt with a gold border; the screen draws its own betting box |
| slots.png | Slots: midnight damask over a mahogany counter, behind the machine |
| roulette.png | Single-zero betting grid, outside bets, and a stationary wheel; shared with world tables |

Bridge to Slots come from `python tools/manor/compose_felts.py [name ...]` (Pillow and NumPy). It takes the rails and corner ornaments of the painted tables above, of `art-source/roulette/mat.png` and of the blackjack table, fills whatever was printed on their cloth with clean cloth from beside it, dyes the cloth, and sets the title in the blackjack table's painted letters. Edit the script, not the PNGs.

For a new table:

- Store it at 640 × 360 on the game's palette. That is one pixel to a unit of the 360-line layout grid (GAME_DESIGN.md §5.2). The game resizes it for the render resolution and stretches it across the screen, to about 480–853 units.
- Print nothing where the screen puts cards, chips, numbers, buttons or text, and no zones the screen doesn't use.
- Keep the cloth dark and quiet. The gray labels (`TableKit.DIM`) need a contrast above 4.5 on it, which the script checks.
- Keep the rail plain behind the score at the top and the button hints at the bottom.

Roulette's complete 640 × 360 PNG is built from the generated felt and wheel art in `art-source/roulette/` and `res/roulette/`. Export the game's exact geometry with `haxe -cp src -cp tools -main ExportRouletteArt --interp`, then run `node tools/build_roulette_art.cjs` (Sharp required). The seated UI places the animated wheel, chips, and feedback above this artwork, with one shared transform for the texture and hit regions. The `rouletteTable` Haxen fixture uses the same PNG at 2.4 × 1.35 m, for custom maps; the manor's roulette table is a game table with its own top.

The seated games show these through `ui.TableSurface`, which averages each picture to the frame's own pixels (480 or 720 lines, across the width the screen has) and snaps it to the master palette, so the lettering stays even. It keeps the result until the width or the resolution changes. The art sits below cards, pile outlines, labels and controls. Blackjack retains its existing authored layout in `res/materials/blackjack-table.png`. The mahjong tiles are in `res/mahjong/`.
