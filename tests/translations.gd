extends SceneTree

## Every player-facing key must resolve to real copy, never to the key itself.
## Run: godot --headless --path . -s res://tests/translations.gd

var _errors: Array = []
var _key_pattern := RegEx.new()


func _init() -> void:
	_key_pattern.compile("^[a-z][a-z0-9_]*(\\.[a-z0-9_]+)+$")
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	await process_frame
	var data = root.get_node("Data")
	data.apply_language()
	if not FileAccess.file_exists("res://locale/ui_source.txt"):
		_fail("plain translation copy missing; Android cannot read the imported csv")
	var packed = load("res://locale/ui.en.translation")
	if packed == null or not (packed is Translation):
		_fail("English translation resource did not load")
	elif str(packed.get_message("battle.fight")) != "Fight":
		_fail("exported catalog missing battle.fight: %s" % packed.get_message("battle.fight"))
	elif str(packed.get_message("ui.new_game")) != "New Game":
		_fail("exported catalog missing ui.new_game")
	_check_catalog()
	_check_scripts()
	_check_keyed_json("res://town/dawn_town_v3.json")
	_check_keyed_json("res://route1/route1.json")
	_check_keyed_json("res://data/npc_lines.json")
	for id in ["mosslet", "xolspark", "capybub"]:
		_expect("starter." + id)
	if tr("battle.what").find("%s") < 0:
		_fail("battle.what lost its name placeholder: %s" % tr("battle.what"))
	await _check_visible("res://scenes/title.tscn")
	await _check_visible("res://scenes/starter.tscn")
	await _check_visible("res://scenes/intro.tscn")
	if _errors.is_empty():
		print("TRANSLATIONS OK")
		quit(0)
	else:
		for err in _errors:
			push_error(str(err))
		print("TRANSLATIONS FAIL %d" % _errors.size())
		quit(1)


func _check_catalog() -> void:
	var file := FileAccess.open("res://locale/ui.csv", FileAccess.READ)
	if file == null:
		file = FileAccess.open("res://locale/ui_source.txt", FileAccess.READ)
	if file == null:
		_fail("translation source missing")
		return
	var header := file.get_csv_line()
	var key_i := header.find("keys")
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.is_empty() or key_i < 0 or key_i >= row.size():
			continue
		var key := str(row[key_i])
		if key == "":
			continue
		_expect(key)


func _expect(key: String) -> void:
	var message := str(tr(key))
	if message == "" or message == key or _key_pattern.search(message) != null:
		_fail("unresolved %s -> %s" % [key, message])


func _check_scripts() -> void:
	var pattern := RegEx.new()
	pattern.compile("tr\\(\"([a-z][a-z0-9_.]*)\"\\)")
	_scan_dir("res://scripts", pattern)


func _scan_dir(path: String, pattern: RegEx) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if name.begins_with("."):
			name = dir.get_next()
			continue
		var full := path + "/" + name
		if dir.current_is_dir():
			_scan_dir(full, pattern)
		elif name.ends_with(".gd"):
			var text := FileAccess.get_file_as_string(full)
			for match in pattern.search_all(text):
				_expect(match.get_string(1))
		name = dir.get_next()


func _check_keyed_json(path: String) -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	_walk_json(parsed)


func _walk_json(value: Variant) -> void:
	if typeof(value) == TYPE_STRING:
		var text := str(value)
		if _key_pattern.search(text) != null and text.begins_with("dlg."):
			_expect(text)
	elif typeof(value) == TYPE_ARRAY:
		for entry in value:
			_walk_json(entry)
	elif typeof(value) == TYPE_DICTIONARY:
		for key in value:
			_walk_json(value[key])


func _check_visible(scene_path: String) -> void:
	var err := change_scene_to_file(scene_path)
	if err != OK:
		_fail("scene %s" % scene_path)
		return
	for _i in 8:
		await process_frame
	var scene := current_scene
	if scene == null:
		_fail("no scene %s" % scene_path)
		return
	_walk_controls(scene, scene_path)


func _walk_controls(node: Node, scene_path: String) -> void:
	if node is Label or node is Button:
		var text := ""
		if node is Label:
			text = (node as Label).text
		else:
			text = (node as Button).text
		if _key_pattern.search(text) != null:
			_fail("visible key %s on %s" % [text, scene_path])
	for child in node.get_children():
		_walk_controls(child, scene_path)


func _fail(message: String) -> void:
	_errors.append(message)
	print("FAIL ", message)
