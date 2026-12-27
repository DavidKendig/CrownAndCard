# Target Range weapons

SPDX-License-Identifier: CC-BY-NC-SA-4.0

The M16A4, M60, M9 and P90 in the Target Range are rigged Blender models. Cycles renders them as realistic HD frames, and a second step turns those into the game's pixel sprites. All four share one pair of gloved hands.

| Weapon | Model | HD pictures | Reload |
|---|---|---|---|
| USMC M16A4 | [m16a4.blend](m16a4.blend) | [Hero](mockup-hero.png), [first person](mockup-first-person.png) | [17 stills](reload-stills/), [preview](reload-preview.gif) |
| M60 machine gun | [m60.blend](m60/m60.blend) | [Hero](m60/mockup-hero.png), [in the hands](m60/mockup-hands.png) | [20 stills](m60/reload-stills/), [preview](m60/reload-preview.gif) |
| M9 pistol | [m9.blend](m9/m9.blend) | [Hero](m9/mockup-hero.png), [in the hands](m9/mockup-hands.png) | [20 stills](m9/reload-stills/), [preview](m9/reload-preview.gif) |
| FN P90 | [p90.blend](p90/p90.blend) | [Hero](p90/mockup-hero.png), [in the hands](p90/mockup-hands.png) | [20 stills](p90/reload-stills/), [preview](p90/reload-preview.gif) |

Each preview plays the in-game crop at the game's speed, with a short pause before repeating. The other files here are the bare hand under the gloves ([hand-base.blend](hand-base.blend)), the blue reflection in the rifle's optic ([optic-glass.png](optic-glass.png)) and the hand-painted sprites that the first model replaced ([painted-first-version/](painted-first-version/)).

## Rebuilding

Needs Blender 5.2, and Python with Pillow and NumPy. From the project root, with `m16a4`, `m60`, `m9` or `p90` as the weapon and one job at a time:

```
blender --background --factory-startup --python tools/weapons/render.py -- m60 save
python tools/weapons/sprites.py m60
```

| Job | What it does |
|---|---|
| `save` | Builds the model again and **overwrites the blend file**. Skip it to render a model edited by hand. |
| `stills` | The HD key poses of the reload |
| `hold`, `aim`, `reload` | The HD frames for the held, aimed and reload sheets |
| `masks` | A flat picture of each frame that names its parts, so every part gets its own colors |
| `side` | The side view for the rack and its menu |
| `mockup` | The studio pictures |

Add two numbers to `stills`, `hold`, `reload` or `masks` to render only some frames: `stills 11 13` skips the first eleven and stops after the thirteenth. After changing a pose, material or light, run `stills` before `reload`, which reuses every still that is as new as the model.

The frames go to `bin/weapons`. `sprites.py` turns them into the game's sheets for the weapons you name. With no name it draws all four and the rack. `--frames-only` stops after the held and reload sheets, and `--rack` draws only the rack. Then run `haxe tests-sprites.hxml` and `haxe build-js.hxml` to validate and embed the PNGs.

## Reload stills

Each still is a transparent 2580 × 1224 PNG at three times the game's pixels, with the crosshair at (1290, 540). The width covers a 21:9 screen, so the stocks and sleeves run off the edges. Every folder has an `overview.png` that shows them all on gray. `KEYS` in each `*_moves.py` says which game frames the stills are. The renderer poses the rig for the frames between them.

**M16A4** (32 frames in 1.92 seconds)

| Still | What happens |
|---|---|
| 01-empty | At rest. The bolt is locked back on an empty magazine. |
| 02-lift | The rifle comes up and the left hand leaves the handguard |
| 03-grab, 04-pull, 05-away | The empty magazine comes out and goes down out of view |
| 06-fresh, 07-align, 08-seat | A full magazine comes up and goes home |
| 09-release | The hand lets go of the magazine |
| 10-cock, 11-swing | The open hand draws back and swings in |
| 12-smack | The palm hits the bolt catch on the rifle's left side |
| 13-drive | The hit knocks the rifle right and the bolt runs home |
| 14-rebound, 15-lower, 16-return, 17-ready | The hand comes off, turns and goes back to the handguard |

**M60** (40 frames in 3.6 seconds)

| Still | What happens |
|---|---|
| 01-empty | At rest. The belt is gone and the bandoleer hangs limp. |
| 02-hook, 03-rack | The right hand pulls the cocking handle all the way back |
| 04-latch, 05-throw, 06-open | The left hand turns the latch and throws the feed cover up |
| 07-grab | The empty bandoleer comes off |
| 08-fresh, 09-hang | A new one goes on, with its belt lying on the open palm |
| 10-over, 11-lay, 12-free | The palm lays the belt in the feed tray and slides out |
| 13-reach, 14-pull | The hand pulls the cover down over the belt |
| 15-raise, 16-smack, 17-drive | The open palm smacks the cover shut, and the gun dips |
| 18-rebound, 19-return, 20-ready | The hand goes back to the handguard |

**M9** (28 frames in 1.68 seconds)

| Still | What happens |
|---|---|
| 01-empty | At rest. The slide is locked back on an empty magazine. |
| 02-reach, 03-press, 04-drop | The left hand leaves, the thumb presses the release and the magazine falls out |
| 05-fresh, 06-align, 07-insert, 08-push | A full magazine comes up into the grip |
| 09-cock, 10-smack, 11-drive | The open palm draws back and smacks it home |
| 12-rebound, 13-over, 14-pinch | The hand goes over the top and takes the slide |
| 15-pull, 16-slam | It pulls the slide back and lets it run forward |
| 17-off, 18-return, 19-wrap, 20-ready | The hand wraps around the grip again |

**P90** (32 frames in 2.08 seconds)

| Still | What happens |
|---|---|
| 01-empty | At rest. The clear magazine is empty, with its follower at the back. |
| 02-lift, 03-squeeze, 04-tip | The left hand comes over the top, squeezes the latch and tips the magazine up |
| 05-draw, 06-off, 07-bare | It draws the magazine back and off |
| 08-fresh, 09-feed, 10-seat, 11-lower | Fifty fresh rounds go in under the sight and lie down on the receiver |
| 12-raise, 13-smack, 14-drive, 15-rebound | The open palm smacks the magazine down flat |
| 16-hook, 17-rack, 18-snap | Two fingers pull the charging handle and let it snap forward |
| 19-return, 20-ready | The hand goes back to the front grip |

## Scripts

| Script | Job |
|---|---|
| [guns.py](../../tools/weapons/guns.py) | The numbers the renderer and the sprites share: frames, crops and sheet names |
| [m16a4.py](../../tools/weapons/m16a4.py), [m60.py](../../tools/weapons/m60.py), [m9.py](../../tools/weapons/m9.py), [p90.py](../../tools/weapons/p90.py) | The weapons: parts, materials and a bone for everything that moves. The notes at the top list the bones and how far they go. |
| [m16a4_moves.py](../../tools/weapons/m16a4_moves.py), [m60_moves.py](../../tools/weapons/m60_moves.py), [m9_moves.py](../../tools/weapons/m9_moves.py), [p90_moves.py](../../tools/weapons/p90_moves.py) | How each one is held, aimed, fired and reloaded |
| [kit.py](../../tools/weapons/kit.py) | Modeling helpers and the metal and plastic materials |
| [hands.py](../../tools/weapons/hands.py) | The hands: rig, poses and how they sit on a weapon |
| [glove.py](../../tools/weapons/glove.py), [canvas.py](../../tools/weapons/canvas.py) | The kid-leather gloves: cut, seams, stitches, folds and grain, painted as height maps |
| [sleeve.py](../../tools/weapons/sleeve.py) | Shirt cuffs, cufflinks, sleeves, sleeve buttons and the signet ring |
| [scene.py](../../tools/weapons/scene.py), [look.py](../../tools/weapons/look.py) | The player's eye, the lights, the camera and the timing between poses |
| [render.py](../../tools/weapons/render.py) | HD frames at three times the game's pixels |
| [sprites.py](../../tools/weapons/sprites.py) | The sprite look: reduced, sharpened, edged and put on the palette. Also draws the muzzle flashes, the optic's reticle, the P90's ring and the rack. |

## Sprites

| Sprite | Layout |
|---|---|
| [m16a4_v2.png](../../res/sprites/m16a4_v2.png) | Five frames in a row: rest, flash, bolt back, bolt home and settling |
| [m60.png](../../res/sprites/m60.png), [m9.png](../../res/sprites/m9.png), [p90.png](../../res/sprites/p90.png) | The same five frames and then the empty weapon, three to a row |
| [m16a4_reload_v2.png](../../res/sprites/m16a4_reload_v2.png), [m60_reload.png](../../res/sprites/m60_reload.png), [m9_reload.png](../../res/sprites/m9_reload.png), [p90_reload.png](../../res/sprites/p90_reload.png) | The reload, four frames to a row |
| [m60_aim.png](../../res/sprites/m60_aim.png), [m9_aim.png](../../res/sprites/m9_aim.png), [p90_aim.png](../../res/sprites/p90_aim.png) | The six held frames again, seen over the sights |
| [m16a4_scope.png](../../res/sprites/m16a4_scope.png) | The view through the rifle's optic, 432 × 360, with the chevron's tip at (216, 180) |
| `*_flash.png` | The muzzle flash, centered on the muzzle |
| `*_profile.png` | The rack menu's side view |
| [rifle-rack.png](../../res/manor/rifle-rack.png) | The rack with all four, in the frame of the manor's [bow rack](../../res/manor/bow-rack.png) |

Held frames are 580 × 408 with the crosshair at (160, 180). Reload and aimed frames are 860 × 408 with the crosshair at (430, 180). The bottom 48 rows sit below the view until recoil lifts the weapon. A reload starts on the exact pixels of the empty weapon (except the rifle's, which has no empty frame) and ends on those of the resting one. `MUZZLES` in [WeaponArt.hx](../../src/ui/WeaponArt.hx) says where each flash goes, so update it when a hold changes.

## Optic artwork

The built-in imagegen tool generated the glass with transparency enabled using this prompt.

> Use case: stylized-concept
> Asset type: a single circular blue glass material sprite on transparent background for a retro pixel-art video game.
> A face-on, perfectly round polished midnight blue optical glass disc. Only glass, no metal rim, no casing, no other objects. Center the circle and fill 95% of the square image. Inside, inky almost-black navy glass with a luminous crescent of reflected cobalt on the upper left, a thin crisp ice blue glint along the curve at ten o'clock, a faint secondary sapphire arc low on the right, a diagonal soft cool blue reflection band sweeping across the glass from lower left to upper right. Center mostly dark. Art-directed hand-pixeled 90s game sprite, limited palette, controlled pixel clusters, slight ordered dithering at the edges of the highlights. Deep dark, not a glowing orb. Perfectly flat orthographic view. No symbols, no lettering, no markings, no shadow beneath, transparent outside the disc.

## Sources

No photo is used in the art. These, all from Wikimedia Commons, were measured for proportions:

| Weapon | Photos | License |
|---|---|---|
| M16A4 | [PEO M16A4 Rifle.jpg](https://commons.wikimedia.org/wiki/File:PEO_M16A4_Rifle.jpg) by the US Army. The optic was modeled by eye from photos of Marines. | Public domain |
| M60 | [M60 Medium Machine Gun (7414626098).jpg](https://commons.wikimedia.org/wiki/File:M60_Medium_Machine_Gun_%287414626098%29.jpg), [M60 machine gun.jpg](https://commons.wikimedia.org/wiki/File:M60_machine_gun.jpg) | Public domain |
| | [Vietnam, M-60 (10470306103).jpg](https://commons.wikimedia.org/wiki/File:Vietnam,_M-60_%2810470306103%29.jpg) | CC0 |
| M9 | [M9 Pistol (7414627354).jpg](https://commons.wikimedia.org/wiki/File:M9_Pistol_%287414627354%29.jpg), [M9-pistolet.jpg](https://commons.wikimedia.org/wiki/File:M9-pistolet.jpg), [M9 DA-SN-91-11017.jpg](https://commons.wikimedia.org/wiki/File:M9_DA-SN-91-11017.jpg), [M9 main parts.jpg](https://commons.wikimedia.org/wiki/File:M9_main_parts.jpg), [KJW Beretta M9 GBB.jpg](https://commons.wikimedia.org/wiki/File:KJW_Beretta_M9_GBB.jpg) | Public domain |
| P90 | [PS90c.png](https://commons.wikimedia.org/wiki/File:PS90c.png), [PS90d.png](https://commons.wikimedia.org/wiki/File:PS90d.png), [FN-P90 2.jpg](https://commons.wikimedia.org/wiki/File:FN-P90_2.jpg) | CC0 |
| | [P90 Cyprus.jpg](https://commons.wikimedia.org/wiki/File:P90_Cyprus.jpg), [Security guards pet a Cheetah.jpg](https://commons.wikimedia.org/wiki/File:Security_guards_pet_a_Cheetah.jpg) | Public domain |

The inside of the M60's feed follows drawings in the Army manuals TM 9-1005-224-10 and TM 9-1005-224-23&P, which are in the public domain.

The hand is "Hand - Realistic" by Dan Ulrich, from the Blender project's [Human Base Meshes](https://download.blender.org/demo/asset-bundles/human-base-meshes/) bundle 1.4.1. The bundle marks it CC0. The rig, glove, cuff and sleeve are new.
