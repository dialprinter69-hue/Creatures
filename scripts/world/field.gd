extends Node2D

const Rules = preload("res://scripts/world/rules.gd")
const Widgets = preload("res://scripts/ui/widgets.gd")
const Paths = preload("res://scripts/paths.gd")
const Pal = preload("res://scripts/palette.gd")

const DIR_FRAME := {"down": 0, "up": 1, "left": 2, "right": 3}
const TOWN_START := Vector2i(7, 43)

var map: Dictionary = {}
var kind := "town"
var tile := Vector2i.ZERO
var facing := "down"
var busy := false
var player: Sprite2D
var actors: Node2D
var air: Node2D
var step_frame := 0
var npcs: Array = []
var creatures: Array = []
var warps := {}
var pickups: Array = []
var signs: Array = []
var trainers: Array = []
var lines: Dictionary = {}
var anim_props: Array = []
var bunting: Array = []
var lights: Array = []
var smoke: Array = []
var objective: Label
var tint: CanvasModulate
var steps := 0
var clock := 0.0
var tint_tick := 0.0
var on_shrine := false


func _ready() -> void:
	Data.apply_language()
	Game.set_mode("overworld")
	_load_lines()
	_load_map()
	_build()
	_place_player()
	_spawn_contents()
	_apply_clock(true)
	if Game.banner != "":
		var key := Game.banner
		Game.banner = ""
		busy = true
		await Ui.lines([tr(key)])
		busy = false


func _process(delta: float) -> void:
	clock += delta
	tint_tick += delta
	_tick_motion(delta)
	_apply_clock(false)
	if busy or Game.mode() != "overworld":
		return
	if Touch.consume_accept():
		busy = true
		_finish_interact()
		return
	if Touch.consume_cancel():
		busy = true
		_finish_menu()
		return
	var dir := Touch.held_dir()
	if dir != "":
		busy = true
		_finish_move(dir)


func _finish_interact() -> void:
	await _interact()
	if is_inside_tree():
		busy = false


func _finish_menu() -> void:
	await _open_menu()
	if is_inside_tree():
		busy = false


func _finish_move(dir: String) -> void:
	await _try_move(dir)
	if is_inside_tree():
		busy = false


func _load_lines() -> void:
	var file := FileAccess.open("res://data/npc_lines.json", FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) == TYPE_DICTIONARY:
		lines = parsed


func _load_map() -> void:
	var id := str(Game.map_id)
	if id == "dawn_town":
		kind = "town"
		map = _read_json("res://town/dawn_town_v2.json")
		Sfx.play_music("town")
	elif id == "route_1":
		kind = "route"
		map = _read_json("res://route1/route1.json")
		Sfx.play_music("route")
	else:
		kind = "interior"
		map = _interior_map(id)
		Sfx.play_music("town")
	if int(Game.flags.get("world", 0)) != 2 and kind == "town":
		var start: Array = map.get("player_start", [TOWN_START.x, TOWN_START.y])
		Game.tile_x = int(floor(float(start[0])))
		Game.tile_y = int(floor(float(start[1])))
		Game.facing = "up"
		Game.flags["world"] = 2
		Game.flags["respawn"] = {"map": "dawn_town", "x": Game.tile_x, "y": Game.tile_y, "facing": "up"}
	tile = Vector2i(Game.tile_x, Game.tile_y)
	facing = str(Game.facing)
	if not Rules.in_bounds(map, tile.x, tile.y) or Rules.collision_at(map, tile.x, tile.y) == 1:
		var start: Array = map.get("player_start", [4, 4])
		tile = Vector2i(int(floor(float(start[0]))), int(floor(float(start[1]))))
	if Game.just_battled:
		Game.just_battled = false


func _read_json(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed


func _interior_map(id: String) -> Dictionary:
	var rows: Array = []
	var collision: Array = []
	var height: Array = []
	var ground: Array = []
	for y in 8:
		var text := ""
		var col: Array = []
		var hei: Array = []
		var gro: Array = []
		for x in 10:
			var door := x == 4 and y == 7
			var wall := x == 0 or y == 0 or x == 9 or y == 7
			if door:
				text += "D"
				col.append(0)
			elif wall:
				text += "X"
				col.append(1)
			else:
				text += "."
				col.append(0)
			hei.append(0)
			gro.append(0)
		rows.append(text)
		collision.append(col)
		height.append(hei)
		ground.append(gro)
	return {
		"name": _interior_title(id),
		"ascii": rows,
		"collision": collision,
		"height": height,
		"ground": ground,
		"player_start": [4, 5],
		"size": [10, 8],
	}


func _interior_title(id: String) -> String:
	match id:
		"home_interior":
			return "Your House"
		"lab":
			return "Ceiba's Lab"
		"clinic":
			return "Clinic"
		"shop":
			return "Shop"
		"chapel":
			return "Chapel"
		"cantina":
			return "Cantina"
		"rival_interior":
			return "Sol's House"
		_:
			return "Room"


func _build() -> void:
	var ground := Sprite2D.new()
	ground.centered = false
	ground.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ground.texture = _ground_texture()
	if kind != "interior":
		var shader := load("res://assets/fx/water.gdshader") as Shader
		if shader != null:
			var material := ShaderMaterial.new()
			material.shader = shader
			ground.material = material
	add_child(ground)

	actors = Node2D.new()
	actors.y_sort_enabled = true
	add_child(actors)
	air = Node2D.new()
	add_child(air)

	tint = CanvasModulate.new()
	add_child(tint)

	player = Sprite2D.new()
	player.texture = Paths.player_walk()
	player.hframes = 8 if player.texture != null and player.texture.get_width() >= 128 else 1
	player.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	player.centered = false
	actors.add_child(player)
	var camera := Camera2D.new()
	camera.position = Vector2(8, 8)
	var size: Array = map.get("size", [20, 15])
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = int(size[0]) * 16
	camera.limit_bottom = int(size[1]) * 16
	camera.enabled = true
	player.add_child(camera)
	camera.make_current()

	var hud := CanvasLayer.new()
	hud.layer = 15
	add_child(hud)
	var panel := Panel.new()
	panel.position = Vector2(8, 6)
	panel.size = Vector2(300, 36)
	panel.add_theme_stylebox_override("panel", Widgets.style())
	hud.add_child(panel)
	objective = Widgets.label(_objective_text(), Pal.PAPER)
	objective.position = Vector2(8, 8)
	objective.size = Vector2(284, 22)
	panel.add_child(objective)


func _ground_texture() -> Texture2D:
	var size: Array = map.get("size", [10, 8])
	var width := int(size[0])
	var height := int(size[1])
	var image := Image.create(width * 16, height * 16, false, Image.FORMAT_RGBA8)
	if kind == "interior":
		image.fill(Color("c4a574"))
		for y in height:
			for x in width:
				if Rules.cell(map, x, y) == "X" or Rules.cell(map, x, y) == "D":
					image.fill_rect(Rect2i(x * 16, y * 16, 16, 16), Color("5c4033") if Rules.cell(map, x, y) == "X" else Color("8a5a32"))
		return ImageTexture.create_from_image(image)
	var tileset_path := "res://town/tileset_v2/tileset_v2.png" if kind == "town" else "res://route1/tileset_r1/tileset_r1.png"
	var spec_path := "res://town/tileset_v2/tileset_v2.json" if kind == "town" else "res://route1/tileset_r1/tileset_r1.json"
	var spec := _read_json(spec_path)
	var columns := int(spec.get("columns", 32))
	var atlas_tex := load(tileset_path) as Texture2D
	if atlas_tex == null:
		image.fill(Color("6f8f4e"))
		return ImageTexture.create_from_image(image)
	var atlas := atlas_tex.get_image()
	var grid: Array = map.get("ground", [])
	for y in height:
		if y >= grid.size():
			continue
		var row: Array = grid[y]
		for x in width:
			if x >= row.size():
				continue
			var index := int(row[x])
			if index < 0:
				continue
			var src := Rect2i((index % columns) * 16, int(index / columns) * 16, 16, 16)
			if src.position.x + 16 <= atlas.get_width() and src.position.y + 16 <= atlas.get_height():
				image.blit_rect(atlas, src, Vector2i(x * 16, y * 16))
	return ImageTexture.create_from_image(image)


func _place_player() -> void:
	_move_actor(player, tile, 24)
	_set_frame(player, facing, false)


func _spawn_contents() -> void:
	if kind == "interior":
		_spawn_interior()
		return
	_index_warps()
	_spawn_props()
	_spawn_npcs(map.get("npcs", []))
	_spawn_creatures(map.get("creatures", []))
	_spawn_pickups(map.get("items", []), false)
	_spawn_pickups(map.get("hidden_items", []), true)
	for entry in map.get("signs", []):
		signs.append(entry)
	for entry in map.get("trainers", []):
		trainers.append(entry)
		_spawn_trainer_sprite(entry)
	_spawn_bunting()
	_spawn_smoke()


func _spawn_interior() -> void:
	var id := str(Game.map_id)
	warps["4,7"] = {"to": "back", "locked": false}
	var who := {"name": "Keeper", "sprite": "elder", "tile": [4, 3], "role": "waits inside", "facing": "down"}
	var spoken: Array = ["The room is quiet. Route 1 is still north of town.", "The cave and the jade ruin can wait."]
	if id == "home_interior":
		who = {"name": "Mom", "sprite": "gardener", "tile": [3, 3], "role": "home", "facing": "down"}
		spoken = _stored_lines("Mom", spoken)
	elif id == "lab":
		who = {"name": "Prof. Ceiba", "sprite": "professor", "tile": [6, 3], "role": "lab", "facing": "down"}
		spoken = _stored_lines("Prof. Ceiba", spoken)
	elif id == "clinic":
		who = {"name": "Nurse", "sprite": "sol", "tile": [4, 3], "role": "heals", "facing": "down"}
		spoken = ["Let me see your partners.", "There. The shrine on Route 1 can do this too."]
	_spawn_npcs([who])
	if not npcs.is_empty():
		npcs[0]["lines"] = spoken
		npcs[0]["heals"] = id == "clinic"


func _index_warps() -> void:
	for entry in map.get("warps", []):
		var at: Array = entry.get("tile", [0, 0])
		var key := "%d,%d" % [int(floor(float(at[0]))), int(floor(float(at[1])))]
		warps[key] = entry


func _spawn_props() -> void:
	var props_path := "res://town/tileset_v2/props_v2.json" if kind == "town" else "res://route1/tileset_r1/props_r1.json"
	var image_path := "res://town/tileset_v2/props_v2.png" if kind == "town" else "res://route1/tileset_r1/props_r1.png"
	var spec := _read_json(props_path)
	var sprites: Dictionary = spec.get("sprites", {})
	var atlas := load(image_path) as Texture2D
	if atlas == null:
		return
	for entry in map.get("objects", []):
		var name := str(entry.get("sprite", ""))
		if not sprites.has(name):
			continue
		var rect: Dictionary = sprites[name]
		var region := AtlasTexture.new()
		region.atlas = atlas
		region.region = Rect2(float(rect.x), float(rect.y), float(rect.w), float(rect.h))
		var node := Sprite2D.new()
		node.texture = region
		node.centered = false
		node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var feet := float(entry.get("sort_y", float(entry.get("y", 0)) + float(entry.get("h", 0))))
		node.position = Vector2(float(entry.get("x", 0)), feet)
		node.offset = Vector2(0, float(entry.get("y", 0)) - feet)
		actors.add_child(node)
		var lower := name.to_lower()
		if "fountain" in lower or "smoke" in lower or "fall" in lower:
			anim_props.append({"node": node, "base": node.position.y, "phase": float(anim_props.size())})
		if "lamp" in lower or "candle" in lower:
			_add_light(node.position + Vector2(float(rect.w) * 0.5, float(rect.h) * 0.4), 1.3)


func _spawn_npcs(rows: Array) -> void:
	for entry in rows:
		var at: Array = entry.get("tile", [0, 0])
		var spot := Vector2i(int(floor(float(at[0]))), int(floor(float(at[1]))))
		var node := _actor_sprite(_npc_texture(str(entry.get("sprite", "elder"))))
		var face := str(entry.get("facing", "down"))
		_move_actor(node, spot, 24)
		_set_frame(node, face, false)
		actors.add_child(node)
		var record := {
			"name": str(entry.get("name", "Someone")),
			"role": str(entry.get("role", "")),
			"tile": spot,
			"home": spot,
			"facing": face,
			"node": node,
			"behavior": _behavior(entry),
			"lines": _lines_for(str(entry.get("name", ""))),
			"heals": "heal" in str(entry.get("role", "")).to_lower(),
			"timer": randf_range(0.4, 1.6),
			"patrol": 0,
		}
		npcs.append(record)


func _spawn_creatures(rows: Array) -> void:
	for entry in rows:
		var at: Array = entry.get("tile", [0, 0])
		var spot := Vector2i(int(floor(float(at[0]))), int(floor(float(at[1]))))
		var species := str(entry.get("species", "eyegrub"))
		var node := _actor_sprite(_creature_texture(species))
		_move_actor(node, spot, 24)
		actors.add_child(node)
		creatures.append({
			"species": species,
			"tile": spot,
			"home": spot,
			"facing": "down",
			"node": node,
			"timer": randf_range(0.3, 1.4),
		})


func _spawn_pickups(rows: Array, hidden: bool) -> void:
	for entry in rows:
		var at: Array = entry.get("tile", [0, 0])
		var spot := Vector2i(int(floor(float(at[0]))), int(floor(float(at[1]))))
		var node: Sprite2D = null
		if not hidden:
			var tex := load("res://route1/tileset_r1/new_item_orb.png") as Texture2D
			if tex != null:
				node = Sprite2D.new()
				node.texture = tex
				node.centered = false
				node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				_move_actor(node, spot, tex.get_height())
				actors.add_child(node)
		pickups.append({
			"item": str(entry.get("item", "something")),
			"tile": spot,
			"hidden": hidden,
			"node": node,
			"id": "%s_%d_%d" % [Game.map_id, spot.x, spot.y],
		})


func _spawn_trainer_sprite(entry: Dictionary) -> void:
	if bool(Game.flags.get("trainer_%s" % str(entry.get("id", "")), false)):
		return
	var at: Array = entry.get("tile", [0, 0])
	var spot := Vector2i(int(floor(float(at[0]))), int(floor(float(at[1]))))
	var node := _actor_sprite(_npc_texture(str(entry.get("sprite", "kid"))))
	var face := str(entry.get("facing", "down"))
	_move_actor(node, spot, 24)
	_set_frame(node, face, false)
	actors.add_child(node)
	entry["node"] = node
	entry["tile_i"] = spot


func _spawn_bunting() -> void:
	for entry in map.get("air", []):
		if str(entry.get("type", "")) != "papel_picado":
			continue
		var points: Array = entry.get("points", [])
		if points.size() < 2:
			continue
		var a: Array = points[0]
		var b: Array = points[points.size() - 1]
		for i in 8:
			var t := float(i) / 7.0
			var flag := Polygon2D.new()
			flag.polygon = PackedVector2Array([Vector2(-5, 0), Vector2(5, 0), Vector2(0, 10)])
			flag.color = Color("d64545") if i % 2 == 0 else Color("f0d060")
			var x := lerpf(float(a[0]), float(b[0]), t) * 16.0
			var y := lerpf(float(a[1]), float(b[1]), t) * 16.0
			flag.position = Vector2(x, y)
			air.add_child(flag)
			bunting.append({"node": flag, "base": y, "phase": float(i)})


func _spawn_smoke() -> void:
	var spots: Array = []
	if kind == "town":
		spots = [Vector2i(7, 40), Vector2i(47, 13), Vector2i(47, 20)]
	for spot in spots:
		var puff := Polygon2D.new()
		puff.polygon = PackedVector2Array([Vector2(-4, 0), Vector2(4, 0), Vector2(2, -8), Vector2(-2, -8)])
		puff.color = Color(0.85, 0.85, 0.82, 0.7)
		puff.position = Vector2(spot.x * 16 + 8, spot.y * 16)
		air.add_child(puff)
		smoke.append({"node": puff, "base": puff.position, "phase": float(smoke.size())})
		_add_light(puff.position, 0.8)


func _add_light(at: Vector2, energy: float) -> void:
	var lamp := PointLight2D.new()
	var tex := load("res://assets/fx/glow.png") as Texture2D
	lamp.texture = tex
	lamp.texture_scale = 3.0
	lamp.color = Color(1.0, 0.78, 0.42)
	lamp.energy = energy
	lamp.position = at
	lamp.enabled = false
	add_child(lamp)
	lights.append(lamp)


func _npc_texture(sprite_id: String) -> Texture2D:
	var walk := "res://assets/sprites/npcs/%s_walk.png" % sprite_id
	if FileAccess.file_exists(walk):
		return load(walk)
	var still := "res://assets/sprites/npcs/%s.png" % sprite_id
	if FileAccess.file_exists(still):
		return load(still)
	return load("res://assets/sprites/npcs/elder.png")


func _creature_texture(species: String) -> Texture2D:
	var walk := "res://assets/sprites/overworld/%s_walk.png" % species
	if FileAccess.file_exists(walk):
		return load(walk)
	var still := "res://assets/sprites/overworld/%s.png" % species
	if FileAccess.file_exists(still):
		return load(still)
	return Paths.battle_sprite(species, false)


func _actor_sprite(texture: Texture2D) -> Sprite2D:
	var node := Sprite2D.new()
	node.texture = texture
	node.centered = false
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if texture != null and texture.get_width() >= 128 and texture.get_height() <= 32:
		node.hframes = 8
	return node


func _behavior(entry: Dictionary) -> String:
	var name := str(entry.get("name", ""))
	if lines.has(name) and typeof(lines[name]) == TYPE_DICTIONARY:
		var block: Dictionary = lines[name]
		if block.has("behavior"):
			return str(block.behavior)
	var role := str(entry.get("role", "")).to_lower()
	if "play" in role or "chase" in role or "pick" in role or "paint" in role or "tend" in role:
		return "wander"
	if "sweep" in role or "stack" in role:
		return "patrol"
	if "tell" in role or "warn" in role:
		return "turn"
	return "stand"


func _stored_lines(name: String, fallback: Array) -> Array:
	if lines.has(name) and typeof(lines[name]) == TYPE_DICTIONARY:
		var block: Dictionary = lines[name]
		var spoken: Array = block.get("lines", [])
		if not spoken.is_empty():
			return spoken
	return fallback


func _lines_for(name: String) -> Array:
	return _stored_lines(name, ["The jade ruin, the cave, and Route 1 are all anyone talks about."])


func _move_actor(node: Sprite2D, spot: Vector2i, tex_h: int) -> void:
	var feet := float(spot.y * 16 + 16)
	node.position = Vector2(spot.x * 16, feet)
	node.offset = Vector2(0, -tex_h)


func _set_frame(node: Sprite2D, dir: String, stepping: bool) -> void:
	if node.hframes < 8:
		node.frame = 0
		return
	var base := int(DIR_FRAME.get(dir, 0)) * 2
	node.frame = base + (1 if stepping and step_frame == 1 else 0)


func _tick_motion(delta: float) -> void:
	for bit in bunting:
		var node: Polygon2D = bit.node
		node.position.y = float(bit.base) + sin(clock * 2.2 + float(bit.phase)) * 2.0
	for bit in anim_props:
		var node: Sprite2D = bit.node
		node.position.y = float(bit.base) + sin(clock * 3.0 + float(bit.phase)) * 1.5
	for bit in smoke:
		var node: Polygon2D = bit.node
		var phase := fmod(clock * 0.45 + float(bit.phase) * 0.3, 1.0)
		var base: Vector2 = bit.base
		node.position = base + Vector2(sin(clock + float(bit.phase)) * 2.0, -phase * 18.0)
		node.modulate.a = 1.0 - phase
	if busy or Game.mode() != "overworld":
		return
	for record in npcs:
		record.timer = float(record.timer) - delta
		if float(record.timer) > 0.0:
			continue
		record.timer = randf_range(0.8, 1.6)
		_npc_act(record)
	for record in creatures:
		record.timer = float(record.timer) - delta
		if float(record.timer) > 0.0:
			continue
		record.timer = randf_range(0.7, 1.5)
		_creature_act(record)


func _npc_act(record: Dictionary) -> void:
	var behavior := str(record.behavior)
	if behavior == "turn":
		var order := ["down", "left", "up", "right"]
		var index := order.find(str(record.facing))
		record.facing = order[posmod(index + 1, order.size())]
		_set_frame(record.node, str(record.facing), false)
		return
	if behavior == "stand":
		return
	var dir := ""
	if behavior == "patrol":
		var path := ["right", "right", "left", "left"]
		dir = path[int(record.patrol) % path.size()]
		record.patrol = int(record.patrol) + 1
	else:
		var choices := ["up", "down", "left", "right"]
		dir = choices[randi() % choices.size()]
	var spot: Vector2i = record.tile
	var nxt: Vector2i = spot + Rules.DELTA[dir]
	var home: Vector2i = record.home
	if absi(nxt.x - home.x) > 3 or absi(nxt.y - home.y) > 3:
		return
	if not _vacant(nxt, record):
		record.facing = dir
		_set_frame(record.node, dir, false)
		return
	if not Rules.can_step(map, spot, dir, _gates_open()):
		return
	record.tile = nxt
	record.facing = dir
	step_frame = 1 - step_frame
	_move_actor(record.node, nxt, 24)
	_set_frame(record.node, dir, true)


func _creature_act(record: Dictionary) -> void:
	var choices := ["up", "down", "left", "right"]
	var dir: String = choices[randi() % choices.size()]
	var spot: Vector2i = record.tile
	var nxt: Vector2i = spot + Rules.DELTA[dir]
	var home: Vector2i = record.home
	if absi(nxt.x - home.x) > 4 or absi(nxt.y - home.y) > 4:
		return
	if nxt == tile:
		_wild_battle(str(record.species), 3)
		return
	if not _vacant(nxt, record):
		return
	if not Rules.can_step(map, spot, dir, _gates_open()):
		return
	record.tile = nxt
	record.facing = dir
	_move_actor(record.node, nxt, 24)
	_set_frame(record.node, dir, true)


func _vacant(spot: Vector2i, except: Dictionary) -> bool:
	if spot == tile:
		return false
	for record in npcs:
		if record != except and record.tile == spot:
			return false
	for record in creatures:
		if record != except and record.tile == spot:
			return false
	for entry in trainers:
		if entry.get("tile_i", Vector2i(-99, -99)) == spot:
			return false
	return true


func _try_move(dir: String) -> void:
	facing = dir
	Game.facing = dir
	_set_frame(player, dir, false)
	var nxt: Vector2i = tile + Rules.DELTA[dir]
	var warp: Dictionary = _warp_at(nxt)
	if not warp.is_empty():
		if bool(warp.get("locked", false)) or _dest_blocked(warp):
			await _blocked_message(warp)
			return
		await _go_warp(warp, dir)
		return
	if Rules.cell(map, nxt.x, nxt.y) == "C" and not _gates_open():
		await Ui.lines([tr("field.gate")])
		return
	if Rules.cell(map, nxt.x, nxt.y) == "~" and not _can_surf(nxt):
		await Ui.lines([tr("field.surf")])
		return
	var creature := _creature_at(nxt)
	if not creature.is_empty():
		_wild_battle(str(creature.species), 3)
		return
	var surf := Rules.cell(map, nxt.x, nxt.y) == "~" and _can_surf(nxt)
	if not surf and not Rules.can_step(map, tile, dir, _gates_open()):
		Sfx.play("bump")
		return
	await _commit_step(dir, nxt)


func _commit_step(dir: String, nxt: Vector2i) -> void:
	var duration := 0.09 if bool(Data.options.get("auto_run", true)) else 0.16
	var feet := float(nxt.y * 16 + 16)
	var tween := create_tween()
	tween.tween_property(player, "position", Vector2(nxt.x * 16, feet), duration)
	step_frame = 1 - step_frame
	_set_frame(player, dir, true)
	await tween.finished
	if not is_inside_tree():
		return
	player.position = Vector2(nxt.x * 16, feet)
	player.offset = Vector2(0, -24)
	tile = nxt
	Game.tile_x = tile.x
	Game.tile_y = tile.y
	if await _pickup_at(tile, false):
		return
	if Rules.cell(map, tile.x, tile.y) == "v" and dir == "down":
		await _maybe_tip("tip_ledge", tr("field.tip_ledge"))
	await _shrine()
	var table := Rules.grass_table(Rules.cell(map, tile.x, tile.y))
	if table != "":
		await _maybe_tip("tip_grass", tr("field.tip_grass"))
		if not Game.just_battled and _roll_grass(table):
			return
	if _trainer_sight():
		return
	steps += 1
	if steps % 20 == 0:
		Game.autosave()


func _shrine() -> void:
	var rest: Dictionary = map.get("rest_stop", {})
	if rest.is_empty():
		on_shrine = false
		return
	var at: Array = rest.get("tile", [-1, -1])
	var here := int(floor(float(at[0]))) == tile.x and int(floor(float(at[1]))) == tile.y
	if here and not on_shrine:
		on_shrine = true
		_set_respawn()
		Sfx.play("heal")
		await Ui.lines([tr("field.heal")])
	elif not here:
		on_shrine = false


func _can_surf(spot: Vector2i) -> bool:
	if int(Game.bag.get("surf_charm", 0)) <= 0:
		return false
	for entry in map.get("surf_spots", []):
		var area: Array = entry.get("area", [])
		if area.size() < 4:
			continue
		if float(spot.x) >= float(area[0]) and float(spot.x) <= float(area[2]) and float(spot.y) >= float(area[1]) and float(spot.y) <= float(area[3]):
			return true
	return false


func _interact() -> void:
	var step := Vector2i.ZERO
	if Rules.DELTA.has(facing):
		step = Rules.DELTA[facing]
	var ahead := tile + step
	for record in npcs:
		if record.tile == ahead:
			record.facing = _opposite(facing)
			_set_frame(record.node, str(record.facing), false)
			await Ui.lines(record.lines)
			if bool(record.get("heals", false)):
				_set_respawn()
				Game.heal_party()
				Sfx.play("heal")
				await Ui.lines([tr("field.heal")])
			return
	if _fishing_at(ahead):
		await Ui.lines([tr("field.rod")])
		return
	for entry in signs:
		var at: Array = entry.get("tile", [-1, -1])
		if int(floor(float(at[0]))) == ahead.x and int(floor(float(at[1]))) == ahead.y:
			await Ui.lines([str(entry.get("text", ""))])
			return
	if await _pickup_at(tile, true):
		return
	if await _pickup_at(ahead, true):
		return
	var warp: Dictionary = _warp_at(ahead)
	if not warp.is_empty():
		if bool(warp.get("locked", false)) or _dest_blocked(warp):
			await _blocked_message(warp)
		else:
			await _go_warp(warp, facing)


func _open_menu() -> void:
	var menu := preload("res://scripts/ui/pause_menu.gd").new()
	add_child(menu)
	await menu.closed
	menu.queue_free()
	if objective != null:
		objective.text = _objective_text()


func _pickup_at(spot: Vector2i, hidden_only: bool) -> bool:
	for record in pickups:
		if record.tile != spot:
			continue
		if hidden_only and not bool(record.hidden):
			continue
		if not hidden_only and bool(record.hidden):
			continue
		if bool(Game.flags.get("item_%s" % str(record.id), false)):
			continue
		if hidden_only or bool(record.hidden):
			pass
		Game.flags["item_%s" % str(record.id)] = true
		var label := _give_item(str(record.item))
		if record.node != null:
			record.node.queue_free()
		Sfx.play("confirm")
		await Ui.lines([tr("field.got") % label])
		return true
	return false


func _give_item(label: String) -> String:
	var low := label.to_lower()
	if "orb" in low or "lure" in low:
		var count := 3 if "x3" in low.replace(" ", "") else 1
		Game.bag["lurepod"] = int(Game.bag.get("lurepod", 0)) + count
		return "%s x%d" % [Data.item_name("lurepod"), count]
	if "potion" in low or "antidote" in low or "berry" in low or "candy" in low:
		Game.bag["tonic"] = int(Game.bag.get("tonic", 0)) + 1
		return Data.item_name("tonic")
	Game.item_box[label] = int(Game.item_box.get(label, 0)) + 1
	return label


func _wild_battle(species: String, level: int) -> void:
	var id := Data.species_id(species)
	if id == "":
		id = species if Data.creatures.has(species) else ""
	if id == "":
		return
	Game.just_battled = true
	Game.tile_x = tile.x
	Game.tile_y = tile.y
	Game.facing = facing
	Game.pending_encounter = {"species": id, "level": level}
	Game.autosave()
	Ui.go("res://scenes/battle.tscn")


func _roll_grass(table: String) -> bool:
	var grind := Rules.is_grind(tile, table)
	if randi() % 100 >= Rules.step_chance(grind):
		return false
	var enc: Dictionary = map.get("encounters", {})
	var block: Dictionary = enc.get(table, {})
	var part := Rules.day_part(int(Time.get_datetime_dict_from_system().hour))
	var rows: Array = block.get(part, block.get("day", []))
	var rolled := Rules.roll_encounter(rows, randi(), grind)
	if rolled.is_empty():
		return false
	_wild_battle(str(rolled.species), int(rolled.level))
	return true


func _trainer_sight() -> bool:
	for entry in trainers:
		var id := str(entry.get("id", ""))
		if bool(Game.flags.get("trainer_%s" % id, false)):
			continue
		var origin: Vector2i = entry.get("tile_i", Vector2i(-99, -99))
		var dir := str(entry.get("facing", "down"))
		if not Rules.DELTA.has(dir):
			continue
		var delta: Vector2i = Rules.DELTA[dir]
		var clear := true
		for step in range(1, int(entry.get("sight_tiles", 1)) + 1):
			var spot := origin + delta * step
			if spot == tile:
				if clear:
					_start_trainer(entry)
					return true
				return false
			if Rules.collision_at(map, spot.x, spot.y) == 1:
				clear = false
	return false


func _start_trainer(entry: Dictionary) -> void:
	Game.just_battled = true
	Game.tile_x = tile.x
	Game.tile_y = tile.y
	Game.facing = facing
	var team: Array = []
	for mon in entry.get("team", []):
		team.append({"species": str(mon.get("species", "eyegrub")), "level": int(mon.get("level", 3))})
	Game.pending_encounter = {
		"kind": "trainer",
		"id": str(entry.get("id", "")),
		"name": str(entry.get("name", "Trainer")),
		"intro": str(entry.get("intro", "")),
		"team": team,
		"reward": int(entry.get("reward", 0)),
		"double": bool(entry.get("double_battle", false)),
	}
	Game.autosave()
	Ui.go("res://scenes/battle.tscn")


func _warp_at(spot: Vector2i) -> Dictionary:
	var key := "%d,%d" % [spot.x, spot.y]
	if warps.has(key) and typeof(warps[key]) == TYPE_DICTIONARY:
		return warps[key]
	return {}


func _dest_blocked(warp: Dictionary) -> bool:
	var label := str(warp.get("to", ""))
	if label == "back":
		return false
	if label == "Route 2 checkpoint":
		return true
	return _map_id_for(label) == ""


func _blocked_message(warp: Dictionary) -> void:
	var label := str(warp.get("to", "")).to_lower()
	if "cave" in label:
		await Ui.lines([tr("field.boulder")])
	elif "ruin" in label:
		await Ui.lines([tr("field.ruin")])
	elif "route 2" in label:
		await Ui.lines([tr("field.route2")])
	else:
		await Ui.lines([tr("field.locked")])


func _go_warp(warp: Dictionary, dir: String) -> void:
	var label := str(warp.get("to", ""))
	var dest_hint := _map_id_for(label)
	if dest_hint != "" and dest_hint != "dawn_town" and dest_hint != "route_1":
		await _maybe_tip("tip_door", tr("field.tip_door"))
	if label == "back":
		var back: Dictionary = Game.flags.get("door_return", {})
		Game.map_id = str(back.get("map", "dawn_town"))
		Game.tile_x = int(back.get("x", TOWN_START.x))
		Game.tile_y = int(back.get("y", TOWN_START.y))
		Game.facing = str(back.get("facing", "down"))
	else:
		var dest := _map_id_for(label)
		if dest == "":
			await Ui.lines([tr("field.locked")])
			return
		if kind != "interior":
			Game.flags["door_return"] = {"map": Game.map_id, "x": tile.x, "y": tile.y, "facing": "down"}
		Game.map_id = dest
		var landing := _landing(dest, warp, dir)
		Game.tile_x = landing.x
		Game.tile_y = landing.y
		Game.facing = _arrival_facing(dest, dir)
		if dest == "route_1":
			Game.flags["visited_route"] = true
	Game.flags["world"] = 2
	Game.autosave()
	await Ui.go("res://scenes/overworld.tscn")


func _landing(dest: String, warp: Dictionary, dir: String) -> Vector2i:
	if dest == "route_1" and str(Game.map_id) == "route_1":
		return Vector2i(17, 98)
	if dest == "dawn_town" and kind == "route":
		return Vector2i(34, 1)
	if warp.has("dest_tile"):
		var at: Array = warp.dest_tile
		var spot := Vector2i(int(at[0]), int(at[1]))
		if dir == "north" or dir == "up":
			spot.y += 1
		elif dir == "south" or dir == "down":
			spot.y -= 1
		return spot
	if dest == "route_1":
		return Vector2i(17, 98)
	if dest == "dawn_town":
		return Vector2i(34, 1)
	return Vector2i(4, 5)


func _arrival_facing(dest: String, dir: String) -> String:
	if dest == "route_1":
		return "up"
	if dest == "dawn_town" and kind == "route":
		return "down"
	if kind != "interior" and dest != "dawn_town" and dest != "route_1":
		return "up"
	return dir


func _map_id_for(label: String) -> String:
	var key := label.to_lower()
	if "route 1" in key:
		return "route_1"
	if "dawn" in key:
		return "dawn_town"
	if key in ["home_interior", "rival_interior", "clinic", "shop", "chapel", "lab", "cantina"]:
		return key
	return ""


func _gates_open() -> bool:
	return int(Game.bag.get("machete_charm", 0)) > 0 or bool(Game.flags.get("gate_open", false))


func _fishing_at(spot: Vector2i) -> bool:
	for entry in map.get("fishing_spots", []):
		var at: Array = entry.get("tile", [-9, -9])
		if int(at[0]) == spot.x and int(at[1]) == spot.y:
			return int(Game.bag.get("old_rod", 0)) <= 0
	return false


func _creature_at(spot: Vector2i) -> Dictionary:
	for record in creatures:
		if record.tile == spot:
			return record
	return {}


func _set_respawn() -> void:
	Game.flags["respawn"] = {"map": Game.map_id, "x": tile.x, "y": tile.y, "facing": facing}
	Game.heal_party()


func _maybe_tip(flag: String, text: String) -> void:
	if text == "" or bool(Game.flags.get(flag, false)):
		return
	Game.flags[flag] = true
	await Ui.lines([text])


func _apply_clock(force: bool) -> void:
	if tint == null:
		return
	if not force and tint_tick < 5.0:
		return
	if not force:
		tint_tick = 0.0
	var part := Rules.day_part(int(Time.get_datetime_dict_from_system().hour))
	match part:
		"dawn":
			tint.color = Color(1.0, 0.86, 0.74)
		"dusk":
			tint.color = Color(1.0, 0.74, 0.58)
		"night":
			tint.color = Color(0.45, 0.52, 0.78)
		_:
			tint.color = Color(1, 1, 1)
	var night := part == "night" or part == "dusk"
	for lamp in lights:
		lamp.enabled = night
		lamp.energy = 1.4 if part == "night" else 0.7


func _objective_text() -> String:
	if kind == "interior":
		return _interior_title(str(Game.map_id))
	if not bool(Game.flags.get("visited_route", false)):
		return tr("obj.route")
	var beaten := 0
	for entry in trainers:
		if bool(Game.flags.get("trainer_%s" % str(entry.get("id", "")), false)):
			beaten += 1
	if kind == "route" and beaten < trainers.size():
		return tr("obj.trainers")
	return tr("obj.north")


func _opposite(dir: String) -> String:
	match dir:
		"up":
			return "down"
		"down":
			return "up"
		"left":
			return "right"
		_:
			return "left"
