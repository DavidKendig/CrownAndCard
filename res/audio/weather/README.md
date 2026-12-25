# The storm's sounds

SPDX-License-Identifier: CC-BY-NC-SA-4.0

Rain and thunder cut from field recordings. **Every recording is public domain under [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)**, checked on its own page on 2026-12-25, so the repo can redistribute it and builds can be sold. CC0 asks for no credit; the recordists get one anyway.

| File | What it is | Recordings |
|---|---|---|
| `rain-open.ogg` | Standing in the rain: drops on leaves and wet ground | [Rain, Heavy, Falling on Leaves](https://freesound.org/people/CHallSmith/sounds/870824/) by CHallSmith, over [Jonction-Rain-on-plants](https://freesound.org/people/Morti_morti_/sounds/881551/) by Morti_morti_ |
| `rain-glass.ogg` | Under the conservatory's glass | [Rain on skylight window, interior](https://freesound.org/people/TRP/sounds/616530/) by TRP, over [rain on greenhouse](https://freesound.org/people/bruno.auzet/sounds/660701/) by bruno.auzet |
| `rain-indoors.ogg` | Through the manor's walls and roof | [Rain, Indoors, Skylights](https://freesound.org/people/yfjesse/sounds/734236/) by yfjesse, over [Strong Rain on Roof from Inside of the Room](https://freesound.org/people/Erbsland-Music/sounds/428603/) by Erbsland-Music |
| `thunder-near-1.ogg` | A crack, then a long roll | [Extreme Thunder Impact - Munich Trudering](https://freesound.org/people/TSP-Talk/sounds/844420/) by TSP-Talk |
| `thunder-near-2.ogg` | A tearing double crack | [Thunder, close crack light rain](https://freesound.org/people/TRP/sounds/717909/) by TRP |
| `thunder-near-3.ogg` | A sharper, lighter crack | [Trueno_madrugada_DR100_mark3](https://freesound.org/people/Dani_S.T./sounds/693300/) by Dani_S.T. |
| `thunder-middle-1.ogg` | A boom that breaks up as it rolls | [thunder 5 dry](https://freesound.org/people/elmoustachio/sounds/476739/) by elmoustachio |
| `thunder-middle-2.ogg` | A swelling boom | [Thunder, single rolling, rain](https://freesound.org/people/TRP/sounds/616980/) by TRP |
| `thunder-middle-3.ogg` | A steady rolling boom | [Thunder #1](https://bigsoundbank.com/thunder-s2718.html) by Joseph SARDIN, BigSoundBank |
| `thunder-far-1.ogg` | A long, wide rumble | [Thunder, dry distant rolling](https://freesound.org/people/TRP/sounds/717890/) by TRP |
| `thunder-far-2.ogg` | A roll that comes back a second time | [Thunder #8](https://bigsoundbank.com/thunder-8-s3181.html) by Joseph SARDIN and Axeline T., BigSoundBank |
| `thunder-far-3.ogg` | Two slow swells | [Thunder #11](https://bigsoundbank.com/thunder-11-s3184.html) by Joseph SARDIN and Axeline T., BigSoundBank |

## Rebuilding

`python tools/build_weather.py` downloads the recordings, checks each against its SHA-256, and cuts, filters, levels and encodes them (it needs ffmpeg). The cut times, filters and levels are at the top of the script. Freesound's originals need an account, so the script uses its public high-quality previews.

- **Rain** beds are 60 seconds at -22 LUFS. They aren't loops: the game fades each pass into the next (`world.StormAudio`).
- **Thunder** is matched by its loudest moment: -10 LUFS for near, -13 for middle, -16 for far, before a limiter trims the tallest spikes. Near clips begin right at the crack, because the game plays them as the sound arrives.
