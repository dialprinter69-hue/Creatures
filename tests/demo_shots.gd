extends SceneTree

## Title, intro, starter choice, battle, and the pause menu.
## Run: godot --headless --path . -s res://tests/demo_shots.gd


func _init() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("/opt/cursor/artifacts")
	var data = root.get_node("Data")
	data.options["text_speed"] = "slow"
	await _shot("res://scenes/title.tscn", "/opt/cursor/artifacts/title.png", 20)
	await _shot("res://scenes/starter.tscn", "/opt/cursor/artifacts/starter.png", 12)
	var game = root.get_node("Game")
	game.new_game("capybub")
	data.options["text_speed"] = "instant"
	data.options["battle_speed"] = 3
	game.pending_encounter = {"species": "eyegrub", "level": 4}
	await _shot("res://scenes/battle.tscn", "/opt/cursor/artifacts/battle.png", 80)
	game.new_game("mosslet")
	await _shot("res://scenes/overworld.tscn", "/opt/cursor/artifacts/town.png", 10)
	var field := current_scene
	if field != null and field.has_method("_open_menu"):
		field._open_menu()
		for _i in 8:
			await process_frame
		_save("/opt/cursor/artifacts/menu.png")
	await _shot("res://scenes/intro.tscn", "/opt/cursor/artifacts/intro.png", 40)
	print("DEMO SHOTS OK")
	quit(0)


func _shot(path: String, dest: String, frames: int) -> void:
	var err := change_scene_to_file(path)
	if err != OK:
		push_error("scene %s %s" % [path, err])
		return
	for _i in frames:
		await process_frame
	_save(dest)


func _save(dest: String) -> void:
	var image := root.get_viewport().get_texture().get_image()
	image.save_png(dest)
	print("saved ", dest, " ", image.get_width(), "x", image.get_height())
