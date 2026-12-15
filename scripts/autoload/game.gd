extends Node

var party: Array = []
var bag := {"lurepod": 0, "tonic": 0}
var meadow: Array = []
var flags := {}
var map_id := "dawn_town"
var tile_x := -1
var tile_y := -1
var facing := "down"
var play_time := 0.0
var locale := "en"
var player_name := ""
var banner := ""
var pending_encounter := {}
var pending_evolution := {}
var just_battled := false
var money := 0
var item_box := {}
var mode_stack: Array = ["boot"]


func _process(delta: float) -> void:
	if mode() == "overworld" or mode() == "battle" or mode() == "menu" or mode() == "dialogue":
		play_time += delta


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		autosave()


func autosave() -> bool:
	if party.is_empty():
		return false
	return Save.write_save()


func mode() -> String:
	if mode_stack.is_empty():
		return ""
	return str(mode_stack.back())


func set_mode(next: String) -> void:
	mode_stack = [next]


func push_mode(next: String) -> void:
	mode_stack.append(next)


func pop_mode() -> void:
	if mode_stack.size() > 1:
		mode_stack.pop_back()


func set_locale(next: String) -> void:
	locale = "es" if next == "es" else "en"
	Data.choose_language(locale)


func new_game(starter_id: String) -> void:
	var level := int(Data.slice.starter_level)
	party = [Data.make_instance(starter_id, level)]
	bag = Data.slice.start_bag.duplicate(true)
	meadow = []
	item_box = {}
	money = 0
	flags = {"world": 2, "respawn": {"map": "dawn_town", "x": 7, "y": 43, "facing": "up"}}
	map_id = "dawn_town"
	tile_x = 7
	tile_y = 43
	facing = "up"
	play_time = 0.0
	banner = ""
	pending_encounter = {}
	pending_evolution = {}
	just_battled = false


func heal_party() -> void:
	for inst in party:
		inst.hp = Data.max_hp_of(inst)


func first_living() -> int:
	for i in party.size():
		if int(party[i].hp) > 0:
			return i
	return -1


func receive_creature(inst: Dictionary) -> String:
	if party.size() < 6:
		party.append(inst)
		return "party"
	meadow.append(inst)
	return "meadow"


func withdraw_meadow(index: int) -> bool:
	if index < 0 or index >= meadow.size():
		return false
	if party.size() >= 6:
		return false
	party.append(meadow[index])
	meadow.remove_at(index)
	return true


func to_dict() -> Dictionary:
	return {
		"version": 1,
		"locale": Data.language,
		"language_explicit": Data.language_explicit,
		"player_name": player_name,
		"map": map_id,
		"x": tile_x,
		"y": tile_y,
		"facing": facing,
		"party": party,
		"bag": bag,
		"meadow": meadow,
		"flags": flags,
		"play_time": play_time,
		"money": money,
		"item_box": item_box,
	}


func from_dict(data: Dictionary) -> void:
	player_name = str(data.get("player_name", player_name))
	if bool(data.get("language_explicit", false)):
		Data.choose_language(str(data.get("locale", "en")))
	locale = Data.language
	map_id = str(data.get("map", "dawn_town"))
	tile_x = int(data.get("x", 0))
	tile_y = int(data.get("y", 0))
	facing = str(data.get("facing", "down"))
	party = data.get("party", [])
	bag = data.get("bag", {"lurepod": 0, "tonic": 0})
	meadow = data.get("meadow", [])
	flags = data.get("flags", {})
	play_time = float(data.get("play_time", 0.0))
	money = int(data.get("money", 0))
	var stored: Variant = data.get("item_box", {})
	item_box = stored if typeof(stored) == TYPE_DICTIONARY else {}
	banner = ""
	pending_encounter = {}
	pending_evolution = {}
	just_battled = false
	for inst in party:
		_coerce_creature(inst)
	for inst in meadow:
		_coerce_creature(inst)


func _coerce_creature(inst: Dictionary) -> void:
	inst.species = str(inst.species)
	inst.level = int(inst.level)
	inst.xp = int(inst.xp)
	inst.hp = int(inst.hp)
	var moves: Array = []
	for mv in inst.get("moves", []):
		moves.append(str(mv))
	inst.moves = moves
