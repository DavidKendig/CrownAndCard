# Conservatory artwork and gallery

Six PNG assets were generated with the built-in image generation tool. Exact prompts and final project paths are recorded in `prompts.json`. Original generated alpha is preserved for both plant sprites; the game reduces their colors and resolution to match the existing manor art.

- `res/materials/banister-wood.png`: carved mahogany for foyer banisters, newels, and gallery handrails.
- `res/materials/braided-rope.png`: burgundy braided material for existing rope barriers.
- `res/materials/grate-steel.png`: forged metal surface on physical grate bars and balusters.
- `res/materials/planter-ceramic.png`: teal and brass patterned planter sides.
- `res/sprites/conservatory-palm.png`: transparent tall palm.
- `res/sprites/conservatory-fern.png`: transparent fern.

The conservatory has clear brass-framed exterior walls and roof, with rainy nighttime scenery beyond them. Its balcony is on the upper floor, reached from the Library Gallery. The first manor's had a steel grate for a walkway, with real openings and continuous collision, and railings round it. Custom maps can still build one, with the prop shapes **Steel grating** (`galleryDeck`) and **Iron railing** (`ironRail`).

To look at it, type `crownDebug.teleport(80, 12, -60, 15)` in the browser's console (development builds only): x, y, then the direction and tilt in degrees.
