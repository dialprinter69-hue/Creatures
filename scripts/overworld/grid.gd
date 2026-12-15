extends RefCounted

const TILE := 16
const SOLID := "#wRWD=cSF"

const DELTA := {
	"up": Vector2i(0, -1),
	"down": Vector2i(0, 1),
	"left": Vector2i(-1, 0),
	"right": Vector2i(1, 0),
}


static func opposite(facing: String) -> String:
	match facing:
		"up":
			return "down"
		"down":
			return "up"
		"left":
			return "right"
		_:
			return "left"


static func in_bounds(map: Dictionary, x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < int(map.width) and y < int(map.height)


static func cell(map: Dictionary, x: int, y: int) -> String:
	if not in_bounds(map, x, y):
		return "#"
	var row: String = map.rows[y]
	return row.substr(x, 1)


static func is_solid_char(ch: String) -> bool:
	return SOLID.find(ch) >= 0


static func tile_solid(map: Dictionary, x: int, y: int) -> bool:
	return is_solid_char(cell(map, x, y))


static func npc_at(map: Dictionary, x: int, y: int) -> Dictionary:
	for npc in map.get("npcs", []):
		if int(npc.x) == x and int(npc.y) == y:
			return npc
	return {}


static func sign_at(map: Dictionary, x: int, y: int) -> Dictionary:
	for sign in map.get("signs", []):
		if int(sign.x) == x and int(sign.y) == y:
			return sign
	return {}


static func warp_at(map: Dictionary, x: int, y: int) -> Dictionary:
	for warp in map.get("warps", []):
		if int(warp.x) == x and int(warp.y) == y:
			return warp
	return {}


static func blocked(map: Dictionary, x: int, y: int) -> bool:
	if tile_solid(map, x, y):
		return true
	return not npc_at(map, x, y).is_empty()


static func tile_index(ch: String, tall_frame: int) -> int:
	match ch:
		",":
			return 0
		".", "+":
			return 1
		"~":
			return 14 if tall_frame == 1 else 2
		"w":
			return 3
		"#":
			return 4
		"f":
			return 5
		"R":
			return 6
		"W":
			return 7
		"D":
			return 8
		"=":
			return 9
		"c":
			return 10
		"H":
			return 11
		"S":
			return 12
		"F":
			return 13
		_:
			return 4
