# Bookcase art

SPDX-License-Identifier: CC-BY-NC-SA-4.0

Made for the first manor's library. Custom maps can use it as Haxen's prop shapes **Bookcase** (`libraryShelf`, books on its south side) and **Double bookcase** (`libraryShelfDouble`, books on its north and south sides). Dodriec Manor's Library uses the bookcases and book-lined walls in `res/manor/`.

[Bookshelf front PNG](../../res/materials/library-bookshelf.png) was generated with the built-in image_gen tool on 2026-09-29. [Exact prompt](prompts.json).

The full-bleed image shows four shelves of antique books inside a mahogany frame. LibraryArt samples it at 192x256, converts it to the master palette and maps it once over each shelf face. All panels share one texture and mesh. The prop's solid box provides shelf depth, wooden sides, tops and collision.
