# Creatures — notes for future sessions

Creatures is an original monster-collecting RPG in the spirit of a GBA game, built with Godot 4 (GDScript only). Android is the first target. iOS should later export from this same project. Keep the project text-based: scenes (`.tscn`), scripts (`.gd`), and JSON. Do not add binary scene formats or a second language runtime.

## Original creatures

Every creature is an original animal, plant, fossil, or folklore being. Never copy a Pokémon design, name, move, or cry, and never make a creature basically human.

- The player and town NPCs are people. Creatures are not.
- Folklore beings (chaneque, alux, curupira, the whistler) stay animals, plants, objects, or beasts. No human bodies, clothes, or faces.
- Concept sheets in `concept-art/` are reference art only. They are not loaded at runtime. The folder has a `.gdignore` so Godot will not import or export them.
- Starter battle and overworld sprites are cropped from those sheets by `tools/crop_starter_sheets.py` and snapped to `data/palette.json`. `tools/generate_content.py` still writes the placeholder set under `assets/battle/`; do not rerun it over the cropped starters.

## Style

- Base resolution **480×270**, stretch mode `viewport`, aspect `keep`, **integer** scale.
- **16px** tiles. Overworld characters are 16×24. Battle sprites are **96×96**.
- Nearest-neighbor filtering. No smooth scaling of pixel art.
- One master palette (`data/palette.json`). New tiles and sprites use only those colors.
- English is the source language and the default on every device. The phone's locale is ignored. Spanish is used only after the player picks it in Options, and that choice is stored in `user://settings.json` and in the save. Creature names are always the English names, even in Spanish. Location names have an English form (Dawn Town, Alba Path) and a Spanish form. UI and dialogue go through `tr()` and `locale/ui.csv`.

Art and audio slots are listed in `docs/ART_SPEC.md` and `docs/AUDIO_SPEC.md`. Replace those files in place. Do not invent a second path for the same sprite.

## Layout

```
project.godot          Godot 4.8 project, main scene is the title
scenes/                title, starter choice, overworld, battle, evolution
scripts/autoload/      Data, Game, Save, Sfx, Ui, Touch
scripts/battle/        formulas, progression, battle scene
scripts/world/         Dawn Town v2 and Route 1 field scene
scripts/overworld/     shared grid helpers for the original slice maps
scripts/ui/            widgets and the pause menu
data/                  creatures, moves, types, items, maps, slice, palette
locale/ui.csv          English + Spanish UI and dialogue
assets/                generated tiles, sprites, font, sounds
concept-art/           reference JPG sheets (ignored by Godot)
reference/             source roster: canvas, names, jobs, overrides
tools/generate_content.py
tools/build_android.sh
tests/smoke.gd         headless data and rules check
tests/boot.gd          headless scene load
```

Autoloads, in order: `Data`, `Game`, `Save`, `Sfx`, `Ui`, `Touch`.

## Data

Regenerate JSON and placeholder art from the reference files:

```
python3 tools/generate_content.py
```

That overwrites `data/`, `assets/battle/`, tiles, the font, and placeholder sprites. It does **not** overwrite `locale/ui.csv`. Edit map geometry in `build_maps()` inside the generator (or edit `data/maps/*.json` and do not regenerate maps).

The design roster is 211 creatures in `reference/names.json` (English and Spanish). Every non-legendary has 3 stages; the five legendaries are a single stage. Lines 173–211 are three-stage lines. Dribbit, Squallop, and Tlalodon (#209–211) are a wild concept line and are not starters or encounters. Painted lines live in `concept-art/`. `data/creatures.json` is the implemented subset that already has battle stats. Only those species can be sent into battle. `data/roster.json` points at the design list. Important fields:

- `id`, `number`, `name_en`, `name_es`, `types`
- `stats` (`hp`, `atk`, `def`, `spa`, `spd`, `spe`) — generated, not from the design doc
- `evolution`: `method` is `level`, `friendship`, `stone`, `trade`, `special`, or `none`. Only `level` is executed in the game. `level` is the canonical level from the roster.
- `learnset`: `{level, move}` rows. Movepools are generated from the creature's types.
- `design_en`, `design_es`, `concept_art`, `where`, `base` — art and world direction

`data/types.json` is the 17-type chart. An attacking type lists the defenders it hits for 2× (`strong`), 0.5× (`resist`), and 0× (`immune`). Dual types multiply. The chart is parsed from `reference/canvas-src-v4.txt` and must stay faithful to it.

`data/slice.json` is vertical-slice tuning, not canon:

- Starters are Mosslet (Flora), Xolspark (Blaze), and Capybub (Tide), level 5.
- Their **first** evolution is forced to **level 6** so it can be seen quickly. The canonical level (16) stays on the creature. Later stages are unchanged.
- XP is multiplied by 3.
- Eyegrub still evolves at its real level, 6.

Type ids: Plain, Blaze, Tide, Flora, Volt, Frost, Brawl, Venom, Terra, Gale, Mind, Swarm, Stone, Spirit, Drake, Shade, Alloy.

## Maps

Maps are JSON grids. Characters:

| Char | Meaning | Walk |
| --- | --- | --- |
| `,` | short grass | yes |
| `.` `+` | path, warp | yes |
| `~` | tall grass, encounters | yes |
| `H` | spring, press A to heal | yes |
| `f` | flowers | yes |
| `#` | tree | no |
| `w` | water | no |
| `R` `W` `D` | roof, wall, door | no |
| `F` | fountain rim | no |
| `S` | sign | no |
| `c` `=` | cliff, fence | no |

Dawn Town (`dawn_town`, Pueblo Alba) connects south to the Alba Path (`route_1`). Tall grass on the route rolls Eyegrub, Cavylet, Mockling, Embossum, and rarely Owlcoon.

## Rules of the slice

- Grid movement, one tile at a time, with collisions against solid tiles and NPCs.
- Touch: on-screen D-pad, A (confirm), B (cancel / open the menu). Keyboard: arrows or WASD, Z/Enter/Space confirm, X/Esc cancel.
- Battles are turn-based. Damage uses level, power, the physical or special stat pair, STAB 1.5, the type chart, a small random roll, and a 1/16 critical. Stages from Brace, Focus, and Haste run from -6 to +6.
- Catching uses a Lurepod. Lower HP is easier. A full party of 6 sends the creature to the Meadow, which the pause menu can withdraw from.
- Running uses a speed comparison that gets easier each attempt.
- Fainting forces a switch. If the whole party faints, the player is healed at the town spring.
- Save file is `user://save.json` (JSON, version 1).

Not in the slice, on purpose: trainer battles, fishing, day and night, abilities, held items, status ailments, friendship / stone / trade evolution, and more than these two maps.

## Android

`tools/build_android.sh` installs or reuses JDK 17, the Android command-line SDK (platform-tools, build-tools 36.1.0, android-36), Godot 4.8, and the official export templates, then writes a debug keystore **outside the repo** and exports an arm64 debug APK. Do not commit keystores, `local.properties`, or SDK zips.

The export preset is `export_presets.cfg`, preset name `Android`, package `com.dawncreatures.game`. Gradle is off; the official prebuilt template is used. Only `arm64-v8a` is enabled. `project.godot` turns on ETC2/ASTC texture compression because the Android exporter rejects the project without it.

## Checks

```
godot --headless --path . -s res://tests/smoke.gd
godot --headless --path . -s res://tests/boot.gd
```

Smoke covers the roster, the type chart, damage, catching, the level-6 starter evolution, map connectivity, translations, and save/load. Boot loads every gameplay scene and waits until the battle command menu exists.
