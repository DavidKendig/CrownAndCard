# Crown & Card

A first-person, HD pixel-art game night inside a secret society's manor, written in Haxe with Heaps. See [GAME_DESIGN.md](GAME_DESIGN.md) for the full design. It runs fullscreen on Windows and on Apple Silicon Macs.

## Building

Requirements: [Haxe](https://haxe.org) 4.3+, Python 3 (tools), Node.js (JS test run). The game runs on [HashLink](https://hashlink.haxe.org) 1.16, which `tools/fetch_hashlink.ps1` puts in `native/`.

Install the libraries into a project-local repo (`.haxelib/`, git-ignored):

```bash
haxelib newrepo
haxelib install heaps 2.1.0
haxelib install hlsdl 1.16.0
haxelib install hlopenal 1.16.0
haxelib install utest 1.13.2
```

`hlsdl` and `hlopenal` must match the HashLink runtime's version.

| Task | Command |
|---|---|
| Unit tests (interpreter) | `haxe tests.hxml` |
| Unit tests (Windows HashLink, including system randomness) | `haxe tests-hl.hxml` after installing the runtime and building the launcher |
| Unit tests (JavaScript / Node, cross-target check) | `haxe tests-js.hxml` |
| PNG sprite import checks (JavaScript / Node) | `haxe tests-sprites.hxml` |
| Game checks: keys, mouse, controllers, the menus and the screen, in the running game (Windows; it plays out of sight and without sound) | `python tests/game/game_checks.py` |
| Check crash reporting and send a real F10 test error through the launcher to Reports (Windows) | `powershell -File launcher\build.ps1 -Verify` then `python tests/game/game_checks.py --reports` |
| Haxen checks: its mouse, keys and saving (needs Python's `playwright` and Chrome; build Haxen first) | `python tests/browser/haxen_checks.py` |
| Regenerate the card faces and back in `res/cards/` (needs `npm install --no-save sharp`) | `node tools/build_cards.cjs` |
| RNG lint (no `Std.random` / `Math.random`) | `python tools/lint_rng.py` |
| Regenerate RNG reference vectors | `python tools/rng_reference.py` |
| The game | `haxe build-hl.hxml` writes `native/game.hl`. Run `powershell -File tools\fetch_hashlink.ps1` once for the runtime and `powershell -File launcher\build.ps1` for the launcher and Windows random number library. Run `native\hl.exe native\game.hl` or press PLAY in the launcher. |
| Haxen, the map editor | `haxe haxen.hxml`, then the launcher's **HAXEN** button |
| The game on a Mac (Apple Silicon) | `sh tools/build_mac.sh` (writes `native/mac/game`). The HashLink VM doesn't run on arm64, so this compiles the game to C (HL/C, `build-hlc-mac.hxml`) and links it with clang against HashLink 1.16 built from source (`HASHLINK`, default `~/src/hashlink`; its libraries come from Homebrew). Run it with `native/mac/game`, or press PLAY in the Mac launcher |
| Mac launcher | `sh launcher/mac/build.sh` (needs the .NET 10 SDK) writes `Crown & Card.app` at the repo root. It builds the Windows launcher's own code (`launcher/src`, with `MACOS` defined) with an Avalonia UI in `launcher/mac/src` |
| Mac release (disk image) | `sh launcher/mac/package.sh` writes `dist/CrownAndCard-<version>-mac-arm64.dmg`: the Mac launcher with the game and Haxen inside, and the game's Homebrew libraries bundled. It isn't notarized, so the first launch needs right-click > Open. Add it to a release with `gh release upload v<version> dist/CrownAndCard-<version>-mac-arm64.dmg*` |
| Windows release | `tools/release.ps1`, on a PC with the whole project (see [Launcher](#launcher)). The manor's pictures aren't on GitHub, so the **Release (Windows)** GitHub Actions workflow (`.github/workflows/release-windows.yml`), which runs the same script on a Windows runner, stops at its first check |

## Controls

**Walking:** WASD move and the mouse looks around. **Q** and **E** (or the left and right arrows) turn left and right, the up and down arrows (or PgUp/PgDn) look up and down (up to 75° either way), End re-centers, and Shift runs. **F** interacts: sit down at a table, check in, call the lift. The mouse is captured for looking while you walk; **M** frees it, and M or a click takes it back. Menus and tables free it on their own. While the mouse is free, dragging with it still looks.

**Controller:** left stick (or d-pad) moves, right stick looks, LB or clicking the left stick runs, clicking the right stick (or Y) re-centers, **A** interacts, and Start opens the game menu. The game reads controllers itself through SDL (Xbox, PlayStation, Switch and other pads); with more than one, the last to connect plays. If Steam is running, its desktop controller layout also moves the mouse: turn it off in Steam (Settings > Controller) for clean input.

**Game menu:** Esc (or Start on a controller) pauses the game and opens a menu: Resume, Settings, or Quit the game. Arrows or WASD choose and change, F or Enter picks, Esc goes back; the mouse can click the < > arrows.

- **Settings** (render resolution, field of view, head bob, looking style, mouse sensitivity, frame rate, volumes, muting in the background) take effect at once, and the launcher keeps them for next time.
- **Render resolution** is 480 lines by default, or 720. Everything is drawn into one frame that tall and then scaled to the screen: the world, sprites, the hands, the HUD, menus, card tables, cards, tiles and text. Layout stays on a 360-line grid, so nothing moves when you switch, it only gets finer: art from high-resolution sources (materials, sprites, cards, tiles, the casino art) is redrawn at the new size, while the hand-drawn pixel glyphs and the font grow in whole steps (1× at 480, 2× at 720). Switching redraws all the art, which takes a few seconds.

**Target Range:** face the rack on the west wall, press **F** (controller **A**) and choose a weapon. The rack offers the ones whose pictures are in `res/sprites/`: the **M16A4**, **M60**, **M9** and **P90** when they're all there. Turn toward the five targets. Hold the right mouse button or **Z** (**LT**) to aim. Click or press **Space** (**RT**) to fire; with a free mouse, the first click only takes it back. The M60 and P90 keep firing while you hold it. Reload with **R** (**X**). Return the weapon at the rack or leave the room to get your drink back.

**Walkthrough:** press **F4** to look over the house and judge its size, or start in it with `--walk=1`. It shows each room's size, the gaps between tables and how far you've walked.

| Key | Walkthrough action |
|---|---|
| Tab | Floor plan: choose a room with the arrows and Enter, or click anywhere on it. Left and Right change floors |
| V | Walk at 1×, 2× or 4× speed |
| G | Ghost mode: pass through walls. R and X go up and down |
| C | Hide or show the guests |
| N | In or beside a secret room: put the next type of room in it |
| T | Restart the distance and time |
| F4 | Finish |

**Fullscreen** uses a borderless window on the primary display and leaves the desktop resolution alone. The game paces frames at the display's refresh rate. Alt+Tab switches to another program.

**Developer controls** are available in the [separate local build](#native-debugging). The packaged game always runs fullscreen.

**Sprite preview:** click **F2: Sprites** at the bottom left (or press F2). Use **Next / C** to cycle through the cast and **Rotate / R** to inspect eight directions. Claude Van Darn has separate standing, walking and sitting entries. In walkthrough mode, press **F4** to leave the walkthrough before opening the preview. The player body is previewed here pending mirror support; the new first-person hand is visible while walking.

The guests, the chandeliers and the plants are generated PNGs in `res/sprites/`. See [sprite sources and prompts](res/sprites/README.md) for the art provenance and import specification. The game embeds these PNGs and converts them to the master palette when it loads.

## Games

Every game has its own table: casino games, poker and mahjong in the Ballroom Casino (through the hall's west door), partnership and rummy games in the Library, and parlour games in the Saloon. Garden chess is played on the big board in the Conservatory. Step up to a table from the guests' side and face it. The prompt shows **F** (keyboard) or the green **A** (controller); press it to sit down.

| Game | Players | Stakes | Rules reference |
|---|---|---|---|
| Blackjack | You vs the dealer | Bets of 2–50 Sovereigns | [Bicycle Cards: Blackjack](https://bicyclecards.com/how-to-play/blackjack). There's no governing body; each casino sets its own table rules, and ours are in [GAME_DESIGN.md §6.4](GAME_DESIGN.md) |
| Roulette | You vs the house | Straight up 35 to 1, down to even money | Single-zero European wheel with French La Partage. No governing body; house rules are in [GAME_DESIGN.md §6.4](GAME_DESIGN.md) |
| Craps | You vs the house | Pass/Don't Pass, Come/Don't Come, Field, Place, Hardways, props | No governing body; house rules are in [GAME_DESIGN.md §6.4](GAME_DESIGN.md) |
| Slots | Solo | Bets of 1–10 Sovereigns | One authored three-reel machine; house rules are in [GAME_DESIGN.md §6.4](GAME_DESIGN.md) |
| Baccarat | You vs the house, beside 2 NPCs | Bets of 1–50 Sovereigns on Player, Banker (less 5%) or Tie (8 to 1) | [Pagat: Baccarat](https://www.pagat.com/banking/baccarat.html). Punto banco, eight decks. No governing body; house rules are in [GAME_DESIGN.md §6.4](GAME_DESIGN.md) |
| Chemin de Fer | You and 4 NPCs | Banks of 5–50 Sovereigns; the house keeps 5% of a bank's wins | [Pagat: Baccarat](https://www.pagat.com/banking/baccarat.html). Six decks. No governing body; house rules are in [GAME_DESIGN.md §6.4](GAME_DESIGN.md) |
| Three Card Poker | You vs the dealer | Bets of 1–50 Sovereigns on the Ante, on Pair Plus, or on both | [Pagat: Three Card Poker](https://www.pagat.com/banking/3cardpoker.html); pay tables are in [GAME_DESIGN.md §6.4](GAME_DESIGN.md) |
| Video Poker | Solo | One to five coins of 1, 2, 5 or 10 Sovereigns | 9/6 Jacks or Better; house rules are in [GAME_DESIGN.md §6.4](GAME_DESIGN.md) |
| Chuck-a-luck | You vs the house | Bets of 1–50 Sovereigns on the numbers 1 to 6 | Pays 1, 2 or 3 to 1. No governing body; [Wikipedia: Chuck-a-luck](https://en.wikipedia.org/wiki/Chuck-a-luck) describes the standard game, and our house rules are in [GAME_DESIGN.md §6.4](GAME_DESIGN.md) |
| Big Six Wheel | You vs the house | Bets of 1–50 Sovereigns on seven spots | Pays 1, 2, 5, 10, 20 or 45 to 1. No governing body; house rules are in [GAME_DESIGN.md §6.4](GAME_DESIGN.md) |
| Liar's Dice | You and 3 NPCs | Equal stakes of 5–50 Sovereigns; the last one with dice takes the pot | [Wikipedia: Liar's dice](https://en.wikipedia.org/wiki/Liar%27s_dice). There's no governing body; ones are wild and rank above sixes, and the other house rules are in [GAME_DESIGN.md §6.4](GAME_DESIGN.md) |
| Texas Hold'em | You and 3 NPCs | 100-Sovereign buy-in, blinds 1/2, no-limit | [Pagat: Texas Hold'em](https://www.pagat.com/poker/variants/texasholdem.html). For tournament play, the rules authority is the [Poker TDA](https://www.pokertda.com/view-poker-tda-rules/) |
| Five-card draw | You and 3 NPCs | 100-Sovereign buy-in, ante 1, no-limit | [Pagat: Draw Poker](https://www.pagat.com/poker/variants/5draw.html) |
| Seven-card stud | You and 3 NPCs | 100-Sovereign buy-in, ante 1, bring-in 2, fixed limit 4 and 8 | [Pagat: Seven Card Stud](https://www.pagat.com/poker/variants/7stud.html) |
| Spades | You and a partner vs 2 NPCs | Points (game to 500) | [Bicycle Cards: Spades](https://bicyclecards.com/how-to-play/spades) |
| Go Fish | You and 3 NPCs | Books | [Bicycle Cards: Go Fish](https://bicyclecards.com/how-to-play/go-fish) |
| Slapjack | You and 3 NPCs | Every card | [Bicycle Cards: Slapjack](https://bicyclecards.com/how-to-play/slapjack) |
| War | You vs 1 NPC | Every card | [Bicycle Cards: War](https://bicyclecards.com/how-to-play/war) |
| Solitaire (Klondike) | Solo | None | [Bicycle Cards: Solitaire](https://bicyclecards.com/how-to-play/solitaire) |
| Classic Mahjong | You and 3 NPCs | Points (one East round) | Hong Kong-style play with flowers. Tiles are turned as in the [World Series of Mahjong rules](https://www.mahjongtime.com/Mahjong-WSOM-Rules-4.html); the faan table is a house table (GAME_DESIGN.md §6.4) |
| Riichi Mahjong | You and 3 NPCs | Points (25,000 start, one East round) | [World Riichi Championship rules](https://www.worldriichi.org/wrc-rules), the rules authority for Riichi |
| Euchre | You and a partner vs 2 NPCs | Points (game to 10) | [Pagat: Euchre](https://www.pagat.com/euchre/euchre.html) |
| Hearts | You and 3 NPCs | Points (game ends at 100, low score wins) | [Pagat: Hearts](https://www.pagat.com/reverse/hearts.html) |
| Gin Rummy | You vs 1 NPC | Points (game to 100) | [Pagat: Gin Rummy](https://www.pagat.com/rummy/ginrummy.html) |
| Canasta | You vs 1 NPC | Points | [Pagat: Canasta](https://www.pagat.com/rummy/canasta.html). Simplified: no jokers (the card model can't represent them), no red/black threes or freeze pile; house rules are in [GAME_DESIGN.md §6.4](GAME_DESIGN.md) |
| Bridge | You and a partner vs 2 NPCs | Points (game to 700) | [Pagat: Bridge](https://www.pagat.com/auctionwhist/bridge.html). Simplified: no doubling, redoubling, conventions or vulnerability; house rules are in [GAME_DESIGN.md §6.4](GAME_DESIGN.md) |
| Egyptian Rat Screw | You and 3 NPCs | Every card | [Bicycle Cards: Egyptian Rat Screw](https://bicyclecards.com/how-to-play/egyptian-rat-screw) |
| Durak | You vs 1 NPC | Last one holding cards loses | [Pagat: Durak](https://www.pagat.com/beating/durak.html) |
| Garden chess | You vs a guest | None | [FIDE Laws of Chess](https://handbook.fide.com/chapter/E012023), the rules authority for chess |

Poker (the Poker Tournament Directors Association, for tournaments), Riichi Mahjong (the World Riichi Championship) and chess (FIDE) have recognized rules authorities. For the other games, the links point to the standard published rules from the US Playing Card Company (Bicycle) or to [Pagat](https://www.pagat.com/), the reference card-game rules site. Where those rules leave something open, the game's house rule is written in the rules engine (`src/games/`) and in GAME_DESIGN.md §6.4.

**Controls at the table:**

- **Menus:** arrow keys, WASD, the d-pad or the left stick move the highlight. F, Enter or A chooses; Esc or B goes back (or offers to leave the table). The mouse works too.
- **Second action:** Space on the keyboard, the blue X on a controller. It slaps in Slapjack, marks cards to exchange in five-card draw, sends a card to a foundation (or finishes the game) in Solitaire, toggles auto-play in War, and calls "Liar!" in Liar's Dice.
- **Blackjack:** up/down sets the bet (even amounts, so 3:2 always pays whole Sovereigns). Hit, Stand, Double, Split and Surrender appear when they're allowed.
- **Roulette:** click chips on the right to build a bet, then click a number, a line between numbers or an outside bet to place it, and Spin. Undo takes back the last chip or bet and Clear takes back all of them. On the keyboard or a controller, Space or X switches between the chips, the mat and the buttons, the arrows move, and F or A picks.
- **Craps:** the menu walks you through each bet family (line, odds, Come/Don't Come, Field, Place, Hardway, props); up/down sets the amount. Roll the dice from the same menu once your bets are down.
- **Slots:** up/down sets the bet, then pull the lever.
- **Baccarat:** up/down picks a bet and left/right sets the stake, or click the lanes and their arrows. Deal, and the cards come by the table's rules. With 25 or more on a hand you turn its cards yourself: bend the corner, turn the card over, or turn them all. The Banker's 5% is collected when the shoe ends or you leave.
- **Chemin de Fer:** when a bank is up, stake a part of it, call banco for all of it, or pass; up/down (or a click on the arrows) sets the amount. When the bank is offered to you, choose its size or decline. The largest stake plays the punters' hand. Space or X, or a click on the cloth, hurries the others.
- **Three Card Poker:** up/down changes a bet, and Space or X switches between the ante and Pair Plus; with the mouse, click a bet's spot or its − and +. After the deal, Play or Fold. Leaving mid-hand folds.
- **Video Poker:** up/down or 1–5 sets the coins (or click the pay table), and Space or X changes what a coin is worth (or click the Coin meter). After the deal, left/right moves along the cards, Space or X holds one, and F draws; 1–5 or a click holds a card directly. Down turns the hint on or off.
- **Chuck-a-luck and Big Six Wheel:** click a chip on the right, then the spots to bet on. On the keyboard or a controller, left/right picks a spot or a button, up/down picks a chip, and F or A puts it down. Space or X turns the cage or spins the wheel, and between rounds puts the same bets down again.
- **Liar's Dice:** up/down sets how many dice and left/right the face; only legal bids come up. F or A makes the bid, and Space or X calls "Liar!". While the dice are counted, F or A hurries the count. With the mouse, click the arrows, a face and the buttons, or "Leave table" at the bottom.
- **Poker:** Fold, Check or Call, Bet or Raise, and All in; up/down changes the bet size. Leaving mid-hand folds, and your stack goes back to your purse.
- **Spades:** left/right picks a card (only legal cards light up) or sets your bid.
- **Go Fish:** left/right picks the rank to ask for, up/down picks the player.
- **Solitaire:** move the cursor with left/right, and up/down to switch rows or reach deeper into a pile. F picks cards up and puts them down.
- **Euchre:** order it up, pass, or name trump from the menu; discard and play a card with left/right and F, or click it.
- **Hearts:** select three cards to pass (F toggles a card, Space commits your three), then play with left/right and F.
- **Gin Rummy:** draw from the stock or the discard, then play (or knock) a card with left/right and F.
- **Canasta:** menu-driven: draw, meld a rank, lay off, add a deuce to a meld, or discard, all chosen from the menu.
- **Bridge:** bid a level then a strain from the menu, or pass; play your hand (and the dummy's, once it's revealed) with left/right and F, or click a card.
- **Egyptian Rat Screw:** F turns over your top card; Space slaps the pile for doubles, sandwiches, top-bottom or a marriage.
- **Durak:** attack or defend with left/right and F; take the table with the second action when you can't beat it.
- **Garden chess:** face the board and press F or A, then carry on the game that stands there as Black, or start a new one. Move the cursor with the arrows, the d-pad or the stick, and F or A picks a piece up and puts it down; or click the piece and its square. Space or X lets you offer a draw or resign. Esc or B puts a piece back, or steps away from the board, where the game waits.
- **Saving:** the purse is saved when you check in with Mr. Quill.

## Haxen: the map editor

**Haxen** opens the game's floor plan and lets you make your own maps. Open it from the launcher's **HAXEN** button: maps save to `%LOCALAPPDATA%\CrownAndCard\maps`, and **Play test** starts the game on the map you're editing. Haxen is a web page, shown in a window of its own by Chrome or Edge. Opened without the launcher (`web/haxen.html`), it saves maps in that browser instead and can't start a play test.

- **Open:** start from a copy of Dodriec Manor (`res/maps/manor.json`), a blank room, or one of your saved maps. **Import** and **Export** move maps as `.json` files, for example to share one.
- **Floors:** the panel at the top right lists the floors from the highest down. **+ Floor above** and **+ Floor below** add an empty one, 3.6 m away, and **Delete floor** removes one with everything on it. A floor's elevation moves its rooms and what stands on it. Page Up and Page Down change floors; the next floor down shows through faintly. Everything you paint and place goes on the floor you're looking at. A room painted on a second floor gets a copy there, at that floor's height, so the two can differ.
- **Rooms:** pick a room (or Wall) on the right, then paint cells with the **Brush** (B), **Rect** (R) or **Fill** (F) tools. Each room sets its floor and ceiling heights (measured from the ground floor), its floor, ceiling and wall textures, and how dark it is.
- **Things to place:**
  - **Props** (P): tables, pillars, counters and so on. Set their height, their shape (a box, a column, a railing, a round table, or a box with a painted front such as a bookcase, a range or a boiler), their textures, and whether they're solid, walkable on top or invisible.
  - **Pictures** (I): portraits, signs, doors, rugs and the painted fronts of furniture. Pick one, then click a wall, the side of a prop, or the floor. On the plan, a wall picture is a pink line with a tick on the side it faces, and a floor picture is a pink outline.
  - **Guests** (G): characters with art, facing and an optional walk route. The legionnaire can go on rounds instead: a list of stops where he stands or sits for a while.
  - **Lights** (L) and **chandeliers** (C).
  - **Fixtures** (X): the front doors (leave the game), the front drive (a circular drive with a fountain, cars and a van to walk into; the doors then open onto it, and its gates are the way out), the front desk (check in and save), the fountain, the grand, curved and basement stairs, the lift, the dumbwaiter, the card table and the roulette table (the menu of games), a **game table** for any one game, turned to face any side, the private party table (multiplayer, closed for now), a velvet rope, a four-poster bed, garden chess (a board to play on, with an unfinished game; each board keeps its own), archery targets, potted plants, and windows onto the storm (in a tall room's outside wall, on the ground floor).
  - **The player start** (S).
- **Secret rooms:** a room beside a dumbwaiter's shaft can be a secret one, whose contents can be swapped. Its panel shows **What's in it**, and whether the **Secret walls** are glass, for testing, or solid, for players. [Secret rooms](res/maps/README.md#secret-rooms) says how to add one to a map.
- **Select** (V): click to pick, drag to move, and drag a prop's corners to resize. Delete removes, Ctrl+D duplicates, and the arrow keys nudge (Shift for bigger steps). The pictures on a prop move, copy and delete with it. A copy lands beside the original, clear of other furniture if there's room. If you leave a prop right on top of another, the two may mix up their pictures. Alt+click picks a picture that lies on a prop, and again for the next one there.
- **View:** scroll to zoom, right-drag or Space-drag to pan, Home to fit. Ctrl+Z / Ctrl+Y undo and redo, and Ctrl+S saves.
- **Older maps:** maps made with any earlier release open, and save in the current format, which those releases can't read.
- **Problems:** the panel runs the game's own checks. Click a problem to find it on its floor of the plan. A map with errors saves, but can't be played until they're fixed.
- **Playing a custom map:** use the launcher's **MAP** button to choose what PLAY starts, or to walk through that map. Without the launcher, use `--map=<name>`. If a map is missing or broken, the game plays Dodriec Manor and says why.

The file format is described in [res/maps/README.md](res/maps/README.md).

## Native debugging

On Windows, close the launcher and run `rebuild.bat` after source changes. It can also use a portable compiler in `bin\toolchain\haxe` and `bin\toolchain\neko` when Haxe is missing from PATH. Open **developer.bat** and press **PLAY** for a 1280×720 developer window with the launcher's live log and Reports. The normal launcher always selects the player build. Both use your usual maps, settings and saves.

For a developer build alone, run `haxe build-dev.hxml` then `native\hl.exe bin\dev\game.hl --dev-windowed`. On Apple Silicon, use `sh tools/build_mac.sh --dev` then `bin/dev/mac/game --dev-windowed`. Omit the flag for fullscreen. Only developer builds recognize it.

The Windows game uses `native/cc_entropy.hdll` to seed shuffles from Windows. The launcher build compiles it, and the package check requires it. A standalone development build can still run without it. In that case the log warns that shuffles use a weaker timing-based fallback.

Press **F8** while walking to pause and open the console. Enter runs a command, Up and Down recall recent commands, and Esc or F8 returns to the game. Commands and results appear in the game log.

| Command | Result |
|---|---|
| `state` | Show the room, coordinates, heading, pitch, frame rate, resolution and purse. |
| `inspect` | Identify the room materials, nearest fixture and nearby prop on this floor. |
| `tp 53 4.5 0 90 0` | Move to the foyer. Enter X and Y in metres, followed by optional floor height, yaw and pitch in degrees. The current height is the default. Blocked destinations are rejected. |
| `home` | Return to the map's starting point. |
| `walk` | Toggle walkthrough mode. |
| `storm` | Request a lightning strike on maps with a storm. The game's cooldown still applies. |
| `help` or `clear` | List commands or clear the console. |

**F3** toggles debug text. **F12** saves the game frame, including an open console, under `%LOCALAPPDATA%\CrownAndCard\screenshots\`. With the console closed, **F10** deliberately triggers an error. Run through the launcher to check its stack trace in **Reports → Open log**. The standalone game writes `logs\game.log` and keeps the previous session as `logs\game.prev.log`.

The launcher waits for both output streams to finish before recording the exit code. Reports include up to five earlier errors and their stacks when they fall outside the last 60 lines. The automated checks use separate data folders.

## Launcher

`launcher/` holds the Windows game launcher's source; building it (see below) compiles `CrownAndCardLauncher.exe` to the repo root, next to `native/` and `web/`, so it finds the dev build the same way a packaged release finds its own files. It's C# on the .NET Framework 4.8 that ships with Windows 10 and 11, so the exe runs without installing anything.

**On a Mac** (Apple Silicon), `Crown & Card.app` is the same launcher with a window made in Avalonia (`launcher/mac/`; it needs the .NET 10 SDK to build). It keeps its files in `~/Library/Application Support/CrownAndCard` instead of `%LOCALAPPDATA%\CrownAndCard`, and it's updated by hand.

The launcher follows the manor's navy, burgundy, brass and ivory palette. Its news page pairs a framed pixel-art masquerade scene with the Manor Gazette; settings and reports retain full-width layouts. The static PNG is embedded in the executable. Art provenance and the generation prompt are in [launcher/assets/README.md](launcher/assets/README.md).

- **News:** the latest posts from [davidkendig.info](https://davidkendig.info), from every category, cached for offline use.
- **Settings:** graphics and audio options, passed to the game as `--key=value` arguments. What you change in the game menu is saved here too.
- **Error tracking:** the game reports its state every 5 seconds, plus any errors, to the launcher, which records each session under `%LOCALAPPDATA%\CrownAndCard\sessions\`. Reports stay on the computer; nothing is uploaded.
- **Game log:** the game logs what it's doing (window size and focus, the graphics driver and frame pacing, controllers connecting, slow frames, uncaught errors with their stack, and every play at the tables, yours and the house players': cards played, bids, bets, draws, rolls and who won) and the launcher shows it live in the game log window beside the game, with the game's reported events and the launcher's own notes. Plays only record what the table can see (a card drawn from the stock stays hidden until it's played). Filter by level or source (**Plays at the tables** shows just the moves), search (Ctrl+F), copy lines, or follow along. It opens with the game (Settings > Launcher), from the **LOG** button, or from **Open log** in Reports for a past session; each session keeps it as `session.log`. The viewer reads the most recent 50,000 lines or 4 MiB of a saved log, whichever is smaller. The full file stays in the session folder. Run on its own, the game writes `%LOCALAPPDATA%\CrownAndCard\logs\game.log`. In devtools builds F10 throws a test error to check the whole path.
- **Play:** starts the game. On Windows the launcher searches its own installation folder and its game subfolders. Choose the game folder in Settings if you keep the game elsewhere. While it loads (up to a minute or two on a slow PC) it shows a loading screen. If it can't start on a PC, the launcher says why.
- **Maps:** the **MAP** button picks what PLAY starts, Dodriec Manor or one of your own maps, and can start it as a walkthrough. **HAXEN** opens the map editor (see above).
- **Multiplayer** isn't open yet: a velvet rope closes the Private Party until it's finished. To open it, set `Level.MULTIPLAYER_OPEN` in `src/world/Level.hx` and take the rope out of `tools/manor/build_manor.py`. When it's open: take the empty chair at the Private Party table to host or join a Texas Hold'em table with friends on the same version (up to six players; the host can fill seats with house players). The host's lobby shows a 16-character join code, and friends type or paste it at their own Private Party table. On the same network it just works; over the internet the host forwards TCP port 47724 to their PC and chooses **Host over the internet** with their public address, so the code points there. The launcher carries the connection (it has no multiplayer controls of its own), and your name at the table is in its Settings. Everyone sits down with 1,000 chips that never touch your purse or save. Each hand is shuffled from a seed every player adds to, and every guest's game replays the hand afterwards to check the host dealt it fairly ([GAME_DESIGN.md §13.13](GAME_DESIGN.md)).
- **Install:** `CrownAndCard-Setup-<version>.exe` (Inno Setup) installs for the current user into `%LOCALAPPDATA%\Programs\CrownAndCard` with no admin prompt: one page, one click, and the launcher opens. The Setup exe isn't signed yet, so Windows may say it protected your PC; **More info > Run anyway** goes on. The game, its HashLink runtime and Haxen are inside. It adds a Start menu entry (and an optional desktop icon) and a normal uninstaller in Windows' installed apps. The zip is a portable alternative.
- **Updates:** on start it checks the latest [GitHub release](https://github.com/DavidKendig/CrownAndCard/releases) and offers anything newer. When you click Install, it downloads that release's Setup exe, checks its SHA-256 against GitHub's digest, runs it and closes; the installer replaces the files. A copy inside a git checkout only reports the new version.
- **Controller:** A or Start plays, LB/RB switch tabs, Y toggles the music.
- **Menu music:** plays the menu loop (`music\menu-loop-dark.ogg` next to the exe, from `res/audio/music/`) on repeat. It follows the Master and Music sliders, fades out while the game runs, and has an on/off switch in the header. It's decoded by [stb_vorbis](launcher/native/README.md) (MIT or public domain).

| Task | Command |
|---|---|
| Rebuild the player and developer games, Haxen and the launcher | `rebuild.bat` |
| Build the exe (needs Visual Studio Build Tools with the C# and C++ build tools) | `powershell -File launcher\build.ps1` |
| Build the launcher and check game selection, crash recording, maps, settings and multiplayer | `powershell -File launcher\build.ps1 -Verify` |
| Build the release: `dist\CrownAndCard\`, the portable zip and the Setup exe (run `haxe build-hl.hxml`, `tools\fetch_hashlink.ps1` and `haxe haxen.hxml` first; also needs [Inno Setup 6](https://jrsoftware.org/isinfo.php): `winget install JRSoftware.InnoSetup`) | `powershell -File launcher\build.ps1 -Package` |
| Show or bump the version (0.YY.BBB: year, then build number) | `python tools/version.py` / `python tools/version.py bump` |
| Build, package and publish a GitHub release (needs `gh`). It builds the game and Haxen itself, and fetches HashLink when `native\hl.exe` is missing. `-Target` is the branch or commit to tag; without it GitHub tags the default branch. It stops while the manor's secret rooms still have the glass walls they have for testing | `powershell -File tools\release.ps1 -Bump -Notes "What changed"` |
| Check the menu music decodes and the audio device opens (result in `%LOCALAPPDATA%\CrownAndCard\launcher.log`) | `CrownAndCardLauncher.exe --check-audio` |
| Regenerate the launcher icon | `python tools/make_launcher_icon.py` |

## License

Copyright (C) 2026 David Kendig

This project uses two licenses: one for code, one for everything else.

| What | License | File |
|---|---|---|
| **Code:** Haxe source (`src/`), tests (`tests/`), tools (`tools/`), build files (`*.hxml`), shaders | [GNU AGPL-3.0](https://www.gnu.org/licenses/agpl-3.0.html) | [LICENSE](LICENSE) |
| **Assets:** art, sprites, textures, palettes, music, sound (`res/`), game data and writing (`data/`), maps (`res/maps/`, including maps made with Haxen), documentation (`docs/`, `GAME_DESIGN.md`) | [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/) | [LICENSE-ASSETS](LICENSE-ASSETS) |

- **Code (AGPL-3.0):** you may use, modify and share the code, but if you distribute it or let people use a modified version over a network, you must release your source code under the same license.
- **Assets (CC BY-NC-SA 4.0):** you may share and adapt the assets for **non-commercial** purposes only, with credit ("Crown & Card by David Kendig"), and you must share your adaptations under the same license.
- **Third-party files** (fonts, libraries and anything else not made for this project) keep their own licenses, noted alongside them. Currently that's `launcher/native/stb_vorbis.c` (MIT or public domain) and the field recordings behind the storm's rain and thunder in `res/audio/weather/` (CC0, [credits](res/audio/weather/README.md)).

If a file doesn't fit either category, ask before assuming. For commercial licensing, contact the author.
