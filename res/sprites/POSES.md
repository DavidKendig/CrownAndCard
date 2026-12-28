# Guest poses

SPDX-License-Identifier: CC-BY-NC-SA-4.0

Made with built-in image generation, using the existing male and female guest PNGs as identity references.

Standing guests retain `masked_guest.png` and `female_guest.png`. Seated poses use `male_guest_seated.png` and `female_guest_seated.png`: five directions with chairs, imported to 128x168 per frame at 128 texels/m. Walking poses use `male_guest_walk.png` and `female_guest_walk.png`: five directions across and eight steps down, 72x120 per frame at 64 texels/m. The renderer mirrors five views into eight and selects animation rows independently. Mirrored views run half a round ahead, because a mirror image swaps the left and right foot.

The walkers keep the standing guests' proportions. `tools/build_walk.py` makes both sheets from the paintings in `art-source/characters/`: it reduces all eight steps of a view by the same amount about the same point, matches each view's width and colors to the standing guest seen from the same side, gives every step the standing guest's own head, and saves the frames at the size the game uses. The import doesn't resize them again. The female guest's standing rear three-quarter frame is mirrored into the canonical direction on import. How far a round of steps carries a guest is `SpriteArt.stride`, so the feet don't slide. The walks and Claude's sheets each have a second one at twice the size, `_2x`, for a render resolution of 720 lines.

## Masquerade guests

Every visit to the built-in manor reshuffles the 84 unnamed guest roles. Named characters, staff and stage performers keep their assigned art. The map fixes each role's position, seat and route. Haxen shows the original preview art, and custom maps keep the cast chosen by their author.

`world.ManorGuests` uses a separate random stream for the crowd. The target mix is 60% White, 20% Asian, 15% Hispanic and 5% Black. Each count rounds up or down by less than one guest. Men and women each fill 40–60% of the roles. Within each group the game draws all available masks of each outfit type before reusing one. Repeated dress designs cycle through shuffled colors.

Press **F2** in play, then **H** once for the masked women, twice for the men in tuxedos, three times for the blue-uniformed staff, and four times to return to the original cast. **C** cycles guests forward, **Shift+C** goes back, **J** switches to dresses and changes color, **K** cycles standing, walking and sitting, and **R** rotates.

### Blue-uniformed staff

The [lineup](../../art-source/characters/staff/lineup.png) shows `staff_m1` through `staff_m8` above `staff_f1` through `staff_f8`. These are fixed staff roles. The original `male_staff` and `female_staff` standing sprites are still available.

Choose the base ID in Haxen for standing or rounds, add `_walk` for a two-point route or `_seated` for a permanent seat. The saloon and library attendants walk to their chairs, sit, adjust their collars and return to work. The [animation preview](../../art-source/characters/staff/preview.gif) shows the eight walking steps and four seated poses for each uniform.

The [source sheets and generation prompts](../../art-source/characters/staff/) supply the five painted views per pose. The game mirrors three views for the remaining directions. Rebuild the shared layers with `haxe -cp src -cp tools -lib heaps -main PackStaff -js bin/staff.js` followed by `node bin/staff.js`. Run `haxe tests-sprites.hxml` to check both render scales.

### Tuxedos

In Haxen, use `gent_<mask>` for standing or rounds, `gent_<mask>_walk` for a two-point walk, or `gent_<mask>_seated` for a seated guest. The blue uniform remains `male_staff`. From the first tuxedo in the preview, press **Shift+C** to jump to the last mask.

The men wear charcoal tuxedos with ivory waistcoats. Each uses the original male guest's eight walking steps. The seated sequence includes a bow-tie adjustment.

The [source sheets](../../art-source/characters/masquerade/) share the seated poses in `mensit.png`. The [generation prompts](../../art-source/characters/masquerade/men-prompts.json) list each mask and hairstyle in row order.

| Guests | Masks in preview order | Source sheets | Previews |
| --- | --- | --- | --- |
| 1–10 | spade, lion, devil, owl, falcon, crown, skull, dragon, diamond, bat | `men0.png`, `men1.png` | [Lineup](../../art-source/characters/masquerade/tuxedos.png) · [Animation](../../art-source/characters/masquerade/preview-tuxedos.gif) |
| 11–17 | phoenix, sunburst, crescent, leaf, tiger, starburst, heart | `men2.png`, `men3.png` | [Lineup](../../art-source/characters/masquerade/tuxedos-asian.png) · [Animation](../../art-source/characters/masquerade/preview-tuxedos-asian.gif) |
| 18–23 | club, jaguar, wave, wing, serpent, rose | `men4.png`, `men5.png` | [Lineup](../../art-source/characters/masquerade/tuxedos-hispanic.png) · [Animation](../../art-source/characters/masquerade/preview-tuxedos-hispanic.gif) |
| 24–27 | solar, raven, emerald, bolt | `men6.png` | [Lineup](../../art-source/characters/masquerade/tuxedos-black.png) · [Animation](../../art-source/characters/masquerade/preview-tuxedos-black.gif) |

To see a full walk, sit and rise sequence in play, visit the library gallery, dining hall or garden pavilion. The guest in each role varies by visit.

### Dresses

In Haxen, choose `lady_<mask>_<color>` for a standing guest or one who goes on rounds. Use the `_walk` suffix for a two-point walk and `_seated` for a guest who stays seated. The blue uniform remains `female_staff`. All 27 guests share the teal guest's gown cut and eight-step gait. Each mask and hairstyle comes in seven dress colors.

The [source directory](../../art-source/characters/masquerade/) contains the built-in image generation [prompts](../../art-source/characters/masquerade/prompts.json).

| Guests | Source sheets | Previews |
| --- | --- | --- |
| 1–10 | `cast0.png`, `cast1.png` | [Wardrobe](../../art-source/characters/masquerade/wardrobe.png) · [Animation](../../art-source/characters/masquerade/preview.gif) |
| 11–17 | `cast2.png`, `cast3.png` | [Wardrobe](../../art-source/characters/masquerade/wardrobe-asian.png) · [Animation](../../art-source/characters/masquerade/preview-asian.gif) |
| 18–23 | `cast4.png`, `cast5.png` | [Wardrobe](../../art-source/characters/masquerade/wardrobe-hispanic.png) · [Animation](../../art-source/characters/masquerade/preview-hispanic.gif) |
| 24–27 | `cast6.png` | [Wardrobe](../../art-source/characters/masquerade/wardrobe-black.png) · [Animation](../../art-source/characters/masquerade/preview-black.gif) |

| Guest | Mask | Original map preview role |
| --- | --- | --- |
| 11 | `camellia` | Walks to a chair in the garden pavilion, sits, touches her necklace and rises |
| 12 | `peacock` | Stud table |
| 13 | `jade` | Riichi table |
| 14 | `midnight` | Three-card poker table |
| 15 | `crane` | Walks the ballroom aisle in a blue evening gown |
| 16 | `lotus` | Slapjack table |
| 17 | `sunray` | Slot machines |
| 18 | `marigold` | Chuck-a-Luck table |
| 19 | `seashell` | Chemin de Fer table |
| 20 | `cardinal` | Walks between the ballroom tables in a red gown |
| 21 | `orchid` | Walks, sits and rises on the north side of the library gallery |
| 22 | `lightning` | Hearts table |
| 23 | `dragonfly` | Saloon bar |
| 24 | `amber` | Walks to a chair by the dining hall windows, sits, touches her necklace and rises |
| 25 | `kingfisher` | Liar's Dice table in a blue gown with silver trim |
| 26 | `laurel` | Euchre table in the library |
| 27 | `flame` | Walks between the ballroom tables in a red gown |

The four seated dress poses come from `sit.png`.

### Packing and testing

Repack the head and seated atlases for both costumes from the project root with `haxe -cp src -cp tools -lib heaps -main PackMasquerade -js bin/pack.js`, then `node bin/pack.js`.

`art.MasqueradeArt` assembles only the requested combinations at the active resolution. It shades the clothes before adding the head and chair. The seated rows are rest, hand to pearls or bow tie, halfway down and nearly down. Rising plays the last two rows in reverse. Run `haxe tests-sprites.hxml` to check every combination at both resolutions.

## Claude Van Darn

The active sheets live in [claude/](claude/). `legionnaire.png`, `legionnaire_walk.png` and `legionnaire_seated.png` each have five directions across and eight rows down. Claude appears unmasked in every view. Standing, talking and walking frames measure 80x128 at 64 texels/m. Seated frames measure 168x224 at 128 texels/m to leave room for the forward lean when he sits down. `tools/build_claude.py` packs the [paintings](../../art-source/characters/legionnaire/pixel/) at both resolutions.

`legionnaire_talk.png` has six rows. In order they show rest, the hand lifting, the open palm, the raised finger and alternate mouth shapes for the last two gestures. After the salute Claude plays this silent greeting once if the player is still nearby.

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

Find Claude in the west spare room off the Main Corridor. In normal play, press F2 to open the preview, C to advance through the cast and R to rotate the view. His four entries show saluting, walking, sitting and talking. The other guests stand, walk and sit in the Ballroom Casino, the Entrance Hall and the rooms around them.

Validation: `haxe tests-sprites.hxml` checks every imported cel, transparency gutters, animation variation, blue lighting, references and walking-route bounds/collision/reversal. It also compares every step's height, floor line and head with the standing guest.

## Prompts

The walks' prompts are in `art-source/characters/gentleman/prompts.json` and `art-source/characters/lady/prompts.json`.
