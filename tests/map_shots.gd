extends SceneTree

## Town and Route 1 after the map creatures were removed.
## Run under xvfb: godot --path . -s res://tests/map_shots.gd


func _init() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("/opt/cursor/artifacts")
	var game = root.get_node("Game")
	game.new_game("mosslet")
	await _shot("res://scenes/overworld.tscn", "/opt/cursor/artifacts/town.png", 12)
	game.map_id = "route_1"
	game.tile_x = 18
	game.tile_y = 40
	game.facing = "down"
	game.flags["world"] = 3
	await _shot("res://scenes/overworld.tscn", "/opt/cursor/artifacts/route1.png", 12)
	print("MAP SHOTS OK")
	quit(0)


func _shot(path: String, dest: String, frames: int) -> void:
	var err := change_scene_to_file(path)
	if err != OK:
		push_error("scene %s" % err)
		return
	for _i in frames:
		await process_frame
	var image := root.get_viewport().get_texture().get_image()
	if image == null:
		push_error("no image")
		return
	image.save_png(dest)
	print("saved ", dest)
