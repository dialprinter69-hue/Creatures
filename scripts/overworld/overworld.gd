extends Node2D

const Grid = preload("res://scripts/overworld/grid.gd")
const Widgets = preload("res://scripts/ui/widgets.gd")
const Pal = preload("res://scripts/palette.gd")

var map: Dictionary
var tile := Vector2i.ZERO
var facing := "down"
var moving := false
var locked := false
var step_frame := 0
var bump_dir := ""
var safe_tile := Vector2i(-999, -999)
var player: Sprite2D
var camera: Camera2D
var npc_nodes := {}
var map_sprite: Sprite2D
var tileset: Image
var grass_tick := 0.0
var grass_frame := 0


func _ready() -> void:
	Data.apply_language()
	Game.set_mode("overworld")
	Sfx.play_music("town" if str(Game.map_id) == "dawn_town" else "route")
	map = Data.map(Game.map_id)
	if Game.tile_x < 0:
		var spawn: Dictionary = map.spawn
		Game.tile_x = int(spawn.x)
		Game.tile_y = int(spawn.y)
		Game.facing = str(spawn.facing)
	tile = Vector2i(Game.tile_x, Game.tile_y)
	facing = Game.facing
	if Game.just_battled:
		safe_tile = tile
		Game.just_battled = false
	_build_world()
	_place_actors()
	if Game.banner != "":
		var key := Game.banner
		Game.banner = ""
		await Ui.lines([tr(key)])


func _process(delta: float) -> void:
	grass_tick += delta
	if grass_tick >= 0.45:
		grass_tick = 0.0
		grass_frame = 1 - grass_frame
		_paint_map()
	if Game.mode() != "overworld" or moving or locked:
		return
	if Touch.consume_accept():
		_interact()
		return
	if Touch.consume_cancel():
		_open_menu()
		return
	var dir := Touch.held_dir()
	if dir != "":
		_try_move(dir)


func _build_world() -> void:
	var tex: Texture2D = load("res://assets/tiles/tileset.png")
	tileset = tex.get_image()
	map_sprite = Sprite2D.new()
	map_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	map_sprite.centered = false
	add_child(map_sprite)
	_paint_map()

	var sun := DirectionalLight2D.new()
	sun.energy = 1.0
	sun.color = Color("fff6e8")
	add_child(sun)

	player = Sprite2D.new()
	player.texture = preload("res://scripts/paths.gd").player_walk()
	player.hframes = 8
	player.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	player.centered = false
	add_child(player)

	var glow := Sprite2D.new()
	glow.texture = load("res://assets/fx/glow.png")
	glow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	glow.position = Vector2(8, 12)
	glow.scale = Vector2(1.4, 1.4)
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = material
	glow.modulate = Color(1, 1, 1, 0.45)
	player.add_child(glow)

	var lamp := PointLight2D.new()
	lamp.texture = load("res://assets/fx/glow.png")
	lamp.texture_scale = 2.2
	lamp.color = Color("f2b35a")
	lamp.energy = 0.4
	lamp.blend_mode = Light2D.BLEND_MODE_ADD
	lamp.position = Vector2(8, 10)
	player.add_child(lamp)

	camera = Camera2D.new()
	camera.position = Vector2(8, 12)
	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = int(map.width) * Grid.TILE
	camera.limit_bottom = int(map.height) * Grid.TILE
	player.add_child(camera)
	camera.make_current()

	for npc in map.get("npcs", []):
		var sprite := Sprite2D.new()
		sprite.texture = preload("res://scripts/paths.gd").npc_sheet(str(npc.id))
		sprite.hframes = 4 if sprite.texture != null and sprite.texture.get_width() <= 64 else 16
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.centered = false
		sprite.position = Vector2(int(npc.x) * Grid.TILE, int(npc.y) * Grid.TILE - 8)
		sprite.z_index = int(npc.y)
		sprite.frame = _dir_index(str(npc.facing)) if sprite.hframes == 4 else int(npc.sprite) * 4 + _dir_index(str(npc.facing))
		add_child(sprite)
		npc_nodes[str(npc.id)] = sprite

	var tag := CanvasLayer.new()
	tag.layer = 5
	add_child(tag)
	var name_label := Widgets.label(Data.map_name(str(map.id)), Pal.PAPER)
	name_label.position = Vector2(8, 4)
	var backing := Panel.new()
	backing.position = Vector2(4, 2)
	backing.size = Vector2(name_label.get_theme_font("font").get_string_size(name_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 16, 28)
	backing.add_theme_stylebox_override("panel", Widgets.style())
	backing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_child(backing)
	name_label.position = Vector2(8, 4)
	tag.add_child(name_label)


func _paint_map() -> void:
	var image := Image.create(int(map.width) * Grid.TILE, int(map.height) * Grid.TILE, false, Image.FORMAT_RGBA8)
	for y in int(map.height):
		var row: String = map.rows[y]
		for x in int(map.width):
			var index := Grid.tile_index(row.substr(x, 1), grass_frame)
			image.blit_rect(tileset, Rect2i(index * Grid.TILE, 0, Grid.TILE, Grid.TILE), Vector2i(x * Grid.TILE, y * Grid.TILE))
	map_sprite.texture = ImageTexture.create_from_image(image)


func _place_actors() -> void:
	player.position = Vector2(tile.x * Grid.TILE, tile.y * Grid.TILE - 8)
	player.z_index = tile.y
	_update_player_frame()


func _try_move(dir: String) -> void:
	facing = dir
	Game.facing = dir
	_update_player_frame()
	var delta: Vector2i = Grid.DELTA[dir]
	var next: Vector2i = tile + delta
	if Grid.blocked(map, next.x, next.y):
		if bump_dir != dir:
			Sfx.play("cancel")
			bump_dir = dir
		return
	bump_dir = ""
	moving = true
	tile = next
	Game.tile_x = tile.x
	Game.tile_y = tile.y
	step_frame = 1 - step_frame
	_update_player_frame()
	var dest := Vector2(tile.x * Grid.TILE, tile.y * Grid.TILE - 8)
	var tween := create_tween()
	tween.tween_property(player, "position", dest, 0.14)
	await tween.finished
	if not is_inside_tree():
		return
	moving = false
	player.z_index = tile.y
	var warp := Grid.warp_at(map, tile.x, tile.y)
	if not warp.is_empty():
		Game.map_id = str(warp.map)
		Game.tile_x = int(warp.tx)
		Game.tile_y = int(warp.ty)
		Game.facing = str(warp.facing)
		get_tree().change_scene_to_file("res://scenes/overworld.tscn")
		return
	await _maybe_encounter()


func _maybe_encounter() -> void:
	var enc = map.get("encounter")
	if typeof(enc) != TYPE_DICTIONARY:
		return
	if Grid.cell(map, tile.x, tile.y) != "~":
		return
	if tile == safe_tile:
		return
	if Game.first_living() < 0:
		locked = true
		await Ui.lines([tr("dlg.too_tired")])
		locked = false
		safe_tile = tile
		return
	if randf() >= float(enc.rate):
		return
	locked = true
	safe_tile = tile
	_rustle()
	Sfx.play("menu")
	await get_tree().create_timer(0.28).timeout
	if not is_inside_tree():
		return
	Game.pending_encounter = _roll(enc.table)
	Game.just_battled = true
	get_tree().change_scene_to_file("res://scenes/battle.tscn")


func _roll(table: Array) -> Dictionary:
	var total := 0
	for row in table:
		total += int(row.weight)
	var roll := randi() % maxi(1, total)
	var cursor := 0
	for row in table:
		cursor += int(row.weight)
		if roll < cursor:
			return {
				"species": str(row.species),
				"level": randi_range(int(row.min), int(row.max)),
			}
	var last: Dictionary = table.back()
	return {"species": str(last.species), "level": int(last.min)}


func _rustle() -> void:
	var bits := CPUParticles2D.new()
	bits.texture = load("res://assets/fx/leaf.png")
	bits.amount = 10
	bits.lifetime = 0.45
	bits.one_shot = true
	bits.explosiveness = 0.9
	bits.direction = Vector2(0, -1)
	bits.spread = 70.0
	bits.initial_velocity_min = 16.0
	bits.initial_velocity_max = 36.0
	bits.gravity = Vector2(0, 40)
	bits.position = Vector2(8, 8)
	player.add_child(bits)
	bits.emitting = true


func _interact() -> void:
	var ahead: Vector2i = tile + (Grid.DELTA[facing] as Vector2i)
	var npc := Grid.npc_at(map, ahead.x, ahead.y)
	if not npc.is_empty():
		_face_npc(npc)
		await Ui.lines(_translate_lines(npc.lines))
		if str(npc.get("script", "")) == "give_lurepods" and not bool(Game.flags.get("sol_gift", false)):
			Game.bag.lurepod = int(Game.bag.get("lurepod", 0)) + int(Data.slice.sol_gift)
			Game.flags["sol_gift"] = true
			await Ui.lines([tr("dlg.sol.gift")])
		return
	var sign := Grid.sign_at(map, ahead.x, ahead.y)
	if not sign.is_empty():
		await Ui.lines(_translate_lines(sign.lines))
		return
	if Grid.cell(map, tile.x, tile.y) == "H":
		Game.heal_party()
		Sfx.play("heal")
		await Ui.lines([tr("dlg.spring")])


func _translate_lines(keys: Array) -> Array:
	var out: Array = []
	for key in keys:
		out.append(tr(str(key)))
	return out


func _face_npc(npc: Dictionary) -> void:
	var sprite: Sprite2D = npc_nodes.get(str(npc.id))
	if sprite == null:
		return
	sprite.frame = _dir_index(Grid.opposite(facing)) if sprite.hframes == 4 else int(npc.get("sprite", 0)) * 4 + _dir_index(Grid.opposite(facing))


func _open_menu() -> void:
	Game.push_mode("menu")
	var menu := preload("res://scripts/ui/pause_menu.gd").new()
	add_child(menu)
	await menu.closed
	if is_instance_valid(menu):
		menu.queue_free()
	if Game.mode() == "menu":
		Game.pop_mode()


func _update_player_frame() -> void:
	var base: int = {"down": 0, "up": 2, "left": 4, "right": 6}[facing]
	player.frame = base + step_frame


func _dir_index(dir: String) -> int:
	match dir:
		"down":
			return 0
		"up":
			return 1
		"left":
			return 2
		_:
			return 3
