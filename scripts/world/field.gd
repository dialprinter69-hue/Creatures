extends Node2D

const Rules = preload("res://scripts/world/rules.gd")
const Walkways = preload("res://scripts/world/walkways.gd")
const Sheets = preload("res://scripts/world/sheets.gd")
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
var player_ud: Texture2D
var player_lr: Texture2D
var camera: Camera2D
var cam_pos := Vector2.ZERO
var step_active := false
var step_from := Vector2.ZERO
var step_to := Vector2.ZERO
var step_elapsed := 0.0
var step_dir := ""
var step_hop := false
var step_land := Vector2i.ZERO
var hop_shadow: Polygon2D
var actors: Node2D
var air: Node2D
var step_frame := 0
var npcs: Array = []
var creatures: Array = []
var warps := {}
var interact_spots := {}
var strips: Array = []
var critters: Array = []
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
	var tap := Touch.consume_world_tap()
	if tap.x >= 0.0:
		_tap_world(tap)
		return
	if Touch.consume_accept():
		busy = true
		_finish_interact()
		return
	if Touch.consume_menu() or Touch.consume_cancel():
		busy = true
		_finish_menu()


func _finish_interact() -> void:
	await _interact()
	if is_inside_tree():
		busy = false


func _finish_menu() -> void:
	await _open_menu()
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
		map = _read_json("res://town/dawn_town_v3.json")
		Sfx.play_music("town")
	elif id == "route_1":
		kind = "route"
		map = _read_json("res://route1/route1.json")
		Sfx.play_music("route")
	else:
		kind = "interior"
		map = _interior_map(id)
		Sfx.play_music("town")
	if int(Game.flags.get("world", 0)) != 3 and kind == "town":
		var start: Array = map.get("player_start", [TOWN_START.x, TOWN_START.y])
		Game.tile_x = int(floor(float(start[0])))
		Game.tile_y = int(floor(float(start[1])))
		Game.facing = "up"
		Game.flags["world"] = 3
		Game.flags["respawn"] = {"map": "dawn_town", "x": Game.tile_x, "y": Game.tile_y, "facing": "up"}
	tile = Vector2i(Game.tile_x, Game.tile_y)
	facing = str(Game.facing)
	if not Rules.in_bounds(map, tile.x, tile.y) or Rules.collision_at(map, tile.x, tile.y) == 1:
		var start: Array = map.get("player_start", [4, 4])
		tile = Vector2i(int(floor(float(start[0]))), int(floor(float(start[1]))))
	if Game.just_battled:
		Game.just_battled = false
	_open_walkways()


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
	player_ud = Paths.player_walk()
	player_lr = load("res://assets/sprites/player/walk3.png") as Texture2D
	player.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	player.centered = false
	actors.add_child(player)
	hop_shadow = Polygon2D.new()
	hop_shadow.polygon = PackedVector2Array([Vector2(-6, 0), Vector2(6, 0), Vector2(4, 3), Vector2(-4, 3)])
	hop_shadow.color = Color(0, 0, 0, 0.35)
	hop_shadow.visible = false
	actors.add_child(hop_shadow)
	camera = Camera2D.new()
	var size: Array = map.get("size", [20, 15])
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = int(size[0]) * 16
	camera.limit_bottom = int(size[1]) * 16
	camera.enabled = true
	add_child(camera)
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
	var tileset_path := "res://town/tileset_v3/tileset_v3.png" if kind == "town" else "res://route1/tileset_r1/tileset_r1.png"
	var spec_path := "res://town/tileset_v3/tileset_v3.json" if kind == "town" else "res://route1/tileset_r1/tileset_r1.json"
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
	_pose(player, player_ud, player_lr, facing, 0.0, false)
	cam_pos = player.position + Vector2(8, 12)
	if camera != null:
		camera.global_position = cam_pos.round()


func _open_walkways() -> void:
	var atlas_path := ""
	var props_path := ""
	if kind == "town":
		atlas_path = "res://town/tileset_v3/props_v3.png"
		props_path = "res://town/tileset_v3/props_v3.json"
	elif kind == "route":
		atlas_path = "res://route1/tileset_r1/props_r1.png"
		props_path = "res://route1/tileset_r1/props_r1.json"
	else:
		return
	var tex := load(atlas_path) as Texture2D
	if tex == null:
		return
	var spec := _read_json(props_path)
	Walkways.apply(map, tex.get_image(), spec.get("sprites", {}))


func _physics_process(delta: float) -> void:
	_slide_actors(delta)
	if camera != null and player != null:
		var target := player.position + Vector2(8, 12)
		var follow := 1.0 - exp(-12.0 * delta)
		cam_pos = cam_pos.lerp(target, follow)
		camera.global_position = cam_pos.round()
	if busy or Game.mode() != "overworld" or player == null:
		return
	if step_active:
		_advance_player(delta)
		return
	var turn := Touch.consume_turn()
	if turn != "":
		facing = turn
		Game.facing = turn
		_pose(player, player_ud, player_lr, facing, 0.65, true)
		return
	var dir := Touch.held_dir()
	if dir != "":
		_start_step(dir)


func _spawn_contents() -> void:
	if kind == "interior":
		_spawn_interior()
		return
	_index_warps()
	_spawn_props()
	_spawn_overlays()
	_spawn_npcs(map.get("npcs", []))
	_spawn_creatures(map.get("creatures", []))
	_spawn_pickups(map.get("items", []), false)
	_spawn_pickups(map.get("hidden_items", []), true)
	for entry in map.get("signs", []):
		signs.append(entry)
	for entry in map.get("trainers", []):
		trainers.append(entry)
		_spawn_trainer_sprite(entry)
	if not map.has("animated"):
		_spawn_bunting()
		_spawn_smoke()
	_spawn_lights()
	_spawn_ambient()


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
		if bool(entry.get("locked", false)) and entry.has("interact_from"):
			var face: Array = entry.interact_from
			interact_spots["%d,%d" % [int(face[0]), int(face[1])]] = entry
		var spots: Array = []
		if entry.has("tiles"):
			spots = entry.tiles
		elif entry.has("tile"):
			spots = [entry.tile]
		for spot in spots:
			var sx := int(floor(float(spot[0])))
			var sy := int(floor(float(spot[1])))
			var copy: Dictionary = entry.duplicate()
			copy["step_x"] = sx
			warps["%d,%d" % [sx, sy]] = copy
	if kind == "route":
		for x in range(11, 25):
			if Rules.collision_at(map, x, 99) != 0:
				continue
			warps["%d,99" % x] = {"to": "Dawn Town", "step_x": x, "locked": false}


func _spawn_props() -> void:
	var props_path := "res://town/tileset_v3/props_v3.json" if kind == "town" else "res://route1/tileset_r1/props_r1.json"
	var image_path := "res://town/tileset_v3/props_v3.png" if kind == "town" else "res://route1/tileset_r1/props_r1.png"
	var spec := _read_json(props_path)
	var sprites: Dictionary = spec.get("sprites", {})
	var atlas := load(image_path) as Texture2D
	if atlas == null:
		return
	var ordered: Array = map.get("objects", [])
	ordered = ordered.duplicate()
	ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("draw_order", 0)) < int(b.get("draw_order", 0))
	)
	for entry in ordered:
		var name := str(entry.get("sprite", ""))
		var node := Sprite2D.new()
		node.centered = false
		node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var anim_name := str(entry.get("anim", ""))
		if anim_name != "" and _play_strip(node, anim_name):
			pass
		elif sprites.has(name):
			var rect: Dictionary = sprites[name]
			var region := AtlasTexture.new()
			region.atlas = atlas
			region.region = Rect2(float(rect.x), float(rect.y), float(rect.w), float(rect.h))
			node.texture = region
		else:
			continue
		var feet := float(entry.get("sort_y", float(entry.get("y", 0)) + float(entry.get("h", 0))))
		node.position = Vector2(float(entry.get("x", 0)), feet)
		node.offset = Vector2(0, float(entry.get("y", 0)) - feet)
		actors.add_child(node)


func _spawn_npcs(rows: Array) -> void:
	for entry in rows:
		var at: Array = entry.get("tile", [0, 0])
		var spot := Vector2i(int(floor(float(at[0]))), int(floor(float(at[1]))))
		var node := _actor_sprite(_sheet_texture(entry))
		var spec := _behavior_spec(entry)
		var behavior := _behavior_name(entry)
		var face := str(spec.get("dir", entry.get("facing", "down")))
		var sheets := _bind_sheets(node, entry)
		_move_actor(node, spot, 24)
		_pose(node, sheets.ud, sheets.lr, face, 0.0, false)
		actors.add_child(node)
		var spoken: Array = entry.get("dialogue", [])
		if spoken.is_empty():
			spoken = _lines_for(str(entry.get("name", "")))
		var record := {
			"name": str(entry.get("name", "Someone")),
			"role": str(entry.get("role", "")),
			"tile": spot,
			"home": spot,
			"facing": face,
			"node": node,
			"behavior": behavior,
			"lines": spoken,
			"heals": "heal" in str(entry.get("role", "")).to_lower(),
			"timer": randf_range(0.4, 1.2),
			"patrol": 0,
			"radius": int(spec.get("radius", 3)),
			"speed": float(spec.get("speed", 1.0)),
			"path": spec.get("path", []),
			"dirs": spec.get("dirs", []),
			"interval": float(spec.get("interval", 2.5)),
			"blocks": str(spec.get("blocks_until", "")),
			"gift": entry.get("gift", {}),
			"ud": sheets.ud,
			"lr": sheets.lr,
			"sliding": false,
		}
		npcs.append(record)


func _spawn_creatures(rows: Array) -> void:
	for entry in rows:
		var at: Array = entry.get("tile", [0, 0])
		var spot := Vector2i(int(floor(float(at[0]))), int(floor(float(at[1]))))
		var species := str(entry.get("species", "eyegrub"))
		var node := _actor_sprite(null)
		var sheets := _bind_sheets(node, entry)
		if sheets.ud == null and sheets.lr == null:
			node.texture = _creature_texture(species)
		var spec := _behavior_spec(entry)
		_move_actor(node, spot, 24)
		_pose(node, sheets.ud, sheets.lr, "down", 0.0, false)
		actors.add_child(node)
		creatures.append({
			"species": species,
			"tile": spot,
			"home": spot,
			"facing": "down",
			"node": node,
			"timer": randf_range(0.3, 1.4),
			"behavior": _behavior_name(entry),
			"interact": str(entry.get("interact_text", "")),
			"radius": int(spec.get("radius", 4)),
			"speed": float(spec.get("speed", 1.0)),
			"path": spec.get("path", []),
			"surface": str(spec.get("surface", "")),
			"flees": bool(spec.get("flees", false)),
			"patrol": 0,
			"ud": sheets.ud,
			"lr": sheets.lr,
			"sliding": false,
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
	var node := _actor_sprite(null)
	var sheets := _bind_sheets(node, entry)
	var face := str(entry.get("facing", "down"))
	_move_actor(node, spot, 24)
	_pose(node, sheets.ud, sheets.lr, face, 0.0, false)
	actors.add_child(node)
	entry["node"] = node
	entry["tile_i"] = spot
	entry["ud"] = sheets.ud
	entry["lr"] = sheets.lr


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


func _anim_def(anim_name: String) -> Dictionary:
	var block: Dictionary = map.get("animated", {})
	if block.has(anim_name) and typeof(block[anim_name]) == TYPE_DICTIONARY:
		return block[anim_name]
	return {}


func _play_strip(node: Sprite2D, anim_name: String) -> bool:
	var spec := _anim_def(anim_name)
	if spec.is_empty():
		return false
	var tex := load("res://town/tileset_v3/" + str(spec.get("file", ""))) as Texture2D
	if tex == null:
		return false
	node.texture = tex
	node.hframes = maxi(1, int(spec.get("frames", 1)))
	node.vframes = 1
	strips.append({"node": node, "fps": float(spec.get("fps", 6))})
	return true


func _spawn_overlays() -> void:
	if not map.has("animated"):
		return
	var fx := Node2D.new()
	fx.name = "Water"
	add_child(fx)
	move_child(fx, 1)
	var size: Array = map.get("size", [0, 0])
	for y in int(size[1]):
		for x in int(size[0]):
			if Rules.cell(map, x, y) != "~":
				continue
			var dx := (float(x) + 0.5 - 46.5) / 6.3
			var dy := (float(y) + 0.5 - 37.2) / 4.4
			var which := "pond_8f" if dx * dx + dy * dy <= 1.0 else "stream_8f"
			var node := Sprite2D.new()
			node.centered = false
			node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			node.position = Vector2(x * 16, y * 16)
			if _play_strip(node, which):
				fx.add_child(node)
	var fall := _anim_def("waterfall_8f")
	for place in fall.get("placements", []):
		var node := Sprite2D.new()
		node.centered = false
		node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if not _play_strip(node, "waterfall_8f"):
			continue
		var height := float(fall.get("frame_h", 44))
		node.position = Vector2(float(place[0]), float(place[1]) + height)
		node.offset = Vector2(0, -height)
		actors.add_child(node)
	_spawn_banners()
	for entry in map.get("air", []):
		if str(entry.get("anim", "")) == "papel_picado_4f":
			continue
		var node := Sprite2D.new()
		node.centered = false
		node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if not _play_strip(node, str(entry.get("anim", ""))):
			continue
		node.position = Vector2(float(entry.get("x", 0)), float(entry.get("y", 0)))
		air.add_child(node)


func _spawn_banners() -> void:
	var spec := _anim_def("papel_picado_4f")
	for place in spec.get("placements", []):
		if typeof(place) != TYPE_ARRAY or place.size() < 4:
			continue
		var x0 := float(place[0]) * 16.0
		var y0 := float(place[1]) * 16.0
		var x1 := float(place[2]) * 16.0
		var y1 := float(place[3]) * 16.0
		var count := maxi(1, int(maxf(1.0, x1 - x0) / 64.0))
		for i in count:
			var node := Sprite2D.new()
			node.centered = false
			node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			if not _play_strip(node, "papel_picado_4f"):
				continue
			var t := float(i) / float(count)
			node.position = Vector2(lerpf(x0, x1, t), lerpf(y0, y1, t))
			air.add_child(node)


func _spawn_lights() -> void:
	var cycle: Dictionary = map.get("day_night", {})
	for entry in cycle.get("lights", []):
		var kind_name := str(entry.get("type", "lamp"))
		var radius := float(entry.get("radius_px", 44))
		var at := Vector2.ZERO
		if kind_name == "window":
			var rect: Array = entry.get("rect", [0, 0, 4, 4])
			at = Vector2(float(rect[0]) + float(rect[2]) * 0.5, float(rect[1]) + float(rect[3]) * 0.5)
		else:
			var pos: Array = entry.get("pos", [0, 0])
			at = Vector2(float(pos[0]), float(pos[1]))
		_add_light(at, float(entry.get("energy", 0.8)), Color.html(str(entry.get("color", "#f2b35a"))), radius, kind_name)


func _spawn_ambient() -> void:
	for entry in map.get("ambient_spawners", []):
		var kind_name := str(entry.get("type", ""))
		var times: Array = entry.get("time", [])
		if kind_name == "butterfly":
			var zones: Array = entry.get("zones", [])
			var count := mini(6, int(entry.get("max_alive", 4)))
			for i in count:
				if zones.is_empty():
					break
				var zone: Array = zones[i % zones.size()]
				var node := Sprite2D.new()
				node.centered = false
				node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				if not _play_strip(node, "butterfly_2f"):
					continue
				var base := Vector2(randf_range(float(zone[0]), float(zone[2])) * 16.0, randf_range(float(zone[1]), float(zone[3])) * 16.0)
				node.position = base
				actors.add_child(node)
				critters.append({"node": node, "kind": "butterfly", "base": base, "phase": float(i), "times": times})
		elif kind_name == "bird_flyover":
			var node := Sprite2D.new()
			node.centered = false
			node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			if not _play_strip(node, "bird_3f"):
				continue
			node.position = Vector2(-20, float(entry.get("altitude_px", 46)))
			air.add_child(node)
			critters.append({"node": node, "kind": "bird", "phase": 0.0, "times": times, "altitude": float(entry.get("altitude_px", 46))})
		elif kind_name == "firefly":
			var zones: Array = entry.get("zones", [])
			var count := mini(10, int(entry.get("max_alive", 6)))
			for i in count:
				if zones.is_empty():
					break
				var zone: Array = zones[i % zones.size()]
				var glow := Polygon2D.new()
				glow.polygon = PackedVector2Array([Vector2(-1, -1), Vector2(2, -1), Vector2(2, 2), Vector2(-1, 2)])
				glow.color = Color("ffe56a")
				glow.position = Vector2(randf_range(float(zone[0]), float(zone[2])) * 16.0, randf_range(float(zone[1]), float(zone[3])) * 16.0)
				air.add_child(glow)
				critters.append({"node": glow, "kind": "firefly", "phase": float(i), "times": times, "blink": randf_range(2.0, 5.0)})


func _tick_critters() -> void:
	var part := _clock_part()
	var width := float(map.get("size", [72, 48])[0]) * 16.0
	for bit in critters:
		var node: CanvasItem = bit.node
		var times: Array = bit.get("times", [])
		var show := times.is_empty() or times.has(part)
		node.visible = show
		if not show:
			continue
		var kind_name := str(bit.get("kind", ""))
		if kind_name == "butterfly":
			var base: Vector2 = bit.base
			var sprite := node as Sprite2D
			sprite.position = base + Vector2(sin(clock * 1.1 + float(bit.phase)) * 22.0, sin(clock * 2.2 + float(bit.phase)) * 7.0)
		elif kind_name == "bird":
			var sprite := node as Sprite2D
			var x := fmod(clock * 28.0, width + 40.0) - 20.0
			sprite.position = Vector2(x, float(bit.get("altitude", 46)))
		elif kind_name == "firefly":
			node.modulate.a = 0.25 + 0.75 * absf(sin(clock * float(bit.get("blink", 3.0)) + float(bit.phase)))


func _add_light(at: Vector2, energy: float, color: Color = Color(1.0, 0.78, 0.42), radius: float = 48.0, kind_name: String = "any") -> void:
	var lamp := PointLight2D.new()
	var tex := load("res://assets/fx/glow.png") as Texture2D
	lamp.texture = tex
	lamp.texture_scale = maxf(0.35, (radius * 2.0) / 64.0)
	lamp.color = color
	lamp.energy = energy
	lamp.position = at
	lamp.enabled = false
	lamp.set_meta("kind", kind_name)
	add_child(lamp)
	lights.append(lamp)


func _load_tex(path: String) -> Texture2D:
	if path == "":
		return null
	var full := path if path.begins_with("res://") else "res://" + path
	if path.ends_with("walk3.png"):
		return null
	if not FileAccess.file_exists(full):
		return null
	return load(full) as Texture2D


func _sheet_texture(entry: Dictionary) -> Texture2D:
	var walked := _load_tex(str(entry.get("walk_sprite", "")))
	if walked != null and walked.get_width() == 128:
		return walked
	var face := _load_tex(str(entry.get("sprite", "")))
	if face != null:
		return face
	return _npc_texture(str(entry.get("sprite", "elder")))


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
	if texture != null and texture.get_height() <= 32:
		if texture.get_width() >= 192:
			node.hframes = 1
		elif texture.get_width() >= 128:
			node.hframes = 8
		elif texture.get_width() >= 64:
			node.hframes = 4
	return node


func _behavior_spec(entry: Dictionary) -> Dictionary:
	var raw: Variant = entry.get("behavior", {})
	if typeof(raw) == TYPE_DICTIONARY:
		return raw
	return {}


func _behavior_name(entry: Dictionary) -> String:
	var spec := _behavior_spec(entry)
	if not spec.is_empty():
		var kind_name := str(spec.get("type", "stand"))
		if kind_name == "face":
			return "turn"
		return kind_name
	return _behavior(entry)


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


func _spoken(raw: Array) -> Array:
	var out: Array = []
	for line in raw:
		var text := str(line)
		if text.find(" ") < 0 and text.find(".") >= 0:
			var translated := tr(text)
			out.append(translated if translated != "" else text)
		else:
			out.append(text)
	return out


func _move_actor(node: Sprite2D, spot: Vector2i, tex_h: int) -> void:
	var feet := float(spot.y * 16 + 16)
	node.position = Vector2(spot.x * 16, feet)
	node.offset = Vector2(0, -tex_h)


func _bind_sheets(node: Sprite2D, entry: Dictionary) -> Dictionary:
	var id := Sheets.stem(entry)
	if id == "" and entry.has("species"):
		id = str(entry.species)
	node.set_meta("sheet_id", id)
	var ud := Sheets.texture_for(entry, "walk")
	var lr := Sheets.texture_for(entry, "walk3")
	var idle := Sheets.texture_for(entry, "idle")
	if ud == null:
		ud = idle
	if lr == null:
		lr = ud
	return {"ud": ud, "lr": lr}


func _pose(node: Sprite2D, ud: Variant, lr: Variant, dir: String, phase: float, moving: bool) -> void:
	if node == null:
		return
	var side := dir == "left" or dir == "right"
	var sheet: Texture2D = lr if side and lr is Texture2D else ud if ud is Texture2D else null
	if sheet == null:
		_set_frame(node, dir, moving)
		return
	node.texture = sheet
	var index := int(DIR_FRAME.get(dir, 0))
	if side and sheet.get_width() >= 192:
		node.hframes = 12
		var base := 6 if dir == "left" else 9
		var step := 0
		if moving:
			step = int(phase * 3.0) % 3
		node.frame = base + step
		return
	if sheet.get_width() >= 128:
		node.hframes = 8
		var base := index * 2
		node.frame = base + (1 if moving and phase >= 0.5 else 0)
		return
	node.hframes = 4 if sheet.get_width() >= 64 else 1
	node.frame = index if node.hframes >= 4 else 0


func _slide_actors(delta: float) -> void:
	for group in [npcs, creatures]:
		for record in group:
			if not bool(record.get("sliding", false)):
				continue
			record.slide_t = float(record.slide_t) + delta
			var along := clampf(float(record.slide_t) / 0.25, 0.0, 1.0)
			var start: Vector2 = record.slide_from
			var dest: Vector2 = record.slide_to
			var sprite: Sprite2D = record.node
			sprite.position = start.lerp(dest, along).round()
			_pose(sprite, record.get("ud"), record.get("lr"), str(record.facing), along, true)
			if along >= 1.0:
				record.sliding = false
				sprite.position = dest.round()


func _set_frame(node: Sprite2D, dir: String, stepping: bool) -> void:
	var index := int(DIR_FRAME.get(dir, 0))
	if node.hframes >= 8:
		node.frame = index * 2 + (1 if stepping and step_frame == 1 else 0)
	elif node.hframes >= 4:
		node.frame = index
	else:
		node.frame = 0


func _tick_motion(delta: float) -> void:
	for bit in strips:
		var clip: Sprite2D = bit.node
		if clip.hframes > 1:
			clip.frame = posmod(int(clock * float(bit.fps)), clip.hframes)
	_tick_critters()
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
		_npc_act(record)
	for record in creatures:
		record.timer = float(record.timer) - delta
		if float(record.timer) > 0.0:
			continue
		_creature_act(record)


func _npc_act(record: Dictionary) -> void:
	if bool(record.get("sliding", false)):
		record.timer = 0.05
		return
	var behavior := str(record.behavior)
	if behavior == "turn":
		var order: Array = record.get("dirs", [])
		if order.is_empty():
			order = ["down", "left", "up", "right"]
		var index := order.find(str(record.facing))
		record.facing = str(order[posmod(index + 1, order.size())])
		record.timer = float(record.get("interval", 2.5))
		_set_frame(record.node, str(record.facing), false)
		return
	if behavior == "stand":
		record.timer = 4.0
		return
	var dir := ""
	var reach := int(record.get("radius", 3))
	if behavior == "patrol":
		var path: Array = record.get("path", [])
		if path.is_empty():
			var loop := ["right", "right", "left", "left"]
			dir = str(loop[int(record.patrol) % loop.size()])
			record.patrol = int(record.patrol) + 1
		else:
			var index := int(record.patrol) % path.size()
			var point: Array = path[index]
			var target := Vector2i(int(round(float(point[0]))), int(round(float(point[1]))))
			if record.tile == target:
				record.patrol = index + 1
				record.timer = 0.25
				return
			dir = _dir_toward(record.tile, target)
			reach = 64
		record.timer = 1.0 / maxf(0.25, float(record.get("speed", 1.0)))
	else:
		var choices := ["up", "down", "left", "right"]
		dir = str(choices[randi() % choices.size()])
		record.timer = randf_range(0.6, 1.4)
	_step_record(record, dir, reach, false)


func _creature_act(record: Dictionary) -> void:
	if bool(record.get("sliding", false)):
		record.timer = 0.05
		return
	var behavior := str(record.get("behavior", "wander"))
	var dir := ""
	var reach := int(record.get("radius", 4))
	if bool(record.get("flees", false)) and absi(record.tile.x - tile.x) + absi(record.tile.y - tile.y) <= 3:
		dir = _dir_toward(tile, record.tile)
	elif behavior == "patrol":
		var path: Array = record.get("path", [])
		if not path.is_empty():
			var index := int(record.get("patrol", 0)) % path.size()
			var point: Array = path[index]
			var target := Vector2i(int(round(float(point[0]))), int(round(float(point[1]))))
			if record.tile == target:
				record.patrol = index + 1
				record.timer = 0.3
				return
			dir = _dir_toward(record.tile, target)
			reach = 64
	if dir == "":
		var choices := ["up", "down", "left", "right"]
		dir = str(choices[randi() % choices.size()])
	record.timer = 1.0 / maxf(0.25, float(record.get("speed", 1.0)))
	_step_record(record, dir, reach, str(record.get("surface", "")) == "water")


func _dir_toward(from: Vector2i, target: Vector2i) -> String:
	var dx := target.x - from.x
	var dy := target.y - from.y
	if absi(dx) > absi(dy):
		return "right" if dx > 0 else "left"
	if dy > 0:
		return "down"
	if dy < 0:
		return "up"
	return "down"


func _step_record(record: Dictionary, dir: String, reach: int, on_water: bool) -> void:
	if not Rules.DELTA.has(dir):
		return
	var spot: Vector2i = record.tile
	var nxt: Vector2i = spot + Rules.DELTA[dir]
	var home: Vector2i = record.home
	if absi(nxt.x - home.x) > reach or absi(nxt.y - home.y) > reach:
		record.facing = dir
		_set_frame(record.node, dir, false)
		return
	if nxt == tile or not _vacant(nxt, record):
		record.facing = dir
		_set_frame(record.node, dir, false)
		return
	var water := on_water and Rules.cell(map, nxt.x, nxt.y) == "~"
	if on_water and not water:
		return
	if not water and not Rules.can_step(map, spot, dir, _gates_open()):
		return
	record.tile = nxt
	record.facing = dir
	record.sliding = true
	record.slide_from = record.node.position
	record.slide_to = Vector2(nxt.x * 16, nxt.y * 16 + 16)
	record.slide_t = 0.0
	_pose(record.node, record.get("ud"), record.get("lr"), dir, 0.0, true)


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


func _assess(dir: String) -> String:
	if not Rules.DELTA.has(dir):
		return "bump"
	var nxt: Vector2i = tile + Rules.DELTA[dir]
	var warp: Dictionary = _warp_at(nxt)
	if not warp.is_empty():
		if _warp_open(warp):
			return "warp"
		var label := str(warp.get("to", "")).to_lower()
		if "cave" in label:
			return "prompt:strength"
		if "ruin" in label or "jade" in label:
			return "prompt:key"
		return "prompt:locked"
	if Rules.cell(map, nxt.x, nxt.y) == "C" and not _gates_open():
		return "prompt:gate"
	if Rules.cell(map, nxt.x, nxt.y) == "~" and not _can_surf(nxt):
		return "prompt:surf"
	if _npc_blocks(nxt):
		return "block"
	var land := Rules.landing(map, tile, dir, _gates_open())
	var creature := _creature_at(nxt)
	if creature.is_empty() and land.x >= 0:
		creature = _creature_at(land)
	if not creature.is_empty():
		if str(creature.get("interact", "")) != "":
			return "bump"
		return "battle"
	if land.x < 0:
		return "bump"
	return "move"


func _start_step(dir: String) -> void:
	facing = dir
	Game.facing = dir
	_pose(player, player_ud, player_lr, dir, 0.0, false)
	var kind := _assess(dir)
	if kind == "bump" or kind == "block":
		Sfx.play("bump")
		Touch.buzz(16)
		_pose(player, player_ud, player_lr, dir, 0.7, true)
		return
	if kind.begins_with("prompt:"):
		busy = true
		_say_prompt(kind)
		return
	if kind == "warp":
		busy = true
		_go_warp(_warp_at(tile + Rules.DELTA[dir]), dir)
		return
	if kind == "battle":
		var nxt: Vector2i = tile + Rules.DELTA[dir]
		var foe := _creature_at(nxt)
		if foe.is_empty():
			foe = _creature_at(Rules.landing(map, tile, dir, _gates_open()))
		if not foe.is_empty():
			_wild_battle(str(foe.species), 3)
		return
	var land := Rules.landing(map, tile, dir, _gates_open())
	step_active = true
	step_dir = dir
	step_land = land
	step_from = player.position
	step_to = Vector2(land.x * 16, land.y * 16 + 16)
	step_elapsed = 0.0
	step_hop = land.y >= tile.y + 2 and dir == "down"
	if hop_shadow != null:
		hop_shadow.visible = step_hop


func _advance_player(delta: float) -> void:
	step_elapsed += delta
	var duration := _step_seconds()
	var along := clampf(step_elapsed / duration, 0.0, 1.0)
	var pos := step_from.lerp(step_to, along)
	if step_hop:
		pos.y -= sin(along * PI) * 7.0
		if hop_shadow != null:
			hop_shadow.position = step_from.lerp(step_to, along) + Vector2(8, -2)
			hop_shadow.visible = true
	player.position = pos.round()
	_pose(player, player_ud, player_lr, step_dir, along, true)
	if along < 1.0:
		return
	player.position = step_to.round()
	tile = step_land
	Game.tile_x = tile.x
	Game.tile_y = tile.y
	step_active = false
	if hop_shadow != null:
		hop_shadow.visible = false
	var hopped := step_hop
	step_hop = false
	busy = true
	_arrive(hopped)


func _arrive(hopped: bool) -> void:
	if await _pickup_at(tile, false):
		if is_inside_tree():
			busy = false
		return
	if hopped:
		await _maybe_tip("tip_ledge", tr("field.tip_ledge"))
	await _shrine()
	var table := Rules.grass_table(Rules.cell(map, tile.x, tile.y))
	if table != "" and map.has("encounters"):
		await _maybe_tip("tip_grass", tr("field.tip_grass"))
		if not Game.just_battled and _roll_grass(table):
			return
	if _trainer_sight():
		return
	steps += 1
	if steps % 20 == 0:
		Game.autosave()
	if is_inside_tree():
		busy = false


func _say_prompt(kind: String) -> void:
	if kind == "prompt:surf":
		await Ui.lines([tr("field.surf")])
	elif kind == "prompt:gate":
		await Ui.lines([tr("field.gate")])
	elif kind == "prompt:strength":
		await Ui.lines([tr("field.boulder")])
	elif kind == "prompt:key":
		await _blocked_message({"to": "jade ruin", "locked": true})
	else:
		await Ui.lines([tr("field.locked")])
	if is_inside_tree():
		busy = false


func _step_seconds() -> float:
	if bool(Data.options.get("auto_run", true)):
		return 1.0 / 7.5
	return 0.25


func _tap_world(screen: Vector2) -> void:
	if camera == null:
		return
	var world: Vector2 = get_viewport().get_canvas_transform().affine_inverse() * screen
	var spot := Vector2i(int(floor(world.x / 16.0)), int(floor(world.y / 16.0)))
	if absi(spot.x - tile.x) + absi(spot.y - tile.y) > 2:
		return
	if spot != tile:
		facing = _dir_toward(tile, spot)
		Game.facing = facing
		_pose(player, player_ud, player_lr, facing, 0.0, false)
	busy = true
	_finish_interact()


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
	await _shrine()
	var table := Rules.grass_table(Rules.cell(map, tile.x, tile.y))
	if table != "" and map.has("encounters"):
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
	var here := "%d,%d" % [tile.x, tile.y]
	if interact_spots.has(here):
		var locked: Dictionary = interact_spots[here]
		if _warp_open(locked):
			await _go_warp(locked, facing)
		else:
			await _blocked_message(locked)
		return
	for record in creatures:
		if record.tile == ahead and str(record.get("interact", "")) != "":
			await Ui.lines(_spoken([record.interact]))
			return
	for record in npcs:
		if record.tile == ahead:
			record.facing = _opposite(facing)
			_set_frame(record.node, str(record.facing), false)
			await Ui.lines(_spoken(record.lines))
			await _give_gift(record)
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
			await Ui.lines(_spoken([entry.get("text", "")]))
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
	var count := 3 if "x3" in label.to_lower().replace(" ", "") else 1
	return _grant_named(label, count)


func _grant_named(label: String, count: int) -> String:
	var low := label.to_lower()
	var qty := maxi(1, count)
	if "orb" in low or low == "lure":
		Game.bag["lurepod"] = int(Game.bag.get("lurepod", 0)) + qty
		return "%s x%d" % [Data.item_name("lurepod"), qty]
	if "potion" in low or "antidote" in low or "berry" in low or "candy" in low or "ether" in low:
		Game.bag["tonic"] = int(Game.bag.get("tonic", 0)) + qty
		return "%s x%d" % [Data.item_name("tonic"), qty]
	if "marigold" in low:
		Game.bag["marigold_charm"] = int(Game.bag.get("marigold_charm", 0)) + qty
		return "Marigold Charm"
	if "pan dulce" in low:
		for inst in Game.party:
			var max_hp := Data.max_hp_of(inst)
			inst.hp = mini(max_hp, int(inst.hp) + 30)
		return "Pan Dulce"
	Game.bag[label] = int(Game.bag.get(label, 0)) + qty
	return "%s x%d" % [label, qty]


func _give_gift(record: Dictionary) -> void:
	var gift: Variant = record.get("gift", {})
	if typeof(gift) != TYPE_DICTIONARY or gift.is_empty():
		return
	var flag := "gift_%s" % str(record.get("name", ""))
	if bool(gift.get("once", false)) and bool(Game.flags.get(flag, false)):
		return
	Game.flags[flag] = true
	var label := _grant_named(str(gift.get("item", "something")), int(gift.get("qty", 1)))
	Sfx.play("confirm")
	await Ui.lines([tr("field.got") % label])


func _npc_blocks(spot: Vector2i) -> bool:
	for record in npcs:
		if record.tile != spot:
			continue
		if str(record.get("blocks", "")) == "has_partner" and Game.party.is_empty():
			return true
	return false


func _warp_open(warp: Dictionary) -> bool:
	if not bool(warp.get("locked", false)) and not _dest_blocked(warp):
		return true
	var label := str(warp.get("to", "")).to_lower()
	if ("jade" in label or "ruin" in label) and int(Game.bag.get("marigold_charm", 0)) > 0 and _clock_part() == "dawn":
		return true
	return false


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
		if int(Game.bag.get("marigold_charm", 0)) > 0:
			await Ui.lines([tr("field.dawn_door")])
		else:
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
			var lowered := label.to_lower()
			if ("jade" in lowered or "ruin" in lowered) and _warp_open(warp):
				dest = "jade_ruin"
			else:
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
	Game.flags["world"] = 3
	Game.autosave()
	await Ui.go("res://scenes/overworld.tscn")


func _landing(dest: String, warp: Dictionary, _dir: String) -> Vector2i:
	if dest == "route_1":
		return Vector2i(int(warp.get("step_x", 34)) - 17, 98)
	if dest == "dawn_town" and kind == "route":
		return Vector2i(int(warp.get("step_x", 17)) + 17, 1)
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
	if "route 1" in key or key == "route1":
		return "route_1"
	if "dawn" in key:
		return "dawn_town"
	if "cave" in key or "ruin" in key or "route 2" in key or key == "":
		return ""
	return key.replace(" ", "_")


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
	var phase := _phase_def()
	var modulate: Array = phase.get("modulate", [1, 1, 1])
	if modulate.size() >= 3:
		tint.color = Color(float(modulate[0]), float(modulate[1]), float(modulate[2]))
	else:
		tint.color = Color(1, 1, 1)
	var lamps_on := bool(phase.get("lamps_on", false))
	var windows_on := bool(phase.get("windows_lit", false))
	for lamp in lights:
		var kind_name := str(lamp.get_meta("kind", "any"))
		if kind_name == "window":
			lamp.enabled = windows_on
		elif kind_name == "lamp":
			lamp.enabled = lamps_on
		else:
			lamp.enabled = lamps_on or windows_on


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


func _hour_now() -> int:
	if Game.flags.has("hour"):
		return int(Game.flags["hour"])
	return int(Time.get_datetime_dict_from_system().hour)


func _clock_part() -> String:
	var phase := _phase_def()
	if phase.has("name"):
		return str(phase.name)
	return Rules.day_part(_hour_now())


func _phase_def() -> Dictionary:
	var hour := _hour_now()
	var cycle: Dictionary = map.get("day_night", {})
	var phases: Array = cycle.get("phases", [])
	if phases.is_empty():
		var part := Rules.day_part(hour)
		match part:
			"dawn":
				return {"name": "dawn", "modulate": [1.0, 0.86, 0.74]}
			"dusk":
				return {"name": "dusk", "modulate": [1.0, 0.74, 0.58], "lamps_on": true}
			"night":
				return {"name": "night", "modulate": [0.45, 0.52, 0.78], "lamps_on": true, "windows_lit": true}
			_:
				return {"name": "day", "modulate": [1, 1, 1]}
	var best: Dictionary = {}
	var best_hour := -1
	for phase in phases:
		var start := int(str(phase.get("start", "0:00")).split(":")[0])
		if start <= hour and start >= best_hour:
			best = phase
			best_hour = start
	if best.is_empty():
		for phase in phases:
			if str(phase.get("name", "")) == "night":
				return phase
	return best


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


func audit_main_path() -> Array:
	var problems: Array = []
	if not _audit_seek(true):
		problems.append("stuck before Route 1 at %s" % str(tile))
		return problems
	if str(Game.map_id) != "route_1":
		problems.append("left town onto %s" % str(Game.map_id))
		return problems
	if not _audit_seek(false):
		problems.append("stuck on Route 1 at %s" % str(tile))
	return problems


func _audit_seek(to_exit: bool) -> bool:
	var plan: Array = _audit_plan(to_exit)
	if plan.is_empty():
		return false
	for dir in plan:
		var step := str(dir)
		var kind := _assess(step)
		if kind.begins_with("prompt:") or kind == "block" or kind == "battle":
			push_error("path %s at %s facing %s" % [kind, str(tile), step])
			return false
		if kind == "warp":
			_instant_warp(step)
			return str(Game.map_id) == "route_1" if to_exit else false
		var land := Rules.landing(map, tile, step, false)
		if land.x < 0:
			return false
		tile = land
		Game.tile_x = tile.x
		Game.tile_y = tile.y
	if to_exit:
		return false
	return tile.y <= 5


func _audit_plan(to_exit: bool) -> Array:
	var start := tile
	var queue: Array = [start]
	var prev := {start: Vector2i(-1, -1)}
	var came: Dictionary = {}
	var goal := Vector2i(-1, -1)
	var warp_dir := ""
	while not queue.is_empty():
		var here: Vector2i = queue.pop_front()
		tile = here
		if to_exit and Rules.cell(map, here.x, here.y) == "E":
			goal = here
			break
		if not to_exit and here.y <= 5 and Rules.cell(map, here.x, here.y) != "~":
			goal = here
			break
		for dir in Rules.DELTA:
			var kind := _assess(str(dir))
			if to_exit and kind == "warp":
				var warp: Dictionary = _warp_at(here + Rules.DELTA[str(dir)])
				if _map_id_for(str(warp.get("to", ""))) == "route_1":
					goal = here
					warp_dir = str(dir)
					break
				continue
			if kind != "move":
				continue
			var nxt := Rules.landing(map, here, str(dir), false)
			if nxt.x < 0 or prev.has(nxt):
				continue
			prev[nxt] = here
			came[nxt] = str(dir)
			queue.append(nxt)
		if goal.x >= 0:
			break
	tile = start
	if goal.x < 0:
		return []
	var steps: Array = []
	var cursor := goal
	while cursor != start:
		steps.append(str(came[cursor]))
		cursor = prev[cursor]
	steps.reverse()
	if warp_dir != "":
		steps.append(warp_dir)
	return steps


func _audit_key(at: Vector2i, dir: String) -> String:
	return "%s:%d,%d:%s" % [Game.map_id, at.x, at.y, dir]


func _instant_warp(dir: String) -> void:
	var warp := _warp_at(tile + Rules.DELTA[dir])
	var label := str(warp.get("to", ""))
	var dest := _map_id_for(label)
	var landing := _landing(dest, warp, dir)
	Game.map_id = dest
	Game.tile_x = landing.x
	Game.tile_y = landing.y
	Game.facing = _arrival_facing(dest, dir)
	warps.clear()
	interact_spots.clear()
	_load_map()
	_index_warps()
