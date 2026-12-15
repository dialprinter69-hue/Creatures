extends SceneTree

## Headless check for data, battle math, maps, translations, and save/load.
## Run: godot --headless --path . -s res://tests/smoke.gd

const Formulas = preload("res://scripts/battle/formulas.gd")
const Progress = preload("res://scripts/battle/progress.gd")
const Grid = preload("res://scripts/overworld/grid.gd")

var _errors: Array = []


func _init() -> void:
	process_frame.connect(_on_frame, CONNECT_ONE_SHOT)


func _on_frame() -> void:
	_run()
	if _errors.is_empty():
		print("SMOKE OK")
		quit(0)
	else:
		for err in _errors:
			push_error(str(err))
		print("SMOKE FAIL %d" % _errors.size())
		quit(1)


func _run() -> void:
	var data := root.get_node_or_null("Data")
	if data == null:
		_fail("Data autoload missing")
		return
	_check_roster(data)
	_check_chart(data)
	_check_math(data)
	_check_maps(data)
	_check_translations(data)
	_check_save()


func _fail(message: String) -> void:
	_errors.append(message)
	print("FAIL ", message)


func _check_roster(data) -> void:
	if data.creature_list.size() != 100:
		_fail("expected 100 creatures, got %d" % data.creature_list.size())
	var seen := {}
	for entry in data.creature_list:
		var number := int(entry.number)
		if seen.has(number):
			_fail("duplicate number %d" % number)
		seen[number] = true
		if not data.creatures.has(str(entry.id)):
			_fail("missing id index %s" % entry.id)
		for row in entry.learnset:
			if not data.moves.has(str(row.move)):
				_fail("%s learns unknown move %s" % [entry.id, row.move])
		var into := str(entry.evolution.get("into", ""))
		if into != "" and not data.creatures.has(into):
			_fail("%s evolves into unknown %s" % [entry.id, into])
	for n in range(1, 101):
		if not seen.has(n):
			_fail("missing number %d" % n)
	var moss: Dictionary = data.creature("mosslet")
	if str(moss.types[0]) != "Flora" or str(moss.evolution.into) != "slothbloom":
		_fail("mosslet identity")
	if str(data.creature("xolspark").types[0]) != "Blaze":
		_fail("xolspark type")
	if str(data.creature("capybub").types[0]) != "Tide":
		_fail("capybub type")
	if int(Progress.evolution_level(moss, data.slice)) != 6:
		_fail("starter evolution should be level 6 in the slice")
	if int(Progress.evolution_level(data.creature("eyegrub"), data.slice)) != 6:
		_fail("eyegrub keeps its canonical level-6 evolution")
	if int(Progress.evolution_level(data.creature("slothbloom"), data.slice)) != 34:
		_fail("slothbloom should keep its canonical evolution level")


func _check_chart(data) -> void:
	var chart: Dictionary = data.chart
	if Formulas.effectiveness("Blaze", ["Flora"], chart) != 2.0:
		_fail("blaze vs flora")
	if Formulas.effectiveness("Tide", ["Blaze"], chart) != 2.0:
		_fail("tide vs blaze")
	if Formulas.effectiveness("Blaze", ["Tide"], chart) != 0.5:
		_fail("blaze vs tide")
	if Formulas.effectiveness("Volt", ["Terra"], chart) != 0.0:
		_fail("volt vs terra should be immune")
	if Formulas.effectiveness("Plain", ["Spirit"], chart) != 0.0:
		_fail("plain vs spirit")
	if Formulas.effectiveness("Spirit", ["Plain"], chart) != 0.0:
		_fail("spirit vs plain")
	if Formulas.effectiveness("Blaze", ["Flora", "Swarm"], chart) != 4.0:
		_fail("blaze vs flora/swarm")
	if Formulas.effectiveness("Gale", ["Flora"], chart) != 2.0:
		_fail("gale vs flora")
	for atk in chart:
		for bucket in ["strong", "resist", "immune"]:
			for defender in chart[atk][bucket]:
				if not data.types.has(defender):
					_fail("chart type %s" % defender)


func _check_math(data) -> void:
	if Formulas.xp_for_level(5) != 125 or Formulas.xp_for_level(6) != 216:
		_fail("xp curve")
	var strong := Formulas.damage(10, 40, 40, 40, 1.0, 2.0, 1.0, false)
	var weak := Formulas.damage(10, 40, 40, 40, 1.0, 0.5, 1.0, false)
	var immune := Formulas.damage(10, 40, 40, 40, 1.0, 0.0, 1.0, false)
	if strong <= weak or immune != 0:
		_fail("damage ordering %d %d %d" % [strong, weak, immune])
	var full := Formulas.catch_probability(45, 20, 20)
	var low := Formulas.catch_probability(45, 1, 20)
	if low <= full:
		_fail("catch chance should rise as HP falls")
	var inst: Dictionary = data.make_instance("mosslet", 5)
	if int(inst.level) != 5 or int(inst.hp) != data.max_hp_of(inst):
		_fail("instance hp")
	if inst.moves.is_empty():
		_fail("starter has no moves")
	var species: Dictionary = data.creature("mosslet")
	var gained: Array = Progress.grant_xp(inst, 91, species)
	if int(inst.level) != 6 or gained != [6]:
		_fail("level up to 6 got %s level %s" % [gained, inst.level])
	if Progress.evolution_into(inst, species, data.slice) != "slothbloom":
		_fail("mosslet should be ready to evolve")
	var before := Progress.evolution_into(data.make_instance("mosslet", 5), species, data.slice)
	if before != "":
		_fail("level 5 mosslet must not evolve yet")


func _check_maps(data) -> void:
	for map_id in ["dawn_town", "route_1"]:
		var map: Dictionary = data.map(map_id)
		if map.rows.size() != int(map.height):
			_fail("%s height" % map_id)
		for row in map.rows:
			if str(row).length() != int(map.width):
				_fail("%s width" % map_id)
				return
		var spawn: Dictionary = map.spawn
		if Grid.blocked(map, int(spawn.x), int(spawn.y)):
			_fail("%s spawn blocked" % map_id)
		for warp in map.warps:
			if Grid.cell(map, int(warp.x), int(warp.y)) != "+":
				_fail("%s warp tile" % map_id)
			var dest: Dictionary = data.map(str(warp.map))
			var landed := Grid.cell(dest, int(warp.tx), int(warp.ty))
			if Grid.is_solid_char(landed) or landed == "+":
				_fail("%s warp lands on %s" % [map_id, landed])
		for npc in map.npcs:
			if Grid.tile_solid(map, int(npc.x), int(npc.y)):
				_fail("npc %s on solid" % npc.id)
	var town: Dictionary = data.map("dawn_town")
	var route: Dictionary = data.map("route_1")
	if not _reaches(town, int(town.spawn.x), int(town.spawn.y), "+"):
		_fail("town spawn cannot reach the south gate")
	if not _reaches_tile(town, int(town.spawn.x), int(town.spawn.y), "H"):
		_fail("town spawn cannot reach the spring")
	if not _reaches(route, int(route.spawn.x), int(route.spawn.y), "~"):
		_fail("route cannot reach tall grass")
	var enc: Dictionary = route.encounter
	var weight := 0
	for row in enc.table:
		weight += int(row.weight)
		if not data.creatures.has(str(row.species)):
			_fail("encounter species %s" % row.species)
	if weight <= 0:
		_fail("encounter weights")


func _reaches(map: Dictionary, x: int, y: int, target: String) -> bool:
	return _search(map, x, y, target, true)


func _reaches_tile(map: Dictionary, x: int, y: int, target: String) -> bool:
	return _search(map, x, y, target, false)


func _search(map: Dictionary, x: int, y: int, target: String, target_can_be_solid: bool) -> bool:
	var queue: Array = [Vector2i(x, y)]
	var seen := {Vector2i(x, y): true}
	while not queue.is_empty():
		var here: Vector2i = queue.pop_front()
		if Grid.cell(map, here.x, here.y) == target:
			return true
		for dir in Grid.DELTA:
			var nxt: Vector2i = here + Grid.DELTA[dir]
			if seen.has(nxt) or not Grid.in_bounds(map, nxt.x, nxt.y):
				continue
			var ch := Grid.cell(map, nxt.x, nxt.y)
			if ch != target and Grid.blocked(map, nxt.x, nxt.y):
				continue
			if ch == target and target_can_be_solid:
				return true
			seen[nxt] = true
			queue.append(nxt)
	return false


func _check_translations(data) -> void:
	data._install_translations()
	TranslationServer.set_locale("en")
	if tr("ui.new_game") != "New Game" or tr("creature.mosslet") != "Mosslet":
		_fail("english translations")
	if tr("type.flora") != "Flora":
		_fail("english type name")
	data.choose_language("es")
	if tr("ui.new_game") != "Nueva partida" or data.creature_name("mosslet") != "Mosslet":
		_fail("spanish ui or creature name got %s / %s" % [tr("ui.new_game"), data.creature_name("mosslet")])
	if tr("map.dawn_town") != "Pueblo Alba" or tr("map.route_1") != "Camino del Alba":
		_fail("spanish location names got %s / %s" % [tr("map.dawn_town"), tr("map.route_1")])
	if tr("type.blaze") != "Fuego" or tr("item.lurepod") != "Vaina señuelo":
		_fail("spanish type or item got %s / %s" % [tr("type.blaze"), tr("item.lurepod")])
	data.language_explicit = false
	data.language = "en"
	data.apply_language()
	if tr("map.dawn_town") != "Dawn Town" or tr("map.route_1") != "Alba Path":
		_fail("english location names")
	if data.creature_name("mosslet") != "Mosslet":
		_fail("creature_name must stay English")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://settings.json"))
	TranslationServer.set_locale("en")
	var keys := {}
	var file := FileAccess.open("res://locale/ui.csv", FileAccess.READ)
	file.get_csv_line()
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.size() > 0 and str(row[0]) != "":
			keys[str(row[0])] = true
	var regex := RegEx.new()
	regex.compile("tr\\(\"([a-z0-9_.]+)\"\\)")
	var dir := DirAccess.open("res://scripts")
	_scan_dir(dir, "res://scripts", regex, keys)


func _scan_dir(dir: DirAccess, prefix: String, regex: RegEx, keys: Dictionary) -> void:
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if name.begins_with("."):
			name = dir.get_next()
			continue
		var path := prefix + "/" + name
		if dir.current_is_dir():
			_scan_dir(DirAccess.open(path), path, regex, keys)
		elif name.ends_with(".gd"):
			var text := FileAccess.get_file_as_string(path)
			for match in regex.search_all(text):
				var key := match.get_string(1)
				if not keys.has(key):
					_fail("missing translation key %s used in %s" % [key, path])
		name = dir.get_next()


func _check_save() -> void:
	var game = root.get_node_or_null("Game")
	var save = root.get_node_or_null("Save")
	if game == null or save == null:
		_fail("Game or Save autoload missing")
		return
	game.new_game("xolspark")
	game.tile_x = 4
	game.tile_y = 5
	game.flags["sol_gift"] = true
	if not save.write_save():
		_fail("save write")
		return
	game.party = []
	game.flags = {}
	if not save.read_save():
		_fail("save read")
		return
	if game.party.is_empty() or str(game.party[0].species) != "xolspark":
		_fail("save did not restore the starter")
	if int(game.tile_x) != 4 or not bool(game.flags.get("sol_gift", false)):
		_fail("save did not restore position or flags")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save.path()))
