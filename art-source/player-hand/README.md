# Player's hand

SPDX-License-Identifier: CC-BY-NC-SA-4.0

An original Crown & Card painting made with Codex (`gpt-6.3-astra`) and its built-in image generation, from the game's first hand (`prompts.json` has the exact prompts).

- `hand.png`: the master, on a transparent background. The glass is empty and clear.
- `hand-raw.png`: the same painting before its background was removed and its glass adjusted.
- `preview.png`: the master and its size in the game.

`python tools/build_hand.py` turns `hand.png` into `res/sprites/player_hands_480.png` and `player_hands_720.png`, one for each render resolution, and prints where the glass is and what shape its bowl has. If the painting changes, put those numbers in `src/ui/PlayerHand.hx` and `Drink.coupe()` in `src/held/Drink.hx`, so the drink still fits the glass.
