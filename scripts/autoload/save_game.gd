extends Node

const PATH := "user://save.json"


func has_save() -> bool:
	return FileAccess.file_exists(PATH)


func write_save() -> bool:
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	if file == null:
		push_error("could not write save: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_string(JSON.stringify(Game.to_dict(), "  "))
	return true


func read_save() -> bool:
	var file := FileAccess.open(PATH, FileAccess.READ)
	if file == null:
		return false
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	Game.from_dict(parsed)
	return true


func path() -> String:
	return PATH
