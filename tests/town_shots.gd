extends SceneTree

## Day and night shots of Dawn Town. xvfb-run, no frame_post_draw.


func _init() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("/opt/cursor/artifacts")
	var game = root.get_node("Game")
	game.new_game("mosslet")
	game.flags["hour"] = 12
	await _shot("/opt/cursor/artifacts/town-day.png")
	game.flags["hour"] = 22
	game.flags["world"] = 3
	await _shot("/opt/cursor/artifacts/town-night.png")
	print("TOWN SHOTS OK")
	quit(0)


func _shot(dest: String) -> void:
	var err := change_scene_to_file("res://scenes/overworld.tscn")
	if err != OK:
		push_error("scene %s" % err)
		return
	for _i in 8:
		await process_frame
	var image := root.get_viewport().get_texture().get_image()
	image.save_png(dest)
	print("saved ", dest)
