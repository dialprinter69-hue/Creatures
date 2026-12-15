extends SceneTree

## Loads each gameplay scene for a few frames so script and resource errors surface.
## Run: godot --headless --path . -s res://tests/boot.gd

var _errors: Array = []


func _init() -> void:
	process_frame.connect(_start, CONNECT_ONE_SHOT)


func _start() -> void:
	await _visit("res://scenes/title.tscn", 3)
	await _visit("res://scenes/starter.tscn", 3)
	var game = root.get_node("Game")
	game.new_game("mosslet")
	await _visit("res://scenes/overworld.tscn", 8)
	game.pending_encounter = {"species": "eyegrub", "level": 3}
	await _visit("res://scenes/battle.tscn", 4)
	var battle := current_scene
	for _i in 500:
		if battle != null and str(battle.get("phase")) == "command":
			break
		await process_frame
	if battle == null or str(battle.get("phase")) != "command":
		_errors.append("battle did not reach the command menu (phase %s)" % (battle.get("phase") if battle != null else "none"))
	elif battle.buttons.size() != 4:
		_errors.append("battle command buttons: %d" % battle.buttons.size())
	else:
		print("battle commands ready")
	game.pending_evolution = {"index": 0}
	game.party[0].level = 6
	game.party[0].xp = 216
	await _visit("res://scenes/evolution.tscn", 4)
	if _errors.is_empty():
		print("BOOT OK")
		quit(0)
	else:
		for err in _errors:
			push_error(str(err))
		quit(1)


func _visit(path: String, frames: int) -> void:
	var err := change_scene_to_file(path)
	if err != OK:
		_errors.append("change_scene %s -> %s" % [path, err])
		return
	for _i in frames:
		await process_frame
	var scene := current_scene
	if scene == null or scene.get_script() == null:
		_errors.append("scene script failed to load: %s" % path)
	else:
		print("visited ", path)
