# Big Six art

Both pictures are made by `tools/manor/compose_spots.py` from the paintings in `art-source`, in the game's palette:

- `wheel.png`: the ballroom's wheel, from the same painting as `res/manor/table-big-six.png`. Its 54 stops, clockwise from the Crown at the top, are `games.bigsix.BigSix.WHEEL`; `BigSixTest` reads the order back off both pictures.
- `spots.png`: the counter's seven betting spots side by side.

`ui.BigSixWheel` turns the wheel's painting and samples it again at the frame's own pixels, so it's drawn larger than it's shown.
