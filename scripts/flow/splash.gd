extends Control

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
	var card := Panel.new()
	card.position = Vector2(50, 96)
	card.size = Vector2(380, 72)
	card.modulate.a = 0.0
	card.add_theme_stylebox_override("panel", preload("res://scripts/ui/widgets.gd").style())
	add_child(card)
	var logo := Label.new()
	logo.text = "FIGUEROA GAMES"
	logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	logo.add_theme_font_override("font", Data.font)
	logo.add_theme_font_size_override("font_size", 16)
	logo.add_theme_color_override("font_color", Pal.PAPER)
	logo.position = Vector2(8, 16)
	logo.size = Vector2(364, 40)
	card.add_child(logo)
	var tween := create_tween()
	tween.tween_property(card, "modulate:a", 1.0, 0.45)
	tween.tween_interval(0.7)
	tween.tween_property(card, "modulate:a", 0.0, 0.35)
	tween.finished.connect(_next)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		_next()


func _next() -> void:
	if _left or not is_inside_tree():
		return
	_left = true
	Ui.go("res://scenes/cinematic.tscn")
