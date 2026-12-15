# Dawn Town v3: data package

All data matches `v3-full.png` (frame 0) exactly: a re-render made only from the JSON, the tileset and the sheets differs from it by 0 pixels.

## Contents
- `dawn_town_v3.json`: the full map. `dawn_town_v3.txt` is the ASCII collision/terrain view.
- `tileset_v3/tileset_v3.png` and `.json`: the baked 16px ground tiles, deduplicated. Index = row*32 + col.
- `tileset_v3/props_v3.png` and `.json`: the atlas of every prop and building sprite actually drawn.
- `tileset_v3/anim/*.png`: animation strips (stream, pond, waterfall, fountain, smoke, papel picado, flowers, lily, butterfly, bird).
- `sprites/npcs/`: 15 new townsperson sheets plus walk sheets for the 6 existing NPCs.
- `sprites/overworld/`: 7 creature overworld sheets.
- `sprites/player/walk3.png`.

## Sheet formats (16x24 frames)
- `<name>.png`, 64x24: facing frames in the order down, up, left, right. This is the same as the v2 NPC sheets.
- `<name>_walk.png`, 128x24: down0, down1, up0, up1, left0, left1, right0, right1.
- `<name>_walk3.png`, 192x24: 3 frames per direction (idle, stepA, stepB), in the order down, up, left, right. On down/up, stepB is stepA mirrored. On left/right, stepB repeats stepA.

## Schema changes versus v2
- `version` is 3, and `tileset` points to tileset_v3. Ground tiles now include the baked prop drop shadows and the new boulder cliffs, so the tile count is higher.
- **objects**: same fields as v2, plus:
  - `draw_order`, for an exact reference render
  - optional `anim`, the key into `animated`. Object sprite keys point to `props_v3.json`.
- **New fields**:
  - `air`: smoke and papel picado sprites drawn above everything.
  - `actor_draw`: the frame-0 placement of every NPC, creature and the player, as sheet ref, frame, x, y and shadow center.
  - `actor_shadow` and `shadow_lut`: the palette-safe one-step darken.
- **ASCII codes**:
  - `D` = door (walkable warp tile)
  - `E` = north exit to Route 1
  - `v` = ledge
- **collision**: 0 = walkable, 1 = blocked, 2 = ledge (enter only moving south; you land one tile below).
- Building collision now follows the sprite silhouette. Tree collision is now the trunk only, and small props block only their base.
- **warps**:
  - Each door has its tile and an interior id.
  - Route 1 is a list of exit tiles (x 28-41, row 0) with `dest_map: route1` and `dest_tile: [17,99]`. Route 1's connection is `offset_x 17` (town x = route x + 17), and its main path (17-18) lines up with the town path (34-35).
  - The cave and the jade ruin are locked warps, each with an `interact_from` tile.
- **New gameplay fields**:
  - `ledges`, `player_start` (tile) and `player_start_px`
  - **npcs**: each has `behavior` (stand / face / wander radius / patrol path + speed), 1-3 English `dialogue` lines and an optional `gift`.
  - **creatures**: each has a behavior and `interact_text`.
  - `hidden_items` with real item names.
- **Animation and ambience**:
  - `animated`: each strip lists its file, frame size, fps, `frame_list` rects and durations, and its placements.
  - `ambient_spawners`: butterflies, bird flyovers, night fireflies.
  - `day_night`: the dawn/day/dusk/night CanvasModulate tints and the window-glass palette swap rule. Light sources are every lamp plus each lit window rect.
