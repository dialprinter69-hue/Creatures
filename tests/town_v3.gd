extends SceneTree

const Rules = preload("res://scripts/world/rules.gd")

var _errors: Array = []


func _init() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var town := _json("res://town/dawn_town_v3.json")
	if int(town.get("version", 0)) != 3:
		_fail("version %s" % str(town.get("version", 0)))
	var start_raw: Array = town.get("player_start", [])
	var start := Vector2i(int(start_raw[0]), int(start_raw[1]))
	if Rules.collision_at(town, start.x, start.y) != 0:
		_fail("start is blocked")
	var exit := _first_exit(town)
	if exit.x < 0:
		_fail("no north exit")
	elif not _reaches(town, start, exit):
		_fail("start cannot reach the north exit")
	if not _exit_covers_path(town):
		_fail("exit does not cover the path at columns 34 and 35")
	var ledge := _first_collision(town, 2)
	if ledge.x < 0:
		_fail("no ledge collision")
	elif Rules.landing(town, ledge + Vector2i(0, 1), "up", false).x >= 0:
		_fail("climbed a v3 ledge")
	else:
		var land := Rules.landing(town, ledge + Vector2i(0, -1), "down", false)
		if land != ledge + Vector2i(0, 1):
			_fail("ledge jump landed on %s" % str(land))
	if _errors.is_empty():
		print("TOWN V3 OK")
		quit(0)
	else:
		for err in _errors:
			push_error(str(err))
		quit(1)


func _reaches(map: Dictionary, start: Vector2i, goal: Vector2i) -> bool:
	var queue: Array = [start]
	var seen := {start: true}
	while not queue.is_empty():
		var here: Vector2i = queue.pop_front()
		if here == goal or Rules.cell(map, here.x, here.y) == "E":
			return true
		for dir in Rules.DELTA:
			var nxt := Rules.landing(map, here, dir, false)
			if nxt.x < 0 or seen.has(nxt):
				continue
			seen[nxt] = true
			queue.append(nxt)
	return false


func _exit_covers_path(map: Dictionary) -> bool:
	return Rules.cell(map, 34, 0) == "E" and Rules.cell(map, 35, 0) == "E"


func _first_exit(map: Dictionary) -> Vector2i:
	var rows: Array = map.get("ascii", [])
	for y in rows.size():
		var row := str(rows[y])
		var x := row.find("E")
		if x >= 0:
			return Vector2i(x, y)
	return Vector2i(-1, -1)


func _first_collision(map: Dictionary, wanted: int) -> Vector2i:
	var grid: Array = map.get("collision", [])
	for y in grid.size():
		var row: Array = grid[y]
		for x in row.size():
			if int(row[x]) == wanted and Rules.collision_at(map, x, y + 1) != 1:
				return Vector2i(x, y)
	return Vector2i(-1, -1)


func _json(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed


func _fail(reason: String) -> void:
	_errors.append(reason)
	print("FAIL ", reason)
