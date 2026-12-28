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
| baccarat.png | Baccarat: green felt with PLAYER and BANKER over the two hands, and the Tie, Banker and Player lanes with a place for a guest at each side; the screen draws the scoreboards |
| chemin-de-fer.png | Chemin de Fer: navy felt with BANQUE and PONTE over the two hands |
| three-card-poker.png | Three Card Poker: midnight-blue felt, burgundy rail, the title between the dealer's cards and the bets |
| video-poker.png | Video Poker: midnight damask over a mahogany counter, behind the machine |
| stud.png | Seven-card stud: wine-red felt, a diamond and a club in the lower corners, the title between the hands |
| liars-dice.png | Liar's Dice: the manor's round table seen from a chair, navy felt, two brass rings, an arched title |
| chuck-a-luck.png | Chuck-a-luck: burgundy felt with a gold border, the title at the top; the cage and the six boxes are drawn over it (`res/chuck-a-luck/`) |
| big-six.png | Big Six Wheel: burgundy damask behind the wheel, a green counter in front from y 200 down; the wheel and the seven spots are drawn over it (`res/big-six/`) |

Bridge to Slots, and Baccarat to Big Six Wheel, come from `python tools/manor/compose_felts.py [name ...]` (Pillow and NumPy). It takes the rails and corner ornaments of the painted tables above, of `art-source/roulette/mat.png` and of the blackjack table, fills whatever was printed on their cloth with clean cloth from beside it, dyes the cloth, and sets the title in the blackjack table's painted letters. Edit the script, not the PNGs. Stud's rail and title come from the painted table in the manor (`art-source/manor/tables/table-stud.png`), where the title is arched; the script lays it straight.

Liar's Dice is the exception among them: its table is the manor's own round top, laid down as an oval, with two brass rings and the title set on an arc. The leather cup on it is a picture of its own in `res/dice/`, drawn by `python tools/manor/compose_cups.py`.

What cards and chips have to line up with is not on a felt, because the felt stretches with the window. `python tools/manor/compose_seated.py [name ...]` makes those pieces at two pixels to a layout unit: `res/chips/three-card-spots.png` (Three Card Poker's bet spots) from `art-source/manor/tables/table-three-card.png`, and `res/slots/poker-cabinet.png` and `res/slots/hold-lamp.png` (the Video Poker machine and a lit hold lamp) from `art-source/manor/furniture1/machine-poker.png`. Edit the script, not the PNGs.

For a new table:

- Store it at 640 × 360 on the game's palette. That is one pixel to a unit of the 360-line layout grid (GAME_DESIGN.md §5.2). The game resizes it for the render resolution and stretches it across the screen, to about 480–853 units.
- Print nothing where the screen puts cards, chips, numbers, buttons or text, and no zones the screen doesn't use.
- Keep the cloth dark and quiet. The gray labels (`TableKit.DIM`) need a contrast above 4.5 on it, which the script checks.
- Keep the rail plain behind the score at the top and the button hints at the bottom.

Roulette's complete 640 × 360 PNG is built from the generated felt and wheel art in `art-source/roulette/` and `res/roulette/`. Export the game's exact geometry with `haxe -cp src -cp tools -main ExportRouletteArt --interp`, then run `node tools/build_roulette_art.cjs` (Sharp required). The seated UI places the animated wheel, chips, and feedback above this artwork, with one shared transform for the texture and hit regions. The `rouletteTable` Haxen fixture uses the same PNG at 2.4 × 1.35 m, for custom maps; the manor's roulette table is a game table with its own top.

The seated games show these through `ui.TableSurface`, which averages each picture to the frame's own pixels (480 or 720 lines, across the width the screen has) and snaps it to the master palette, so the lettering stays even. It keeps the result until the width or the resolution changes. The art sits below cards, pile outlines, labels and controls. Blackjack retains its existing authored layout in `res/materials/blackjack-table.png`. The mahjong tiles are in `res/mahjong/`.
