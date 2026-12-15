extends Node

const Formulas = preload("res://scripts/battle/formulas.gd")

var creatures := {}
var creature_list: Array = []
var moves := {}
var items := {}
var types: Array = []
var type_names := {}
var chart := {}
var maps := {}
var slice := {}
var font: Font


func _ready() -> void:
	load_all()
	_install_translations()
	font = _load_font()
	TranslationServer.set_locale("en")


func load_all() -> void:
	var creature_doc: Dictionary = _read_json("res://data/creatures.json")
	creature_list = creature_doc.creatures
	creatures.clear()
	for entry in creature_list:
		creatures[str(entry.id)] = entry
	var move_doc: Dictionary = _read_json("res://data/moves.json")
	moves.clear()
	for entry in move_doc.moves:
		moves[str(entry.id)] = entry
	var item_doc: Dictionary = _read_json("res://data/items.json")
	items.clear()
	for entry in item_doc.items:
		items[str(entry.id)] = entry
	var type_doc: Dictionary = _read_json("res://data/types.json")
	types = type_doc.ids
	type_names = {"en": type_doc.names_en, "es": type_doc.names_es}
	chart = type_doc.chart
	slice = _read_json("res://data/slice.json")
	maps.clear()
	for map_id in ["dawn_town", "route_1"]:
		maps[map_id] = _read_json("res://data/maps/%s.json" % map_id)


func creature(id: String) -> Dictionary:
	return creatures[id]


func move(id: String) -> Dictionary:
	return moves[id]


func item(id: String) -> Dictionary:
	return items[id]


func map(id: String) -> Dictionary:
	return maps[id]


func creature_name(id: String) -> String:
	return tr("creature." + id)


func move_name(id: String) -> String:
	return tr("move." + id)


func type_name(id: String) -> String:
	return tr("type." + id.to_lower())


func item_name(id: String) -> String:
	return tr("item." + id)


func max_hp_of(inst: Dictionary) -> int:
	return Formulas.hp(int(creature(str(inst.species)).stats.hp), int(inst.level))


func make_instance(species_id: String, level: int) -> Dictionary:
	var species := creature(species_id)
	var lvl := int(level)
	var known: Array = []
	for row in species.learnset:
		var mv := str(row.move)
		if int(row.level) <= lvl and not known.has(mv):
			known.append(mv)
	while known.size() > 4:
		known.pop_front()
	return {
		"species": species_id,
		"level": lvl,
		"xp": Formulas.xp_for_level(lvl),
		"hp": Formulas.hp(int(species.stats.hp), lvl),
		"moves": known,
	}


func _read_json(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("missing data file %s" % path)
		return {}
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("bad json %s" % path)
		return {}
	return parsed


func _install_translations() -> void:
	var en := Translation.new()
	en.locale = "en"
	var es := Translation.new()
	es.locale = "es"
	_load_csv("res://locale/ui.csv", en, es)
	for entry in creature_list:
		var id := str(entry.id)
		en.add_message("creature." + id, str(entry.name_en))
		es.add_message("creature." + id, str(entry.name_es))
	for id in moves:
		en.add_message("move." + id, str(moves[id].name_en))
		es.add_message("move." + id, str(moves[id].name_es))
	for id in items:
		en.add_message("item." + id, str(items[id].name_en))
		es.add_message("item." + id, str(items[id].name_es))
		en.add_message("item." + id + ".desc", str(items[id].desc_en))
		es.add_message("item." + id + ".desc", str(items[id].desc_es))
	for id in types:
		var key := "type." + str(id).to_lower()
		en.add_message(key, str(type_names.en[id]))
		es.add_message(key, str(type_names.es[id]))
	for id in maps:
		en.add_message("map." + id, str(maps[id].name_en))
		es.add_message("map." + id, str(maps[id].name_es))
	TranslationServer.add_translation(en)
	TranslationServer.add_translation(es)


func _load_csv(path: String, en: Translation, es: Translation) -> void:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("missing translations %s" % path)
		return
	var header := file.get_csv_line()
	var key_i := header.find("keys")
	var en_i := header.find("en")
	var es_i := header.find("es")
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.is_empty() or key_i >= row.size() or str(row[key_i]) == "":
			continue
		var key := str(row[key_i])
		if en_i < row.size():
			en.add_message(key, str(row[en_i]))
		if es_i < row.size():
			es.add_message(key, str(row[es_i]))


func _load_font() -> Font:
	var loaded = load("res://assets/fonts/creatures.fnt")
	if loaded is FontFile:
		loaded.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		loaded.hinting = TextServer.HINTING_NONE
		loaded.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		return loaded
	push_warning("bitmap font failed to import; using the engine fallback")
	return ThemeDB.fallback_font
