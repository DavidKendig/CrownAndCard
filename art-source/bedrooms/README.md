# Bedroom and basement art

SPDX-License-Identifier: CC-BY-NC-SA-4.0

A king-size four-poster bed, a bedroom carpet, and the stairs, walls and boiler of
an old basement. They were made for the bedrooms and basement that release 0.26.005
added to the first manor. The redesigned manor has neither, so they're for custom
maps: the bed and the stairs are Haxen fixtures, and the carpet and the basement
surfaces are in its texture list.

The bed is the `fourPosterBed` fixture. Its anchor is the center,
with its headboard to the north. Its 1.93 x 2.03 m mattress sits inside a
2.44 x 2.56 m footprint; the finials reach 2.94 m. `FourPosterBed.hx` builds the
frame, separate mattress and coverlet, raised pillows, headboard, footboard,
four turned octagonal posts, corner drapes, gilt ties and solid canopy in 3D.
The four-post and upper tester construction follows the user's
[four-poster reference](https://en.wikipedia.org/wiki/Four-poster_bed).

## PNG artwork

Generated with the built-in `image_gen` tool. The exact prompts are preserved in
[prompts.json](prompts.json). The final game assets are:

- [Surface atlas](../../res/materials/bed-surface-atlas.png): sixteen full-bleed
  tiles in a 4 x 4 grid, sampled once per face with inset UVs.
- [Coverlet top](../../res/materials/bed-coverlet-top.png): an embroidered burgundy
  and gold quilt, mapped once across the top of the bedspread.
- [Bedroom carpet](../../res/materials/bedroom-carpet.png): a seamless custom
  oxblood Axminster-style weave with ivory quatrefoils, old-gold vines and
  midnight-navy accents, repeating every three metres (the `bedroomCarpet` texture).

Atlas rows, left to right:

| Row | First | Second | Third | Fourth |
| --- | --- | --- | --- | --- |
| 1 | Burgundy damask | Mattress ticking | Ivory pillow silk | Pleated velvet |
| 2 | Headboard | Footboard | Carved side rail | Mahogany grain |
| 3 | Fluted post | Brass | Canopy top | Canopy underside |
| 4 | Canopy fascia | Wood end grain | Embroidered hem | Cloth backing |

Every face has PNG artwork, including mattress sides, wood edges, finials,
post bases, curtain ends and the undersides of the canopy, frame and bedding.
Both assets go through the game's palette import and resolution scaling.
All the beds in a map share two meshes and two textures. The sprite verifier checks
that all sixteen atlas regions contain opaque artwork after palette conversion.

To look at one in the game, put it in a small map in Haxen and press Play test.

## Basement stairs and surfaces

The `basementStairs` fixture is an iron-framed opening and nineteen real stone
treads that descend 3.6 m to the north, walkable both ways. The room it leads to
needs a floor 3.6 m lower. The surfaces are the `basementWall`, `basementFloor`,
`basementCeiling`, `basementMetal` and `basementStair` textures, and the boiler is
the prop shape **Boiler** (`basementBoiler`). Dodriec Manor's wine cellar uses
repainted versions of the first three, from `res/manor/`.

The generated basement assets are:

- [Stair surfaces](../../res/materials/basement-stairs.png): worn charcoal stone
  treads and risers with tarnished brass nosing.
- [Basement materials](../../res/materials/basement-materials.png): a four-band
  atlas for damp walls, flagstone floor, cracked low ceiling and corroded metal.
- [Boiler face](../../res/materials/basement-boiler.png): riveted iron boiler,
  gauges, furnace hatch, valves, copper pipes and hanging chain.

The exact built-in `image_gen` prompts are recorded in `prompts.json`.
