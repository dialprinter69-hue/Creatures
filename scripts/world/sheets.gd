extends RefCounted

## Each NPC is drawn from their own sheet. `sprite` in the map is either a
## path (assets/sprites/npcs/mom.png) or a short id (kid).

static func stem(entry: Dictionary) -> String:
	var raw := str(entry.get("sprite", entry.get("sheet", "")))
	if raw == "":
		raw = str(entry.get("walk_sprite", ""))
	if raw == "":
		return ""
	var file := raw
	var slash := raw.rfind("/")
	if slash >= 0:
		file = raw.substr(slash + 1)
	file = file.trim_suffix(".png").trim_suffix("_walk3").trim_suffix("_walk")
	return file


static func file_for(id: String, kind: String) -> String:
	if id == "":
		return ""
	var suffix := ".png"
	if kind == "walk":
		suffix = "_walk.png"
	elif kind == "walk3":
		suffix = "_walk3.png"
	for folder in ["res://assets/sprites/npcs/", "res://assets/sprites/overworld/", "res://assets/sprites/player/"]:
		var path := str(folder) + id + suffix
		if FileAccess.file_exists(path):
			return path
	return ""


static func texture_for(entry: Dictionary, kind: String) -> Texture2D:
	var path := file_for(stem(entry), kind)
	if path == "":
		return null
	return load(path) as Texture2D
