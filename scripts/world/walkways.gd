extends RefCounted

## Bridge, plank, and dock sprites sit on top of stream tiles. Those deck
## cells are land: walkable, and not a surf prompt.

const DECK_WORDS := ["bridge", "plank", "dock", "boardwalk"]


static func apply(map: Dictionary, atlas: Image, sprites: Dictionary) -> int:
	if atlas == null:
		return 0
	var rows: Array = map.get("ascii", [])
	var collision: Array = map.get("collision", [])
	if rows.is_empty() or collision.is_empty():
		return 0
	var opened := 0
	for entry in map.get("objects", []):
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var sprite_name := str(entry.get("sprite", ""))
		var lower := sprite_name.to_lower()
		var deck := false
		for word in DECK_WORDS:
			if lower.find(word) >= 0:
				deck = true
				break
		if not deck or not sprites.has(sprite_name):
			continue
		var rect: Dictionary = sprites[sprite_name]
		var spr := atlas.get_region(Rect2i(int(rect.x), int(rect.y), int(rect.w), int(rect.h)))
		var origin := Vector2i(int(entry.get("x", 0)), int(entry.get("y", 0)))
		var x0 := maxi(0, origin.x / 16)
		var y0 := maxi(0, origin.y / 16)
		var x1 := mini(str(rows[0]).length() - 1, (origin.x + int(entry.get("w", 16)) - 1) / 16)
		var y1 := mini(rows.size() - 1, (origin.y + int(entry.get("h", 16)) - 1) / 16)
		for ty in range(y0, y1 + 1):
			for tx in range(x0, x1 + 1):
				if str(rows[ty])[tx] != "~":
					continue
				if not _deck_covers(spr, origin, tx, ty):
					continue
				var text := str(rows[ty])
				rows[ty] = text.substr(0, tx) + "." + text.substr(tx + 1)
				collision[ty][tx] = 0
				opened += 1
	map["ascii"] = rows
	map["collision"] = collision
	return opened


static func _deck_covers(spr: Image, origin: Vector2i, tx: int, ty: int) -> bool:
	var opaque := 0
	for py in range(ty * 16, ty * 16 + 16):
		for px in range(tx * 16, tx * 16 + 16):
			var sx := px - origin.x
			var sy := py - origin.y
			if sx < 0 or sy < 0 or sx >= spr.get_width() or sy >= spr.get_height():
				continue
			if spr.get_pixel(sx, sy).a > 0.15:
				opaque += 1
	return opaque >= int(16 * 16 * 0.22)
