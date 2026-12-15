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
var language := "en"
var language_explicit := false
var _applying_language := false
var species_by_name := {}
var options := {
	"text_speed": "mid",
	"battle_speed": 1,
	"auto_run": true,
	"exp_share": true,
	"pad_mode": "floating",
	"pad_scale": 1.0,
	"pad_side": "left",
	"pad_opacity": 0.72,
}


func _enter_tree() -> void:
	# The engine copies the phone locale. English wins unless the player chose otherwise.
	TranslationServer.set_locale("en")


func _ready() -> void:
	load_all()
	_install_translations()
	_load_settings()
	apply_language()
	font = _load_font()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and not _applying_language:
		var current := TranslationServer.get_locale()
		if not current.begins_with(wanted_locale()):
			apply_language()


func wanted_locale() -> String:
	if language_explicit and language == "es":
		return "es"
	return "en"


func apply_language() -> void:
	if _applying_language:
		return
	_applying_language = true
	var want := wanted_locale()
	TranslationServer.set_locale(want)
	language = want
	if is_inside_tree() and get_node_or_null("/root/Game") != null:
		Game.locale = want
	_applying_language = false


func choose_language(code: String) -> void:
	language = "es" if code == "es" else "en"
	language_explicit = true
	_save_settings()
	apply_language()


func _load_settings() -> void:
	language = "en"
	language_explicit = false
	options = {
		"text_speed": "mid",
		"battle_speed": 1,
		"auto_run": true,
		"exp_share": true,
		"pad_mode": "floating",
		"pad_scale": 1.0,
		"pad_side": "left",
		"pad_opacity": 0.72,
	}
	if not FileAccess.file_exists("user://settings.json"):
		return
	var file := FileAccess.open("user://settings.json", FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	if bool(parsed.get("language_explicit", false)):
		language_explicit = true
		language = "es" if str(parsed.get("language", "en")) == "es" else "en"
	if parsed.has("text_speed"):
		options.text_speed = str(parsed.get("text_speed", "mid"))
	options.battle_speed = clampi(int(parsed.get("battle_speed", 1)), 1, 3)
	options.auto_run = bool(parsed.get("auto_run", true))
	options.exp_share = bool(parsed.get("exp_share", true))
	options.pad_mode = "fixed" if str(parsed.get("pad_mode", "floating")) == "fixed" else "floating"
	options.pad_scale = clampf(float(parsed.get("pad_scale", 1.0)), 0.8, 1.4)
	options.pad_side = "right" if str(parsed.get("pad_side", "left")) == "right" else "left"
	options.pad_opacity = clampf(float(parsed.get("pad_opacity", 0.72)), 0.35, 1.0)


func _save_settings() -> void:
	var file := FileAccess.open("user://settings.json", FileAccess.WRITE)
	if file == null:
		return
	var payload := options.duplicate()
	payload["language"] = language
	payload["language_explicit"] = language_explicit
	file.store_string(JSON.stringify(payload, "  "))


func set_option(key: String, value: Variant) -> void:
	options[key] = value
	_save_settings()
	if is_inside_tree() and get_node_or_null("/root/Touch") != null:
		Touch.apply_layout()


func text_delay(base: float) -> float:
	var speed := str(options.get("text_speed", "mid"))
	var scale := 1.0
	match speed:
		"slow":
			scale = 1.7
		"fast":
			scale = 0.45
		"instant":
			scale = 0.0
		_:
			scale = 1.0
	var wait := base * scale
	if is_inside_tree() and get_node_or_null("/root/Game") != null and Game.mode() == "battle":
		wait /= float(maxi(1, int(options.get("battle_speed", 1))))
	return wait


func load_all() -> void:
	var creature_doc: Dictionary = _read_json("res://data/creatures.json")
	creature_list = creature_doc.creatures
	creatures.clear()
	species_by_name.clear()
	for entry in creature_list:
		creatures[str(entry.id)] = entry
		species_by_name[str(entry.name_en).to_lower()] = str(entry.id)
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


func species_id(name: String) -> String:
	var key := name.to_lower().strip_edges()
	if creatures.has(key):
		return key
	return str(species_by_name.get(key, ""))


func creature_name(id: String) -> String:
	# Creature names stay English in both languages.
	if creatures.has(id):
		return str(creatures[id].name_en)
	return id


func map_name(map_id: String) -> String:
	return tr("map." + map_id)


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
	# The CSV importer turns locale/ui.csv into an OptimizedTranslation and
	# drops the source file from the Android PCK. OptimizedTranslation cannot
	# accept the move, item, and place names added here. Read the plain copy
	# instead. It is not an imported resource, so the export keeps it.
	var en := Translation.new()
	en.locale = "en"
	var es := Translation.new()
	es.locale = "es"
	_load_csv("res://locale/ui_source.txt", en, es)
	if en.get_message_count() < 20:
		_load_csv("res://locale/ui.csv", en, es)
	for entry in creature_list:
		var id := str(entry.id)
		var english_name := str(entry.name_en)
		en.add_message("creature." + id, english_name)
		es.add_message("creature." + id, english_name)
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
	# Re-apply after the catalogs exist. A phone locale such as en_US must
	# fall back to English until the player picks Spanish in Options.
	apply_language()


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
	var loaded = load("res://assets/ui/font.fnt")
	if not (loaded is FontFile):
		loaded = load("res://assets/fonts/creatures.fnt")
	if loaded is FontFile:
		loaded.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		loaded.hinting = TextServer.HINTING_NONE
		loaded.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		return loaded
	push_warning("bitmap font failed to import; using the engine fallback")
	return ThemeDB.fallback_font
