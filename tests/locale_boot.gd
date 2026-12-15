extends SceneTree

## Boot while the OS locale is Spanish and prove the UI stays English
## until the player explicitly chooses a language.
##
## LANG=es_ES.UTF-8 LC_ALL=es_ES.UTF-8 godot --headless --path . -s res://tests/locale_boot.gd

var _errors: Array = []


func _init() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	var os_locale := OS.get_locale().to_lower()
	if not os_locale.begins_with("es"):
		_fail("OS locale is %s; launch this test with LANG=es_ES.UTF-8" % OS.get_locale())
	await process_frame
	var data = root.get_node("Data")
	data.apply_language()
	if not TranslationServer.get_locale().begins_with("en"):
		_fail("game locale is %s" % TranslationServer.get_locale())
	if tr("ui.new_game") != "New Game":
		_fail("new game string: %s" % tr("ui.new_game"))
	if tr("ui.press_start") != "Press Start":
		_fail("press start string: %s" % tr("ui.press_start"))
	if tr("battle.fight") != "Fight" or tr("menu.party") != "Party":
		_fail("menu strings translated")
	if tr("map.dawn_town") != "Dawn Town" or tr("map.route_1") != "Alba Path":
		_fail("locations: %s / %s" % [tr("map.dawn_town"), tr("map.route_1")])
	if data.creature_name("mosslet") != "Mosslet" or tr("creature.eyegrub") != "Eyegrub":
		_fail("creature names must stay English")
	if tr("move.strike") != "Strike" or tr("item.lurepod") != "Lurepod":
		_fail("move or item name")
	if tr("dlg.kid.1").find("Eyegrub") < 0 or tr("dlg.kid.1").find("Orug") >= 0:
		_fail("dialogue used a Spanish creature name")
	if _errors.is_empty():
		print("LOCALE OK os=%s game=%s" % [OS.get_locale(), TranslationServer.get_locale()])
		quit(0)
	else:
		for err in _errors:
			push_error(str(err))
		print("LOCALE FAIL")
		quit(1)


func _fail(message: String) -> void:
	_errors.append(message)
	print("FAIL ", message)
