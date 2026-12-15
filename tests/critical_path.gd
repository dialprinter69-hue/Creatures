extends SceneTree

const Sheets = preload("res://scripts/world/sheets.gd")

var _errors: Array = []


func _init() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	_check_sheets()
	var game = root.get_node("Game")
	game.new_game("mosslet")
	var err := change_scene_to_file("res://scenes/overworld.tscn")
	if err != OK:
		_fail("scene %s" % err)
		quit(1)
		return
	for _i in 8:
		await process_frame
	var field = current_scene
	if field == null or not field.has_method("audit_main_path"):
		_fail("overworld controller missing")
	else:
		var problems: Array = field.audit_main_path()
		for item in problems:
			_fail(str(item))
		var ids := {}
		for record in field.npcs:
			var id := str(record.node.get_meta("sheet_id", ""))
			if id == "":
				_fail("npc missing sheet")
			else:
				ids[id] = true
		if ids.size() < 15:
			_fail("expected at least 15 npc sheets, got %d" % ids.size())
	if _errors.is_empty():
		print("PATH OK")
		quit(0)
	else:
		for item in _errors:
			push_error(str(item))
		quit(1)


func _check_sheets() -> void:
	var file := FileAccess.open("res://town/dawn_town_v3.json", FileAccess.READ)
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	var ids := {}
	for entry in parsed.npcs:
		var id := Sheets.stem(entry)
		var tex := Sheets.texture_for(entry, "idle")
		if tex == null:
			_fail("no texture for %s" % id)
			continue
		ids[id] = tex
	if ids.size() < 15:
		_fail("json sheets %d" % ids.size())
	var seen_tex := {}
	for id in ids:
		var path := Sheets.file_for(id, "idle")
		if seen_tex.has(path):
			_fail("shared texture %s" % path)
		seen_tex[path] = true


func _fail(reason: String) -> void:
	_errors.append(reason)
	print("FAIL ", reason)
