extends Control

const Paths = preload("res://scripts/paths.gd")
const Pal = preload("res://scripts/palette.gd")

var _left := false


func _ready() -> void:
	Data.apply_language()
	Game.set_mode("splash")
	Sfx.play_music("splash")
	var background := ColorRect.new()
	background.color = Pal.DEEP
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var logo := TextureRect.new()
	logo.texture = Paths.texture("res://assets/ui/studio_logo.png")
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.set_anchors_preset(Control.PRESET_FULL_RECT)
	logo.modulate.a = 0.0
	add_child(logo)
	var tween := create_tween()
	tween.tween_property(logo, "modulate:a", 1.0, 0.45)
	tween.tween_interval(0.7)
	tween.tween_property(logo, "modulate:a", 0.0, 0.35)
	tween.finished.connect(_next)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		_next()


func _next() -> void:
	if _left or not is_inside_tree():
		return
	_left = true
	Ui.go("res://scenes/cinematic.tscn")
