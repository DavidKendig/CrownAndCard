# Skins for the vehicles in the drive

`limo-template.png`, `sedan-template.png`, `coupe-template.png` and `van-template.png` are the empty sheets of the vehicles that stand in front of the manor. The cars are bare until a skin is painted for them.

1. Paint over a copy of the template, at the same proportions. Any size will do: 200 pixels to a meter (the template's own size) is a little finer than the game shows at 720 lines, and twice that is fine too.
2. Save it as `res/vehicles/limo.png` (or `sedan`, `coupe`, `van`), without the `-template`. One skin dresses every vehicle of its type.
3. Run `rebuild.bat`. The game brings the picture into its own colors, like all of its art.

- Each sheet has the flat views a blueprint has: both sides, the front, the rear, the top and a wheel. The van's also has its hold: the walls, the floor, the ceiling and the inside of its doors. Every view reads the right way round, so lettering stays readable on both sides.
- Paint a little past the edges of the gray shapes. Whatever lies outside them isn't shown.
- The thin lines are where the pieces of the body meet. The blue shapes show where the windows would be; a skin can put them anywhere, and paints them itself (there's no real glass).
- The van's rear doors are the two halves of `REAR`, and stand open. The wheel is a single picture for all four.
- Leave out shadows and rain: the game lights the cars itself.

The shapes come from `src/world/Vehicles.hx`: lengths, heights, where the axles are. After a change there, `python tools/manor/vehicle_sheets.py` draws the templates again.
