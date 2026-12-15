extends Control

const Widgets = preload("res://scripts/ui/widgets.gd")
const Pal = preload("res://scripts/palette.gd")
const Paths = preload("res://scripts/paths.gd")

var _field: LineEdit
var _asked := false
var _named := false


func _ready() -> void:
	Data.apply_language()
	Game.set_mode("intro")
	Sfx.play_music("intro")
	var background := ColorRect.new()
	background.color = Pal.DEEP
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var portrait := TextureRect.new()
	portrait.texture = Paths.npc_sheet("professor")
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.position = Vector2(16, 16)
	portrait.size = Vector2(64, 96)
	add_child(portrait)
	_talk()


func _talk() -> void:
	await Ui.lines([
		tr("intro.prof1"),
		tr("intro.prof2"),
		tr("intro.prof3"),
	])
	if not is_inside_tree():
		return
	_show_name_entry()


func _show_name_entry() -> void:
	_asked = true
	var panel := Panel.new()
	panel.position = Vector2(70, 80)
	panel.size = Vector2(340, 120)
	panel.add_theme_stylebox_override("panel", Widgets.style())
	add_child(panel)
	var prompt := Widgets.label(tr("intro.name"))
	prompt.position = Vector2(12, 10)
	prompt.size = Vector2(316, 24)
	panel.add_child(prompt)
	_field = LineEdit.new()
	_field.position = Vector2(12, 40)
	_field.size = Vector2(316, 28)
	_field.max_length = 12
	_field.placeholder_text = tr("intro.name_hint")
	_field.add_theme_font_override("font", Data.font)
	_field.add_theme_font_size_override("font_size", Widgets.FONT_SIZE)
	_field.virtual_keyboard_enabled = true
	panel.add_child(_field)
	var ok := Widgets.button(tr("ui.yes"))
	ok.position = Vector2(12, 78)
	ok.size = Vector2(120, 32)
	ok.pressed.connect(_confirm_name)
	panel.add_child(ok)
	_field.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if _asked and event.is_action_pressed("ui_accept") and _field != null:
		_confirm_name()


func _confirm_name() -> void:
	if _named or _field == null:
		return
	_named = true
	var typed := _field.text.strip_edges()
	Game.player_name = typed if typed != "" else tr("intro.name_hint")
	_field = null
	await Ui.lines([tr("intro.prof4") % Game.player_name])
	if is_inside_tree():
		Ui.go("res://scenes/starter.tscn")
