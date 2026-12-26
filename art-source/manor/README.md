# Manor art masters

SPDX-License-Identifier: CC-BY-NC-SA-4.0

Original Crown & Card paintings for Dodriec Manor, made with Codex (`gpt-6.3-astra`) and its built-in image generation. Each folder except `shared/` has the full-size masters, a `preview.png` and the exact prompts in `prompts.json`. The game's earlier art was the style reference: 1990s Victorian-gothic HD pixel painting in burgundy, mahogany, navy, forest green, ivory and antique brass.

| Folder | What's in it |
|---|---|
| `pilot/` | The style test: green silk wall, parquet, the hall's compass, the shield and swords |
| `walls/` | Saloon paneling, tiles, brick, the outside stone, plank and tin ceilings |
| `materials/` | Navy marble, linen, enamel, lawn, sand, lamp glass, craps rubber. `night-sky` and `night-clouds` aren't used: the game draws its own sky. |
| `fittings/` | Windows, stained glass, curtain, back bar, mirror, key board, target, garden gate, Guest Register |
| `furniture1/`, `furniture2/` | Machines, bar, pianos, cashier, fireplace, kitchen, cellar, security, bathrooms, range |
| `extras1/`, `extras2/`, `extras3/` | Leather, copper and brass, furniture ends and backs, the clerk's side of the front desk, puddles, sandbags, the backs of the archery targets. Some replace first tries that looked flat in the game: the previews and `prompts.json` in `materials/` and `pilot/` still have the old leather, copper, brass, sandbags and craps table (the new craps table is in `tables/`). |
| `tables/` | Casino layouts, the plain round top, shuffleboard |
| `portraits/`, `signs/` | Ten masked portraits, and the door signs. `sign-blank` is the empty plate and isn't used. |
| `shared/` | Earlier Crown & Card masters (basement, kitchen, library, bedroom, bathroom and security) that the manor reuses |

`tools/manor/import_art.py` turns these into `res/manor/`.
