extends SceneTree

const Rules = preload("res://scripts/world/rules.gd")

var _errors: Array = []


func _init() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var data = root.get_node("Data")
	data.language_explicit = false
	data.language = "en"
	data.apply_language()
	if data.wanted_locale() != "en" or TranslationServer.get_locale() != "en":
		_fail("english default locale %s" % TranslationServer.get_locale())
	if tr("ui.new_game") != "New Game" or tr("map.dawn_town") != "Dawn Town":
		_fail("english strings")
	if data.species_id("Mosslet") != "mosslet":
		_fail("species lookup %s" % data.species_id("Mosslet"))

	var town := _json("res://town/dawn_town_v2.json")
	var ledge := _find_char(town, "v")
	if ledge.x < 0:
		_fail("no ledge tile")
	elif Rules.can_step(town, ledge + Vector2i(0, 1), "up", false):
		_fail("ledge allowed a climb")
	elif not Rules.can_step(town, ledge + Vector2i(0, -1), "down", false):
		_fail("ledge blocked the south jump")
	var stair := _find_stair(town)
	if stair.x < 0:
		_fail("no stair step")
	elif not Rules.can_step(town, stair, "up", false):
		_fail("stairs blocked a height change")
	var cliff := {
		"ascii": ["..", ".."],
		"collision": [[0, 0], [0, 0]],
		"height": [[0, 0], [1, 0]],
	}
	if Rules.can_step(cliff, Vector2i(0, 1), "up", false):
		_fail("walked off a height without stairs")

	var route := _json("res://route1/route1.json")
	var tables: Dictionary = route.encounters
	var tall: Dictionary = tables.tall_grass
	var rows: Array = tall.day
	var rolled := Rules.roll_encounter(rows, 0, false)
	if str(rolled.get("species", "")) != "Mosslet" or int(rolled.get("level", 0)) != 2:
		_fail("encounter roll %s" % str(rolled))
	var grind := Rules.roll_encounter(rows, 0, true)
	if int(grind.get("level", 0)) != 3:
		_fail("grind level %s" % str(grind))
	if Rules.step_chance(false) != 10 or Rules.step_chance(true) != 13:
		_fail("encounter rate")
	if not Rules.is_grind(Vector2i(28, 56), "tall_grass"):
		_fail("grind meadow tile")
	if Rules.can_step(route, Vector2i(23, 20), "down", false) and Rules.cell(route, 23, 21) == "C":
		_fail("field gate was open")

	var game = root.get_node("Game")
	var save = root.get_node("Save")
	game.new_game("mosslet")
	if not game.autosave():
		_fail("autosave did not write")
	elif not FileAccess.file_exists(save.path()):
		_fail("autosave file missing")
	else:
		game.party = []
		if not save.read_save():
			_fail("autosave read")
		elif game.party.is_empty() or str(game.party[0].species) != "mosslet":
			_fail("autosave restore")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save.path()))

	if _errors.is_empty():
		print("WORLD OK")
		quit(0)
	else:
		for err in _errors:
			push_error(str(err))
		quit(1)


func _json(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	return parsed


func _find_char(map: Dictionary, ch: String) -> Vector2i:
	var rows: Array = map.ascii
	for y in rows.size():
		var row := str(rows[y])
		var x := row.find(ch)
		if x >= 0:
			return Vector2i(x, y)
	return Vector2i(-1, -1)


func _find_stair(map: Dictionary) -> Vector2i:
	var rows: Array = map.ascii
	for y in range(1, rows.size() - 1):
		var row := str(rows[y])
		var x := row.find("H")
		if x < 0:
			continue
		var here := Vector2i(x, y)
		if Rules.height_at(map, x, y) != Rules.height_at(map, x, y - 1):
			return here
	return Vector2i(-1, -1)


func _fail(reason: String) -> void:
	_errors.append(reason)
	print("FAIL ", reason)
