# Creatures

A small, playable slice of an original monster-collecting game. It is built with Godot 4.8 and GDScript, aimed at Android first, with the same project meant to export to iOS later.

You pick a starter in Dawn Town (Pueblo Alba), walk a short route, and battle, catch, and raise the creatures in the tall grass. One evolution is close enough to see: the starter's first change happens at level 6.

The design roster is 211 creatures (`reference/names.json`). Painted sheets in `concept-art/` are reference only. In-game pixel art, the Dawn Town and Route 1 maps, and the UI font ship in the repo. The UI font is [Press Start 2P](https://fonts.google.com/specimen/Press+Start+2P) by the Press Start 2P Project Authors, licensed under the SIL Open Font License. The license is `assets/ui/font_OFL_LICENSE.txt`.

## Play

Open the project in Godot 4.8 and press Play, or run:

```
godot --path . 
```

Controls:

- Move with the on-screen D-pad, the arrow keys, or WASD.
- **A** (the orange button, or Z / Enter / Space) confirms and talks.
- **B** (the blue button, or X / Esc) cancels and opens the menu on the map.
- The title screen can switch between English and Spanish. Creature ids stay English; the Spanish names are the ones in the roster.

What to try:

1. New Game, then choose Mosslet, Xolspark, or Capybub. The opening can be skipped.
2. Dawn Town is north of your house. Talk to people, step through doors, and jump ledges only toward the south.
3. Leave by the north exit onto Route 1. Tall grass starts battles. The shrine heals your party.
4. Trainers on the route battle when they see you. Fight, open the bag, switch partners, throw a Lurepod, or run from a wild creature.
5. The menu (B) holds the party, bag, box, and save. Options cover text speed, battle speed, auto-run, EXP share, and the touch pad.
6. After a couple of wins your starter reaches level 6 and evolves.
7. Continue on the title screen loads `user://save.json`. The game also saves on its own, and when the app is backgrounded.

A full party is six. Further catches wait in the Meadow until you withdraw them.

## Android debug APK

The debug package is `com.dawncreatures.game`, signed with a debug keystore that the build script creates under your user config directory. That keystore is not in git.

The demo APK is attached to the prerelease [v0.2.5-demo](https://github.com/dialprinter69-hue/Creatures/releases/tag/v0.2.5-demo).

### Install on a phone, no computer

The repository is private, so sign in to GitHub in the phone's browser first.

1. Open this link in Chrome (or the browser you want to use): [creatures-debug.apk](https://github.com/dialprinter69-hue/Creatures/releases/download/v0.2.5-demo/creatures-debug.apk)
2. Download the file. If GitHub shows the release page instead, tap `creatures-debug.apk` under Assets.
3. Android blocks the install until that browser is allowed to install unknown apps. Open Settings, find that browser (Chrome, for example), and turn on **Install unknown apps**. On some phones this is under Apps, then the browser, then Advanced.
4. Open the downloaded APK from the notification or the Downloads app and tap Install.
5. If Android says the app conflicts with an already installed copy, uninstall Creatures and install this APK again. A debug build cannot replace a copy signed with a different key.

### Install from a computer

On a phone, enable USB debugging and install:

```
adb install -r creatures-debug.apk
```

If a previous install of this package was signed with a different key, uninstall it first:

```
adb uninstall com.dawncreatures.game
```

The APK is arm64. It is a debug build for sideloading, not a Play Store bundle.

### Rebuild on Linux or macOS

You do not need Android Studio. You do need JDK 17, curl, unzip, and Python 3.

```
# Debian/Ubuntu
sudo apt-get install openjdk-17-jdk-headless unzip curl python3

# macOS
brew install openjdk@17
```

Then, from the repo root:

```
tools/build_android.sh
```

The script downloads Godot 4.8, the matching export templates, and the Android command-line tools if they are missing. It installs `platform-tools`, `build-tools;36.1.0`, and `platforms;android-36` into `~/Android/Sdk` (or `~/Library/Android/sdk` on macOS). Override locations with `GODOT`, `JAVA_HOME`, and `ANDROID_HOME`.

The default output is `build/creatures-debug.apk`. Pass another path if you want one:

```
tools/build_android.sh /tmp/creatures-debug.apk
```

## Data and tests

```
python3 tools/generate_content.py
godot --headless --path . -s res://tests/smoke.gd
godot --headless --path . -s res://tests/boot.gd
godot --headless --path . -s res://tests/world_rules.gd
LANG=es_ES.UTF-8 LC_ALL=es_ES.UTF-8 godot --headless --path . -s res://tests/locale_boot.gd
```

See `AGENTS.md` for the folder layout, the data formats, the palette and resolution rules, and the rule that creatures stay original animals and folklore beings.

## Slice limits

This build is the first vertical slice, not the full game.

- Dawn Town and Route 1 use the pixel-art pack. The other design creatures (211 in the concept roster) are concept sheets, not all of them have battle stats. The starter battle and overworld sprites are cropped from the concept sheets.
- Route 2, the cave, the jade ruin, and the field gate stay closed. Surf and fishing spots explain the key item they need; those items are not awarded yet.
- Trainer battles are one creature at a time, including the twins.
- Level-up evolution only. Stones, friendship, and trading are stored in the data and not executed. Starter first-evolutions are pulled down to level 6 so the scene can be tested; the canonical level is still in `data/creatures.json`.
- Movepools and base stats are generated from each creature's types. They are not hand-tuned.
- No abilities or status ailments.
