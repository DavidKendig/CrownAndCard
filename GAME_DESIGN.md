# Crown & Card: Master Game Design Document

| | |
|---|---|
| **Status** | Draft v0.2, in development, with playable releases (§13.12) |
| **Last updated** | 2026-12-28 |
| **Owner** | David Kendig |
| **Engine / Language** | Haxe + [Heaps](https://heaps.io) (HashLink) |
| **Genre** | First-person 2.5D social casino / card-game adventure |
| **Setting** | Dodriec Manor: the only location, always game night, no clock |
| **Look** | HD pixel art rendered through a Build-engine-style sprite pipeline |
| **Saving** | Check in with the front desk clerk at the manor entrance |

> This file is the single source of truth for the game's design. Code, art and data follow it. When a decision changes, update this doc first and record the change in the [Decision Log](#17-open-questions--decision-log).
>
> Sections marked **(DRAFT)** are proposals that still need sign-off. Sections marked **(LOCKED)** are agreed.

---

## Table of Contents

1. [Vision](#1-vision)
2. [Setting & Narrative](#2-setting--narrative)
3. [Core Loops & World Structure](#3-core-loops--world-structure)
4. [World & Level Design](#4-world--level-design)
5. [Art Direction: HD Pixel × Build Engine](#5-art-direction-hd-pixel--build-engine)
6. [The Games](#6-the-games)
7. [RNG & Fairness](#7-rng--fairness)
8. [Characters & the Reaction System](#8-characters--the-reaction-system)
9. [AI Opponents](#9-ai-opponents)
10. [Economy & Progression](#10-economy--progression)
11. [UX, UI & Accessibility](#11-ux-ui--accessibility)
12. [Audio](#12-audio)
13. [Technical Design](#13-technical-design)
14. [Development Roadmap](#14-development-roadmap)
15. [Feature Backlog (MoSCoW)](#15-feature-backlog-moscow)
16. [Risks & Mitigations](#16-risks--mitigations)
17. [Open Questions & Decision Log](#17-open-questions--decision-log)
18. [Glossary](#18-glossary)

---

## 1. Vision

### 1.1 Elevator Pitch

You've received an invitation: a blank playing card embossed with a gold crown. Behind it is **the Order of the Crown & Card**, a secret society that has met for game night for two hundred years. Check in at the front desk of **Dodriec Manor**, where it is always game night, and walk its candlelit halls in first person. Sit down at poker, blackjack, euchre, roulette and craps tables full of eccentric members who cheer, sulk, gossip and hold grudges over every hand you play. Climb the Order's ranks, collect the four Suit Keys, uncover the house's secrets, and earn a seat at the Crown's own table.

### 1.2 Design Pillars

| # | Pillar | What it means in practice |
|---|---|---|
| 1 | **Every Table Tells a Story** | Games are scenes, not menus. Characters react to *your* state (streaks, bluffs, busts, big pots) with poses, barks and grudges that last. |
| 2 | **Honest Games** | Authentic rules, real house edges, and an RNG we can prove is fair. The house never secretly adjusts outcomes. Cheating exists only as clearly-marked narrative that the player can catch. |
| 3 | **A House Full of Secrets** | Build-era level design joy: hidden passages, keys, secret rooms, collectibles, and a mystery to unravel. |
| 4 | **Old-School Look, Modern Comfort** | HD pixel art with a Build-engine feel, plus modern UX: pace controls, dealer walkthroughs, strategy helpers and strong accessibility options. |

### 1.3 Player Fantasy

*"I'm the mysterious new member who walked in with nothing, read the room, learned everyone's tells, broke the bank at the craps table, and ended up toasting at the Crown's side."*

### 1.4 Reference Touchstones

- **Visual / tech:** *Duke Nukem 3D*, *Blood* (its Victorian-gothic Build look), *Ion Fury* (hi-detail art in a real Build engine, our closest target), *Octopath Traveler* (HD-2D glow and depth of field, used sparingly).
- **Tone / setting:** *Knives Out* (eccentric cast in a manor), *Casino Royale* (high-stakes poker tension), *Clue/Cluedo* (a mansion of themed rooms), *The Great Gatsby* (party energy).
- **Gameplay:** *Red Dead Redemption 2* saloon games (in-world tables with characters), the *Yakuza / Like a Dragon* casino side games, *Inscryption* (first-person tabletop with a theatrical host).

### 1.5 Non-Goals

- **No real-money gambling:** no purchasable chips, no loot boxes, no wagering of any kind.
- **Not a shooter.** We borrow Build's look and level design, not its combat.
- **Not an open world.** One dense, handcrafted manor.
- **Not a strategy trainer that promises results.** We teach the rules and the odds honestly.

---

## 2. Setting & Narrative

### 2.1 The Order of the Crown & Card (DRAFT)

The Order is a society of nobles, card sharps, scholars and scoundrels. Its founding motto is **"Fortune favors the honest hand."** Its ranks are named after the cards (see §2.4). The Order is older than the manor it meets in. Its occult trappings (tarot, portraits of past Crowns, ritual toasts) sit under a Jazz Age party.

**Recommended era:** *"The Gilded Hour"*: a 1920s Art Deco party built on a Victorian-gothic manor. This lets each room have its own style (Deco card room, gothic library, clockwork gallery) while staying one coherent world. *(Open question Q1.)*

### 2.2 Dodriec Manor (LOCKED)

The whole game takes place inside the sprawling Dodriec Manor. You enter through the **Entrance Hall**, where the front desk clerk checks you in (this is how you save; §4.2). The ballroom casino and the conservatory open off the hall, and a grand corridor behind it leads to the rest of the house (§4.1). Servants' corridors, dumbwaiters, hidden stairs and a sealed sanctum beneath the floor link them in secret.

**The player is perpetually here.** It is always game night at Dodriec Manor. There is no visible clock, no end of night, and no tally screen. The lighting never changes on a timer, and the night sky outside the windows stays put. The NPC schedule (§3.2) and the metagame / ARG schedule (§3.4) run behind the scenes, but neither is ever presented as time passing.

### 2.3 The Player

- An anonymous initiate. You pick a **mask** (Venetian, animal, domino, plague-doctor, etc.) and attire in the cloakroom when you first check in. You can see both in mirrors.
- **Guests wear half-masks** that leave their mouths and eyebrows visible. Claude Van Darn is the exception. His face is uncovered in every pose.
- **Central hook:** *Who sponsored your invitation?* The answer is revealed when you reach Crown rank.

### 2.4 Rank Ladder

| Rank | Title | Grants |
|---|---|---|
| 0 | **Pip** (Initiate) | Rotunda, Card Room, Grand Salon. Low table maximums. |
| 1 | **Knave** | Higher table maximums. Can hold Suit Keys. |
| 2 | **Queen** | The Game Master arranges tournaments for you. Invitations to private games. |
| 3 | **King** | The Observatory (high-roller room). High table maximums. Loss rebates. |
| 4 | **Ace** | Eligible for the Inner Sanctum (requires all four Suit Keys). |
| 5 | **Crown** | Story finale. The manor carries on, and you keep playing as a Crown. |

You rank up by winning a **rank game** arranged by the Game Master (§3.3). The Game Master offers it once your Rep is high enough (§10.4). Your **signet ring** (visible on your first-person hands) changes with each rank.

### 2.5 Narrative Arc (DRAFT, intentionally light)

The campaign is split into **chapters, one per rank**. Each chapter has a goal (reach the next rank), a Suit Key or room to unlock, and one or two story beats. Story beats trigger from progress (rank-ups, keys, rooms), never from a clock. **The story advances only through games arranged by the Game Master** (§3.3). Free play at any table never advances it on its own.

| Chapter (rank) | Beats (draft) |
|---|---|
| **Pip** | Check in with Mr. Quill at the front desk. Pemberton's tour. Meet the Game Master and play your first arranged game. Rumors of a cheat. |
| **Knave** | The Game Master arranges the Professor's card-counting challenge, which yields the ♠ Spade Key. The Library opens, along with the Twins' suspicious euchre partnership. |
| **Queen** | The Game Master arranges a craps wager against the Colonel for the ♣ Club Key, then a poker tournament in the Smoking Room where Valentine Crake's rivalry peaks. A portrait with its face scratched out leads to the secret bookcase and the ♥ Heart Key. |
| **King** | Assemble the gears for the ♦ Diamond Key. The Clockwork Gallery and the Automaton's riddle. An arranged Chemin de Fer game in the Observatory. The sponsor's identity narrows. |
| **Ace** | With all four keys, the crest-mosaic lift opens the Inner Sanctum. |
| **Crown** | The Game Master arranges the Crown's game. The sponsor is revealed. |

**Subplots:** catching the cheating Twins, the Pit Boss versus the Professor, Madame Zelenka's prophecies, the missing member, and Valentine as rival-turned-ally or rival-turned-antagonist.

---

## 3. Core Loops & World Structure

### 3.1 Loops

| Loop | Duration | Content |
|---|---|---|
| **Micro** | 30 s – 3 min | Bet, play, outcome, **reactions**, next round. |
| **Mid** | 10 – 30 min | Free play at any table. Follow a rumor, explore for secrets, build Rep, manage the bankroll. |
| **Session** | Between check-ins | Play for a while, then walk back to the front desk to check in (save). |
| **Chapter** | Per rank | Talk to the Game Master, win the arranged games, unlock a Suit Key or room, rank up (§2.5). |
| **Meta** | Campaign | Ranks, Suit Keys, relationships, collections, cosmetics, mastering each game. |

### 3.2 No Visible Time: Events & the NPC Schedule

- **No visible clock and no end of night** (§2.2). No HUD element, menu, bark or visual ever tells the player what time it is.
- **Events trigger from progress and table state:** a toast at the bar when you rank up, a rumor on the Notice Board pointing you back to the Game Master, a band sting when a table gets hot, story beats when you unlock a key or room.
- **NPC schedule:** members follow a schedule that moves them between rooms and activities. Its timing isn't specified in this document. **It must never feel like a nightly clock:**
  - No time-of-night cues: no "it's getting late" or "early yet" barks, no closing time, no last call, and no lighting, music or crowd changes tied to the schedule.
  - Movement looks motivated by character, not by the hour: "Fancy a drink," "The dice are calling me," following a rival, chasing a hot table.
  - NPCs always finish the current hand or round before leaving a table.
  - Mood and boredom (§8.3) can cause short detours from the schedule.
  - The automap shows where you last saw each member.

### 3.3 Free Play & the Game Master (LOCKED)

The player never leaves Dodriec Manor, and there are **no selectable game modes**.

- **Everything is free play.** Walk up to any table, sit down and play, anytime.
- **One table per game type in each room.** No practice tables, no stakes tiers, no duplicate tables. Each table has one fixed rule set, shown on its placard.
- **Table limits follow your rank:** the minimum bet stays low, and the maximum rises as you rank up (§10.1).
- **Learning happens at the real table:** the first time you sit at each table, the dealer offers a short walkthrough of the rules. You can ask again anytime (§11.2).

**The Game Master** is the only way to advance the story. Talk to them in the Rotunda to set up an **arranged game**:

| Part of an arranged game | What it means |
|---|---|
| **Where** | The normal table for that game type. It's reserved for the arranged game while it runs, then returns to free play. |
| **Who** | Specific opponents or partners, e.g. the Colonel at craps or the Twins at euchre. |
| **Terms** | The stakes, the win condition ("win going alone", "last player standing"), and any special house rules. |
| **Prize** | Story progress: a rank-up, a Suit Key, a room, or a story beat. Rep and cosmetics for optional ones. |

- **Story games** move the chapter forward (§2.5). **Rank games** promote you (§2.4). **Optional side games** pay Rep and cosmetics.
- Which arranged games the Game Master offers depends on your rank, Rep and keys (§10.4).
- If you lose, talk to the Game Master again to set up a rematch.
- Tournaments are arranged games: single-table events at the normal table.
- After Crown, the story ends but the manor carries on, and the Game Master keeps offering side games.

### 3.4 Metagame / ARG Layer (separate document)

A scheduled metagame / ARG plot will be implemented. **Its schedule, plot and mechanics are designed in a separate document and are intentionally left out of this one.**

This doc only notes where it touches the systems described here. The separate document defines the actual integration:

- Like the NPC schedule, it is **never presented as a clock** (§2.2, §3.2).
- It will likely need hooks into the event bus (§13.2), the Reaction Director (§8.5), the NPC schedule (§3.2), the Game Master (§3.3), the Notice Board (§4.2), and check-in saves (§13.7).
- **Honest Games still applies** (§7.10). Nothing in the metagame may alter outcome RNG.

---

## 4. World & Level Design

### 4.1 Layout Overview

The manor follows the owner's hand-drawn floor plan (2026-12 redesign, §17.2). It's 98 × 75 m over four storeys: the ground floor, a second and a third floor, and the wine cellar, drawn as one map (`res/maps/manor.json`, §13.6). North is up, and the front doors face south, onto a drive that lies outside the plan.

```mermaid
flowchart TB
  FR["FRONT DRIVE<br/>Gates · Circular drive round the cherub fountain · Cars and a walk-in van"]
  FD(["FRONT DOORS (game start)"])
  EH["THE ENTRANCE HALL<br/>Front desk · Fountain · Curved twin stairs"]
  BC["BALLROOM CASINO<br/>16 casino stations · Cashier · Bandstand"]
  CV["CONSERVATORY<br/>Garden games under glass"]
  PP["PRIVATE PARTY<br/>Multiplayer table (§13.13)"]
  MC["MAIN CORRIDOR"]
  SA["SALOON<br/>Bar · 6 parlour-game tables"]
  KI["KITCHEN"]
  WC["WINE CELLAR (below)"]
  WB["WOMEN'S & MEN'S BATHROOMS"]
  SE["SECURITY"]
  SP["TWO SPARE ROOMS (unassigned)"]
  LI["LIBRARY<br/>Two storeys · 6 card tables · Lift"]
  SF["SECOND FLOOR HALL<br/>7 offices and conference rooms · 2 bathrooms"]
  TF["THIRD FLOOR HALL<br/>Master suite · 6 guest rooms, each with a bathroom"]
  S2["SECRET ROOM (second floor)"]
  S3["SECRET ROOM (third floor)"]
  DH["DINING HALL"]
  TR["TARGET RANGE"]
  GP["GARDEN PAVILION"]
  PG["PORTRAIT GALLERY (upstairs)"]
  LG["LIBRARY GALLERY (upstairs)"]
  CB["CONSERVATORY BALCONY (upstairs)"]

  FR === FD
  FD ==> EH
  EH --- BC
  EH --- CV
  EH == "under the landing" ==> MC
  EH == "curved stairs" ==> PG
  BC -- "two guards" --- PP
  BC --- SA
  BC --- KI
  MC --- SA
  MC --- WB
  MC --- SE
  MC --- SP
  MC --- LI
  MC --- DH
  MC --- TR
  MC --- GP
  SA --- KI
  SA --- DH
  KI -- "stairs down" --- WC
  PG --- LG
  LI -- "lift, floors 1 and 2" --- LG
  PG --- SF
  SF == "back stairs" ==> TF
  SF -- "elevator, floors 2 and 3" --- TF
  KI -. "dumbwaiter" .- WC
  KI -. "dumbwaiter" .- SF
  KI -. "dumbwaiter" .- TF
  SF -. "dumbwaiter" .- S2
  TF -. "dumbwaiter" .- S3
  LG --- CB
```

| Room | Size | From the front desk, on foot |
|---|---|---|
| Entrance Hall | 26 × 23 m, 9 m high | 0 m |
| Ballroom Casino | 38 × 23 m, 9 m high | 15 m |
| Conservatory | 30 × 23 m, 9 m high | 14 m |
| Main Corridor | 4–6 m wide, 37 m long | 24 m |
| Library | 29 × 26 m, 9 m high | 46 m |
| Saloon | 14 × 22 m | 37 m |
| Dining Hall | 35 × 14 m, 6 m high | 55 m |
| Target Range | 40 × 10 m | 58 m |
| Garden Pavilion | 20 × 10 m | 62 m |
| Second Floor Hall | 4 m wide, 25 m long | 44 m |
| Conference Room | 10 × 9 m | 62 m |
| Board Room | 10 × 13 m | 55 m |
| Third Floor Hall | 4–6 m wide, 31 m long | 77 m |
| Master Bedroom | 10 × 10 m, and a 10 × 5 m bathroom | 101 m |
| Two secret rooms | 10 × 9 m each | By dumbwaiter only |

- **Second floor (4.5 m up):** offices and conference rooms around a hall that starts at the Portrait Gallery, in the space over the low rooms in the middle of the house. The tall rooms (the Entrance Hall, Ballroom Casino, Conservatory, Library and Dining Hall) keep their full height, and nothing is built over them. It holds the Manager's, Secretary's, Accounts and Records offices, a Conference Room, a Board Room and a Meeting Room, and women's and men's bathrooms.
- **Third floor (9 m up):** the bedrooms, over the second floor. The Master Bedroom has a master bathroom, and the Ruby, Topaz, Garnet, Emerald, Sapphire and Onyx rooms for guests each have a small one.
- **Ways up:** the curved stairs and the library's lift run between the ground and second floors. The **back stairs** at the north end of the house climb to the third floor toward the front, and an **elevator** in the hall, 2.6 m square like the library's, runs between the second and third floors. The kitchen's dumbwaiter reaches every floor (§4.2).
- **Room to move:** casino stations stand at least 2.5 m apart, library tables 4.7 m and saloon tables 2 m. Walking takes 2.2 m/s, so most of the ground floor is within 30 seconds of the front desk, and the bedrooms on the third floor within a minute.
- **The front drive** (`world.FrontDrive`): a court 60 × 60 m in front of the house, open to the storm. An avenue 7 m wide runs from the gates in the south to a circular drive, 29 m across, that passes the front doors. The doors stand under a porch with four columns and a pediment, swing in by themselves when the player comes up to them from either side, and shut again behind them. When a visit begins they stand open for a moment, as if the player has just come in.
  - **The cherub fountain** stands in the middle of the circle: a basin 8.6 m across, a bowl on a stem, and on top a winged stone cherub with a cloth round his hips, who relieves himself into the basin after the Manneken Pis in Brussels. He faces the front doors.
  - **Vehicles:** three stretch limousines, four town cars, three coupes and two classic cars stand round the loop and down both sides of the avenue, with room to walk between them. A **delivery van** is backed up to the front doors with both rear doors open. It's shaped after Ford's Transit passenger van, with the medium roof and the extended body: 6.7 m long and 2.52 m high (`world.Van`). A step folded out behind it and its bumper lead up into a lit hold, 4 m long and empty, that the player can walk into. The **classic cars** are late-fifties American hardtops with tail fins, after Cadillac's Coupe de Ville of 1959 (`world.Classic`), without its badges. All of them are solid. They're bare chassis for now, for skins painted later (§5.9).
  - **The rest:** lawns with trees, clipped hedges and cones, ten lamp posts, and a tall hedge on both sides that nobody gets past. Rain stays out of the porch and the van, and drums on their roofs.
- **Rooms from the first design** (the Rotunda, Card Room, Grand Salon, Smoking Room, Clockwork Gallery, Tavern Cellar, Observatory and Inner Sanctum) aren't on this plan. Their games moved as §4.3 shows. The suit keys, rank unlocks, music and Game Master's table that refer to them (§2.4, §3.3, §4.4, §12.1) still need new homes: open question Q16.
- **Rooms 0.26.005 added to the first manor** (its bedrooms, the Old Basement and the Midnight Salon) aren't on it either. Their furniture, fixtures and surfaces can be used in custom maps (§13.6).

### 4.2 The Entrance Hall (Hub)

**The Entrance Hall** is where every visit begins, and the hub every wing opens from. It's modeled on a château hall: a round, 9 m high room in the first manor's colors, with deep red damask over dark carved paneling, a coffered mahogany ceiling, and a navy-and-ivory marble floor around an inlaid compass.

- **Curved twin stairs** climb the round wall on both sides to a 4.5 m landing, with an ivory balustrade, a mahogany rail and a red carpet held by brass rods. Both flights are walkable, and the landing leads to the Portrait Gallery and the rest of the upper floor.
- **Set dressing:** ivory marble columns and lit stained-glass windows behind the landing, statues on pedestals, lantern posts on the stair ends, and shields and spears on the walls.
- **Under the landing**, double doors lead to the Main Corridor. **Grand double doors** west and east, 4.4 m high between fluted jambs, stand ajar into the Ballroom Casino and the Conservatory. The way between their leaves is about 2 m wide.
- **On arrival** the player stands just inside the front doors, facing the hooded, robed Mr. Quill at the front desk. The fountain stands behind him.

- **Departure:** the front doors open onto the drive (§4.1). Walking up to the closed gates at its far end opens a translucent confirmation over the world. Stay cancels and returns control; Leave quits the game, without saving. The game menu can quit from anywhere. On maps without a drive, the question comes up at the front doors. It rearms only after the player steps away. It ignores keys and buttons on the frame it appears.
- **Current check-in implementation:** interact with Quill using F / controller A to persist a local Guest Register checkpoint. Every visit starts at the welcome desk; the current render build records visit/check-in progress, with the full campaign payload added as those systems are implemented. Saving remains explicit, never automatic.
- **Entrance art:** the first manor's own burgundy damask, mahogany, coffers and marble, resized for the new hall (`res/manor/`, §5.9). The fountain is solid revolved 3D mesh geometry, with marble bowls, brass rims, water surfaces and animated falling streams; it is not a camera-facing sprite.
- **Card assets:** the standard deck has 52 individual 200 × 280 PNG faces (5:7 poker-card proportions) plus a matching back. Rank labels, suit shapes and pip counts are authored deterministically; generated masked court portraits and the ornamental back follow the manor palette. The blackjack table uses an authored layout.
- **Seated tabletop assets:** authored felt and brass/wood borders for Hold'em, five-card draw, Spades, Go Fish, Slapjack, War, Solitaire, Hearts, Euchre, Bridge, Canasta, Durak, Gin Rummy, Egyptian Rat Screw, Craps and Slots (`res/tabletops/`), palette-snapped at runtime. Blackjack retains its betting layout. Classic and Riichi Mahjong (§6.4) play with the art kit in `res/mahjong/`: 42 unique PNG faces, a back and a blank tile, with 136/144-tile manifests.

- **The Front Desk:** Mr. Ambrose Quill, the front desk clerk, keeps the **Guest Register**. **Checking in with him is the only way to save** (§13.7). Loading a save puts you back at the front desk.
- **Greeting:** Quill greets you by name and rank, sometimes with a dry remark about your latest win or loss. There's no stats screen. Your records live in the Journal (§10.7).
- **The Cloakroom:** pick your mask and attire on first arrival, and change them later.

**The hub's other jobs**, which the first design gave to a separate Rotunda, are spread over the rooms around the hall:

- **The Counting House:** the cashier cage, in the Ballroom Casino, against the Entrance Hall's wall in the corner by the Saloon. Buy-in, cash out and markers (loans). The slot machines line the wall between it and the Entrance Hall's doors, more than 2 m clear of the staff door in the cage's end, so the cashier can get out.
- **The Bar:** Otto the bartender, drinks, gossip and rumors. In the Saloon.
- **The Band Stage:** in the Ballroom Casino. A diegetic band with sprite musicians who play stings for big moments anywhere in the house.
- **The Dumbwaiter:** in the kitchen's northeast corner, a wooden car big enough to stand in. It runs from the Wine Cellar past the Kitchen to the halls of the second and third floors, and is the only way into the two secret rooms (§4.5). Use a hatch to call it. Inside, a bell push offers the floors. On the second and third floors, the paneling on its south side slides up into the secret room there, for a rider who steps right up to it. The list of floors never mentions those rooms.
- **Portrait Gallery:** upstairs, between the landing and the library. Past Crowns, lore and clues. One portrait is scratched out.
- **Not placed yet** (Q16): the Game Master's table, the Notice Board, the Hall of Mirrors, the Crest Mosaic lift to the Inner Sanctum, and Pemberton's Post.

### 4.3 Themed Rooms

| Room | Theme & mood | Games |
|---|---|---|
| **Ballroom Casino** | Burgundy damask, marble columns, gilt chandeliers, a bandstand, a cashier's cage, and tall windows onto the storm in both outside walls | Blackjack, Baccarat, Three Card Poker, Roulette, Craps, Texas Hold'em, Seven-Card Stud, Five-Card Draw, Chemin de Fer, Liar's Dice, Chuck-a-luck, Big Six Wheel, Slots, Video Poker, Classic Mahjong, Riichi Mahjong |
| **Library** | Two storeys of books, a gallery and a lift, hushed | Euchre, Hearts, Spades, Bridge, Canasta, Gin Rummy |
| **Saloon** | Dark paneling, a long bar, a piano | Go Fish, Slapjack, War, Egyptian Rat Screw, Durak, Solitaire |
| **Conservatory** | A 9 m glasshouse with a balcony, palms and rain on the glass | Garden chess (§6.4). Set out but not open yet\*: croquet, boules, shuffleboard, skittles and quoits |
| **Target Range** | A 40 m brick gallery with sand underfoot | Practice at five targets with an M16A4, M60, M9 or P90 (§5.6), Archery\* |
| **Private Party** | Behind two guards, off the ballroom, and roped off until multiplayer is finished | The multiplayer table\* (§13.13) |
| **Dining Hall** | Green silk, two long tables, and curtained windows that look out on the storm | None: dinner and conversation |
| **Garden Pavilion** | An open shelter at the back of the house, in the rain | None |
| **Two spare rooms** | Finished, off the Main Corridor. Claude Van Darn (§8.1) and his chair have the west one to themselves; the east one is empty | Unassigned |

\* The table or set piece stands in the room at its real size, but can't be played yet. A velvet rope across the Private Party's doorway says so when you walk up to it.

**One table per game type in the whole house** (§3.3). Every table is free play, and its limits follow your rank (§10.1).

**Sitting down:** step up to a table from the guests' side and face it, and a prompt names the game: the **F** key on a keyboard, or the **green A** button on a controller, whichever the player last used. Pressing it sits the player down at that game. The world goes on, dimmed, behind the seated view (§5.7): only the game menu and the question at the gates pause it. Leaving the game stands the player up again. A custom map's **card table** fixture opens a menu of every game instead.

### 4.4 Suit Keys (homage to Build's colored keycards) (DRAFT)

| Key | Opens | How it's earned |
|---|---|---|
| ♠ Spade Key | The Library | Win the Professor's blackjack challenge, arranged by the Game Master |
| ♣ Club Key | The Smoking Room | Win a craps wager against the Colonel, arranged by the Game Master |
| ♥ Heart Key | The Tavern Cellar | Find the secret bookcase passage (exploration) |
| ♦ Diamond Key | The Clockwork Gallery | Assemble 3 clockwork gears hidden in the manor |

Keys are **never gated by random outcomes**. Every key path is deterministic, based on skill or exploration.

### 4.5 Secrets & Collectibles

- **Secret areas**, counted per room and in total (*"Secrets found: 3/12"*): rotating bookcases, sliding panels, servants' hatches (crouch-crawl), the roof, the wine vault.
- **The secret rooms:** one on the second floor and one on the third, beside the dumbwaiter's shaft. Only the dumbwaiter opens into them.
  - **What's in them can be swapped.** Each room is one of a list of types (`world.SecretRooms.TYPES`), which brings its surfaces, furniture, lights and pictures. Both are blank for now. A sample type, the Hidden study, shows how one is made. The game can change a room's type while it runs (`Main.swapSecretRoom`).
  - **For testing, their walls to the halls are glass** that people walk through (`secretWalls: "clear"` in the map). **Before players get the game this becomes `"solid"`**: change `SECRET_WALLS` in `tools/manor/build_manor.py` and run it. Making a release stops until that's done (`tools/check_secret_walls.ps1`). In custom maps, Haxen's "Solid, for players" does the same. Then the halls show an ordinary wall, and the floor plan leaves the rooms out.
- **The Deck of Secrets:** 52 hidden playing cards scattered through the manor. Completing a suit unlocks a cosmetic card back. Completing the deck unlocks a lore ending.
- **Lore pages ("Ciphers"):** the Order's history, told through portraits, letters and ledgers.
- **Clockwork gears**, needed for the ♦ key.

### 4.6 Movement & Interaction

| Input | Action |
|---|---|
| WASD + mouse | Walk and look (controller supported). The mouse is captured while the player walks (§11.4); **M** frees it, and M or a click takes it back |
| Q / E, or Left / Right | Turn left (counterclockwise) / right (clockwise) |
| Up / Down, or PageUp / PageDown | Look up and down, to 75° (§5.5). End looks straight ahead again |
| Shift | Run. *Running in the manor earns disapproving looks* (etiquette) |
| Ctrl | Crouch: peek under tables, crawl through hatches |
| F | Use: doors, sit, talk, examine, pick up. Also chooses in menus and at the tables, with Enter. On a controller: A. On-screen prompts show the F keycap or the green A button, following the device the player last touched |
| Tab | Automap |
| G | Gesture wheel: toast, tip, nod, shrug, applaud, taunt |
| Esc | The game menu (§11.4), or stand up from a table (between rounds) |

- **Interactables:** doors, tables and seats, the cage, the bar, the notice board, portraits, bookshelves, a phonograph (change the room's music), mirrors, the dumbwaiter, and NPCs (short talk menu: *Chat · Gossip · Invite to play · Challenge*).
- **Talk system:** barks plus small menus, not deep branching dialogue.
- **Jump:** not planned (manor decorum). Revisit if secret-area design needs it.

### 4.7 Automap

A Build-style automap overlay drawn like an **architect's floor-plan sketch** on parchment. It shows explored rooms, table types, current NPC locations (once you've met them) and found secrets.

### 4.8 Walkthrough Mode (development)

A way to walk the house and judge whether it's big enough. **F4** switches it on and off during play, the `walk=1` option starts in it (native and web), and the launcher's MAP menu has **Walk through it now**.

- **Room card:** the room's name, size, height and floor area, how many game tables it holds and the smallest gap between them, the distance to the wall ahead and from side to side, and the distance walked and time taken.
- **Floor plan (Tab, or Back on a controller):** every room on every floor, with its size and walking distance from the front desk. Left and Right change floors. Choose a room to stand in it, or click anywhere on the plan. Secret rooms are only on it while their walls are glass.
- **Keys:** V walks at 1×, 2× or 4× speed. G is ghost mode, which passes through walls (R and X go up and down). C hides the guests, and T restarts the distance and time. In or near a secret room with a glass wall, N puts the next type in it (§4.5).

---

## 5. Art Direction: HD Pixel × Build Engine

### 5.1 Definition of the Look (LOCKED: art style set 2026-09-27)

> **HD pixel art rendered through a Build-engine-style sprite pipeline.** The world is a 2.5D space of textured walls, floors and ceilings. Everything living in it (guests, dealers, props, smoke) is a crisp pixel-art **sprite** that snaps between drawn angles as you circle it, shaded by palette-based light tables. Picture *Blood*'s Victorian manor levels redrawn by a modern pixel artist at twice the detail, lit by candlelight.

**We keep the look, not the limitations.** Under the hood it's a real 3D renderer, so we get room-over-room, true depth sorting and no sprite clipping, while it still reads unmistakably as Build.

### 5.2 Resolution & Pixel-Grid Rules

- **Layout grid: 360 lines.** Every screen is laid out in grid units, 360 down and as many across as the shape of the picture gives: 640 at 16:9, 576 at 16:10, 840 at 21:9.
- **Render resolution: 480 lines, or 720** (a setting, §11.4). The world, the hands, the HUD, the menus, the tables and the text are all drawn into one frame that tall (`render.LowResView`). Changing it moves nothing; it only makes the pixels finer.
- **The frame goes to the screen** with nearest-neighbor sampling. The player build is always fullscreen (§13.5). It fills the screen at its own shape, down to 4:3; a narrower one, such as a monitor on its side, gets a 4:3 picture as wide as the screen, with black above and below.
- **One pixel grid:** nothing reaches the screen except through the frame, so on-screen pixels are always the same size. No mixels.
- **Art follows the resolution** (`render.Resolution`). Pictures with a high-resolution source are redrawn from it for the frame's own pixels, when they load and whenever the setting changes. Art drawn by hand in grid pixels (the font, the button glyphs, the card indices) only grows in whole steps: one pixel to a dot at 480 lines, two at 720.
- **Authored texel density:** **64 texels per meter** for environments and world sprites, and twice that at 720 lines where the source has it. A 1.75 m guest is about 112 texels tall. Closer than about 5 m, texels grow chunky, which is the intended Build look.
- **Hero density (2×, 128 texels/m)** applies to seated NPC table poses and table props, which are seen up close. *The Phase 0 art test must validate these numbers.*

### 5.3 The Build-Style Sprite System

| Build feature | Our implementation |
|---|---|
| **8-direction rotation from 5 drawn angles** (front, front-¾, side, back-¾, back; the other 3 mirrored) | Default for all walking sprites. Asymmetric characters (eyepatch, one-sided sash) get all 8 angles drawn. |
| **Face sprites** (always face the camera, stay vertical) | Guests, dealers, candles, plants, smoke. Cylindrical billboards that never tilt with camera pitch. |
| **Wall sprites** (flat, aligned to a wall) | Paintings, posters, notices, wall sconces, the scratched-out portrait. |
| **Floor sprites** (flat, aligned to a floor) | Rugs, the crest mosaic, spilled chips, cards on tables (in the world view), light pools. |
| **Palette swaps** | Crowd guests reuse 3–4 base bodies, recolored plus swappable masks and hats. Dealers wear house colors per room. |
| **Sprite scaling** | Per-sprite scale for variety (tall and short guests), used sparingly. |
| **Animated tiles** | Fireplaces, candle flames, the slot-machine marquee, a flickering chandelier. |
| **Translucency (two levels, 33% / 66%)** | Cigar smoke, glass, ghostly portrait effects, the Observatory dome. |
| **Parallax sky** | The Observatory dome and the manor's windows. The storm sky is drawn by direction from the eye, so clouds and bolts keep their place behind the trees (`render.SkyShader`). |
| **Mirrors** | The Hall of Mirrors and powder rooms. The player's own masked sprite is visible. |
| **Sector movers** | Sliding doors, the rotating bookcase, the crest-mosaic lift, the dumbwaiter, the Sanctum's rising table. |

**Angle selection:** `angleIndex = round((atan2(camToSprite) − spriteFacing) / 45°) mod 8`. Indices 5–7 mirror 3–1 horizontally. Sprites snap between angles and never interpolate. The snap *is* the effect.

### 5.4 Lighting & Palette Shading

- **Indexed-color pipeline (Build-authentic):** all textures and sprites are authored in a **master 256-color palette** (Aseprite indexed mode) and stored as 8-bit index textures. *Ion Fury* shows 256 colors is enough for hi-detail art. Revisit per-room palettes if it proves limiting.
- **Shade tables ("palookups"):** a LUT texture of **256 palette indices × 32 shade levels**. The shader resolves `color = shadeLUT[index, shade]`, which gives Build's characteristic banded falloff, including the "shade to black through hue shifts" look. Maps with painted surfaces use a steadier table, where a color changes ramp only when the new one is clearly closer, so dim wood and tile don't break into olive and lavender patches.
- **Per-area shade and visibility:** each room or area has a base shade and a *visibility* value (how fast things darken with distance). Candlelit library: dark and short. Chandeliered salon: bright and long.
- **Light sprites:** light sources lower the shade value in their radius. Flicker is animated by shade offsets.
- **Lightning:** 15 more shade tables, one per flash level, hold the same colors under a hard cold light, so a strike stays inside the palette too. The light comes from the bolt's own direction (`world.StormLight`).
  - It falls through windows, glass walls, glass roofs and open sides in the shape of their panes. Columns and slim pillars throw their shadows across the floor and walls, and things standing against it are left in silhouette.
  - A window that's a picture on an outside wall, like the Dining Hall's, lets it in too, and the panes fall across the tables. The picture keeps its curtains, frame and leading, but its glass is cut out and the wall is open behind it, so the real storm and grounds show through. Where the wall can't be opened, the painted glass stays and lights up with the sky.
  - A room is lit only by the openings it can see, storey by storey. The hall's windows don't light the room behind its wall, or the cellar under its floor.
- **Palette variants per room:** warm-candle, cool-moonlight and green-felt tints, applied as alternate LUT sets (like Build's per-sector palettes).
- **Optional ordered dithering** between shade steps (a setting). Off by default.
- **Modern touches, applied at the render resolution to protect the pixel grid:** soft bloom on flames and chandeliers, depth-of-field blur on the room behind you when seated (the HD-2D nod).

### 5.5 Camera

- **Y-shearing look up and down** by default, the authentic Build feel. Toggle to true perspective pitch in settings (comfort).
- **Look range: 75° up and 75° down.** Y-shearing covers Build's own range (about 31°), and past that the camera really pitches. Shearing further smears the image, so this keeps the Build feel for everyday glances while still letting the player look straight up at a dome or down at the floor.
- Head bob and hand sway, with a slider down to 0.
- FOV slider (70–110°, default 90° horizontal at 16:9).
- **Seated:** the camera locks to the seat and eases in to a narrower FOV. Mouse free-look is limited to a cone so you can glance at the people around you.

### 5.6 First-Person Hands (the "weapon sprite")

Your hands are HUD sprites at the bottom of the screen, just like Duke's weapons. They sway with walking and bob with breathing.

| Context | Hands |
|---|---|
| Walking | Empty, or holding a drink, cigar holder or lucky charm (cosmetic) |
| Target Range | Borrow a USMC M16A4, an M60, an M9 or an FN P90 at the rack. Returning it or leaving the room restores the same glass. |
| Using | Reach out to open doors, pick up cards, knock on panels |
| Poker / trick-taking | **Hold your hand of cards up, fanned.** Peek at hole cards with a lift gesture. |
| Betting | Push chip stacks. Tap the felt to check. Wave off to stand. |
| Craps | Shake and throw the dice |
| Baccarat | **Squeeze** the card slowly on big bets (a tension mini-interaction) |
| Slots | Pull the lever |
| Cosmetics | Gloves, the rank signet ring, card protectors |

**Size.** A hand is drawn as big as a real one held 35 cm from the eye. A glass 9 cm across is 82 units wide on the 640 × 360 layout grid (§5.2), and the hand with its sleeve covers about a third of the screen's width. `tools/build_hand.py` draws the hand once for each render resolution.

**The drink moves.** The painting is of a hand holding an *empty* glass. The game draws the drink inside it from a small water simulation (`src/held/`):

- The surface leans when the player starts, stops or turns, then sloshes at the pace of a real drink this size and settles. Bubbles rise in it.
- A careful wrist takes up most of the shaking. Strolling and looking around hardly ever spill a drop, and neither does running straight ahead; dodging about or doubling back at a run does. Drops fly off the rim, and the glass stays that much emptier.
- The glass can be filled and sipped from, from full to empty. For now it starts half full, and nothing in the game fills or empties it except spilling.
- The hand sway setting (0 to 100%) scales how much the hand moves, not the drink.

**Target practice.** First-person PNGs show each weapon in the player's white gloves. They are rendered from rigged Blender models and reduced to the game's palette, so the action, the spent cases and the magazine or belt really move. A shot makes a flash and a short kick that settles back to the point of aim. Rounds take time to reach the targets and drop under gravity. Lane dividers stop them. Rings score from 1 at the edge to 5 in the gold. The practice score and shot marks clear when the weapon goes back.

- **Controls:** the left mouse button or Space (RT) fires, the right mouse button or Z (LT) aims, and R (X) reloads. A click only fires while the mouse is captured; one that takes the mouse back doesn't.
- **The rack** offers the weapons whose pictures are in the build (`ui.WeaponArt`), and leaves out the others.

| Weapon | Fires | Rounds | Aiming | Reload |
|---|---|---|---|---|
| M16A4 | Once per press | 30 | 4× optic | 1.9 s: a new magazine, then an open palm smacks the bolt catch |
| M60 | 550 a minute while held, with a heavy kick | 100 | Iron sights | 3.6 s: the feed cover opens, a fresh belt goes in, and the palm smacks the cover shut |
| M9 | Once per press, with a sharp kick | 15 | Iron sights | 1.7 s: the magazine drops out, the palm smacks a new one home and the slide goes forward |
| P90 | 900 a minute while held, with a light kick | 50 | Ring sight | 2.1 s: the clear magazine comes off the top, and the palm smacks a new one down flat |

Muzzle speeds and rates of fire are the real ones. Automatic fire sweeps from side to side in a fixed rhythm, not by chance, so a player can learn to hold it on target.

### 5.7 The Seated Table View (DRAFT: validate in Phase 0 spike)

**Rule: readability beats purity.** Any card the player must read is drawn crisp, for the frame's own pixels (§5.2).

**Proposed hybrid:**

1. **Background:** the live 3D room (other tables and crowd) behind a slight depth-of-field blur, with seated NPCs as hero-density billboards across the table.
2. **Felt layer:** a screen-space pixel-art tableau per game family and seat, with the table surface drawn in baked perspective. The seated camera looks down steeply enough (~50–60°) that one card atlas drawn "at felt angle" works for all felt cards.
3. **Hands layer:** held cards and chip pushes (§5.6).
4. **UI layer:** bet spots, totals, the action bar, and an optional "table summary" strip for accessibility.

**Rotating pixel art** never turns finished pixels, which shimmers. The Big Six wheel is sampled again from its larger painting for every frame, at the frame's own pixels, averaged over the way it has just turned, and then snapped to the palette (`ui.BigSixWheel`). Anything else that rotates does the same, or uses pre-rendered or RotSprite-style frames baked at build time.

**Garden chess** has no seated view: the camera rises over the board in the room, and the world goes on around it (§6.4).

### 5.8 Character Art Spec & Budget (estimates)

| Set | Density | Angles | Frames (approx.) |
|---|---|---|---|
| World idle | 64 t/m | 5 drawn → 8 | 4 × 5 = 20 |
| World walk | 64 t/m | 5 drawn → 8 | 8 × 5 = 40 |
| World talk gesture | 64 t/m | 2 | 8 |
| Table body poses (idle, lean-in, recoil, slump, drink, arms-up) | 128 t/m | 3 drawn (front, ¾, profile) → 5 | ~6 poses × 3 frames × 3 = ~54 |
| Table expressions, as a **paper-doll head overlay** (happy, ecstatic, annoyed, furious, shocked, smug, thinking, bored, tipsy) | 128 t/m | 3 | ~9 × 2 × 3 = ~54 |
| Tells (1–3 per poker NPC) | 128 t/m | 3 | ~4 × 3 × 2 = ~24 |
| Dialogue portrait (screen-space, 96×96) | 1:1 | 1 | 6–8 expressions |
| **Total per main character** | | | **~200 frames** |

**Walks keep the standing figure's proportions:** the same height, head, build and colors in every step and from every side. All steps of a view are reduced by the same amount, never fitted to their frame one by one, and the distance walked sets the step, so the feet don't slide (`tools/build_walk.py`, `world.GuestWalkPath`).

**Guests on their rounds** (`world.GuestRounds`) follow a route with timed stops. Claude Van Darn uses four sprite sheets for standing, walking, sitting and talking. He breathes, straightens his tunic and twirls his mustache. When the player approaches, he turns and salutes, then gestures and moves his mouth if the player stays nearby. He nods instead when seated. Two intermediate poses show him sitting down and rising. The sprite builder (`tools/build_claude.py`) uses the same chair artwork and position for every seated frame.

**Cost savers:** mirrored angles, head overlays instead of full-body redraws per expression, front-only dealers, palette-swapped crowd, and modular masks and hats.

### 5.9 Environment Art Spec

- Wall and floor textures at 64 texels/m. Typical tiles 64×64, 128×128 or 128×192 (a 3 m wall).
- A **modular kit per room theme:** walls, trim, doors, windows, and 20–40 props.
- **Every surface the player can see is painted art**, not a flat color or a drawn pattern: walls, floors, ceilings, furniture fronts and tops, table felts, machines, signs and portraits. New pieces match the existing art: 1990s Victorian-gothic HD pixel painting in burgundy, mahogany, navy, forest green, ivory and antique brass.
- **From painting to game:** full-size masters and their exact prompts live in `art-source/manor/`. `tools/manor/import_art.py` crops each one to its real size in the house, at 64 texels/m or up to 160 for things seen up close, and snaps it to the master palette. It keeps metal off the brightest golds, which turn olive in shadow. `tools/manor/compose_felts.py` puts the later seated games' felts together from the earlier painted tables, and `compose_tables.py` lays out the card, round and mahjong tables on those felts, so a table in a room shows the same felt the player sits down to. `compose_seated.py` builds the pieces that can't be part of a felt, because a felt stretches with the window and cards and chips have to line up with them: the bet spots of Three Card Poker and the Video Poker machine with its hold lamps. The casino layouts come straight from the importer.
- **Two sets of surfaces:** maps with more than 8 lights, like the manor, are lit when they load (§13.6) and use the painted surfaces in `res/manor/`. Small custom maps keep the first manor's pictures (`res/materials/`, or ones drawn in code) under the same names, so older maps look the way they did. The names only the first manor's later rooms used, for the bedroom carpet, the basement metal and the purple salon, have one picture each and work in both.
- **Vehicle skins:** the cars, limousines and van in the drive are boxy chassis made of flat pieces, in plain grays until their art is painted. Each type wears one picture, `res/vehicles/<id>.png`, laid out like a blueprint: both sides, front, rear, top and a wheel, and for the van the inside of its hold. The game uses a skin as soon as it's there. `tools/manor/vehicle_sheets.py` draws the empty sheets to paint over (`art-source/vehicles/`).
- Tables are room-specific props (blackjack arc, craps tub, roulette layout, round poker table, card table).

### 5.10 UI & Fonts

- Pixel fonts: a Deco display face, a readable body face, and a card-index face.
- Diegetic where possible: brass plaques, table placards, notice cards, the parchment automap.
- An optional **"HD text"** setting (planned) renders body text at the screen's own resolution for readability, the one exception to §5.2's single frame.

### 5.11 Post-Effects (all optional)

CRT/scanline filter, vignette, film grain, bloom, and seated depth-of-field. All toggleable. Defaults are tasteful and subtle.

---

## 6. The Games

### 6.1 Shared Table Framework

Every game sits on a common framework:

- **Free play:** there is one table per game type in each room, open anytime (§3.3).
- **Fixed rules per table:** each table has one rule set, shown with payouts and house edge on a brass placard. The rules engines support common variants so that the Game Master's **arranged games** can change the terms. Players never pick a variant.
- **Seats:** pick an open seat. Seat position matters for some etiquette (for example, blackjack's "third base").
- **Buy-in:** convert Sovereigns to chips at the table or at the cage. **Color up** when leaving.
- **Limits:** the minimum bet stays low, and the maximum follows your rank (§10.1).
- **Betting UI:** pick a chip denomination (number keys or wheel), click a bet spot, right-click to remove. **Rebet** and **Double rebet**.
- **Dealing presentation:** a speed setting (Relaxed / Brisk / Instant) and skip-animation.
- **Dealer tipping:** a gesture. Improves dealer affinity. Purely social, never changes outcomes.
- **Leaving:** only between rounds. Walking away mid-hand forfeits the hand and costs etiquette.
- **Arranged games:** the table is reserved while the Game Master's game runs, then returns to free play.

### 6.2 Game Families (shared engines control scope)

| Family | Shared engine | Games |
|---|---|---|
| **Banking cards** | Shoe, cut card, discard tray, dealer-vs-seats flow | Blackjack, Baccarat, Chemin de Fer, Three Card Poker, *(post: Spanish 21, Caribbean Stud, Let It Ride, Pai Gow)* |
| **Wheels** | Choreographed spin, layout betting | Roulette, Big Six |
| **Dice** | Choreographed throws, dice presentation | Craps, Chuck-a-luck, Liar's Dice, *(post: Sic Bo)* |
| **Poker** | Hand evaluator, betting rounds, pots & side pots, showdown | Texas Hold'em, Seven-Card Stud, Five-Card Draw, *(post: Omaha)* |
| **Trick-taking** | Deal, bidding, trick play, scoring | Euchre, Hearts, Spades, *(post: Whist, Bridge)* |
| **Machines** | Reel strips, paytables, hold/draw | Mechanical Slots, Video Poker |
| **Signature** | Custom | *Crown & Card* |
| **Parlour** | Small standalone engines (no betting) | Go Fish, Slapjack, War, Solitaire |

### 6.3 Game Catalog & Priority Tiers

| Game | Room | Family | Players | AI load | Tier |
|---|---|---|---|---|---|
| Blackjack | Ballroom Casino | Banking | 1–7 vs dealer | Low | **T1 (slice)** |
| Roulette | Ballroom Casino | Wheels | 1 vs house | None | Added 2026-09-28 |
| Texas Hold'em | Ballroom Casino | Poker | 2–9 | **High** | T2 (alpha) |
| Craps | Ballroom Casino | Dice | 1 vs house | None | Added 2026-09-28 |
| Euchre | Library | Tricks | 4 (partners) | Med–High | T2 |
| Baccarat | Ballroom Casino | Banking | 1–14 vs house | None | T2 |
| Hearts | Library | Tricks | 4 | Med | T3 (launch) |
| Spades | Library | Tricks | 4 (partners) | Med | T3 |
| Seven-Card Stud | Ballroom Casino | Poker | 4 | High | T3 |
| Five-Card Draw | Ballroom Casino | Poker | 2–6 | Med | T3 |
| Three Card Poker | Ballroom Casino | Banking | 1–6 vs dealer | None | T3 |
| Chemin de Fer | Ballroom Casino | Banking | 5 | Low–Med | T3 |
| Video Poker | Ballroom Casino | Machines | 1 | None | T3 |
| Slots | Ballroom Casino | Machines | 1 | None | Added 2026-09-28 |
| Liar's Dice | Ballroom Casino | Dice | 4 | Med | T3 |
| Big Six Wheel | Ballroom Casino | Wheels | 1–8 | None | T3 |
| Chuck-a-luck | Ballroom Casino | Dice | 1–6 | None | T3 |
| *Crown & Card* | Inner Sanctum | Signature | 4 | Med–High | T3 |
| Go Fish | Saloon | Parlour | 4 | Low | Added 2026-09-28 |
| Slapjack | Saloon | Parlour | 4 | Low (reaction times) | Added 2026-09-28 |
| War | Saloon | Parlour | 2 | None | Added 2026-09-28 |
| Solitaire (Klondike) | Saloon | Parlour | 1 | None | Added 2026-09-28 |
| Gin Rummy | Library | Rummy | 2 | Med | Added 2026-09-28 |
| Canasta | Library | Rummy | 2 | Med | Added 2026-09-28 |
| Bridge | Library | Tricks | 4 (partners) | High | Added 2026-09-28 |
| Egyptian Rat Screw | Saloon | Parlour | 4 | Low (reaction times) | Added 2026-09-28 |
| Durak | Saloon | Beating | 2 | Med | Added 2026-09-28 |
| Classic Mahjong, Riichi Mahjong | Ballroom Casino | Tiles | 4 | Med | Added 2026-09-28 |
| Garden Chess | Conservatory | Board | 2 | Med | Added 2026-12-28 |
| Omaha, Whist, Cribbage, Sic Bo, Pai Gow, Caribbean Stud, Let It Ride, Spanish 21, Bagatelle | various | various | | | T4 (post-launch) |

> **Scope guard:** 18 launch games is ambitious. The **minimum viable launch** is T1 + T2 + Hearts, Spades, Video Poker, Chemin de Fer and *Crown & Card* (11 games). Every room keeps at least one table. The rest can slip to post-launch.

### 6.4 Per-Game Specs (summary; each game gets its own spec doc in `docs/games/` during its phase)

**Blackjack**
- Table rules: 6 decks, dealer stands on soft 17, double after split, late surrender, insurance, dealer peek. **Blackjack always pays 3:2.**
- *Implemented (`games.blackjack`):* double on any two cards; split any two ten-value cards; split to four hands; split aces get one card each and can't be resplit; a 21 after a split pays 1:1. Bets run 2–50 Sov in even amounts, so 3:2 and half-bet insurance always pay in whole Sovereigns. The seated view deals cards one at a time in true deal order, and the hole card flips when the dealer plays. The player plays alone against the dealer for now; the NPC seats come with §9.4.
- Continuous shoe with a cut card at ~75% penetration, so **card counting genuinely works**. The Pit Boss's "heat" system responds (§8.8).
- Seven seats. NPCs play basic strategy with personality deviations.
- Post-launch: side bets (Perfect Pairs, 21+3).

**Roulette**
- Table rules: single-zero European wheel with French La Partage on even-money bets.
- Inside bets: straight, split, street, corner, six-line, basket. Outside bets: dozens, columns, even-money.
- French call bets (voisins, tiers, orphelins) with a racetrack UI.
- Croupier "no more bets" timing, the dolly marker, and a number-history board that feeds NPC superstitions about hot and cold numbers.
- *Implemented (`games.roulette`):* the full bet set above is in the rules engine and covered by `RouletteTest`, including La Partage. The seated table offers a direct clickable 0–36 mat with straight, split, street, corner, six-line, basket and all outside bets. Click 1/5/10/25/50/100/250-Sovereign chips to build an amount, then click a space or boundary to place it. Chips put on one space in several goes count as one bet, so La Partage halves the whole amount. Undo removes the last chip in hand or placement; Clear returns all unspun reservations. Spin is enabled only with placed bets and an empty hand. The layout locks while the existing wheel animation runs, then settles and highlights the winning number. Keyboard/controller users switch between chip tray, layout and actions with Space/X, navigate with arrows/D-pad, and confirm with F/A.

**Craps**
- Pass/Don't Pass, Come/Don't Come, Odds (3-4-5×), Place, Field, Big 6/8, Hardways, Props (Any 7, Any Craps, Yo, Horn, Hi-Lo).
- **Shooter rotation:** when the dice reach you, you throw them. The flick gesture controls only the animation; the RNG decides the outcome.
- The stickman calls the game ("Yo-leven!"). Hot rolls draw a crowd.
- **Dice etiquette:** don't say "seven", keep hands clear, the dice must hit the back wall. "Dark side" (Don't Pass) bettors get side-eye.
- *Implemented (`games.craps`):* Pass/Don't Pass and Come/Don't Come with 3-4-5x odds (up to 6x laid behind the two Don't bets, on any point), all four through one "Odds" line in the menu, Field, Place (4, 5, 6, 8, 9, 10), Hardways (4, 6, 8, 10), and the props Any Seven, Any Craps, Yo and Hi-Lo, all covered by `CrapsTest`. Big 6/8 and Horn aren't modeled: Place already covers 6 and 8 on better terms, and Horn is just Any Craps plus Yo bet separately. The Pass line after the come-out and Come bets with a number are contract bets: walking away gives them up, after a warning, and everything else is returned. Come and Don't Come bets with a number are settled on the come-out too, with Come odds off (handed back either way). Place and Hardway bets are off on the come-out, and the table says so. A Place bet that hits pays its winnings and stays up. Lay odds too small to win a whole Sovereign are refused. The seated table (in the Ballroom Casino) walks the bet menu one family at a time rather than a mouse-driven layout; the dice are shown resolved beside the menu, not tumbling, and the bets on the table are listed below it.

**Baccarat (Punto Banco)**
- Eight decks. Full automatic third-card tableau. Player and Banker pay 1:1 and push on a tie; Tie pays 8:1.
- 5% Banker commission, tracked exactly and collected at the end of the shoe or when the player leaves.
- **Scoreboards:** bead plate and big road. NPCs chase patterns (gambler's-fallacy flavor).
- The **squeeze** on big bets.
- *Implemented (`games.baccarat`):* bets of 1–50 on any mix of Player, Banker and Tie, or none, to watch a hand. A fresh shoe burns its first card and as many more as it counts (ten for a ten or a court card). The cut card lies 14 cards from the end; the coup it comes out in is finished and one more is played. Commission is kept in twentieths of a Sovereign and collected in whole Sovereigns, rounded up, so small bets and leaving early can't dodge it. Chips it will take can't be bet. With 25 or more on the Player or the Banker, the player turns that hand's cards, bending a corner up a step at a time; a card can also be turned over at once, or all of them together. The big road runs six rows deep, with dragon's tails and numbered ties. Baroness Ilse follows streaks and doubles after a loss, and Sir Reggie loves the tie; both bet their own chips and never touch the cards. `BaccaratTest` counts every six-card order of the shoe and reproduces the house edges in §7.9.

**Chemin de Fer**
- The aristocrats' baccarat: players take turns holding the bank, and the bank passes around the table.
- Players make some drawing decisions themselves, which gives NPC personalities room to show.
- One table in the Ballroom Casino, with five seats.
- *Implemented (`games.baccarat.CheminDeFer`):* six decks, following [Pagat](https://www.pagat.com/banking/baccarat.html). The banker puts up 5–50. From the banker's right on, each seat may call banco (the whole bank, alone), stake a part, or pass; whoever has just lost a banco to this bank may call it again first (banco suivi). What nobody covers goes back to the banker. The largest stake plays for the punters: it draws on 0–4, stands on 6 and 7 and chooses on 5. If nobody else has bet, as after a banco, it may draw or stand on anything but 0, where it must draw; the house players keep to the table even then. The banker follows the third-card table, except with 3 against a 9 and 5 against a 4, where they choose. A losing bank moves to the right. A winning one keeps its winnings and may be played again or passed on; anything above 50 goes to the banker's purse. The house keeps 5% of a bank's wins in whole Sovereigns rounded up, and what was rounded comes off that seat's next commission. The player sits with Colonel Blythe (always draws on 5, never holds a bank past three wins), Baroness Ilse (big banks, and almost always banco suivi), Valentine Crake (stands on 5, and goes after the player's bank) and Madame Zelenka (small stakes, unreadable). They decide only from what their seat can see, and buy in again when they run out. Leaving with chips on a dealt coup plays it out by the book.

**Texas Hold'em**
- Table rules: No-Limit cash game. Side pots and all-in run-outs. Show-or-muck choice.
- **Tournaments** are arranged by the Game Master and played as single-table events at this table.
- Hand history viewer.
- **Tells** (§8.9), table-talk barks, bad-beat reactions.
- The Society takes no rake.

**Five-Card Draw** shares Hold'em's no-limit engine. It's the kitchen-table game in the Tavern Cellar, with loose, rowdy NPCs.

**Seven-Card Stud**
- Table rules: fixed limit, four players, ante 1, bring-in 2, bets of 4 on third and fourth street and 8 from fifth street. Two cards down, four up, one down; the best five of seven win.
- The Deacon's game: patient, and he remembers every card that was folded.
- *Implemented (`games.poker.StudTable`):* a sibling of the no-limit engine that shares its hand evaluator and its main and side pots (`Pots`). Rules follow [Pagat](https://www.pagat.com/poker/variants/7stud.html), and Robert's Rules of Poker where Pagat is silent.
  - **Third street:** the lowest up card brings it in for 2 or completes to 4, and can't fold. The ace is high; suits break ties, clubs lowest, then diamonds, hearts and spades. If everyone just calls, it doesn't act again.
  - **Later streets:** the best hand showing acts first. Ties go to the first seat from the dealer's left (Pagat uses suits here, Robert's Rules position). An open pair on fourth street lets anyone bet 4 or 8, and after an 8 every raise is 8.
  - **Raises:** a bet and three raises, not counting the bring-in. There's no limit once two players with chips are left, unless it was already reached.
  - **All-ins:** half a bet or more counts as a bet; less can be called or completed but doesn't reopen the betting. What nobody can call goes back. A seat too short for the bring-in puts in what it has and the others still pay 2; if it's all in for the ante, the next player opens or folds.
  - **Showdown:** the last to bet on seventh street shows first, otherwise the first to act, then to the left; players in a side pot show before anyone all in for less. If nobody could bet, the highest hand showing starts. Odd chips go by the highest card, then its suit.
  - **Buy-in:** 100 Sovereigns from the purse, or all of it down to 10. Below 40 chips the player may buy more between hands. Leaving mid-hand folds, and the stack returns to the purse. NPCs with fewer than 10 chips buy back in.
  - **AI (§9.2, Normal):** `StudAi` gets a `StudView` with its own cards, every up card it has seen (folded ones too) and the betting. It runs 160 Monte Carlo samples a decision and assumes better down cards for a player who has bet or raised. The Deacon, the Colonel and Crake keep their Hold'em styles and play about 40%, 60% and 50% of their hands.
  - **Seated view:** the opponents' hands lie side by side along the top, up cards nearer the middle. The player's down cards show the upper part of their face over a card back. At the showdown the hands turn over one by one, unused cards are dimmed and the winner's five are edged in gold.
  - Covered by `StudTest`, with random hands that check every chip.

*Implemented poker (`games.poker`):*
- **Engine:** one no-limit engine for Hold'em and draw, with full and short all-in raises (a short all-in doesn't reopen the betting), main and side pots, and odd chips going to the first winner clockwise from the button. A 5-to-7-card evaluator settles every showdown. Chips nobody called go back to their owner before it, and no one is asked to bet when every other player is all in.
- **Hold'em:** blinds 1/2, heads-up blinds handled.
- **Five-card draw** follows [Pagat](https://www.pagat.com/poker/variants/5draw.html): ante 1, the first round starts left of the dealer, and each player exchanges up to three cards. The second round starts with the opener. If everyone checks the first round, the deal is thrown in and the pot carries over.
- **Buy-in:** 100 Sovereigns from the purse. Leaving mid-hand folds, and the stack returns to the purse. NPCs who go broke buy back in.
- **AI (§9.2, Normal):** Monte Carlo equity against the live opponents' unknown cards, weighed against pot odds and shaded by a looseness/aggression style per character. The Deacon is tight, the Colonel bold, Crake aggressive, and Reggie a loose, passive fish.

*Parlour games (`games.parlour`), rules per [Bicycle Cards](https://bicyclecards.com/how-to-play/) with house rules where the printed rules are silent:*
- **Go Fish:** 5 cards each for four players. Drawing the rank you asked for keeps your turn ("fish your wish"). The NPCs remember who asked for what.
- **Slapjack:** real-time slaps. NPC reaction times come from the AI stream: Tuppence fast, Reggie slow, and Reggie sometimes slaps a queen or king by mistake. House rules: slapping your own card puts it under the center pile, and if every card ends up in the center with no jack on top, the center is reshuffled and dealt back out.
- **War:** one card down and one up per war. House rules: a player who runs short in a war turns up their last card, and one with none left loses; the winner's own cards go under first, then the loser's (the other way round, close to half of all deals never ended). Auto-play is available.
- **Solitaire (Klondike):** turn one card at a time, unlimited passes through the stock, and foundation cards may come back down. Auto-finish runs once nothing is hidden.

**Euchre**
- 24-card deck (9–A), right and left bowers, order up/pass, going alone, points to 10.
- Table rules: stick the dealer.
- The NPC partner follows standard conventions ("next", leading trump to a partner who called).
- **The Twins cheat by signaling.** The player can spot and report them (§2.5).
- *Implemented (`games.euchre`):* the player (South) partners Colonel Blythe (North) against the Vasquez twins. Bower-aware `effectiveSuit`/`power` drive both following suit and trick strength; stick-the-dealer is enforced (`passBid2` throws if the dealer tries to pass with no bid up). House players bid by a hand-strength threshold tuned by simulation; the makers are euchred in about one hand in five. Signal-spotting (§2.5) isn't wired in yet. Seated in the Library.

**Hearts:** passing rotates left, right, across, then hold. Shoot the moon.
- *Implemented (`games.hearts`):* four-hand, no partnerships. Passing cycles Left/Right/Across/Hold by hand number; the held hand skips passing entirely. Must open the first trick with the two of clubs, must follow suit, and hearts can't be led until broken (or led because nothing else is held). Shooting the moon (all 26 points in one hand) swings 26 points onto everyone else instead of scoring the shooter. Seated in the Library.

**Gin Rummy**
- *Implemented (`games.rummy.GinRummy`):* heads-up against the Colonel. `evaluate()` finds the highest-value melding of a hand (3–4 of a rank, or a same-suit run of 3+, ace low with no wrap past king) by bounded backtracking over candidate sets and runs, then sums the rest as deadwood. Knocking needs 10 deadwood points or less; gin (0 deadwood) blocks the opponent from laying off and adds a 25-point bonus. An undercut (the opponent's deadwood is equal to or lower than the knocker's) flips the score to the opponent, +25. A card taken from the discard pile can't be discarded in the same turn. After a knock the defender's melds and lay-offs are chosen for them, so that the least deadwood is left. First to 100 wins.

**Canasta**
- *Implemented (`games.canasta.Canasta`):* the player plays alone against the Deacon (deliberately two-handed, not the traditional four). Deliberately simplified scope: no jokers (the card model has no joker card), so only the deuces are wild; no red-three bonus or black-three freeze mechanics, no frozen pile. A meld needs at least as many naturals as wild cards, and a side has only one meld of each rank; more cards of that rank join it. A canasta is any 7+ card meld (500 points natural, 300 mixed), and going out requires at least one. Until a side has a canasta it must keep at least two cards after melding or laying off; with one, melding the last card goes out. A deuce can only be discarded from a hand of nothing but deuces. Taking the discard pile lays its top card down at once, on the meld of its rank or with two natural cards from the hand. If the stock runs out, the hand is scored without the 100 for going out.
- *UI note:* `CanastaTableUI` is menu-driven rather than a card fan, given scope. Melding offers as many natural cards of a rank as the rules allow, and deuces can be added to a meld one at a time; starting a meld from two naturals and a deuce isn't offered (the engine allows it).

**Bridge**
- *Implemented (`games.bridge.Bridge`):* the player partners the Colonel against the Vasquez twins, deliberately simplified (real Bridge is post-launch scope per §6.3's T4 list; this is a playable core, not tournament rules). The auction bids a level (1–7) and a strain — clubs, diamonds, hearts, spades, no-trump, ascending — or passes; three passes after a bid closes the auction, four with no bid throws the hand in. No doubling, redoubling, conventions or vulnerability. Whoever named the final bid declares; their partner's hand is the dummy, and the declarer plays both hands (`controllerOf`). The dummy is laid face up after the opening lead. When the Colonel declares, the player's hand is the dummy and he plays both, and the screen says so. House players bid only as high as their points support. Scoring keeps the trick-point scale (20/30 a trick, +10 first trick at no-trump) plus a flat 50-point game bonus, or 50 a trick to the defense for a set contract — no slam or rubber bonuses. First to 700 wins.

**Egyptian Rat Screw**
- *Implemented (`games.parlour.EgyptianRatScrew`):* four players (the house rules noted below follow [Bicycle Cards](https://bicyclecards.com/how-to-play/egyptian-rat-screw)). Face cards challenge the next player to beat it within a number of chances (ace 4, king 3, queen 2, jack 1); running out of chances or cards hands the whole pile to the challenger. Any player may slap for doubles, a sandwich (top and third-from-top match), top-bottom (top matches the pile's very first card), or a marriage (king/queen on top); a wrong slap burns a card to the bottom either way, and a player out of cards can still slap back in. House rules: a wrong slap that burns a player's last card passes the turn on, and if every card is in the center with nothing to slap, whoever played last takes the pile. Playing cards is turn-based; slapping is real time, timed off the AI stream like Slapjack.

**Durak**
- *Implemented (`games.durak.Durak`):* heads-up against Sir Reggie, Podkidnoy rules. 36-card deck (6–A), 6 cards each, trump is the last card cut. The attacker plays, the defender beats it (same suit and higher, or any trump) or takes the whole table; while undefeated, the attacker may pile on more cards matching any rank already on the table, up to six or the defender's starting hand size. Once the stock runs out, hands stop refilling and the first to empty their hand is safe; both emptying at once is a draw.
- *UI note:* `DurakTableUI` allows one open attack pair at a time rather than real Durak's simultaneous multi-card throws — a deliberate simplification of the UI, not the engine.

**Mahjong (Classic and Riichi)**
- Four players, points only, one East round. Classic is Hong Kong-style with the eight flowers and seasons. Riichi follows the [World Riichi Championship rules](https://www.worldriichi.org/wrc-rules) of 2025.
- **How tiles lie** is part of the rules, since everyone reads the table from it:
  - The called tile of a meld lies sideways at the end nearest the player it came from: first from the left, in the middle (second of four) from across, last from the right. Riichi puts the called tile of a run first; Classic keeps the run in order and turns it where it stands.
  - A kong made by adding to a called pung: in Riichi the fourth tile lies sideways against the turned one, in Classic it's added upright at the other end. A closed kong turns nothing sideways and hides its two outer tiles.
  - Melds lie in their owner's right-hand corner, the first one made nearest to it, and face their owner.
  - Ponds are rows of six. The riichi discard lies sideways; if it's claimed for a meld, the next discard does. Claimed discards leave the pond.
  - Classic's tile turning follows the [World Series of Mahjong rules](https://www.mahjongtime.com/Mahjong-WSOM-Rules-4.html) (Zung Jung, from Hong Kong).
- *Implemented (`games.mahjong`):* both rule sets share `MahjongGame`, and `TileLayout` alone decides which tiles are turned, stacked or face down.
- **Riichi:** 25,000 points each. Riichi needs a closed ready hand, 1,000 points and four tiles in the wall; the stake goes down once nobody has won on the discard. One winner per discard, the first in turn. Every kong turns over a dora indicator after its replacement tile is drawn, four kongs a hand at most. An added kong can be robbed. Swap calling is barred. Furiten covers one's own discards, a winning tile let go until the next draw or call, and the whole hand after riichi. 4 han 30 fu counts as a mangan, a double-wind pair is worth 2 fu, 13 han is a counted yakuman, renhou is a mangan, and whoever feeds the last of three dragons, four winds or four kongs answers for that yakuman. No red fives, abortive draws or nagashi mangan.
- **Drawn hands:** in Riichi the ready players show their hands, the others stay face down, and 3,000 points change hands between them. In Classic nobody shows and nobody pays.
- **Classic (house table):** 500 points each, no minimum faan. 0 to 13 faan are worth 1, 2, 4, 8, 16, 24, 32, 48, 64, 96 and then 128 points. The discarder pays twice that; on a self-draw everyone pays it.

  | Faan | Items |
  |---|---|
  | 1 | Self-drawn, concealed hand, all chows, each dragon pung, seat wind, prevailing wind, own flower, own season, no flowers, last tile, replacement tile, robbing a kong |
  | 2 | All four flowers, all four seasons |
  | 3 | Mixed one suit, all pungs, small three dragons |
  | 4 | Seven pairs |
  | 7 | Pure one suit |
  | 8 | Great three dragons |
  | 10 | Small four winds, all honors, all terminals |
  | 13 (limit) | Great four winds, four concealed pungs, nine gates, thirteen orphans |

- **The deal** passes after four different dealers. The dealer goes on after winning, in Classic also after a drawn hand and in Riichi when ready at one. A Riichi game ends as soon as someone is below zero, and any game after 16 hands. Leaving the table abandons the game.
- **AI (§9.3, Normal):** the house players decide from a `SeatView`, which holds only their own tiles and what lies face up. They discard for the fewest tiles to a ready hand, call only to get closer, and throw safe tiles against a riichi when far from ready. A discard always lies there equally long before play goes on, whether or not a house player could have called it: a longer wait would tell what they hold.
- **On screen (`MahjongUI`, `MahjongLayout`, `MahjongResult`):** three open melds and a pond of 24 for everyone fit from 4:3 to 21:9. The latest discard has a gold line around it, and FURITEN shows by your name when you can't win on a discard. The winner's hand is shown with the winning tile set apart, the dora and ura-dora, the scoring lines and the payments.

**Garden Chess:** the knee-high set in the Conservatory, played on the board where it stands. No stakes.
- *Implemented (`games.chess`):* the FIDE Laws of Chess: castling, en passant, promotion to any piece, checkmate, stalemate, resignation and agreed draws. The third repetition and fifty moves by each side end the game by themselves, since there's nobody to claim them from; mate on the fiftieth move still wins. A position where neither side has enough left to give mate is a draw too. Moves are written in standard notation (`Nbd7`, `exd6`, `e8=Q#`), on the score sheet and in the play log. Move generation is checked against published counts for seven positions, up to 15.8 million moves deep.
- **The game on the board:** a visit starts with an Italian Game after 5.d3 (`world.GardenChess`). The player can take over Black, or start a new game as either color. The game waits on the board when the player steps away and can be carried on later in the visit.
- **Opponent:** the nearest guest within 5.2 m, in the manor the Chess player. Three strengths: *Friendly* looks one half-move ahead and plays a move up to 1.5 pawns worse half the time; *Club* looks three ahead and slips by up to 0.6 pawns one time in four; *Master* looks at up to 300,000 positions and doesn't slip. All follow captures further and know 28 short openings. Slips and openings come from the table's own stream (§7.3). Thinking is counted in positions, not time, so the same game gives the same moves on every PC. It runs for a few milliseconds of each frame, and an answer takes 0.8 to about 2 s.
- **Draws:** the player can offer one on their move, and again six moves later. The opponent takes it when it's more than 0.8 pawns worse, or from move 30 in an ending that's about even. It never offers one itself, and never resigns.
- **View:** the camera rises from the player's eyes to a place over their side of the board, and fits the board beside the score sheet at any shape of the picture. The player's body stays where it is, after stepping clear of the squares and the rows beside them. Squares are chosen by pointing at them or at the piece on them, or with a cursor. Marks on the board show the last move, check, the piece picked up and where it may go. From up here the pieces have outlines and deeper shading, since white marble vanishes against white squares in lamplight (`world.GardenChessArt`).
- **Pieces:** they glide, knights hop, and a castling rook jumps over the king. A pawn that promotes sinks into the floor and comes up as its new piece. Captured pieces walk off between the squares and stand in rows at the right hand of whoever took them. People bump into a piece where it's going to stand, from the moment it sets off.

**Spades:** partnerships, bidding, nil and blind nil, sandbags.
- *Implemented (`games.spades`):* the player (South) partners Prof. Oyelaran (North) against the Vasquez twins, Rosalind (West) and Rafe (East). Deal and bidding rotate left.
- **Bidding:** bids run 0–13; 0 is nil. Blind nil is offered before you see your cards, only while your side trails by 100 or more.
- **Play:** follow suit. Spades can't be led until broken, unless you hold nothing else.
- **Scoring:** a made bid scores 10 per trick plus 1 per bag; a set loses 10 per trick bid. Every 10 bags costs 100. Nil scores ±100 and blind nil ±200. A nil bidder's tricks don't count toward the partner's bid; they're bags.
- **Game:** first to 500 wins. A side at −200 loses. Leaving mid-game abandons it.
- **AI:** the other three seats play Normal-level heuristics (§9.3) with card tracking: covering a partner's nil, ducking bags once the bid is made, and second hand low, third hand high.

**Three Card Poker:** Ante/Play and Pair Plus. Post-launch: 6-Card Bonus.
- *Implemented (`games.threecard`):* a fresh deck each hand, three cards each. Bets run 1–50 Sov on the Ante, on Pair Plus, or on both; Play equals the ante. The dealer needs queen high: without it the ante pays 1:1 and Play comes back. Ties return both bets. The ante bonus pays 5, 4 and 1 to 1 for a straight flush, three of a kind and a straight, whatever the dealer holds, and is lost with a fold. Pair Plus pays 40, 30, 6, 4 and 1 to 1 for a straight flush, three of a kind, a straight, a flush and a pair. It's settled on the player's own cards, after a fold too. The purse must cover Play before the cards are dealt, so nobody has to fold for want of chips. The odds and the house edge of each bet are printed on the table. Leaving mid-hand folds. The player plays alone against the dealer for now; the NPC seats come with §9.4.

**Video Poker:** one machine, Jacks or Better (9/6). Optional optimal-hold hint.
- *Implemented (`games.videopoker`):* one to five coins of 1, 2, 5 or 10 Sov, so 50 at most. One shuffled deck a hand and one draw, with the replacements from the same deck. The pay table on the machine is in Sovereigns for the coin chosen; five coins raise the royal flush from 250 to 800 a coin. The return with the best play is exact, not sampled: 99.54% at five coins and 98.37% below, counted by `VideoPokerTest` over all 2,598,960 deals, and the machine shows the one that applies. The hint is off until asked for. It counts every draw for all 32 ways to hold, from the five dealt cards alone, then marks the best and gives its average return. Leaving mid-hand settles on the five cards shown.

**Mechanical Slots:** one Victorian three-reel one-armed bandit. Authored reel strips with virtual-reel weighting to a target RTP. **Its RTP is engraved on a brass plaque** (the Honest Games pillar).
- *Implemented (`games.slots`):* a single machine, three identical 33-stop reel strips (Crown, Seven, Bell, Bar, the four suits, Cherry and Blank), one payline. The RTP is exact (94.47%), not sampled: the strip is short enough that `SlotsTest` brute-forces every one of its 33³ equally likely stops. The machine stands in the Ballroom Casino.

**Liar's Dice:** cups, hidden dice, bidding and challenges. Heavy on bluffing and reactions.
- *Implemented (`games.liarsdice`):* the player, Madame Zelenka, Valentine Crake and Tuppence Fitch, five dice each. Everyone puts the same stake in the pot (5, 10, 25 or 50 Sovereigns), and the last one with dice takes all of it. There's no house cut. Covered by `LiarsDiceTest`.
- **Bidding:** a bid says how many dice on the whole table show a face. The next bid is higher: more dice, or as many of a higher face. Ones are wild, and rank above sixes; a bid on ones counts only the ones. No bid names more dice than are in play. The first to bid in a game is drawn by lot.
- **Calling:** instead of bidding, the next player may call the last bidder a liar, and every cup comes up. If there are as many as were bid, or more, the caller loses a die; if not, the bidder does. The loser starts the next round, or the next player with dice if that was their last. There's no "spot on" call and no special round for a player with one die.
- **Leaving:** a player who is out can watch at 2.5 times the speed, start a new game or leave. Leaving mid-game leaves the stake in the pot, after a warning.
- **AI:** Normal level (§9.2). House players see their own dice, the number of dice in play and the bids, nothing else (`View`). They weigh the binomial odds that the last bid is a lie against what each raise is worth, which depends on whether the next player will believe it, and they take a bid as a hint of what the bidder holds. Zelenka is cautious (8% of her decisions weigh a bluff, she raises by the least, and she believes others most), Crake bluffs (25%), and Tuppence is reckless (she'd rather raise than call, by up to two dice more than she must). Nobody bids what their own dice make impossible, raises over a bid that can't be true, or calls one their own dice prove.
- **Measured** (20,000 games or more, seats rotated): among themselves the three win 34.1%, 33.7% and 32.2% of the pots. Against a guest who only counts the odds, the guest wins 24.8% (25% is an even share) in games of about 17 rounds. A guest who bids at random wins none.
- **Seated view:** the manor's round table seen from a chair, with four leather cups. The player's dice lie beside their cup, and the dice that count for the bid being put together are lit. The bid to beat stands large in the middle, with who made it, the dice in play and the pot. The picker offers only legal bids. At a call the cups come up one by one, the bidder's last, while the count runs; F, A or a click hurries it.

**Chuck-a-luck:** three dice in a birdcage, bets on the numbers 1 to 6. A simple, loud crowd-pleaser with a high house edge. NPCs love it.
- *Implemented (`games.chuckaluck`):* a number pays 1:1, 2:1 or 3:1 for one, two or three dice showing it. Over all 216 rolls the house keeps 17/216 (7.87%), which `ChuckALuckTest` counts out. Bets run 1–50 Sov a number, on as many numbers as the player likes. The dice are drawn when the cage is turned; the cage then turns over twice, and three solid dice fall through its waist and come to rest on the faces drawn (`CageMotion`). A roll takes about three seconds and can be cut short after one. The player plays alone for now; the NPC seats come with §9.4.

**Big Six Wheel:** a tall wheel of 54 stops with a leather pointer. Also simple and loud, with a higher edge still.
- *Implemented (`games.bigsix`):* the stops are the ones painted on the ballroom's wheel: 24 × 1, 15 × 2, 7 × 5, 4 × 10, 2 × 20, one Crown and one Spade. The numbers pay themselves to one, the Crown and the Spade 45:1. The house keeps 11.11% on 1, 16.67% on 2, 22.22% on 5, 18.52% on 10, 22.22% on 20 and 14.81% on the Crown or the Spade. `BigSixTest` counts these out over the 54 stops and reads the stops' order back off the pictures of the seated wheel and the ballroom's. Bets run 1–50 Sov a spot. The stop is drawn when the wheel is spun; the wheel then runs down for seven seconds, its pins flicking the pointer, and rests at a different place within the stop each time. The ballroom's wheel doesn't turn yet.
- *Both tables* share their betting (`games.SpotGame`, `ui.SpotTableUI`): chips of 1, 5, 10, 25 and 50 on a row of spots, Clear bets, Same bets again, and the last results at the left. Leaving returns chips that are waiting; a round under way is paid first.

**Crown & Card (signature game, design TBD in Phase 3):** two concept pitches.
- **(a)** A 4-player trick-taking game with secret bids and a hidden "Crown" trump suit that only the Crown-holder knows. The others deduce it from play.
- **(b)** A poker/bluffing hybrid where each round's "Crown card" rewrites one rule.

### 6.5 Definition of Done (per game)

- [ ] Rules engine: pure, deterministic, supports the table's rules plus common variants for arranged games
- [ ] Unit tests cover every rule and payout
- [ ] Simulation: realized RTP matches theory within a 99.9% confidence interval (§7.9)
- [ ] AI (if needed) at Easy, Normal and Hard
- [ ] Seated table view: felt, hands, UI, animations
- [ ] Reaction hooks emit all relevant events (§8.5)
- [ ] Dealer walkthrough, rules placard and strategy helper
- [ ] Accessibility pass: four-color deck, text summary, remappable keys
- [ ] Audio: shuffle/deal/chip foley, dealer or stickman calls

---

## 7. RNG & Fairness

The RNG is foundational. It must be **statistically excellent, reproducible, unbiased, and provably fair**, and it must behave identically on every build target.

### 7.1 Requirements

1. **Quality:** passes the PractRand and TestU01 BigCrush statistical batteries.
2. **Unbiased derivation:** every range, float, shuffle and weighted pick is mathematically unbiased.
3. **Enough state for every shuffle:** 52! ≈ 2^225.6. The outcome RNG needs **more than 226 bits of state**, or some deck orderings can never occur.
4. **Independent streams:** cosmetic randomness (particles, idle animations) must never shift game outcomes.
5. **Deterministic and serializable:** the same seed gives the same results on HashLink and JS. State is saved with the game.
6. **Unpredictable:** seeded from OS entropy. Players can't reverse-engineer the next card.
7. **Fast enough:** trivially met. We draw at most a few thousand numbers per second.

### 7.2 Architecture: Two Tiers

| Tier | Algorithm | Used for | Saved? |
|---|---|---|---|
| **Outcome RNG** | **ChaCha20** (RFC 8439 block function) used as a stream generator | Shuffles, dice, wheels, reels, AI mixed strategies, reactions with gameplay effects, NPC schedule detours | Yes |
| **FX RNG** | **xoshiro128\*\*** (seeded from the outcome tier) | Particles, idle animation offsets, bark text variation, crowd shuffle | No |

**Why ChaCha20:**
- It uses only **32-bit add, XOR and rotate**, which maps cleanly onto Haxe `Int` on every target (no slow 64-bit emulation, unlike PCG64 or xoshiro256).
- It is cryptographically strong, so the next card can't be predicted.
- Its 256-bit key comfortably exceeds the 226 bits needed for all 52! deck orderings.
- It has built-in **random access** (block counter) and **stream separation** (nonce).
- Official test vectors (RFC 8439) make correctness verifiable on every target.
- Speed is irrelevant at our draw rates. ChaCha12 or ChaCha8 are fallbacks if profiling ever says otherwise.

**Why xoshiro128\*\* for FX:** tiny, very fast, 32-bit native, and passes BigCrush. Its 128-bit state is fine for cosmetics but **must never shuffle a deck**.

**Never** use `Std.random()` or `Math.random()` in game code. CI enforces this with a grep-based lint.

### 7.3 Stream Layout

```
Profile master key (256-bit, from OS entropy, stored in save)
 ├─ table/<room>/<table>/shuffle     → shoe and deck shuffles
 ├─ table/<room>/<table>/outcome     → dice, wheel pockets, reel stops
 ├─ ai/<characterId>                 → bluff frequency, mixed strategies
 ├─ reactions                        → reaction picks that affect mood/affinity
 ├─ world                            → NPC schedule detours, crowd spawns
 └─ fx  (xoshiro128**, not saved)    → particles, idle anims, bark variants
```

**Stream derivation (`fork(label)`):** the child key is the first 8 words of the ChaCha20 block function under the parent key, with the nonce derived from a hash of the label. This is deterministic and **independent of creation order**: the craps table's stream doesn't change depending on whether you visited blackjack first.

### 7.4 Cross-Target Determinism in Haxe

- On HashLink and C++, `Int` is 32-bit and wraps. **On JS it does not wrap automatically on `+` and `*`.**
- All RNG and rules math uses `haxe.Int32` (or explicit `| 0` wrapping) plus `>>>` for unsigned shifts.
- **CI determinism test:** generate 1M outputs from a fixed seed on HL and JS, hash both, and assert equal.
- No floating point in outcome-critical paths. Floats are derived only at the edges (§7.5).

### 7.5 Deriving Values Correctly

```haxe
/** Outcome-grade random source. All gameplay randomness goes through this. */
interface IRng {
  function nextU32():Int;                    // 32 random bits
  function below(bound:Int):Int;             // unbiased integer in [0, bound)
  function between(lo:Int, hi:Int):Int;      // unbiased integer in [lo, hi]
  function nextFloat():Float;                // [0, 1) with 53 bits of precision
  function chance(p:Float):Bool;
  function shuffle<T>(items:Array<T>):Void;  // Fisher–Yates
  function pickWeighted<T>(items:Array<T>, weights:Array<Int>):T; // integer weights
  function fork(label:String):IRng;          // independent child stream
  function saveState():RngState;
}
```

- **Integers in a range:** bitmask with rejection, which is unbiased and needs no 64-bit math.
  ```haxe
  function below(bound:Int):Int {            // requires 0 < bound <= 0x7FFFFFFF
    var mask = bound - 1;
    mask |= mask >>> 1; mask |= mask >>> 2; mask |= mask >>> 4;
    mask |= mask >>> 8; mask |= mask >>> 16;
    var x:Int;
    do x = nextU32() & mask while (x >= bound);
    return x;
  }
  ```
  **Never use `nextU32() % n`**, which introduces modulo bias.
- **Floats:** 53-bit doubles built from two draws (`((a >>> 5) * 2^26 + (b >>> 6)) / 2^53`.
- **Shuffle:** Durstenfeld's Fisher–Yates only. Never sort by a random key.
  ```haxe
  function shuffle<T>(a:Array<T>):Void {
    var i = a.length;
    while (i > 1) {
      var j = below(i);
      i--;
      var t = a[i]; a[i] = a[j]; a[j] = t;
    }
  }
  ```
- **Weighted picks** (slot reels, AI choices): integer weights with cumulative table plus `below(total)`. No float accumulation.

### 7.6 Entropy & Seeding

- A small `Entropy` abstraction per target:
  - **JS:** `crypto.getRandomValues`.
  - **HashLink native** uses `BCryptGenRandom` through `cc_entropy.hdll` on Windows and reads `/dev/urandom` on Linux and macOS. The Windows launcher build produces the library and the package check requires it. If the system source is unavailable, the game logs a warning, sets `Entropy.isStrong` to false and falls back to clock and timing noise.
- New profiles get a fresh 256-bit master key. Seeds are logged in debug builds for bug reproduction.

### 7.7 Outcome First, Animation Second

Physics never decides outcomes. The RNG decides first, then the presentation is **choreographed** to match:

- **Cards:** the shoe order is fixed at shuffle time, and dealing reveals it.
- **Roulette:** the pocket is chosen first. The ball-drop timing and wheel phase are then solved so the ball lands in that pocket, and the ball's tick rate slows naturally.
- **Dice:** pick a tumble animation from a library, then remap the face art so the landing faces match the result.
- **Slots:** stops are chosen first. The reels spin, then decelerate onto them.

### 7.8 Save-Scumming & Replays (DRAFT)

- **Recommended:** RNG state is saved when you check in at the front desk (§13.7). Reloading puts you back at the desk with the same RNG state, so the same shoes come out again. That makes save-scumming pointless and makes bugs reproducible. Player decisions still change which cards they receive.
- **Replay log:** seed + action list gives an exact replay. Useful for bug reports and hand history.

### 7.9 Validation & Test Plan

| Test | Method | Pass criteria |
|---|---|---|
| ChaCha20 correctness | RFC 8439 test vectors | Exact match, all targets |
| xoshiro128\*\* correctness | Reference C implementation vectors | Exact match |
| Cross-target determinism | 1M outputs, HL vs JS, hashed | Identical |
| Range uniformity | Chi-square on `below(n)` for n ∈ {2, 3, 6, 37, 38, 52, 312, …} | p-values not extreme across repeated runs |
| Shuffle uniformity | 52×52 card-by-position matrix over 10M shuffles | Chi-square passes |
| Statistical battery | Dump 32 GB+ to **PractRand** (nightly/offline) | No anomalies |
| Game RTP | Headless sim harness vs theoretical edge | Within 99.9% CI |

**Reference house edges** (the sim harness must reproduce these):

| Game / Bet | Theoretical house edge |
|---|---|
| Blackjack, 6D S17 DAS 3:2, basic strategy | ≈ 0.4% (rule-dependent; H17 adds ≈ 0.2%) |
| Roulette, European | 2.70% |
| Roulette, American | 5.26% |
| Roulette, French even-money (La Partage) | 1.35% |
| Craps, Pass Line / Don't Pass | 1.41% / 1.36% |
| Craps, Odds | 0% |
| Baccarat, Banker (5% comm.) / Player / Tie 8:1 | 1.06% / 1.24% / 14.36% |
| Chemin de Fer, punters / bank (5% comm.), 6 decks, by the book | 1.24% / 1.06% |
| Three Card Poker, Ante (playing Q-6-4 and better) / Pair Plus | 3.37% of the ante / 2.32% |
| Video Poker, Jacks or Better 9/6 (optimal play), five coins / fewer | 0.46% (99.54% RTP) / 1.63% (98.37% RTP) |
| Big Six | 11.11% (1), 16.67% (2), 22.22% (5), 18.52% (10), 22.22% (20), 14.81% (Crown, Spade) |
| Chuck-a-luck | 7.87% |
| Slots | Authored per machine (target 92–96% RTP) |
| Poker, trick-taking, Liar's Dice | None (player vs player) |

### 7.10 Fairness Policy

- **No rubber-banding, pity timers or streak manipulation** in outcome RNG. Ever.
- **AI never sees hidden information.** AI receives an `ObservationView`, never the full game state. The API enforces this.
- **Narrative cheaters** (the Twins, one shady back-room table) are explicitly scripted, visible to an observant player, and exposing them is rewarded.
- **Debug tools** (peek at shoe, force outcome) are compiled out of release builds with `#if debug`.

### 7.11 Optional: The Auditor's Seal (commit-reveal)

At each new shoe or session, a brass plaque shows a **SHA-256 commitment** (`haxe.crypto.Sha256`) of the shoe order plus a salt. After the shoe ends, the Journal reveals the order and salt so players can verify the dealer couldn't have changed anything. Cheap to build, great for the Honest Games pillar.

---

## 8. Characters & the Reaction System

### 8.1 The Cast (DRAFT)

| Character | Role | Plays | Personality | Signature reactions & tells |
|---|---|---|---|---|
| **The Crown** | Masked head of the Order | Crown & Card | Unknowable, theatrical | Speaks through notes and the Herald until you reach Ace rank |
| **Mr. Ambrose Quill** | Front desk clerk | none | Fussy, precise, never forgets a face | Keeps the Guest Register (saving). Greets you by name and rank at check-in, sometimes with a dry remark about your latest win or loss. |
| **The Game Master** | Arranges the Order's official games | (arranges) | Formal, impartial, theatrical | Sets up every story, rank and side game: the table, opponents, terms and prize. The only way to advance the story. Stationed at their own table in the Rotunda. |
| **Pemberton** | Majordomo / butler | none | Impeccable, dry wit | Your first tour, escort (fast travel), markers. Discreetly appears when you go broke. |
| **Otto Brandt** | Bartender | none | Warm gossip broker | Delivers rumors and hints. Remembers your drink. |
| **Colonel Augustus Blythe** | Retired officer | Craps, Blackjack, Hold'em | Loud, superstitious, generous when winning | Blames you for "taking the dealer's bust card." Loves hardways. Salutes hot shooters. |
| **Claude Van Darn** | Unmasked veteran in French Foreign Legion-inspired dress uniform, with a white kepi, sand tunic, fringed epaulettes and blue sash | Undecided | Undecided | Salutes and gives a short animated greeting when you come near. Twirls his mustache when he sits. |
| **Baroness Ilse von Adler** | High roller | Baccarat, Roulette | Bored by small stakes, thrilled by chaos | Fan-snap on wins. Martingales after losses (a running joke). Tell: fans faster when bluffing. |
| **Professor Marguerite Oyelaran** | Mathematician | Blackjack, Poker, Euchre | Precise, wry | Quotes odds. Tuts at bad basic-strategy plays. Counts cards, feuds with the Pit Boss, can teach you counting. |
| **"Deacon" Josiah Crane** | Soft-spoken card player | Hold'em, Stud | Calm, aphoristic | Proverbs at showdown. Tell: checks his pocket watch when weak. |
| **Madame Zelenka** | Fortune teller | Roulette, Liar's Dice | Eerie, theatrical | Makes "predictions" before spins. She's right exactly at chance rate (the Journal tracks it). |
| **Sir Reginald "Reggie" Pumphrey** | Wealthy, tipsy | Anything, badly | Cheerful loser | Loose-passive "fish." Spectacular losses, genuine joy. Gets tipsier with every drink. |
| **Rosalind & Rafe Vasquez** | "The Twins" | Euchre, Spades | Charming, too coordinated | Cheating subplot. Visible signals (card taps) that an observant player can learn. |
| **Valentine Crake** | Your rival initiate | Poker, Craps, Blackjack, Liar's Dice | Competitive, needling | Shows up everywhere you are. Rival → ally or antagonist. |
| **Harlan Voss** | Pit Boss | (watches) | Suspicious, polite menace | Card-counting "heat" (§8.8). Warns, then backs you off. |
| **Solène** | Roulette croupier | (deals) | Unflappable | "Rien ne va plus." Rare smile for big wins. |
| **"Big Earl" Dumont** | Craps stickman | (deals) | Showman | Iconic dice calls. Hypes hot rolls. |
| **Tuppence Fitch** | Below-stairs card sharp | Liar's Dice, Five-Card Draw | Cheeky, fast-talking | Runs the Tavern Cellar games. Guides you to secrets. |
| **Tock** | Clockwork automaton | (Clockwork Gallery host) | Mechanical, cryptic | Riddles. Whirs and clicks as reactions. |

Plus a **crowd** of generic members: 3–4 base bodies with palette swaps, masks and hats, and generic bark sets.

### 8.2 Personality Model

Each character has static **traits** (0–1):

`temperament` (calm ↔ volatile) · `superstition` · `competitiveness` · `warmth` · `talkativeness` · `riskAppetite` · `etiquetteStrictness` · `tiltSensitivity`

Poker NPCs also have a playing profile (§9.2).

### 8.3 Mood (dynamic)

- **Valence** (unhappy ↔ happy) and **arousal** (bored ↔ excited). These drive pose and expression choice.
- **Tilt** (0–1): rises with bad beats and losses to the player. **It changes AI play** (looser, more aggressive, more bluffs).
- **Drunkenness** (0–1): rises with drinks. Looser play, wobbly speech-bubble text.
- **Boredom:** high boredom makes an NPC leave the table and wander to another room (§3.2).
- All mood values decay toward baseline over time.

### 8.4 Relationships & Memory

- **Affinity** from −100 to +100, from each NPC toward the player and between NPCs (built-in rivalries such as the Colonel and the Baroness).
- **Memory ledger:** notable events stored per NPC, with decay. For example: *"busted me out"*, *"saved me going alone"*, *"tipped me"*, *"reported the Twins."*
- **Memory drives greetings** in the world ("Ah, the scoundrel who rivered my flush!"), willingness to share gossip, and whether they'll agree to sit in on an arranged game.
- **Gossip network:** high-salience events become **rumors** that spread from NPC to NPC as you play. Otto surfaces them, and they shape your reputation ("Word travels fast in this house.").

### 8.5 The Reaction Director

A data-driven, rule-matching dialog system, inspired by Valve's contextual response system (*Left 4 Dead*).

```mermaid
flowchart LR
  E[Rules engine<br/>emits GameEvent] --> Q[Build query<br/>event + table facts]
  Q --> C[Choose candidates<br/>seated NPCs · dealer ·<br/>nearby spectators · room]
  C --> F[Add responder facts<br/>traits · mood · affinity ·<br/>memory · cooldowns]
  F --> M[Match rules<br/>most specific wins,<br/>weighted among ties]
  M --> A[Arbitrate<br/>max 1–2 speakers,<br/>staggered timing]
  A --> O[Output<br/>pose · bark · emote ·<br/>sfx · crowd · effects]
```

1. **Events** come from pure rules engines (`HandResolved`, `PotAwarded`, `DiceRolled`, `AllIn`, `BluffRevealed`…) plus derived events from a **streak/salience tracker** (`HotStreak(n)`, `ColdStreak(n)`, `BigWin(relative)`, `NearMiss`, `BadBeat`).
2. The **query** is a flat set of facts: `{event, game, table, subject, subjectIsPlayer, amount, amountRelToBankroll, streak, potSize, playerAction, seat, time, …}`.
3. **Candidates:** seated NPCs, the dealer, spectators within earshot and line of sight, and the whole room for huge events.
4. **Rules** are authored in CastleDB. Each rule has criteria, a weight, a response and cooldowns. The most specific matching rule wins (the one with the most criteria), with weighted random choice among ties.
5. **Arbitration** limits simultaneous speakers and staggers responses (dealer first, then neighbors, then crowd) so reactions feel natural, not like a chorus.
6. **Salience** = event magnitude × relevance to the responder × novelty. Repeated reactions lose weight (anti-fatigue).

**Example rule (data):**

```yaml
id: colonel_blames_bust_card
when:
  event: BlackjackRoundResolved
  dealer.result: Made21OrBetter
  player.lastAction: Hit
  player.seat: ThirdBase
  speaker: colonel
  speaker.superstition: "> 0.6"
response:
  pose: furious
  bark: colonel.bust_card_blame   # "You took the dealer's bust card, you absolute pup!"
  effects: { affinity.player: -2, mood.valence: -0.2 }
cooldown: 20 game-minutes
```

### 8.6 Reaction Channels

| Channel | Examples |
|---|---|
| **Pose / expression** | Lean in on all-ins, recoil at busts, slump on bad beats, fan-snap, arms up |
| **Barks** | Speech bubble with subtitles. A portrait for key lines. Voice grunt or VO (Q9). |
| **Emotes** | Small pixel icons: !, ?, ♥, 💢, 💤, 💧 |
| **SFX & music** | Band stings, crowd gasps, applause, music ducking on all-ins |
| **Crowd** | Spectators gather at exciting tables and disperse when it cools |
| **Gameplay effects** | Tilt, affinity, gossip, NPCs copying your bets, the Pit Boss's heat |

### 8.7 Crowd & Excitement

- Each table has an **excitement** value built from bet sizes relative to limits, streaks, pot sizes and all-ins.
- Spectators are drawn toward high-excitement tables (a room-level heat map). A hot craps table pulls a crowd.
- **Superstitious NPCs copy the hot player's bets** at roulette and craps ("riding the hot shooter").
- Excitement feeds the adaptive music layers (§12).

### 8.8 Etiquette & Superstitions

| Behavior | Reaction |
|---|---|
| Saying "seven" (gesture wheel) at craps | Table-wide outrage, affinity drop |
| Hitting at third base when the dealer then makes a hand | The Colonel blames you |
| Betting the Don't Pass ("dark side") | Side-eye from Pass bettors, the Colonel grumbles |
| Leaving mid-hand, slow-rolling at showdown | Etiquette penalty, poker NPCs tilt at you |
| Sprinting indoors | Tuts and disapproving looks |
| Tipping dealers | Dealer warmth, friendly banter, harmless "hints" |
| **Card counting** | Pit Boss **heat**: bet spread correlated with the true count raises heat. Heat leads to a *polite warning*, then *"flat bet or leave,"* then being **backed off** from blackjack until heat cools. Heat decays as you play rounds at other games, or you can clear it by doing Voss a favor. Lowered by camouflage: tipping, drinking, flat-betting occasionally. |

### 8.9 Tells (poker and bluffing games)

- Each poker/bluff NPC has **1–3 tells**: animation cues bound to their hidden state (strong hand, weak hand, bluffing).
- Tells have **reliability** (for example, 70% honest). They're learnable but never certain.
- **The Journal's tells notebook** automatically records observations confirmed at showdown ("Deacon checked his watch, then showed air.").
- **Study action:** focus the camera on an NPC to catch subtle tells, at the cost of slower play.
- **Stretch goal:** Hard-difficulty NPCs track *your* betting patterns (sizing and timing) and adapt.

### 8.10 Player-State Reactions (checklist)

| Player state or event | Typical reactions |
|---|---|
| Big win | Congratulations or envy by personality. Dealer calls "Winner!" Crowd applause. Band sting on huge wins. |
| Hot streak (3+) | Crowd gathers. NPCs copy bets. Zelenka "foresaw it." |
| Cold streak | Sympathy. Zelenka's cryptic advice. Reggie offers a drink. |
| Poor strategy play | The Professor tuts ("Basic strategy says *stand*"). The Colonel approves anything bold. |
| All-in | Table goes silent, music ducks, NPCs lean in. Eruption at showdown. |
| Bluff shown | The victim tilts, affinity drops, and a rumor spreads. |
| Broke | Whispers. Pemberton appears discreetly. Reggie offers "a loan, old sport." |
| Rank-up | A toast at the bar. NPCs greet you by your new title. |
| Caught cheaters | Big Rep gain. The Twins' affinity crashes. Other members warm to you. |
| Lucky charm equipped | Superstitious NPCs comment (cosmetic only). |

**Bark volume target:** 150+ lines per main character and 40+ per crowd archetype, all with cooldowns.

---

## 9. AI Opponents

### 9.1 Principles

- AI **never cheats**: it sees only its `ObservationView`.
- Personality is expressed through play style. AI weaknesses are part of the character, not bugs.
- There are three difficulty levels. Mood (tilt, drunkenness) changes play dynamically.
- **Deterministic:** AI randomness comes from its own outcome-tier stream (§7.3).

### 9.2 Poker AI

- **Profile parameters:** VPIP, PFR, aggression factor, 3-bet %, c-bet %, fold-to-3-bet, bluff frequency, calling-station tendency, tilt sensitivity.
- **Preflop:** starting-hand ranges scaled by position and tightness.
- **Postflop:** Monte Carlo equity against estimated opponent ranges (500–2,000 samples, time-sliced across frames), compared with pot odds and implied odds. Board-texture heuristics, position awareness.
- **Opponent modeling (Hard):** tracks the player's VPIP and PFR and adjusts ranges.
- **Tournaments:** blind-level pressure and stack-size awareness. ICM is a stretch goal.
- **Hand evaluator:** a fast 7-card perfect-hash evaluator with small lookup tables. Validated against brute-force enumeration.

### 9.3 Trick-Taking AI (Euchre, Hearts, Spades)

| Difficulty | Approach |
|---|---|
| Easy | Rule-based heuristics |
| Normal | Heuristics + card tracking (voids, played cards, trump count) |
| Hard | **Perfect-Information Monte Carlo (PIMC):** sample hidden hands consistent with known voids, evaluate each legal move across the samples, pick the best average |

Partner conventions per game. Bidding heuristics tuned via simulation.

### 9.4 House-Game NPC Behavior

- **Blackjack:** basic strategy with personality deviations. The Colonel always hits 16 ("Fortune favors the bold!"). The Professor spreads bets with the count.
- **Craps:** bet menus per personality. The Colonel plays Pass + max odds + hardways. Reggie plays props. The Professor plays Don't Pass.
- **Roulette:** favorite numbers, pattern-chasing, the Baroness's Martingale.

---

## 10. Economy & Progression

### 10.1 Currency & Chips

- **Currency:** Sovereigns (Sov). You start with a 1,000 Sov invitation stake.
- **Chip colors** (US-standard for readability, each with a printed denomination and a unique edge pattern for colorblind players): 1 white · 5 red · 25 green · 100 black · 500 purple · 1,000 gold "Crown" · 5,000+ plaques.

There is one table per game type, so stakes aren't split across tables. **Each table's minimum bet stays low (1–5 Sov), and its maximum follows your rank:**

| Your rank | Table maximum |
|---|---|
| Pip | 50 |
| Knave | 200 |
| Queen | 1,000 |
| King | 5,000 |
| Ace / Crown | 25,000 |

Arranged games set their own stakes (§3.3).

### 10.2 Money Design Note

House games are **negative expected value by design** (authentic, per §7.9). Sustainable income comes from **skill games** (poker and trick-taking against NPCs), **arranged games**, **favors**, and **comps and loss rebates** at high ranks. The **economy sim** in the harness models "typical" and "reckless" players across the campaign to keep bankrolls in a fun range.

### 10.3 Going Broke (no soft-locks)

- **Pemberton's Marker:** a loan. It costs Rep until repaid. *Current build:* when the purse can't cover the smallest bet at a casino or poker table, the table offers a 500 Sov marker. The amount owed is tracked and saved; repayment and the Rep cost come later.
- **Favors:** manor errands that pay chips and double as exploration content.
- **Low minimums everywhere:** every table's minimum bet stays low, so you can always play on a short stack.
- Story beats and keys are gated by **Rep, keys and skill, never by cash alone**. An NPC with high affinity can sponsor the stake for an arranged game.

### 10.4 Reputation (Rep) & Arranged Games

Rep is separate from money, so rank progression can't be ground out on even-money bets.

| Rep source | Example |
|---|---|
| Optional side games (Game Master) | "Win a Euchre hand going alone," "Hit 10 rolls without sevening out," "Break the bank at roulette" |
| Tournaments (Game Master) | Placing in a poker tournament |
| Notable play | Big pots, perfect basic strategy over a shoe, shooting the moon |
| Social | High affinity with members, exposing the Twins |
| Exploration | Secrets, Deck of Secrets cards, lore |
| Penalties | Etiquette breaches, unpaid markers, being backed off |

### 10.5 Comps

The Order "comps" members based on play volume (authentic casino flavor): free drinks (cosmetic), priority seating, **loss rebates** at King rank (for example, 10% of your baccarat losses, paid when you color up and leave the table), and private-game invitations.

### 10.6 Cosmetics (no gameplay advantage)

Masks, attire (visible in mirrors), card backs, card protectors, gloves, the rank signet ring, and a held item while walking (drink, cigar holder, charm). **Lucky charms** change only NPC reactions.

### 10.7 The Journal

- **Per-game stats:** hands played, net, biggest win, **realized RTP versus theoretical** (honest numbers).
- **Poker hand history** with replay.
- **Tells notebook** and **NPC dossiers** (affinity, memories, favorite games).
- Lore pages, the Deck of Secrets album, rules references, and Auditor's Seal verification.

### 10.8 Achievements (examples)

*Natural* (first blackjack) · *Hot Shooter* · *Moon Shot* (shoot the moon in Hearts) · *Loner* (win going alone) · *Eighty-Sixed* (backed off by the Pit Boss) · *Secret Keeper* (all secrets) · *Full Deck* (Deck of Secrets) · *Honest Hand* (expose the Twins) · *Crowned*.

---

## 11. UX, UI & Accessibility

### 11.1 HUD States

- **Walking:** minimal. Crosshair dot, interact prompt, chips, rank crest.
- **Seated:** action bar (context keys: H hit, S stand, D double, P split, and so on), chip selector, bet totals, optional odds helper, optional text table summary.

### 11.2 Learning Support

- **Dealer walkthroughs:** the first time you sit at each table, the dealer offers a short walkthrough of the rules during real play. Ask again anytime.
- **Strategy helper** (toggle): basic-strategy hints, pot odds and equity, optimal video-poker holds. It's optional and turned off during arranged games.
- **Rules placards** at every table. A **glossary tooltip** on game terms.

### 11.3 Pace Controls

Deal speed (Relaxed / Brisk / Instant), skip animations, auto-rebet, auto-muck losing hands, and **fast-forward** for NPC-only turns.

### 11.4 Accessibility

- **Four-color deck** option, large card indices, high-contrast card faces.
- Chips carry printed values and unique edge patterns, not just color.
- **Subtitles for every bark** with speaker names, adjustable text size, and a dyslexia-friendly font option.
- **Motion comfort:** head bob and hand sway to 0, y-shear or true pitch, FOV slider, mouse sensitivity from 25 to 300%, no screen shake, reduced flicker.
- **Mouse look:** while the player walks, the mouse is captured and turns the camera. M frees it, and M or a click on the game takes it back. The game menu, seated games and dialogs free it on their own, and it's captured again afterwards. While the mouse is free, dragging with it still looks.
- **Game menu** (`ui.PauseMenu`): Esc, or Start on a controller. It pauses the world, lifts and walking guests included, and offers Resume, Settings and Quit the game (which asks first).
  - **Settings:** render resolution (§5.2), field of view, head bob and sway, shear or perspective look, mouse sensitivity, frame rate display, the master, music, effects and voice volumes, and muting in the background.
  - They take effect at once. The launcher keeps them for next time (§13.12); without it they last until the game closes.
- **Flashing lights:** lightning never flashes more than three times in any second. A setting to soften it further is planned.
- **Seated-only mode:** travel between rooms via menu for players who dislike first-person movement.
- Full input remapping, controller support, hold/toggle options.
- **Text table summary** for every game (screen-reader-friendly in a later phase).

### 11.5 Responsible Framing

No real money and no purchases. Honest stats, including realized losses. An optional gentle session-length reminder.

---

## 12. Audio

### 12.1 Music (adaptive, per room)

| Area | Style |
|---|---|
| Rotunda | Live jazz trio / string quartet (the diegetic band) |
| Card Room | Cool Deco jazz |
| Grand Salon | Big-band swing |
| Library | Solo piano / harpsichord |
| Smoking Room | Smoky noir blues |
| Clockwork Gallery | Music box / calliope |
| Tavern Cellar | Folk fiddle and accordion |
| Observatory | Celestial ambient |
| Inner Sanctum | Organ and choir |

- **Adaptive layers:** table excitement adds stems. An all-in ducks the music and brings in a tension stem.
- **Band stings** for big moments are heard across the house.
- **Phonograph:** the player can change a room's track.

### 12.2 Sound Effects

Card foley (riffle, bridge, deal snap, pitch, squeeze bend), chips (stack clack, splash, color-up), dice (tumble, back-wall hit), the roulette ball (tick rate slows with the choreographed deceleration), slot mechanics (lever, reel clunks, payout rattle), doors, footsteps per floor material, and room tone.

**The storm** (`world.Lightning`, `world.StormAudio`):

- **Rain** is three recordings mixed for where the player stands: falling in the open (the Garden Pavilion); drumming on glass, with a little of the rain outside behind it (the Conservatory, and any room with a glass roof); and through walls everywhere else, louder near windows and under the roof, almost gone in the cellar. The mix follows the player from room to room within about half a second. Out on the drive it falls in the open, and drums overhead under the porch and in the van.
- **Custom maps** get the storm if they have a front drive, or if it can be seen from inside (§13.6): through a window (the fixture, a window picture on an outside wall, or the ones beside tall front doors), glass walls, a glass roof or an open side. Without any of those they stay quiet and dry.
- **Strikes** come 10–28 seconds apart in four kinds: *near*, just past the grounds; *middle*; *crawlers*, which run along under the clouds; and distant *sheet* lightning with no bolt to see. A bolt feels its way down, lands, and most flicker once or twice more. Three in four fall where the player can see them.
- **Thunder** follows at the speed of sound: under 1.3 seconds for a near strike, up to 10 for the farthest. Each distance has its own recordings, muffled by the room the player is in.

### 12.3 Voices (Q9)

The options are short VO barks per character ("Ha!", "Blast!", "Oh ho!") or per-character gibberish voices. Full text subtitles either way.

### 12.4 Spatial Audio

Positional emitters placed in Haxen (planned; the fireplace crackle, crowd murmur, the band). Crowd noise bleeds through open doorways. Distance attenuation.

---

## 13. Technical Design

### 13.1 Stack (engine LOCKED, rest DRAFT)

| Concern | Choice | Notes |
|---|---|---|
| Language | **Haxe 4.3+** | Evaluate Haxe 5 once stable |
| Engine | **[Heaps](https://heaps.io)** (h3d / h2d / hxd / HXSL shaders) **(LOCKED)** | 3D scene for the world, h2d for the table layer, HUD and UI |
| Target | **HashLink** with SDL and OpenAL | The game runs natively on both platforms. Windows plays `game.hl` on the HashLink VM; Apple Silicon Macs compile it to C (HL/C), because the VM doesn't run there. Linux later. Steam. |
| JavaScript | **Haxen and the tests** | Haxen (§13.6) is a web page, and the unit tests also run on Node, which shows up differences between targets. The game itself has no web build. |
| Levels | **Haxen** (our own map editor, JSON maps) | Grid levels baked into 3D (§13.6) |
| Game data | **CastleDB** | Cast, barks, reaction rules, items, table configs, arranged games |
| Sprites | **Aseprite** (indexed mode) | Export sheets + JSON. Import pipeline to index textures. |
| UI | h2d + **domkit** | CSS-like styling |
| Serialization | **hxbit** or JSON | Saves. hxbit also leaves the door open to networking. |
| Tests | **utest** | Rules, RNG, evaluators |
| CI | GitHub Actions | Build HL + JS, tests, short sims per PR, long sims nightly |

**Engine decision (LOCKED 2026-09-27): Heaps.** It's a proven 3D Haxe engine with custom shaders (HXSL), native (HashLink) and web targets, and shipped commercial games. The Build look (§5) is built on top of it as a custom render pipeline (§13.5).

### 13.2 Architecture

```mermaid
flowchart TB
  subgraph LOGIC["Pure logic: no rendering, headless, fully tested"]
    RNG[rng] --> CARDS[cards & evaluators]
    RNG --> RULES
    CARDS --> RULES[games: rules engines]
    RULES --> AI[ai]
    ECON[economy & progression]
  end
  subgraph SIM["Simulation layer"]
    BUS((Event bus))
    REACT[reactions: director · mood · memory · gossip]
    WORLD[world: map · player · NPC schedule]
  end
  subgraph PRES["Presentation (Heaps)"]
    RENDER[render: Build-style pipeline]
    TABLE[table views & hands HUD]
    UI[ui · journal · automap]
    AUDIO[audio]
  end
  RULES --> BUS
  BUS --> REACT
  BUS --> ECON
  BUS --> TABLE
  REACT --> RENDER
  REACT --> AUDIO
  REACT --> AI
  WORLD --> RENDER
  TOOLS[tools: sim harness · rng dump] -.-> LOGIC
```

**Golden rule:** rules engines are pure and deterministic. `state + action + rng → new state + events`. They know nothing about rendering. This is what makes testing, simulation, replays and the reaction system possible.

### 13.3 Proposed Repository Layout

```
CrownAndCard/
├─ GAME_DESIGN.md            ← this document
├─ LICENSE                   ← AGPL-3.0 (code)
├─ LICENSE-ASSETS            ← CC BY-NC-SA 4.0 (assets)
├─ build-hl.hxml  build-hlc-mac.hxml  haxen.hxml  tests*.hxml  (sim.hxml: planned)
├─ src/
│  ├─ Main.hx
│  ├─ core/        state machine, event bus, front-desk check-in (save/load), settings and options, game log
│  ├─ rng/         ChaCha20, Xoshiro128ss, RngStream, Entropy (per target)
│  ├─ cards/       Card, Deck, Shoe, poker evaluator, blackjack totals
│  ├─ games/       pure rules engines: blackjack/, spades/ so far; grouped by family as they grow
│  ├─ ai/          poker, tricks, casino NPC policies, profiles
│  ├─ reactions/   ReactionDirector, rules, mood, memory, gossip, salience
│  ├─ world/       map format, level baking, player controller, collision, fixtures, storm, interactables, NPC schedule
│  ├─ haxen/       the map editor, §13.6
│  ├─ held/        the drink in the player's hand, §5.6
│  ├─ net/         multiplayer tables, §13.13
│  ├─ art/         procedural placeholder art (until real Aseprite art exists)
│  ├─ render/      render resolution and frame, HXSL shaders (palette/shade, billboard), sprite sets, hands HUD, post
│  ├─ table/       seated views per family, chip & card presentation (for now in ui/: *TableUI, CardFaces)
│  ├─ ui/          menus, HUD, journal, automap
│  └─ audio/
├─ res/            sprites, textures, palettes & shade LUTs, audio (Ogg Vorbis: audio/music, audio/weather, the range's shots), fonts
├─ art-source/     full-size art masters and their prompts
├─ data/           CastleDB (.cdb)
├─ res/maps/       map files: manor.json (the built-in manor), §13.6
├─ tests/          utest suites, and checks of the running game (game/) and of Haxen (browser/)
├─ tools/          sim harness, rng dump (PractRand), asset scripts, rng reference, lint
├─ native/         the game as built (generated): game.hl and the HashLink runtime
├─ web/            haxen.html, the map editor (haxen.js is generated)
├─ launcher/       game launcher: Windows (C#, .NET Framework 4.8), and the Mac one in mac/ (Avalonia, .NET 10), §13.12
├─ installer/      Inno Setup script for the Windows installer, §13.12
└─ docs/           per-game specs and art bible, split out as this doc grows
```

### 13.4 Key Interfaces (sketch)

```haxe
/** Every table game is a pure, deterministic state machine. */
interface TableGame<S, A> {
  function newRound(state:S, rng:IRng):Array<GameEvent>;
  function legalActions(state:S, seat:Int):Array<A>;
  function apply(state:S, seat:Int, action:A, rng:IRng):Array<GameEvent>;
  function awaiting(state:S):Awaiting;          // Seat(i) | Dealer | Resolve | RoundOver
  function observe(state:S, seat:Int):Dynamic;  // ObservationView: hidden info removed
}

enum GameEvent {
  RoundStarted;
  BetPlaced(seat:Int, spot:String, amount:Int);
  CardDealt(to:Target, card:Card, faceUp:Bool);
  DiceRolled(values:Array<Int>);
  WheelResult(pocket:Int);
  ActionTaken(seat:Int, action:String);
  HandResolved(seat:Int, result:HandResult, net:Int);
  PotAwarded(seats:Array<Int>, amount:Int, handName:String);
  RoundEnded;
}
```

### 13.5 Rendering Pipeline

1. **World pass** → 3D scene to its own color target with depth, at the render resolution (§5.2):
   - Walls, floors and ceilings sample **index textures** (nearest), then the **shade LUT** at `shade = areaShade + distance × visibility − lights`.
   - Maps with more than 8 lights carry their light in the mesh, worked out when they load (`world.LightField`, §13.6). Smaller ones pass their lights to the shader.
   - Sprites are cylindrical billboards (face), wall- or floor-aligned quads. The frame is chosen by angle (§5.3). Alpha-test cutout, plus two translucency levels.
   - Mirrors use a reflected-camera pass. The parallax sky is drawn by direction from the eye, on a box around the grounds (`render.SkyShader`, §5.3).
2. **Seated composite** (when seated): depth-of-field on the world target, then the felt tableau layer.
3. **Hands HUD** layer (h2d).
4. **UI** layer (h2d, or outside the frame for "HD text").
5. **Post:** optional bloom, vignette, dithering.
6. **Frame:** steps 1 to 5 land in one image at the render resolution (`render.LowResView`). The 2D layers are laid out on the 360-line grid and drawn at the frame's own density.
7. **Upscale** to the backbuffer with nearest-neighbor sampling, filling the screen (§5.2). Optional CRT filter at output resolution.

**Window.** The player build uses borderless fullscreen on the primary display. Switching applications leaves the desktop resolution alone. The separate developer build accepts `--dev-windowed` for local testing. Its F8 console supports position and object inspection, safe teleportation and testing walkthrough mode and lightning. See [Native debugging](README.md#native-debugging).

**Pacing:** the game waits for the display's refresh itself (`core.FramePacer`), because OpenGL's vsync ran far below it on some drivers.

### 13.6 World Data & Level Baking

- **Haxen authoring (decided 2026-09-28, replacing LDtk):** maps are made in **Haxen**, the project's own map editor (`src/haxen/`, built with `haxe haxen.hxml` into `web/haxen.html`). It's a web page, which the launcher's HAXEN button opens in a window of its own. It edits a top-down plan:
  - **Rooms:** cells painted with room keys. Each room has floor and ceiling heights, measured from the ground floor, plus textures and shade.
  - **Walls:** `#` cells.
  - **Props:** boxes with base and top heights, a shape (a plain box, a column, a railing, a round table and more, listed in `MapData.KINDS`), textures, and solid / walk-on-top / invisible flags.
  - **Pictures:** portraits, signs, doors, rugs and the painted fronts of furniture, from `res/manor/`. They hang on walls and the sides of props, or lie flat on floors and tabletops. Pictures on a prop move, copy and delete with it.
  - **Fixtures:** built set pieces placed by an anchor (`world.Fixtures`): the front doors, the front drive, front desk, fountain, grand stairs, curved twin stairs, basement stairs, lift, dumbwaiter, game tables, card table, roulette table, private party table, four-poster bed, garden chess, archery targets, velvet rope, potted plants and windows. Each brings its geometry, art and interaction (leave, check in, sit down, play chess). A map can hold several garden chess boards, on any floor; each keeps its own game. Game tables pick a game and turn in quarters. Windows go in an outside wall of a room at least 6 m high and face into it. The rest keep their manor orientation. All but the windows and the front drive can stand on any floor.
  - **The front drive** goes with front doors in the map's southernmost wall, and lies outside the grid: a rectangle of open ground south of it that people can walk on (`GridMap.grounds`). Its cars and open doors stand at any angle, so they collide as turned boxes (`GridMap.Block`) instead of props. A map without the fixture plays as before, with painted doors.
  - **Floors:** a list of the house's floors, one plan each, sharing the room list (see below).
  - **Secret rooms:** a room can be marked as one in the map file. Its panel then sets what's in it and where its glass wall goes, and the map's panel makes those walls glass or solid (§4.5).
  - **Everything else:** guests (art, facing, and a walk route or rounds with stops and chairs), point lights, chandelier sprites and the player start.
  - **Tools:** undo and redo, snapping, and a problems list that runs the same checks the game uses (`world.MapData.check`), with each problem locatable on the plan.
- **Storeys:** a map has a ground floor plan and any number of others above and below it, each a plan over the same grid. **All heights are world heights**, in meters from the ground floor. A room's own floor and ceiling say how high it sits, and guests, fixtures and the start say how high they stand (`z`). `#` on an upper or lower storey means no room there, so a tall hall is one room drawn once, and what's above or below shows through stairwells, galleries and atriums.
  - **Haxen's Floors panel** lists the floors from the highest down, numbered as on a lift (1, G, B1). It adds one above the highest or below the lowest, 3.6 m away and empty, and deletes, renames and raises them. Raising a floor takes its rooms and everything on it along. PageUp and PageDown change floors. The next floor down shows faintly, and cells where a taller room from another floor comes through are hatched. A room painted on a second floor gets a copy at that floor's height, so changing one doesn't change the other. New things stand on the floor in view.
  - **Checks:** rooms on two storeys that fill the same space are flagged, with the storey named.
  - **In the game:** asked with the player's feet height, a cell gives the room holding that height (`world.GridMap`). Walls are drawn between rooms at each height, with gaps where rooms on other storeys open into the same heights. Desks, tables and doors only answer someone on their own storey. Stairs (the fixtures, or walk-on props), lifts and dumbwaiters carry the player between storeys. Windows only go in the ground floor's walls.
- **Map files:** versioned JSON (`format: "crown-and-card-map"`, `version: 3`). `res/maps/README.md` describes every field. The manor itself is `res/maps/manor.json`, first drawn by `tools/manor/build_manor.py`. Custom maps are files in `%LOCALAPPDATA%\CrownAndCard\maps\<name>.json`, saved through the launcher's local API (`api/maps`), or kept in browser storage when Haxen runs without the launcher.
  - **Older files still load.** Two releases wrote different files called version 2: 0.26.012's has storeys as above, and 0.26.005's measures each floor's rooms and things from that floor's `elevation`. The latter is turned into storeys at world heights when it loads, and `.` cells (open to the floor below) become `#`. Version 1 files load too. Haxen saves them all as version 3, which older releases can't open.
- **Playing a map:**
  - **Launcher:** the MAP button picks the manor or any custom map for PLAY. Haxen's Play test starts a real launcher session on the map it's editing (`api/playtest`).
  - **Loading:** the game takes the `map` option and falls back to the manor, with a notice, if a custom map is missing or fails its checks.
  - **Reserved name:** "manor" is the built-in map.
- **Light:** maps with more than 8 lights have their light baked when they load, from every light in reach with line of sight. Smaller maps keep the shader's 8 live lights, and the first manor's surfaces (§5.9).
- **Later:** diagonal cells for 45° walls, floor-height zones, doors and sector movers, secrets, triggers, sound emitters, NPC schedule points and turning the other fixtures. These are all planned Haxen additions.
- **Bake step:** generate wall quads from grid edges, floor and ceiling quads with heights, and step and stair geometry. Batch by texture.
- **Coordinates:** meters, Z up, +X east, +Y north. The camera is set right-handed, so facing north puts east on the right.
- **Collision:** 2D circle-versus-segment against the wall grid, with step-height rules. It's simple and robust, and it's Build-like.
- **NPC navigation:** A* on the grid with steering. Seats are reservable slots.
- **If rooms need freeform shapes**, Haxen can grow a polygon-sector mode later. The grid is the Phase 0–2 choice.

### 13.7 Save System: Checking In at the Front Desk (LOCKED)

- **Saving happens in one place:** talk to Mr. Quill at the front desk in the Entrance Hall and sign the **Guest Register**. There is no save-anywhere and no autosave.
- **Save slots are pages in the Register.** Each page shows your mask, rank and Sovereigns.
- **Loading** a save puts you at the front desk, just after checking in.
- **You can't check in mid-hand.** Stand up from your table and walk to the Entrance Hall. It's one room from the hub, so it's never far.
- **Contents:** profile, bankroll, rank, Rep, keys, collectibles, relationships and memories, **RNG states**, Journal stats. *Current build:* check-ins, rooms visited, the purse (Sovereigns) and Pemberton's marker; a new member starts with the 1,000 Sov stake. RNG states aren't saved yet, so each visit starts fresh shoes.
- **A page that can't be read** (a crash or a disk error) doesn't cost the purse: the game falls back to the page saved before it, kept beside it as `guest-register.json.bak`, and says so on arrival. A page from a newer version of the game is left alone and never overwritten.
- **Settings** save separately and immediately. They aren't part of the game state.
- Versioned save files with migrations.
- **Quit and crash protection:** open question Q12.

### 13.8 Tooling & Debug (all `#if debug`)

- In-game console: give chips, set rank, teleport to room, spawn NPC.
- **RNG inspector:** stream states, peek at the next N cards (debug only).
- **Force-outcome** commands for testing reactions ("deal the player a blackjack").
- **Reaction debugger:** shows the query, the matched rules and why the winner won.
- **Sim harness** (headless CLI): run N rounds per game with bot strategies, output realized edge, variance, chi-square and confidence intervals. Also AI-vs-AI poker tournaments for tuning, and the economy sim.
- **RNG dump tool:** streams raw output to a file or stdout for PractRand.
- **Film tool** (`tools/film/film.py`): films the running game along a script of shots, frame by frame and out of sight, with gliding cameras or the player walking on real key presses. For showing changes; not in the game that ships.

### 13.9 Performance Targets

- 60 FPS minimum at 1080p output on integrated GPUs (Intel Iris Xe class). Unlocked frame rate option.
- Whole manor resident in memory (< 1 GB). Room transitions are seamless (no loading screens).

### 13.10 Build & CI

- `haxe build-hl.hxml` (the fullscreen game), `build-dev.hxml` (developer controls), `haxen.hxml` (the editor), `tests.hxml`, `tests-js.hxml` and `tests-sprites.hxml`. `tools/build_mac.sh` compiles the game on a Mac. `rebuild.bat` builds everything on Windows. `tests/game/game_checks.py` tries keys, mouse, controllers and menus in the running game, and `tests/browser/haxen_checks.py` does the same for Haxen. `sim.hxml` is planned.
- **Releases:** `tools/release.ps1` builds, packages and publishes the Windows release. It needs the manor's pictures, which aren't on GitHub, and stops at once without them. So does the **Release (Windows)** GitHub Actions workflow, which would run the unit tests and then that script. `launcher/mac/package.sh` makes the Mac disk image.
- **Planned:** GitHub Actions on every PR: build the game and Haxen, utest on both targets, the determinism test, short RTP sims, and a lint that bans `Std.random` and `Math.random`.
- **Planned, nightly:** long RTP sims plus a PractRand run.

### 13.11 Licensing (LOCKED)

| What | License | File |
|---|---|---|
| **Code:** `src/`, `tests/`, `tools/`, `*.hxml`, shaders | GNU **AGPL-3.0** | `LICENSE` |
| **Assets:** `res/` (art, audio, palettes, maps in `res/maps/`), `data/` (cast, barks, game data), `docs/`, this document | **CC BY-NC-SA 4.0** | `LICENSE-ASSETS` |

The README explains the split for visitors.

- **File headers:** code files start with `// SPDX-License-Identifier: AGPL-3.0-or-later`. Asset sidecar and data files use `CC-BY-NC-SA-4.0`.
- **The author can still sell the game** (Steam and so on). Licenses bind other people, not the copyright holder.
- **In-game legal notice (to do):** an About page in the game menu (§11.4) will show the copyright, the no-warranty notice, both licenses and a link to the source code. The AGPL expects interactive programs to show these notices.
- **Online features:** multiplayer tables (§13.13) are hosted by a player's own launcher, and every player runs the same AGPL build, so everyone already has the source. If a hosted relay or lobby server ever ships, its users must be offered that server's source code.
- **Contributions:** set up a **contributor license agreement (CLA) before accepting outside code or assets.** Without one, the author loses the ability to sell builds containing contributors' work, or to link it with proprietary platform SDKs such as Steamworks and console SDKs.
- **Dependencies:** Heaps, HashLink, the Haxe standard library and CastleDB are MIT-licensed, which is compatible with AGPL. The launcher's music decoder, stb_vorbis, is MIT or public domain, and the Mac launcher's window toolkit, Avalonia, is MIT. HashLink's own release brings the libraries the game runs on (SDL, OpenAL and others), which keep their licenses. Any new code dependency must be AGPL-compatible (MIT, BSD, Apache-2.0, LGPL or GPLv3 all qualify). Third-party assets such as fonts and sound effects must allow redistribution, and they keep their own licenses.

### 13.12 Game Launcher (LOCKED)

A small launcher sits in front of the game. On Windows it's `CrownAndCardLauncher.exe` (`launcher/`), written in C# for the .NET Framework 4.8 that ships with Windows 10 and 11, so it needs no runtime installed. A per-user Setup exe installs it with its decoder DLL, the menu music, the game and its HashLink runtime, and Haxen.

**On a Mac** (Apple Silicon), `Crown & Card.app` (`launcher/mac/`) is the same launcher: the code in `launcher/src`, with a window of its own made with Avalonia on .NET 10. It comes as a disk image with everything inside. It isn't notarized yet, and it's updated by hand.

| Feature | How it works |
|---|---|
| **News** | Reads posts from davidkendig.info through its WordPress REST API, with the RSS feed as a fallback. Shows all posts by default; a launcher setting can narrow it to one category. The last good copy is cached for offline use. Links only open if they point at the site. |
| **Settings pass-through** | Graphics (render resolution, FOV, head bob, look style, mouse sensitivity, FPS counter) and audio (master, music, effects, voices, mute in background). Passed as `--key=value` arguments, using the same keys the game reads (`src/core/Settings.hx`). The game clamps every value. What the player changes in the game menu (§11.4) comes back through `api/settings` and is saved here. The storm and the range's shots follow Master and Effects; Music and Voices wait until the game has any. |
| **Error tracking** | The launcher runs a tiny HTTP server on 127.0.0.1 only, behind a random per-launch token. The game (`src/core/Telemetry.hx`) posts a state heartbeat every 5 seconds (room, position, heading, FPS, view size) and start, error and quit events. The launcher writes one folder per session under `%LOCALAPPDATA%\CrownAndCard\sessions\` and keeps the last 30. Each session ends as OK, errors reported, crashed or unknown. The Reports tab shows them and can copy a text report. **Nothing is uploaded.** The game refuses telemetry URLs that aren't local. |
| **Game log** | The game writes a log (`src/core/GameLog.hx`): window, display and controller changes, slow frames, uncaught errors with their stack, and every play at the tables that the table can see. The launcher shows it live in its own window, with filters and a search, and keeps it with the session as `session.log`. The **LOG** button opens it, and Reports opens a past one. The launcher drains both output streams before finalizing a session, preserves errors even without a corresponding event and records the exit code. Run without the launcher, the game writes `%LOCALAPPDATA%\CrownAndCard\logs\game.log`. |
| **Launch** | Starts the game: `CrownAndCard.exe`, or `hl.exe` + `game.hl`, next to the launcher or in its `native\` folder. The launcher waits for the game to report in before minimizing, so the game opens in front. |
| **A slow or failed start** | Building the manor takes seconds on a fast PC and a minute or more on a slow one, and nothing may look like a black, dead window meanwhile. The game shows a loading screen first (`src/ui/LoadingScreen.hx`) and may take as long as it needs. If it can't start (no OpenGL 3.2, an error before the first picture), it ends with an exit code, and the launcher says so, with the reason from the game's log. |
| **Menu music** | Loops the menu theme (`music\menu-loop-dark.ogg`, shipped next to the exe) seamlessly. It follows the Master × Music sliders, fades out while the game runs (and in the background when "Mute in background" is on), and has an on/off switch in the header. Decoded by stb_vorbis in `cc_vorbis.dll` (also shipped next to the exe) and played through the Windows waveOut API. |
| **Installer** | Inno Setup (`installer/CrownAndCard.iss`) builds `CrownAndCard-Setup-0.YY.BBB.exe`, with the game and Haxen in it. It has one page, with the desktop icon's checkbox and **Install**, and opens the launcher when it's done. It installs per user into `%LOCALAPPDATA%\Programs\CrownAndCard` with no admin prompt, adds a Start menu entry, an optional desktop icon and a standard uninstaller, and closes a running launcher through Windows Restart Manager. Over an older version it removes the web build that came with it. `launcher\build.ps1 -Package` checks the packaged files first (`tools/check_package.py`): everything the game needs must be there, of the right version, with every library either packed along or part of Windows. |
| **Updates** | Checks https://github.com/DavidKendig/CrownAndCard for the latest release (tag `v0.YY.BBB`) at startup (a setting turns this off) and offers anything newer. Installing always needs the player's click: the launcher downloads that release's Setup exe, verifies the SHA-256 digest GitHub publishes, runs it and exits. A development copy inside a git checkout only reports the new version. Releases are published with `tools/release.ps1`. |
| **Antivirus** | Behavior-based antivirus (Bitdefender's Advanced Threat Control flagged 0.26.001) reacts to malware-like patterns. So the launcher never unpacks and loads code at run time, never rewrites or relaunches its own exe, and never scans or kills other processes; updates go through the installer. Signing the exe and installer (for example Azure Trusted Signing, or SignPath's free open-source program) is the remaining step to stop unsigned-file warnings. |
| **Versioning** | `version.json` holds **0.YY.BBB**: 0, the two-digit year, then a build number from 001 (`python tools/version.py bump`; a new year resets it to 001). The game, the launcher and the release tag all read it. |
| **Maps & Haxen** | The **MAP** button picks what PLAY starts: Dodriec Manor or a custom map from `%LOCALAPPDATA%\CrownAndCard\maps`. It can also start the chosen map in walkthrough mode (§4.8) and open that folder. **HAXEN** opens the map editor, a web page served by the launcher, in an app window of its own (Chrome if installed, otherwise Edge, in guest mode with its own data folder), which saves maps and runs play tests through the local API (§13.6). Starting the launcher a second time brings the open one forward. |
| **Controller** | The launcher reads XInput (Apple's GameController on a Mac): A or Start plays, LB/RB switch tabs, Y toggles the music. The game reads controllers itself through SDL: Xbox, PlayStation, Switch and others; with more than one, the last to connect plays. In the game, the left stick (or d-pad) moves, the right stick looks, LB or L3 runs, R3 or Y re-centers the view, A interacts and Start opens the game menu. |

### 13.13 Multiplayer Tables (DRAFT, started 2026-09-29)

**Not open yet:** until this is finished, a velvet rope closes the Private Party's doorway, and its table can't be taken in any map. To open it, set `Level.MULTIPLAYER_OPEN` and take the rope out of the map (`tools/manor/build_manor.py`).

Friends with the same build sit at one card table together. **Multiplayer lives at the Private Party table** (behind the two guards off the Ballroom Casino, §4.3): taking its empty chair (F / A) opens a menu to **host a table**, **host over the internet** or **join a table** with a code. While seated, the manor goes on behind a dimmed backdrop; leaving the table ends the session and stands the player up in the room. There is no shared manor: other players are only ever seen at the table. The first game is **Texas Hold'em**; empty seats can be filled with house players (PokerAi).

**Connecting (host + join code).** No server to run or pay for.
- **Host a table:** the player's launcher listens on TCP port **47724**, and the table's lobby shows a **join code**: the host's address, the port and a random session key, in 16 characters (`XXXX-XXXX-XXXX-XXXX`, Crockford base32).
- **Join a table:** friends type or paste the code at their own Private Party table (keyboard; Ctrl+V pastes). Their launcher connects, sends the key, its build number and the player's name; the host refuses a wrong key, a different build, or a full table (6 seats).
- On the same home network the code just works. **Host over the internet:** the host forwards port 47724 on their router and types their public address, so the code carries it instead of the home-network address. Windows Firewall asks the host once to allow the launcher.
- The name at the table is set in the launcher's Settings ("Name at multiplayer tables"; the Windows account name to start with).
- **Star topology:** guests only ever talk to the host. The host's launcher relays messages and stamps each one with the sender's id, so no one can speak for another player.
- **The game asks, the launcher connects** (§13.12). Through the local server the game starts and ends sessions (`api/net/host`, `api/net/join`, `api/net/leave`, `api/net/state`), then `api/net/events` streams session events (server-sent events) and `api/net/send` posts messages. Games never open network connections themselves. The launcher has no multiplayer controls of its own; it ends any session when the game window closes.

**Coming and going:** a player who leaves during a hand keeps the chair until the hand is over. A guest who arrives while every chair is taken by the hand waits, and gets a house player's or a leaver's chair afterwards. Only guests who were dealt in check the deal.

**Who runs the table.** The host's game is the dealer: it runs the rules engine (`games.poker.PokerTable`), accepts each guest's actions for their own seat only, and sends every player a view with only the cards that player may see. House players are run by the host.

**Fair dealing (shared seed, §1.2 Honest Games, §7.11).** No one, the host included, can choose the deck:
1. Before each hand the host picks a secret 32-byte seed and sends only its SHA-256 hash (the **commitment**).
2. Every guest answers with a fresh random 32-byte seed of their own.
3. The deck is shuffled by ChaCha20 seeded with SHA-256(host seed ‖ each guest seed in seat order). The host can't steer it, because it committed before seeing the guests' seeds; a guest can't steer it, because they never see the host's seed.
4. When the hand ends, the host reveals its seed. Every guest's game checks it against the commitment, **replays the whole hand** from the seeds and the action log, and confirms its own cards, the board and the payouts. A mismatch is shown to everyone at the table.

Limit: during a hand the host's computer holds the deck (it has to deal it), so a host who inspects their own game's memory could see hidden cards. Commit-reveal proves the deal wasn't chosen, not that no one peeked. Full "mental poker" cryptography, where no single machine ever holds the deck, is a possible later step.

**Chips.** Multiplayer chips are separate from the single-player purse: everyone sits down with the same session stack (1,000). Nothing won or lost at a multiplayer table touches the Guest Register.

**Not yet:** internet play without port forwarding (a relay), finding hosts on the network automatically, more games, and rejoining after a dropped connection.

---

## 14. Development Roadmap

### 14.1 Phase Map

```mermaid
flowchart LR
  P0["Phase 0<br/>Pre-production<br/><i>design lock · tech & art spikes</i>"]
  P1["Phase 1<br/>Foundations<br/><i>headless core: RNG, cards,<br/>rules engines, sim harness</i>"]
  P2["Phase 2<br/>Vertical Slice<br/><i>Entrance Hall + Casino + Saloon,<br/>Blackjack & Roulette, 4 characters</i>"]
  P3["Phase 3<br/>Alpha<br/><i>all systems, all rooms greyboxed,<br/>T2 games, campaign skeleton</i>"]
  P4["Phase 4<br/>Beta<br/><i>content complete: T3 games,<br/>full cast & art, story, audio</i>"]
  P5["Phase 5<br/>Release<br/><i>polish, ratings, Steam</i>"]
  P6["Phase 6<br/>Post-launch<br/><i>T4 games, mods, extras</i>"]

  P0 --> P1 --> P2 --> P3 --> P4 --> P5 --> P6
  P0 -. "art test & render spike<br/>feed the slice" .-> P2
```

**Critical path:** RNG → cards & shoe → blackjack rules → table framework → seated view + hands HUD → Reaction Director v1 → **vertical slice**.

### 14.2 Phases, Deliverables & Exit Criteria

#### Phase 0: Pre-production
- [ ] Sign off this GDD (resolve the §17 open questions)
- [x] **Render spike:** Heaps project, 360p target with nearest upscale, walk a greybox room, mouse look with y-shear *(done; the frame is now 480 or 720 lines, §5.2)*
- [ ] **Sprite spike:** 8-angle billboard from 5 drawn angles, face, wall and floor sprites, indexed texture + shade-LUT shader *(face sprites, palette swaps and shade LUT done; wall and floor sprites to do)*
- [ ] **Seated view spike:** felt tableau + hands HUD + readable cards (validates §5.7)
- [x] **RNG spike:** ChaCha20 passing RFC 8439 vectors *(interpreter and JS pass; HashLink still to run)*
- [ ] **Art test:** master palette, one character (walk, idle, 6 table reactions, head overlays), one room texture kit, one blackjack table, hands
- [ ] Research simulated-gambling age ratings and storefront policies
- **Exit:** *"A pixel-art guest standing in a candlelit room looks right, and you can read the cards."* Style and tech approach locked.

#### Phase 1: Foundations (headless, no graphics needed)
- [ ] `rng`: ChaCha20, xoshiro128\*\*, streams and forks, entropy, save state, full test plan (§7.9) *(done except HashLink entropy and the PractRand run)*
- [ ] `cards`: Card, Deck, Shoe (cut card, penetration), blackjack totals, 7-card poker evaluator *(Card, Deck and Shoe done)*
- [ ] Game framework: `TableGame` interface, events, observation views
- [ ] Rules engines: **Blackjack** and **Roulette** (table rules + common variants)
- [ ] Sim harness v1 + economy sim skeleton
- [ ] CI: builds, tests, determinism test, RNG lint *(tests, cross-target determinism check and `tools/lint_rng.py` exist, and the release workflow runs the tests; a workflow for every change to do)*
- **Exit:** RTP sims match theory. The determinism test passes. 100% rules test coverage for T1 games.

#### Phase 2: Vertical Slice
- [ ] Entrance Hall + Ballroom Casino (cage, Pemberton) + Saloon (bar), at near-final art quality
- [ ] Front desk clerk (Mr. Quill): check-in saving and loading via the Guest Register
- [ ] Blackjack and Roulette fully playable seated (bets, dealing, choreographed wheel)
- [ ] Hands HUD. Walk and sit transitions.
- [ ] Characters: Pemberton, the Colonel, the Professor, Harlan Voss (Pit Boss). Reaction Director v1 with ~40 rules.
- [ ] Chips and economy basics, settings v1, audio pass v1
- [ ] The Game Master with one arranged game (the ♠ key path, stubbed)
- **Exit:** a 20–30 minute session that 5+ outside playtesters call fun. Reactions noticeably land.

#### Phase 3: Alpha
- [ ] Poker engine + **Texas Hold'em** with AI profiles and tells
- [ ] **Craps**, **Euchre** (trick engine), **Baccarat**
- [ ] All rooms greyboxed. Suit Keys, ranks, Rep, and the Game Master's arranged games (story, rank, side, tournaments).
- [ ] NPC schedule (never reads as a clock; §3.2), crowd and excitement, gossip, memory, the Pit Boss's heat
- [ ] Automap, Journal v1, dealer walkthroughs
- [ ] Signature game *Crown & Card* designed and paper-prototyped
- [ ] Integration hooks for the metagame / ARG schedule (§3.4; spec lives in the separate document)
- **Exit:** the full campaign skeleton is playable from Pip to Crown with placeholder content.

#### Phase 4: Beta (content complete)
- [ ] T3 games (Hearts, Spades, Stud, Draw, Three Card Poker, Chemin de Fer, Video Poker, Slots, Liar's Dice, Big Six, Chuck-a-luck, *Crown & Card*)
- [ ] Full cast art and barks (§8.10 volume targets). Final environment art for all rooms.
- [ ] Secrets, the Deck of Secrets, lore, story beats, the sponsor reveal
- [ ] Music and adaptive layers, VO or gibberish voices, spatial audio
- [ ] Accessibility complete (§11.4). Localization-ready strings.
- [ ] Balance: economy sim, AI tuning, Rep curve
- [ ] Performance targets met on minimum spec
- **Exit:** content complete, no blocker bugs, a full campaign playtest by 10+ people.

#### Phase 5: Polish & Release
- [ ] Bug fixing, playtest iteration, UX polish
- [ ] Steam page, achievements, cloud saves, trailer
- [ ] Age-rating submissions (ESRB/PEGI/IARC)
- [ ] Linux build, notarized macOS build, Steam Deck verification *(an Apple Silicon build and launcher exist, §13.12)*
- **Exit:** ship.

#### Phase 6: Post-Launch
- [ ] T4 games, starting with the ones players ask for most
- [ ] New rooms or visiting-guest events (themed, inside Dodriec Manor)
- [ ] **Mod support:** custom maps from Haxen *(maps done: made, saved, shared as .json files and played from the launcher)*, plus CastleDB data packs (Build's mapping community is the spirit here)
- [ ] Online multiplayer tables *(started early, 2026-09-29: host + join code, Texas Hold'em, §13.13)*

---

## 15. Feature Backlog (MoSCoW)

| Feature | § | Priority |
|---|---|---|
| First-person walking hub + themed rooms | 4 | **Must** |
| HD pixel Build-style renderer (sprites, shade LUT, y-shear) | 5 | **Must** |
| Hands HUD | 5.6 | **Must** |
| ChaCha20/xoshiro RNG with test plan | 7 | **Must** |
| T1 + T2 games | 6 | **Must** |
| Reaction Director + mood + affinity | 8 | **Must** |
| Economy, ranks, Rep, going-broke safety net | 10 | **Must** |
| Free-play tables, one per game type per room | 3.3 | **Must** |
| The Game Master & arranged games (the only story path) | 3.3 | **Must** |
| Dealer walkthroughs, strategy helper | 11.2 | **Must** |
| Core accessibility (four-color deck, subtitles, motion comfort) | 11.4 | **Must** |
| Front-desk check-in saving (Guest Register) | 4.2, 13.7 | **Must** |
| Suit Keys + secrets | 4.4–4.5 | **Should** |
| NPC schedule (never reads as a clock) | 3.2 | **Must** |
| Crowd & excitement, NPCs copying bets | 8.7 | **Should** |
| Tells + tells notebook | 8.9 | **Should** |
| Pit Boss heat / card counting | 8.8 | **Should** |
| Gossip network | 8.4 | **Should** |
| Journal with realized RTP | 10.7 | **Should** |
| T3 games | 6 | **Should** |
| Light narrative + sponsor mystery | 2.5 | **Should** |
| Automap | 4.7 | **Should** |
| Deck of Secrets collectible | 4.5 | **Could** |
| Auditor's Seal (commit-reveal) | 7.11 | **Could** |
| Mirrors with the player sprite | 5.3 | **Could** |
| Phonograph music control | 12.1 | **Could** |
| Baccarat squeeze interaction | 6.4 | **Could** (done 2026-12-28) |
| CRT and other post filters | 5.11 | **Could** |
| Player cheating mechanic (mark cards, palm chips; risk expulsion) | n/a | **Could** (Q5) |
| Online multiplayer tables | 13.13 | **Could** (in progress) |
| Mod support | 14 (P6) | **Won't (v1)** |
| Real money, purchasable chips, loot boxes | 1.5 | **Never** |

---

## 16. Risks & Mitigations

| # | Risk | Impact | Mitigation |
|---|---|---|---|
| 1 | **Scope:** 18 launch games | High | Engine families (§6.2), priority tiers, a minimum-viable launch of 11 games, per-game Definition of Done |
| 2 | **Sprite art volume** (~200 frames × 15 characters) | High | Mirrored angles, head-overlay expressions, front-only dealers, palette-swapped crowd, modular masks. Possibly trim the cast. |
| 3 | **Poker AI quality** | High | Start with rule-based + Monte Carlo. Tune via AI-vs-AI sims. Personalities make quirks read as character. |
| 4 | **Card readability at pixel resolution** | Med | Hybrid seated view (§5.7), large indices, four-color deck, text summary. Validated in Phase 0. |
| 5 | **Cross-target determinism bugs** | Med | `Int32` discipline, CI determinism test, no floats in outcome paths |
| 6 | **Motion sickness** (y-shear, bob) | Med | Comfort options, seated-only mode |
| 7 | **Ratings and storefront policy** for simulated gambling | Med | Research in Phase 0. No chip monetization. Clear "no real money" messaging. |
| 8 | **Heaps learning curve** / sparse docs | Med | Early spikes, study the samples and community, keep the renderer small and custom |
| 9 | **Reaction fatigue** (repetitive barks) | Med | Cooldowns, novelty weighting, bark volume targets, arbitration limits |
| 10 | **Small-team burnout** | High | Early vertical slice, ruthless tiering, headless-first logic |

---

## 17. Open Questions & Decision Log

### 17.1 Open Questions

| # | Question | Recommendation |
|---|---|---|
| Q1 | Era and aesthetic? | 1920s Art Deco party in a Victorian-gothic manor ("The Gilded Hour") |
| Q2 | Internal resolution: 640×360 or 480×270? | **Resolved 2026-12-26:** screens are laid out on a 640×360 grid and drawn at 480 lines, or 720 as a setting (§5.2). |
| Q3 | Story weight: light mystery or pure sandbox? | Light, optional mystery (§2.5) |
| Q4 | Save-scum policy? | Persist RNG state (§7.8) |
| Q5 | Can the player cheat? | Post-launch "Could." Catching cheaters is in scope for v1. |
| Q6 | Platforms? | PC (Steam) first: Windows and Apple Silicon Macs, fullscreen for players. No web build (2026-12-28). Consoles later. |
| Q7 | Team size and timeline? | Needed to put dates on the roadmap |
| Q8 | Multiplayer ever? | **Resolved 2026-09-29: yes, multiplayer tables** (host + join code, shared-seed dealing, §13.13). No shared manor for now. |
| Q9 | Voices: VO barks, gibberish or text only? | Short VO barks + subtitles |
| Q10 | Level format: LDtk grid or a custom sector editor? | **Resolved 2026-09-28: a custom editor, Haxen,** with versioned JSON grid maps (§13.6). |
| Q11 | Signature game *Crown & Card*: pitch (a) or (b)? | Paper-prototype both in Phase 3 |
| Q12 | Checking in is the only save. Should quitting also leave a one-time suspend save (deleted when you resume) so closing the game never loses progress? | Yes. It can't be used to reload outcomes, so it keeps check-in as the real save. |
| Q13 | Where does the metagame / ARG design doc live? | Outside this repo if the repo will ever be public, so the ARG isn't spoiled |
| Q14 | The Observatory used to hold high-limit copies of Hold'em and Baccarat. With one table per game type and no stakes tiers, what should it hold? | Chemin de Fer, one grand table (reuses the baccarat engine). Alternative: move Baccarat there from the Card Room. *Since then the casino holds both (§4.3), and the manor has no Observatory (Q16).* |
| Q15 | Does the Game Master have a name and a backstory tie-in (for example, to the sponsor mystery)? | Leave it to the story pass |
| Q16 | The new manor (§4.1) has no Rotunda, Card Room, Grand Salon, Smoking Room, Clockwork Gallery, Tavern Cellar, Observatory or Inner Sanctum. Where do the suit keys, rank unlocks, Game Master, Notice Board, Hall of Mirrors, crest lift and Pemberton's Post go, and what are the two spare rooms for? | Undecided. The Library, the Private Party, the wine cellar and the spare rooms are the natural candidates for locked or hidden places. |

### 17.2 Decision Log

| Date | Decision | By |
|---|---|---|
| 2026-09-27 | Game is written in **Haxe** | David |
| 2026-09-27 | Theme: **secret-society game night**, first-person, central hub with themed rooms | David |
| 2026-09-27 | Art style: **HD pixel art with a Build-engine sprite effect** | David |
| 2026-09-27 | RNG must be high quality → ChaCha20 (outcomes) + xoshiro128\*\* (FX) proposed | Proposed |
| 2026-09-27 | Engine: **Heaps** ([heaps.io](https://heaps.io)) | David |
| 2026-09-27 | **No time of day:** no clock, no day/night cycle, no night-based campaign structure. Chapters follow rank instead. | David |
| 2026-09-27 | Setting: the whole game takes place in **Dodriec Manor** | David |
| 2026-09-27 | Saving: **check in with the front desk clerk** at the manor entrance. No autosave. | David |
| 2026-09-27 | A scheduled **metagame / ARG plot** will be implemented. Its details stay out of this doc and live in a separate document. | David |
| 2026-09-27 | **No end-of-night tally and no visible clock.** The player is perpetually in the world, with no separate game modes. NPCs follow a schedule that must never read as a nightly clock. | David |
| 2026-09-27 | **No selectable game modes.** Every room is free play with one table per game type. The story advances only through games set up by talking to the **Game Master**. | David |
| 2026-09-27 | Licensing: **AGPL-3.0 for code, CC BY-NC-SA 4.0 for assets** (§13.11) | David |
| 2026-09-27 | A **Windows launcher** shows davidkendig.info news, passes graphics and audio settings through, records game state for error tracking, and launches the game (§13.12) | David |
| 2026-09-27 | **Versioning 0.YY.BBB** (year, then build number), starting at **0.26.001**. The launcher **self-updates from GitHub releases**, and the game and launcher get **controller support** (§13.12). | David |
| 2026-09-27 | After an antivirus detection, 0.26.002 ships an **Inno Setup installer**. Updates run through it with the player's OK, and the launcher avoids malware-like runtime behavior (§13.12). | David |
| 2026-09-28 | The Card Room table gets an **E / green-A prompt** and a **game menu** that seats the player at the chosen game. **Blackjack and Spades** are the first two playable games. Until the Library exists, Spades is played at the Card Room table (§4.3, §6.4). | David |
| 2026-09-28 | **Texas Hold'em, Five-card draw, Go Fish, Slapjack, War and Solitaire** join the table menu. The last four are new to the catalog as parlour games. The camera's look range grows to **±75°**, with y-shearing kept for the first ~31° (§5.5). The README lists each game with a link to its rules source. | David |
| 2026-09-28 | **Haxen**, a browser map editor opened from the launcher, replaces LDtk (resolves Q10). The manor moves into `res/maps/manor.json`, and its set pieces become placeable fixtures. The game plays any map chosen in the launcher, and Haxen play-tests through it (§13.6, §13.12). | David |
| 2026-09-28 | **Classic (Hong Kong-style) and Riichi Mahjong** join the card table on the tile art kit (`games.mahjong`). Riichi follows the WRC rules without abortive draws, chankan or nagashi mangan. The launcher now **streams the controller** (XInput) to the game, since Steam's desktop layout and browser gamepad rules could hide it. Windowed play shows a **16:9 frame**, and fullscreen fills the screen (§5.2). | David |
| 2026-09-28 | A placed guest **always faces the way it's placed** unless the map says otherwise: character sheets drawn turned toward screen-right are mirrored on import to the face-sprite convention (§5.3). Haxen guests gain **Turns** (turns to face the player) before **Turns slowly** (spins in place); the two are exclusive (§13.6). | David |
| 2026-09-29 | **Multiplayer tables** start (resolves Q8): one player's launcher hosts and friends join with a code; tables only, no shared manor; Texas Hold'em first; the host's game deals, and every hand is shuffled from a **shared seed** (host commitment plus guest seeds) that guests verify by replaying the hand (§13.13). | David |
| 2026-09-29 | Multiplayer **moves from the launcher to the Private Party table**: its empty chair opens host / host over the internet / join. The launcher keeps the network session but loses its MULTIPLAYER button; the player's name moves to its Settings (§13.13). | David |
| 2026-09-29 | The launcher opens the web build in **Chrome, falling back to Edge**, because Edge's browsing controls take the controller from the game (§13.12). | David |
| 2026-12-25 | **The manor is redesigned** from the owner's floor plan: a château entrance hall with curved twin stairs, a ballroom casino that holds every casino game, a conservatory with garden games, and an upper floor and wine cellar (§4.1–4.3). It replaces the first manor as the game's map; the first is **kept unchanged** as `manor-original`. | David |
| 2026-12-25 | **Walkthrough mode** (F4) for checking the size of the house: measurements, a floor plan to jump around from, speed and ghost settings (§4.8). | David |
| 2026-12-25 | **Painted art for every surface** of the new manor, reusing the game's existing art where it fits and painting the rest in the same style (§5.9). The Entrance Hall goes back to the first manor's **deep red**, replacing the redesign's cream and green (§4.2). | David |
| 2026-12-25 | Each game has **its own table in the world** instead of the Card Room's one menu table (§4.3). The map format moves to version 2, with storeys, pictures and turned tables (§13.6). | Proposed |
| 2026-12-25 | The player's hand is **drawn at real size** (about half again as big as before), holding an empty glass that the game pours a **moving drink** into: it sloshes, spills over the rim, and can be filled and sipped (§5.6). | David (request), details proposed |
| 2026-12-25 | **Better rain and lightning:** the storm gets branching bolts, clouds lit from inside, and light through the windows (§5.4). Its synthesized sounds are replaced by **field recordings**, limited to public-domain and CC0 ones so the repo can redistribute them and builds can be sold (§12.2, §13.11). | David (request), details proposed |
| 2026-12-25 | The **cashier moves** to the ballroom corner by the Entrance Hall and the Saloon, and the ballroom's two outside walls get **windows** like the hall's, as a fixture that custom maps can use too (§4.2, §4.3). **New walking guests** keep the standing guests' proportions, with eight steps instead of four (§5.8). | David |
| 2026-12-25 | **Claude Van Darn** joins the cast, in a dress uniform inspired by the French Foreign Legion. He stands, walks and sits in the west spare room (§4.3, §5.8, §8.1). His role, personality and games are undecided. | David |
| 2026-12-25 | The **Target Range** rack lends a USMC M16A4. First-person PNGs replace the drink while the rifle is out. Stepping through the doorway returns it automatically (§5.6). | David (request), details proposed |
| 2026-12-25 | The M16A4's sprites come from a **rigged, realistic Blender model** instead of hand-painted layers. Its HD renders are reduced to the game's pixels and palette, with animated firing and reloading (§5.6). | David |
| 2026-12-25 | The M16A4's reload will end with the left hand **smacking the bolt catch with an open palm**. The HD key poses are done (`art-source/weapons/reload-stills`), and the sprite frames come later (§5.6). | David |
| 2026-12-26 | The Target Range's rack also lends an **M60**, an **M9** and an **FN P90**, made like the M16A4: a rigged, realistic Blender model for each, reduced to sprites. The M60 and P90 fire automatically, and every reload has its own open-palm smack (§5.6). | David (request), details proposed |
| 2026-12-26 | **The first manor is removed** from the game, the launcher's MAP button and Haxen, which reverses keeping it as `manor-original` (2026-12-25). It stays in git history. Small custom maps keep its textures, stairs and card table (§4.3, §13.6). | David |
| 2026-12-26 | **Keyboard:** Q turns the player counterclockwise and E clockwise, and **F replaces E** as the interact key (§4.6). F also chooses in menus and at the tables, so the prompts always show one key. In ghost mode, X goes down instead of F (§4.8). | David (request), menus and X proposed |
| 2026-12-26 | The new manor is released as **0.26.012**, for Windows, before the features of 0.26.005 (its own game window, in-game menu, resolution setting, direct PlayStation and Switch controllers, Haxen's Floors panel, the Mac build) are merged into it (§13.12). The build number skips ahead; the next release continues from 012. | David |
| 2026-12-26 | **0.26.005's features and the new manor are merged into one game.** One map model: storeys, with every height in world meters. The format moves to version 3, which still reads 0.26.005's maps with `floors`, and Haxen gets its Floors panel back (§13.6). The redesigned manor is the one built-in map; what 0.26.005 added to the first manor (bedrooms, basement, salon) can be placed in custom maps (§4.1, §5.9). The mouse is captured for looking and Esc opens a game menu, as in 0.26.005, while Q, E and F work as in 0.26.012 (§4.6, §11.4). Everything is drawn into one frame at 480 or 720 lines (§5.2). Both the native and the web build ship, and the launcher plays the native one first (§13.1, §13.12). | David (request), details proposed |
| 2026-12-26 | **0.26.013** is the first release of the merged game. On another PC 0.26.012 showed only a black window; the likely reason is that its page stays black for as long as loading takes, and for good if something fails. Now a loading screen, or the reason in words, takes the place of black; the launcher offers the browser window when the native one can't start; and the installer is one page (§13.12). | David (request), details proposed |
| 2026-12-28 | The Entrance Hall gets **grand double doors** into the Ballroom Casino and the Conservatory. The **slot machines move** to the wall between those doors and the cashier's cage, which is 1.6 m shorter and gains a staff door, so the cashier can get out (§4.2). The **Dining Hall's windows are see-through**, with the same curtains, frames and leading as before (§5.4). | David (request), details proposed |
| 2026-12-28 | The house gets a **second floor of offices and conference rooms and a third floor of bedrooms**, over the low rooms only (§4.1). **Back stairs** at the north end climb toward the front. The library's lift stays between floors 1 and 2, and a new **elevator** runs between 2 and 3. A **dumbwaiter** in the kitchen's northeast corner serves the cellar, both upper halls and a **secret room** on each upper floor, whose contents can be swapped (§4.5). Their walls are glass until release. The second floor has women's and men's bathrooms, and every bedroom has its own. The Saloon's ceiling comes down from 4.5 to 4.1 m to make room for the floor above. | David (request), details proposed |
| 2026-12-28 | **The eight casino games that only had a table can be played:** Baccarat, Chemin de Fer, Three Card Poker, Video Poker, Seven-Card Stud, Liar's Dice, Chuck-a-luck and the Big Six Wheel. All keep to bets of 1–50 or a 100 Sov buy-in, print or state their odds, and have their house edges counted out by tests (§6.4, §7.9). | David (request), details proposed |
| 2026-12-28 | **Native game only.** Windows and Apple Silicon players use fullscreen. A separate local developer build has windowed play and an F8 console. The launcher records native crashes through the last line of output. Haxen stays a web page and starts native play tests (?5.2, ?11.4, ?13.1, ?13.5, ?13.12). | David (request) |
| 2026-12-28 | **The Private Party is roped off** with a velvet rope until multiplayer is finished. Its table is closed too, in every map (§4.3, §13.13). | David (request), details proposed |
| 2026-12-28 | **Garden chess is playable** on the Conservatory's board, without stakes, seen from above in the room itself instead of in a seated view, because the set already stands there at its real size. The opponent has three strengths, never resigns or offers a draw, and thinks in positions rather than seconds, so a game is the same on every PC. Draws by repetition and after fifty moves are automatic, since there's no arbiter to claim them from (§6.4). | David (request), details proposed |
| 2026-12-28 | **Mahjong tiles turn as in the published rules:** Riichi by the World Riichi Championship rules of 2025, Classic by the World Series of Mahjong (Zung Jung) rules, which come from Hong Kong and print it exactly. Claimed discards leave the pond, kongs can be robbed and a riichi hand can declare a closed kong, which replaces "no chankan" of 2026-09-28. Riichi still needs 1,000 points and four tiles in the wall, although the WRC dropped both, because most tables play them (§6.4). | David (request), details proposed |
| 2026-12-28 | **Commission** at Baccarat and Chemin de Fer is counted exactly and collected in whole Sovereigns, rounded up. Rounding each bet would make small ones free or overcharge them (§6.4). | Proposed |
| 2026-12-28 | **Seven-Card Stud is fixed limit** and has its own engine beside the no-limit one. The betting rules share almost nothing, and the multiplayer replays depend on the no-limit engine. Robert's Rules of Poker decide where Pagat is silent (§6.4). | Proposed |
| 2026-12-28 | In Liar's Dice **ones are wild and rank above sixes**, there's no "spot on" call and no special round for one die, and the last one with dice takes the pot, with no house cut (§6.4). | Proposed |
| 2026-12-28 | Chuck-a-luck pays 1, 2 and 3 to 1, and the Big Six Wheel's Crown and Spade pay 45 to 1. Its stops are the ones painted on the ballroom's wheel, and a test reads them back off the picture (§6.4, §7.9). | Proposed |
| 2026-12-28 | **Craps:** the Pass line after the come-out and Come bets with a number are contract bets, and Place and Hardway bets are off on the come-out. Before, leaving the table refunded losing bets, and Place bets had a large edge for the player (§6.4). | Proposed |
| 2026-12-28 | In **War** the winner's own cards go under first, and in **Egyptian Rat Screw** the last player to play takes a pile nobody can slap. Without these, almost half of all War deals and 9% of the Rat Screw games never ended (§6.4). | Proposed |
| 2026-12-31 | **A drive leads to the front of the manor** (§4.1): gates, an avenue and a circular drive to the front doors, round a large fountain with a peeing cherub. Limousines and cars stand along it, as boxy chassis whose skins are painted later, and a Ford-style delivery van is backed up to the front doors, open, to walk into. | David (request), details proposed |
| 2026-12-31 | Because the front doors now open onto the drive, the **question about leaving the manor moves to the gates** at its far end (§4.2). Maps without a drive keep it at the front doors. | Proposed |
| 2026-12-31 | The **delivery van is a Ford Transit passenger van** with the medium roof and the extended body, and more cars stand down the drive (§4.1). Ford only sells the extended body with the high roof, so its measurements are a mix of two real models. | David |
| 2026-12-31 | **Two of the cars are classic American cars** (§4.1), one on the loop and one on the avenue. They're shaped after a 1959 Cadillac, because tail fins still say "classic" on a bare chassis. | David (two classics), model proposed |

---

## 18. Glossary

| Term | Meaning |
|---|---|
| **Build engine** | Ken Silverman's 1990s 2.5D engine (*Duke Nukem 3D*, *Blood*, *Shadow Warrior*). Sector-based worlds with sprite actors. |
| **Face / wall / floor sprite** | Build's three sprite alignments: camera-facing, flat on a wall, flat on a floor |
| **Palookup / shade table** | Palette lookup tables that map (color index, shade level) to a darker color. Build's lighting model. |
| **Visibility** | Per-area value controlling how fast shade increases with distance |
| **Y-shearing** | Build's look-up/down technique: shifting the horizon instead of rotating the camera |
| **Mixels** | Mixed pixel sizes on screen, which we avoid |
| **Texel density** | Texture pixels per world meter |
| **RTP / house edge** | Return to player / the house's expected profit per unit wagered |
| **Penetration** | How deep into the shoe cards are dealt before reshuffling |
| **Heat** | Pit Boss suspicion of card counting |
| **VPIP / PFR / AF** | Poker stats: voluntarily put money in pot, preflop raise %, aggression factor |
| **Tilt** | Emotional play after losses |
| **PIMC** | Perfect-Information Monte Carlo, a sampling technique for hidden-information card AI |
| **Salience** | How noteworthy an event is to a given character |
| **Choreographed outcome** | The RNG decides first, then the animation is solved to match |
| **Color up** | Exchanging small chips for larger denominations when leaving a table |
| **Marker** | A casino credit line / loan |
| **Check-in** | Saving the game by signing the Guest Register at the front desk |
| **Free play** | Sitting down at any table to play normally, with no story stakes |
| **Game Master** | The NPC who sets up arranged games. The only way to advance the story. |
| **Arranged game** | A game the Game Master sets up at a normal table, with specific opponents, terms and a prize |
