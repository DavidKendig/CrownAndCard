# Guest poses

SPDX-License-Identifier: CC-BY-NC-SA-4.0

Made with built-in image generation, using the existing male and female guest PNGs as identity references.

Standing guests retain `masked_guest.png` and `female_guest.png`. Seated poses use `male_guest_seated.png` and `female_guest_seated.png`: five directions with chairs, imported to 128x168 per frame at 128 texels/m. Walking poses use `male_guest_walk.png` and `female_guest_walk.png`: five directions across and eight steps down, 72x120 per frame at 64 texels/m. The renderer mirrors five views into eight and selects animation rows independently. Mirrored views run half a round ahead, because a mirror image swaps the left and right foot.

The walkers keep the standing guests' proportions. `tools/build_walk.py` makes both sheets from the paintings in `art-source/characters/`: it reduces all eight steps of a view by the same amount about the same point, matches each view's width and colors to the standing guest seen from the same side, gives every step the standing guest's own head, and saves the frames at the size the game uses. The import doesn't resize them again. The female guest's standing rear three-quarter frame is mirrored into the canonical direction on import. How far a round of steps carries a guest is `SpriteArt.stride`, so the feet don't slide. The walks and Claude's sheets each have a second one at twice the size, `_2x`, for a render resolution of 720 lines.

## Claude Van Darn

`legionnaire.png`, `legionnaire_walk.png` and `legionnaire_seated.png` each have five directions across and eight rows down. Claude appears unmasked in every view. Standing and walking frames measure 80x128 at 64 texels/m. Seated frames measure 168x224 at 128 texels/m to leave room for the forward lean when he sits down. `tools/build_legionnaire.py` makes them from the paintings in `art-source/characters/legionnaire/`.

| Row | Standing | Walking | Seated |
|---|---|---|---|
| 1 | At rest | Right heel down | At rest |
| 2 | Breathing in | | Breathing in |
| 3 | The right hand comes up | | Halfway down to the chair |
| 4 | Hand at the chest | | Nearly down |
| 5 | Salute | Left heel down | The right hand comes up |
| 6 | Salute with a nod | | Hand at the mustache |
| 7 | Hands on the sash | | Twirling the mustache |
| 8 | Tugging the tunic straight | | A nod |

`world.GuestRounds` picks the rows. His chair is `party_chair.png`, painted into the seated sheet exactly as the game draws it empty. His uniform is the same on both sides, so the mirrored views fit; only the hand he salutes with changes sides, and he turns to face the player before he salutes.

## In the game

Find Claude in the west spare room off the Main Corridor. In normal play, press F2 to open the preview, C to advance through the cast and R to rotate the view. His standing, walking and seated animations are the three entries with his name. The other guests stand, walk and sit in the Ballroom Casino, the Entrance Hall and the rooms around them.

Validation: `haxe tests-sprites.hxml` checks every imported cel, transparency gutters, animation variation, blue lighting, references and walking-route bounds/collision/reversal. It also compares every step's height, floor line and head with the standing guest.

## Prompts

The walks' prompts are in `art-source/characters/gentleman/prompts.json` and `art-source/characters/lady/prompts.json`.
