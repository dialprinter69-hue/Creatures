# Creatures art spec

Drop-in pixel art for the vertical slice. Replace a PNG and leave the file name, pixel size, and frame layout alone. Do not add a new importer step. The game loads these paths directly and samples them with nearest-neighbor filtering.

The painted sheets in `concept-art/` are reference only. They are not loaded at runtime.

## Global rules

- Master palette: `data/palette.json`. Stay inside it. Do not add anti-aliased edges or unique colors per drawing.
- Transparency: RGBA PNG. Fully transparent pixels are empty. Do not premultiply alpha. Do not put a flat background behind a sprite.
- Filtering: nearest only. No blur, no mipmaps, no linear scale. The project stretches a 480×270 view by an integer factor.
- Outlines: 1px `ink` (`#1a120e`) on sprites that sit on a background.
- Tile size is 16×16. Overworld actors are 16×24 with the origin at the top-left and the feet on the bottom row. Battle creatures are 96×96, centered.
- Do not rename ids. A creature id is the English slug (`mosslet`, not a number and not the Spanish name).

## Tiles

`assets/tiles/tileset.png`

- 16×16 cells, 16 columns, one row (256×16).
- Index map is `assets/tiles/tileset.json`. Do not reorder cells without editing that file.

| Index | Id | Used for |
| --- | --- | --- |
| 0 | meadow | short grass, walkable, no encounters |
| 1 | path | path and warp tiles |
| 2 | tall_grass | tall grass, encounters |
| 3 | water | solid |
| 4 | tree | solid border |
| 5 | flower | walkable decoration |
| 6 | roof | solid |
| 7 | wall | solid |
| 8 | door | solid |
| 9 | fence | solid |
| 10 | cliff | solid |
| 11 | spring | walkable, heals on A |
| 12 | sign | solid |
| 13 | fountain_rim | solid |
| 14 | tall_grass_alt | second tall-grass frame, same cell size |
| 15 | path_alt | unused variant |

## UI frames and font

| File | Size | Notes |
| --- | --- | --- |
| `assets/ui/font.png` | atlas | 16×16 glyphs, nearest, no antialiasing |
| `assets/ui/font.fnt` | BMFont | `page` file is `font.png`. `lineHeight` 16, `xadvance` 16. Do not switch to a proportional TTF |
| `assets/ui/frame_text.png` | 48×48 | 9-patch. Outer 4 pixels are the border (ink, paper, gold, ink). Center is the fill and may stretch |
| `assets/ui/frame_menu.png` | 48×48 | same 9-patch rules as the text frame |
| `assets/ui/logo.png` | 220×48 | title wordmark, transparent background |
| `assets/ui/studio_logo.png` | 220×48 | opening studio card, transparent background |
| `assets/ui/icon_192.png` | 192×192 | launcher icon |
| `icon.png` | 128×128 | Godot project icon |

## Player and NPCs

Walk sheets are horizontal strips. Frame size is 16×24. Origin is the top-left. Feet are the bottom 8 pixels.

`assets/sprites/player/walk.png` is 128×24, 8 frames:

`down0, down1, up0, up1, left0, left1, right0, right1`

NPC sheets are 64×24, 4 frames, one frame per facing, no walk cycle yet:

`down, up, left, right`

| File | Who |
| --- | --- |
| `assets/sprites/npcs/elder.png` | Alma, Dawn Town |
| `assets/sprites/npcs/kid.png` | Nico, Dawn Town |
| `assets/sprites/npcs/gardener.png` | Lila, Dawn Town |
| `assets/sprites/npcs/sol.png` | Sol, Alba Path |
| `assets/sprites/npcs/hiker.png` | Teo, Alba Path |
| `assets/sprites/npcs/professor.png` | Professor Solano, the opening |

People are the only human drawings. Creatures are never human.

## Battle sprites

One file per creature id. Front and back are both required for every id in the roster. The slice only shows the ids listed below, but the empty slots for the other ids already exist so a later route does not need a code change.

- Front: `assets/sprites/battle/front/<id>.png` — 96×96, creature facing the player.
- Back: `assets/sprites/battle/back/<id>.png` — 96×96, creature facing away, used for the player's side.

Transparent background. Center the body. Leave a few pixels of padding so a 1px outline is not clipped.

### Shown in this slice

Starters and the evolution the slice can reach:

- `mosslet`, `slothbloom`
- `xolspark`, `xolblaze`
- `capybub`, `capyrill`

Wild encounters on Alba Path, plus Eyegrub's level-6 evolution:

- `eyegrub`, `owlcoon`
- `cavylet`
- `mockling`
- `embossum`

## Battle background

`assets/backgrounds/battle/grass.png` — 480×180, opaque. Drawn behind the sprites on the Alba Path. A later town or cave can add a sibling file; the slice only loads `grass.png`.

## Title and opening

All of these are 480×270 except the legendary art.

| File | Size | Use |
| --- | --- | --- |
| `assets/backgrounds/title/sky.png` | 480×270 | back parallax layer, opaque |
| `assets/backgrounds/title/hills.png` | 480×270 | middle layer, transparent above the hills |
| `assets/backgrounds/title/ground.png` | 480×270 | front layer, transparent above the ground |
| `assets/ui/logo.png` | 220×48 | wordmark on the title |
| `assets/sprites/title/legendary.png` | 128×128 | legendary silhouette on the title |
| `assets/backgrounds/cinematic/sky.png` | 480×270 | cinematic back layer |
| `assets/backgrounds/cinematic/mountains.png` | 480×270 | cinematic middle layer, transparent sky |
| `assets/backgrounds/cinematic/trees.png` | 480×270 | cinematic front layer, transparent sky |
| `assets/sprites/cinematic/legendary.png` | 128×128 | legendary silhouette in the cinematic |
| `assets/ui/studio_logo.png` | 220×48 | first card of the opening |

Parallax layers are scrolled horizontally by the game. Draw them so the left and right edges can tile, or keep the horizon flat so a slow pan does not show a seam.

## Move effects

16×16, transparent, one burst shape per type. The battle scene spawns these as particles.

`assets/fx/moves/plain.png`
`assets/fx/moves/blaze.png`
`assets/fx/moves/tide.png`
`assets/fx/moves/flora.png`
`assets/fx/moves/volt.png`
`assets/fx/moves/frost.png`
`assets/fx/moves/brawl.png`
`assets/fx/moves/venom.png`
`assets/fx/moves/terra.png`
`assets/fx/moves/gale.png`
`assets/fx/moves/mind.png`
`assets/fx/moves/swarm.png`
`assets/fx/moves/stone.png`
`assets/fx/moves/spirit.png`
`assets/fx/moves/drake.png`
`assets/fx/moves/shade.png`
`assets/fx/moves/alloy.png`

Shared sparkle used on the title and evolution screen: `assets/fx/spark.png` (8×8). Tall-grass rustle: `assets/fx/leaf.png` (8×8). Player lamp glow: `assets/fx/glow.png` (64×64, soft alpha, still from the palette).

## What the slice needs before anything else

If art arrives in pieces, replace these first. The game already runs on the generated stand-ins.

1. `assets/ui/font.png` and `assets/ui/logo.png`
2. `assets/ui/frame_text.png` and `assets/ui/frame_menu.png`
3. Title layers, studio logo, and both legendary silhouettes
4. `assets/sprites/player/walk.png` and the six NPC sheets
5. Battle fronts and backs for the eleven slice ids listed above
6. `assets/backgrounds/battle/grass.png` and the seventeen move-effect sprites
