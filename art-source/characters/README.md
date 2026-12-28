# Guests painted for their own sheets

SPDX-License-Identifier: CC-BY-NC-SA-4.0

Original Crown & Card paintings, made with Codex (`gpt-6.3-astra`) and its built-in image generation. Nobody in them is a real person, and no real badges are used.

## Walking guests

The masked gentleman and the lady, walking. The game's own standing guests were the models, so the walkers keep the same height, head and build.

| Folder | What's in it |
|---|---|
| `gentleman/`, `lady/` | One sheet for each of the five views, on a transparent background, and the exact prompts in `prompts.json` |
| `gentleman/raw/`, `lady/raw/` | The same sheets as painted, on green |
| `guides/` | What the paintings were made from: a figure in the right pose for each step (`guide-*`), and the standing guests side by side (`standing-*`) |

Each sheet has eight steps of one round of the walk, four across and two down, in 384 × 512 cells. The figure is 430 pixels tall, with the hips 192 pixels from the cell's left edge and the soles on line 474. The right heel lands in step 1 and the left heel in step 5, in all five views.

`python tools/build_walk.py` turns them into `res/sprites/male_guest_walk.png` and `female_guest_walk.png`, with a sheet of each at twice the size (`_2x`) for a render resolution of 720 lines, and prints how well their sizes agree with the standing figures. `haxe tests-sprites.hxml` checks the result.

## Claude Van Darn

The current art lives in [legionnaire/pixel](legionnaire/pixel/). Run `python tools/build_claude.py` to pack both resolutions into [res/sprites/claude](../../res/sprites/claude/) and export the [animated PNG previews](legionnaire/pixel/animations/). See the [row guide](../../res/sprites/POSES.md#claude-van-darn) and the [ImageGen prompts](legionnaire/pixel/prompts.json).

The masked gentleman and male steward provided the proportions and pixel style for `pixel/turn.png`. That turnaround supplied Claude's identity for all four actions. The five walking paintings also use the matching `guides/guide-gent-*.png` poses. The last row of `pixel/details.png` uses `pixel/seat.png` as a second reference.

### Earlier Claude sheets

Claude wears a sand dress uniform inspired by the French Foreign Legion, with the house crown on his white kepi. His face is uncovered. The eyes, brow, cheekbones and nose were redrawn in pixels on the original paintings, including the tilted heads and the sliver of cheek visible from behind. Keep the visor shadow separate from his brows when editing these frames.

| In `legionnaire/` | What it is |
|---|---|
| `turn.png` | Five unmasked views at rest, used as the reference for his face and proportions |
| `stand-*`, `walk-*`, `seat-*` | The finished frames for each view, on a transparent background |
| `preview.gif` | Standing, walking and seated animation samples from the game's three sheets |

Each animation source has eight frames, four across and two down, in 384 × 512 cells. He is 430 pixels tall without his kepi, with the hips (or the middle of the chair) 192 pixels from the cell's left edge and the soles on line 474.

| Cell | `stand` | `walk` | `seat` |
|---|---|---|---|
| 1 | At rest | Right heel lands | Halfway down to the chair |
| 2 | Right hand starts up | | Nearly down |
| 3 | Hand at his chest | | Seated, at rest |
| 4 | Salute | | Breathing in |
| 5 | Salute with a nod | Left heel lands | Right hand on its way up |
| 6 | Hands on his sash | | Hand at his mustache |
| 7 | Tugs his tunic straight | | Twirls it |
| 8 | At rest | | Nods |

Run `python tools/build_legionnaire.py` from the project root to add the manor's chair, map the colors to the game palette and rebuild the three PNGs in `res/sprites/` and their `_2x` versions. The builder derives both breathing frames from the resting poses. See [the row guide](../../res/sprites/POSES.md#claude-van-darn) for the in-game order.
