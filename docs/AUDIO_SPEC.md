# Creatures audio spec

The game never generates sound in a shader or a synth at runtime. It plays files from the slots below. Replace a file in place. Missing files are skipped, so a half-delivered pack still boots.

Final deliveries are `.ogg` (Vorbis), one loop or one shot per slot. Until those exist, the same slot name as `.wav` is accepted. Music loops from the start of the file. SFX do not loop.

Keep music stereo or mono, 44.1 kHz. Keep SFX short and mono. No lyrics. Nothing that imitates a specific Pokémon cry or track.

## Music

Played with `Sfx.play_music(slot)`. Starting a slot that is already playing does nothing. `Sfx.stop_music()` cuts it.

| Slot | File | When it plays | Loop |
| --- | --- | --- | --- |
| splash | `assets/audio/music/splash.ogg` | Studio card | no |
| cinematic | `assets/audio/music/cinematic.ogg` | Opening parallax scene | yes |
| title | `assets/audio/music/title.ogg` | Title screen, after the cinematic | yes |
| intro | `assets/audio/music/intro.ogg` | Professor Solano's talk and the naming screen | yes |
| town | `assets/audio/music/town.ogg` | Dawn Town | yes |
| route | `assets/audio/music/route.ogg` | Alba Path | yes |
| battle | `assets/audio/music/battle.ogg` | Wild battle | yes |
| victory | `assets/audio/music/victory.ogg` | After a win, before the field returns | no |
| evolution | `assets/audio/music/evolution.ogg` | Evolution scene | yes |

## SFX

Played with `Sfx.play(slot)`. One shot.

| Slot | File | When it plays |
| --- | --- | --- |
| confirm | `assets/audio/sfx/confirm.wav` | Accept a choice, successful catch chime's quieter cousin |
| cancel | `assets/audio/sfx/cancel.wav` | Back, bump into a wall |
| menu | `assets/audio/sfx/menu.wav` | Open the pause menu |
| cursor | `assets/audio/sfx/cursor.wav` | Move a menu cursor |
| press_start | `assets/audio/sfx/press_start.wav` | Press Start on the title |
| battle_start | `assets/audio/sfx/battle_start.wav` | The slide into a wild battle |
| cry | `assets/audio/sfx/cry.wav` | A creature appears or is sent out. One shared cry until per-id cries exist |
| hit | `assets/audio/sfx/hit.wav` | A move connects |
| super | `assets/audio/sfx/super.wav` | Super-effective hit, with the screen shake |
| faint | `assets/audio/sfx/faint.wav` | HP hits zero |
| throw | `assets/audio/sfx/throw.wav` | Optional. Lurepod throw currently reuses `menu` if this file is absent |
| catch | `assets/audio/sfx/catch.wav` | A catch succeeds |
| heal | `assets/audio/sfx/heal.wav` | Spring or Berry Tonic |
| level | `assets/audio/sfx/level.wav` | Level up |
| evolve | `assets/audio/sfx/evolve.wav` | Evolution flash |

Per-type cries are optional and win over the shared cry when the file exists:

`assets/audio/sfx/cry_<type>.wav` where `<type>` is `plain`, `blaze`, `tide`, `flora`, `volt`, `frost`, `brawl`, `venom`, `terra`, `gale`, `mind`, `swarm`, `stone`, `spirit`, `drake`, `shade`, or `alloy`.

Per-creature cries, if a later pack adds them, use `assets/audio/sfx/cry_<id>.wav` (for example `cry_mosslet.wav`) and win over the type cry and the shared cry.
