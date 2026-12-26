# Bathroom fixtures

SPDX-License-Identifier: CC-BY-NC-SA-4.0

A pedestal sink, a toilet and a freestanding brass toilet-paper spool stand, made for the first manor's bathroom. Custom maps can use them: they're Haxen's prop shapes **Bathroom sink**, **Toilet** and **Paper roll stand** (`bathroomSink`, `bathroomToilet` and `bathroomRoll`). Dodriec Manor's bathrooms use the pictures in `res/manor/`.

PNG art created with the built-in image_gen tool on 2026-09-29; [exact prompts](prompts.json).

- [Pedestal sink](../../res/sprites/bathroom-sink.png)
- [Toilet](../../res/sprites/bathroom-toilet.png)
- [Toilet roll on spool stand](../../res/sprites/bathroom-roll-stand.png)

Each original transparent sheet contains five viewing angles, imported at 96x128 per frame. BathroomArt uses the regular directional sprite renderer, lighting and palette conversion. The props' boxes are hidden: they provide collision while the PNGs provide the visible fixtures. These are decorative, without plumbing interactions.
