extends SceneTree


func _init() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("/opt/cursor/artifacts")
	var game = root.get_node("Game")
	game.new_game("mosslet")
	game.flags["hour"] = 12
	await _enter()
	var field = current_scene
	var touch = root.get_node("Touch")
	touch.preview_stick(Vector2(78, 188))
	await _frames(4)
	_save("controls.png")
	field.tile = Vector2i(36, 21)
	field._place_player()
	field.cam_pos = field.player.position
	await _frames(3)
	_save("npcs.png")
	field.tile = Vector2i(31, 26)
	field._place_player()
	field.cam_pos = field.player.position
	await _frames(3)
	_save("bridge.png")
	game.pending_encounter = {"species": "eyegrub", "level": 4}
	var data = root.get_node("Data")
	data.options["text_speed"] = "instant"
	data.options["battle_speed"] = 3
	change_scene_to_file("res://scenes/battle.tscn")
	for _i in 80:
		await process_frame
		var battle = current_scene
		if battle != null and str(battle.get("phase")) == "command":
			break
	_save("battle-ui.png")
	print("FEEL SHOTS OK")
	quit(0)


func _enter() -> void:
	change_scene_to_file("res://scenes/overworld.tscn")
	for _i in 6:
		await process_frame


func _frames(count: int) -> void:
	for _i in count:
		await process_frame


func _save(name: String) -> void:
	var image := root.get_viewport().get_texture().get_image()
	image.save_png("/opt/cursor/artifacts/" + name)
	print("saved ", name)
