# Asset sources and licences

Every asset in the repository is listed here with its source and licence. Original means made for this project, by script where a script is named.

| Path | Source | Licence |
|---|---|---|
| `assets/fonts/archivo.woff2` | [Archivo](https://github.com/Omnibus-Type/Archivo) by The Archivo Project Authors, via `@fontsource-variable/archivo` 6.0.1 | SIL OFL 1.1, text in `assets/fonts/OFL.txt` |
| `data/track_plans.json` | Original, track plans from the owner's game plan | MIT |
| `assets/audio/engines/*` | Original, firing by firing engine loops, `engines.py` in `tools/audio/` | MIT |
| `assets/audio/loops/*` | Original, tyres, rubble, scraping, wind, `loops.py` in `tools/audio/` | MIT |
| `assets/audio/impacts/*` | Original, car hits, glass, torn panels, `impacts.py` in `tools/audio/` | MIT |
| `assets/audio/weapons/*` | Original, rivet gun, dynamite, blasts, pick-up, `weapons.py` in `tools/audio/` | MIT |
| `assets/audio/demolition/*` | Original, charges, cracks, groan, fall, collapse, `demolition.py` in `tools/audio/` | MIT |
| `assets/audio/match/*` and `assets/audio/ui/*` | Original, match signals and menus, `stingers.py` in `tools/audio/` | MIT |
| `assets/audio/music/notice_*` | Original, "Notice to Quit", composed and played by `music.py`, four stems in `tools/audio/` | MIT |

## Sound

`python3 tools/audio/make_all.py` rebuilds every file (about a minute; needs numpy, scipy and ffmpeg). `python3 tools/audio/check.py` measures them all. `tools/audio/record.gd` records a bot match per bus and `mix_report.py` reads it.

Levels are whole-file LUFS for loops and the loudest 0.4 s for one-shots, true peak under -0.3 dB:

| Kind | LUFS |
|---|---|
| Engine, tyre, rubble and scrape loops | -20 |
| Wind / line alarm | -26 / -22 |
| Metal light, medium, heavy | -21, -17, -15 |
| Explosions / collapse | -12 / -10.5 |
| Masonry crack, groan, fall | -14 to -15 |
| Match signals / menus | -15 to -22 / -20 to -27 |
| Music, all four stems together | -16 |
| `assets/cars/muscle.glb` | Original, made by `tools/blender/build_cars.py` | MIT |
| `assets/cars/pickup.glb` | Original, made by `tools/blender/build_cars.py` | MIT |
| `assets/cars/buggy.glb` | Original, made by `tools/blender/build_cars.py` | MIT |
| `assets/cars/grunge.webp` | Original, made by `tools/blender/build_cars.py textures`: paint flakes, scratches and grime in red, green and blue | MIT |
| `assets/cars/sheet_normal.webp` | Original, made by `tools/blender/build_cars.py textures`: beaten sheet metal | MIT |
| `assets/cars/timber.webp` | Original, made by `tools/blender/build_cars.py textures`: weathered boards | MIT |
