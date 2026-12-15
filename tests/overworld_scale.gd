extends SceneTree

## Wild creatures are not standing on the map, and no battle sprite is drawn there.
## Route 1's encounter grass is large enough that the road has to cross it.
## Run: godot --headless --path . -s res://tests/overworld_scale.gd

const Rules = preload("res://scripts/world/rules.gd")

var _errors: Array = []


func _init() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	_check_route_grass()
	var game = root.get_node("Game")
	game.new_game("mosslet")
	await _check_map("res://scenes/overworld.tscn")
	game.map_id = "route_1"
	game.tile_x = 18
	game.tile_y = 40
	game.facing = "up"
	game.flags["world"] = 3
	await _check_map("res://scenes/overworld.tscn")
	if _errors.is_empty():
		print("OVERWORLD SCALE OK")
		quit(0)
	else:
		for err in _errors:
			push_error(str(err))
		print("OVERWORLD SCALE FAIL %d" % _errors.size())
		quit(1)


func _check_map(scene_path: String) -> void:
	var err := change_scene_to_file(scene_path)
	if err != OK:
		_fail("scene %s" % err)
		return
	for _i in 8:
		await process_frame
	var field = current_scene
	if field == null:
		_fail("no overworld")
		return
	if field.creatures.size() != 0:
		_fail("%s still has %d map creatures" % [field.kind, field.creatures.size()])
	_scan_sprites(field)


func _scan_sprites(node: Node) -> void:
	if node is Sprite2D:
		var sprite := node as Sprite2D
		var tex := sprite.texture
		if tex != null:
			var path := tex.resource_path
			if path.contains("/battle/") or path.contains("assets/battle/"):
				_fail("battle sprite on the map: %s" % path)
			if path.contains("/overworld/") and tex.get_height() > 32:
				_fail("overworld sheet too tall: %s %d" % [path, tex.get_height()])
			var frames := maxi(1, sprite.hframes)
			var frame_h := int(tex.get_height() / frames) if path.contains("/overworld/") else tex.get_height()
			if path.contains("/overworld/") and frame_h > 32:
				_fail("creature frame %d px in %s" % [frame_h, path])
	for child in node.get_children():
		_scan_sprites(child)


func _check_route_grass() -> void:
	var route: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://route1/route1.json"))
	if route.is_empty():
		_fail("route json")
		return
	if route.get("creatures", [1]).size() != 0:
		_fail("route json still lists creatures")
	var town: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://town/dawn_town_v3.json"))
	if town.get("creatures", [1]).size() != 0:
		_fail("town json still lists creatures")
	var tall := 0
	var dark := 0
	var orchid := 0
	var water := 0
	var rows: Array = route.ascii
	for y in rows.size():
		var row := str(rows[y])
		for x in row.length():
			var ch := row.substr(x, 1)
			var table := Rules.grass_table(ch)
			if table != "":
				if Rules.collision_at(route, x, y) != 0:
					_fail("encounter grass blocked at %d,%d" % [x, y])
				var encounters: Dictionary = route.encounters
				var block: Dictionary = encounters.get(table, {})
				var day: Array = block.get("day", [])
				if day.is_empty():
					_fail("no day table for %s" % table)
			if ch == ",":
				tall += 1
			elif ch == ";":
				dark += 1
			elif ch == "*":
				orchid += 1
			elif ch == "~":
				water += 1
	if tall < 300:
		_fail("tall grass only %d tiles" % tall)
	if dark < 40:
		_fail("dark grass only %d" % dark)
	if orchid < 24:
		_fail("orchid grass only %d" % orchid)
	if water < 250:
		_fail("water only %d" % water)
	var big := _large_patches(route, ",")
	if big < 4:
		_fail("expected several large tall-grass patches, got %d" % big)
	if not _reaches(route, false):
		_fail("Route 1 no longer connects south to north")
	if _reaches(route, true):
		_fail("a road still avoids every encounter patch")


func _large_patches(map: Dictionary, ch: String) -> int:
	var rows: Array = map.ascii
	var seen := {}
	var big := 0
	for y in rows.size():
		var row := str(rows[y])
		for x in row.length():
			if row.substr(x, 1) != ch or seen.has(Vector2i(x, y)):
				continue
			var queue: Array = [Vector2i(x, y)]
			seen[Vector2i(x, y)] = true
			var count := 0
			var min_x := x
			var max_x := x
			var min_y := y
			var max_y := y
			while not queue.is_empty():
				var here: Vector2i = queue.pop_front()
				count += 1
				min_x = mini(min_x, here.x)
				max_x = maxi(max_x, here.x)
				min_y = mini(min_y, here.y)
				max_y = maxi(max_y, here.y)
				for dir in Rules.DELTA:
					var nxt: Vector2i = here + Rules.DELTA[dir]
					if seen.has(nxt):
						continue
					if Rules.cell(map, nxt.x, nxt.y) != ch:
						continue
					seen[nxt] = true
					queue.append(nxt)
			var wide := max_x - min_x + 1
			var deep := max_y - min_y + 1
			if count >= 24 and wide >= 6 and deep >= 4:
				big += 1
	return big


func _reaches(map: Dictionary, avoid_grass: bool) -> bool:
	var start := Vector2i(17, 99)
	var queue: Array = [start]
	var seen := {start: true}
	while not queue.is_empty():
		var here: Vector2i = queue.pop_front()
		if here.y <= 5 and Rules.cell(map, here.x, here.y) != "~":
			return true
		for dir in Rules.DELTA:
			var nxt := Rules.landing(map, here, dir, false)
			if nxt.x < 0 or seen.has(nxt):
				continue
			if avoid_grass and Rules.grass_table(Rules.cell(map, nxt.x, nxt.y)) != "":
				continue
			seen[nxt] = true
			queue.append(nxt)
	return false


func _fail(message: String) -> void:
	_errors.append(message)
	print("FAIL ", message)
