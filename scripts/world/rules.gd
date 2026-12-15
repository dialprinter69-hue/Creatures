extends RefCounted

const DELTA := {
	"up": Vector2i(0, -1),
	"down": Vector2i(0, 1),
	"left": Vector2i(-1, 0),
	"right": Vector2i(1, 0),
}

const GRIND_ORIGIN := Vector2i(28, 56)


static func cell(map: Dictionary, x: int, y: int) -> String:
	var rows: Array = map.get("ascii", [])
	if y < 0 or y >= rows.size():
		return "X"
	var row := str(rows[y])
	if x < 0 or x >= row.length():
		return "X"
	return row.substr(x, 1)


static func in_bounds(map: Dictionary, x: int, y: int) -> bool:
	var rows: Array = map.get("ascii", [])
	if y < 0 or y >= rows.size():
		return false
	return x >= 0 and x < str(rows[y]).length()


static func collision_at(map: Dictionary, x: int, y: int) -> int:
	var grid: Array = map.get("collision", [])
	if y < 0 or y >= grid.size():
		return 1
	var row: Array = grid[y]
	if x < 0 or x >= row.size():
		return 1
	return int(row[x])


static func height_at(map: Dictionary, x: int, y: int) -> int:
	var grid: Array = map.get("height", [])
	if y < 0 or y >= grid.size():
		return 0
	var row: Array = grid[y]
	if x < 0 or x >= row.size():
		return 0
	return int(row[x])


static func can_step(map: Dictionary, from: Vector2i, dir: String, gates_open: bool) -> bool:
	if not DELTA.has(dir):
		return false
	var delta: Vector2i = DELTA[dir]
	var to := from + delta
	if not in_bounds(map, to.x, to.y):
		return false
	var ch_to := cell(map, to.x, to.y)
	var ch_from := cell(map, from.x, from.y)
	if collision_at(map, to.x, to.y) == 2:
		return false
	if ch_to == "v" and dir == "up":
		return false
	if ch_to == "C":
		if not gates_open:
			return false
	elif collision_at(map, to.x, to.y) == 1:
		return false
	var h0 := height_at(map, from.x, from.y)
	var h1 := height_at(map, to.x, to.y)
	if h0 == h1:
		return true
	var stair := ch_from == "H" or ch_to == "H"
	var jump := dir == "down" and (ch_from == "v" or ch_to == "v")
	if stair:
		return true
	if jump and absi(h0 - h1) <= 1:
		return true
	return false


static func landing(map: Dictionary, from: Vector2i, dir: String, gates_open: bool) -> Vector2i:
	if not DELTA.has(dir):
		return Vector2i(-1, -1)
	var delta: Vector2i = DELTA[dir]
	var to := from + delta
	if not in_bounds(map, to.x, to.y):
		return Vector2i(-1, -1)
	if collision_at(map, to.x, to.y) == 2:
		if dir != "down":
			return Vector2i(-1, -1)
		var land := to + Vector2i(0, 1)
		if not in_bounds(map, land.x, land.y):
			return Vector2i(-1, -1)
		if collision_at(map, land.x, land.y) == 1:
			return Vector2i(-1, -1)
		return land
	if not can_step(map, from, dir, gates_open):
		return Vector2i(-1, -1)
	return to


static func grass_table(ch: String) -> String:
	match ch:
		",":
			return "tall_grass"
		"*":
			return "orchid_grass"
		";":
			return "dark_grass"
		_:
			return ""


static func is_grind(tile: Vector2i, table: String) -> bool:
	if table != "tall_grass":
		return false
	return absi(tile.x - GRIND_ORIGIN.x) <= 6 and absi(tile.y - GRIND_ORIGIN.y) <= 6


static func step_chance(grind: bool) -> int:
	if grind:
		return int(round(10.0 * 1.25))
	return 10


static func day_part(hour: int) -> String:
	if hour >= 5 and hour < 8:
		return "dawn"
	if hour >= 8 and hour < 17:
		return "day"
	if hour >= 18 and hour < 20:
		return "dusk"
	return "night"


static func roll_encounter(rows: Array, roll: int, grind: bool) -> Dictionary:
	var usable: Array = []
	var total := 0
	for row in rows:
		if typeof(row) != TYPE_DICTIONARY:
			continue
		var rate := int(row.get("rate", 0))
		if rate <= 0:
			continue
		usable.append(row)
		total += rate
	if total <= 0:
		return {}
	var pick := posmod(roll, total)
	var acc := 0
	for row in usable:
		acc += int(row.get("rate", 0))
		if pick < acc:
			var min_l := int(row.get("min", 2))
			var max_l := int(row.get("max", min_l))
			var span := maxi(1, max_l - min_l + 1)
			var level := min_l + posmod(roll, span)
			if grind:
				level += 1
			return {"species": str(row.get("species", "")), "level": level}
	return {}
