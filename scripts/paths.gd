extends RefCounted

## Drop-in asset paths. See docs/ART_SPEC.md and docs/AUDIO_SPEC.md.


static func texture(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var loaded = load(path)
		if loaded is Texture2D:
			return loaded
	return null


static func battle_sprite(species_id: String, from_back: bool) -> Texture2D:
	var side := "back" if from_back else "front"
	var direct := texture("res://assets/sprites/battle/%s/%s.png" % [side, species_id])
	if direct != null:
		return direct
	if not Data.creatures.has(species_id):
		return null
	var number := int(Data.creature(species_id).number)
	return texture("res://assets/battle/%03d.png" % number)


static func player_walk() -> Texture2D:
	var sheet := texture("res://assets/sprites/player/walk.png")
	if sheet != null:
		return sheet
	return texture("res://assets/sprites/player.png")


static func npc_sheet(npc_id: String) -> Texture2D:
	var direct := texture("res://assets/sprites/npcs/%s.png" % npc_id)
	if direct != null:
		return direct
	return texture("res://assets/sprites/npcs.png")


static func ui_frame() -> Texture2D:
	return texture("res://assets/ui/frame_text.png")


static func audio_file(kind: String, slot: String) -> AudioStream:
	for ext in ["ogg", "wav"]:
		var path := "res://assets/audio/%s/%s.%s" % [kind, slot, ext]
		if ResourceLoader.exists(path):
			var loaded = load(path)
			if loaded is AudioStream:
				return loaded
	var legacy := "res://assets/sfx/%s.wav" % slot
	if kind == "sfx" and ResourceLoader.exists(legacy):
		var old = load(legacy)
		if old is AudioStream:
			return old
	return null
