# Audio

All audio ships as **Ogg Vorbis** (`.ogg`): an open, royalty-free format. Heaps decodes it itself on HashLink builds, and on the web `core.OggSound` hands it to the browser.

| File | What it is | Source | License |
|---|---|---|---|
| `music/menu-loop-dark.ogg` | Crown & Card menu loop. Plays in the launcher (§13.12). | Encoded from `C&C Menu Loop Dark.wav` (48 kHz stereo) with libvorbis at quality 6 (~192 kbps) | CC BY-NC-SA 4.0 (project asset license) |
| `weather/*.ogg` | The storm: rain in the open, on glass and indoors, and near, middle and far thunder (§12.2) | Field recordings, cut by `tools/build_weather.py`. Credits: [weather/README.md](weather/README.md) | Recordings are CC0 1.0 |
| `range-shot.ogg` | The M16A4's shot in the Target Range | Original Sound effect. Trimmed 225 ms of lead-in, raised 3 dB and faded the tail before Vorbis encoding at 48 kHz | CC BY-NC-SA 4.0 (project asset license) |
| `range-m60.ogg`, `range-m9.ogg`, `range-p90.ogg` | The other weapons' shots | Made from `range-shot.ogg` by `tools/build_range_shots.py`: another speed, weight and length for each, plus the clack of its action | CC BY-NC-SA 4.0 (project asset license) |

## Loops

The encode keeps the exact sample count of the source (9,964,800 frames, 207.600 s), so the loop point is seamless. To re-encode after editing the master:

```bash
ffmpeg -i "C&C Menu Loop Dark.wav" -map_metadata -1 -c:a libvorbis -q:a 6 -metadata title="C&C Menu Loop Dark" -metadata album="Crown & Card" res/audio/music/menu-loop-dark.ogg
```

Then run `CrownAndCardLauncher.exe --check-audio` (a dev copy reads the loop from `res/audio/music/`; release packages copy it to `music\` next to the exe) to confirm it decodes to the same length (the result goes to `%LOCALAPPDATA%\CrownAndCard\launcher.log`).
