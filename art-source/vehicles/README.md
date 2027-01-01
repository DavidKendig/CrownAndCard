# Skins for the vehicles in the drive

`limo-template.png`, `sedan-template.png`, `coupe-template.png`, `classic-template.png` and `van-template.png` are the empty sheets of the vehicles that stand in front of the manor. The cars are bare until a skin is painted for them.

1. Paint over a copy of the template, at the same proportions. Any size will do: 200 pixels to a meter (the template's own size) is a little finer than the game shows at 720 lines, and twice that is fine too.
2. Save it as `res/vehicles/limo.png` (or `sedan`, `coupe`, `classic`, `van`), without the `-template`. One skin dresses every vehicle of its type.
3. Run `rebuild.bat`. The game brings the picture into its own colors, like all of its art.

- Each sheet has the flat views a blueprint has: both sides, the front, the rear, the top and a wheel. The van's also has its hold: the walls, the floor, the ceiling and the inside of its doors. Every view reads the right way round, so lettering stays readable on both sides.
- Paint a little past the edges of the gray shapes. Whatever lies outside them isn't shown.
- The thin lines are where the pieces of the body meet. The blue shapes show where the windows would be. On the van and the classic car the others show chrome, gray plastic, lamps, grilles and the gaps round the doors. They're only a guide: a skin paints all of it itself (there's no real glass).
- The van is a Ford Transit passenger van, medium roof, extended body. Its windshield is on `FRONT`, its hood on `TOP`. Its rear doors are the middle of `REAR`, and stand open. The step inside takes the lowest 20 cm of `INSIDE OF THE REAR DOORS`.
- The classic car is a 1959 Cadillac Coupe de Ville without its badges. Its windshield, its rear window and the trunk between the fins are on `TOP`, except the corners of the windshield: those are the triangles ahead of the front posts on `LEFT SIDE` and `RIGHT SIDE`. The insides of the fins are on `TOP` too, except their last 75 cm, which take the same picture as their outsides.
- The wheel is a single picture for all four. Its dark ring is the tire.
- Leave out shadows and rain: the game lights the cars itself.

The shapes come from `src/world/Vehicles.hx`, the classic car's from `src/world/Classic.hx` and the van's from `src/world/Van.hx`: lengths, heights, where the axles are. After a change there, `python tools/manor/vehicle_sheets.py` draws the templates again.
