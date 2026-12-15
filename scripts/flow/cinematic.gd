extends Control

const Paths = preload("res://scripts/paths.gd")

var _left := false
var _layers: Array = []


func _ready() -> void:
	Data.apply_language()
	Game.set_mode("cinematic")
	Sfx.play_music("cinematic")
	var speeds := [0.0, 12.0, 28.0]
	var index := 0
	for path in [
		"res://assets/backgrounds/cinematic/sky.png",
		"res://assets/backgrounds/cinematic/mountains.png",
		"res://assets/backgrounds/cinematic/trees.png",
	]:
		var holder := Control.new()
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.position = Vector2.ZERO
		holder.size = Vector2(960, 270)
		add_child(holder)
		for copy in 2:
			var layer := TextureRect.new()
			layer.texture = Paths.texture(path)
			layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			layer.stretch_mode = TextureRect.STRETCH_SCALE
			layer.position = Vector2(copy * 480, 0)
			layer.size = Vector2(480, 270)
			layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
			holder.add_child(layer)
		_layers.append({"node": holder, "speed": speeds[index]})
		index += 1
	var legendary := TextureRect.new()
	legendary.texture = Paths.texture("res://assets/sprites/cinematic/legendary.png")
	legendary.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	legendary.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	legendary.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	legendary.position = Vector2(176, 70)
	legendary.size = Vector2(128, 128)
	legendary.modulate.a = 0.0
	add_child(legendary)
	var tween := create_tween()
	tween.tween_property(legendary, "modulate:a", 1.0, 1.2)
	tween.tween_interval(1.4)
	tween.finished.connect(_next)


func _process(delta: float) -> void:
	for entry in _layers:
		var row: Dictionary = entry
		var speed := float(row.speed)
		if speed == 0.0:
			continue
		var node: Control = row.node
		node.position.x -= speed * delta
		if node.position.x <= -480.0:
			node.position.x += 480.0


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		_next()


func _next() -> void:
	if _left or not is_inside_tree():
		return
	_left = true
	Ui.go("res://scenes/title.tscn")
