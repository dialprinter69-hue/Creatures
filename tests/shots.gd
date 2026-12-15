extends SceneTree

## Headless screenshots. Do not wait on RenderingServer.frame_post_draw.
## xvfb-run -a godot --path . -s res://tests/shots.gd


func _init() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("/opt/cursor/artifacts")
	await _shot("res://scenes/title.tscn", "/opt/cursor/artifacts/title.png", 12)
	var game = root.get_node("Game")
	game.new_game("mosslet")
	await _shot("res://scenes/overworld.tscn", "/opt/cursor/artifacts/town.png", 8)
	game.pending_encounter = {"species": "eyegrub", "level": 3}
	var data = root.get_node("Data")
	data.options["text_speed"] = "instant"
	data.options["battle_speed"] = 3
	await _shot("res://scenes/battle.tscn", "/opt/cursor/artifacts/battle.png", 90)
	print("SHOTS OK")
	quit(0)


func _shot(path: String, dest: String, frames: int) -> void:
	var err := change_scene_to_file(path)
	if err != OK:
		push_error("scene %s %s" % [path, err])
		return
	for _i in frames:
		await process_frame
	var image := root.get_viewport().get_texture().get_image()
	image.save_png(dest)
	print("saved ", dest, " ", image.get_width(), "x", image.get_height())
