# Midnight Salon

SPDX-License-Identifier: CC-BY-NC-SA-4.0

Art for a nightclub-style cocktail salon, made for the one 0.26.005 added to the first manor. The redesigned manor has a saloon instead, so these are for custom maps: a round brass pedestal table (the prop shape **Cocktail table**, `salonTable`), a bartender and a singer (guests), and the `clubPurple` and `clubTeal` textures for the room's accents.

Generated with the built-in image_gen tool on 2026-09-29. Exact prompts: [prompts.json](prompts.json).

- [Bartender PNG](../../res/sprites/bartender.png): five transparent directional views, imported through SpriteArt at 48x112 per frame, with the existing directional mirroring and palette conversion.
- [Round tabletop PNG](../../res/tabletops/salon-round.png): transparent circular overhead cocktail-table art, imported at 256x256. SalonArt places the surface over a round brass rim and pedestal; hide the prop's box so only the table shows. A `collisionRadius` in the map file makes its collision round.

These are decorative; drink-ordering interactions are not implemented.

- [Singer and vintage microphone](../../res/sprites/salon-singer.png): five transparent directional views of a burgundy-gowned jazz singer at a classic chrome microphone stand. Generated with the built-in image_gen tool; [exact prompt](singer-prompt.json). Imported at 64x128 per frame, including the complete stand and its base. This is a visual sprite, without singing audio or animation.
