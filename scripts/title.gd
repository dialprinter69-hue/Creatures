extends Control

const Widgets = preload("res://scripts/ui/widgets.gd")
const Pal = preload("res://scripts/palette.gd")

var _buttons: Array = []
var _index := 0


func _ready() -> void:
	Game.set_mode("title")
	var background := ColorRect.new()
	background.color = Pal.DEEP
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var art := TextureRect.new()
	art.texture = load("res://assets/ui/boot.png")
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(art)

	var title := Widgets.label(tr("ui.title"), Pal.GOLD)
	title.position = Vector2(16, 12)
	title.add_theme_font_size_override("font_size", 8)
	add_child(title)
	var tag := Widgets.label(tr("ui.tagline"))
	tag.position = Vector2(16, 28)
	tag.size = Vector2(220, 24)
	add_child(tag)

	var box := VBoxContainer.new()
	box.position = Vector2(150, 150)
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	_add_button(box, tr("ui.new_game"), _new_game)
	_add_button(box, tr("ui.continue"), _continue)
	var lang := tr("ui.lang_en") if Game.locale == "en" else tr("ui.lang_es")
	_add_button(box, "%s: %s" % [tr("ui.language"), lang], _toggle_language)

	var hint := Widgets.label(tr("ui.controls"), Pal.CREAM)
	hint.position = Vector2(78, 250)
	hint.size = Vector2(320, 16)
	add_child(hint)
	_paint()


func _process(_delta: float) -> void:
	if Game.mode() != "title" or _buttons.is_empty():
		return
	var dir := Touch.consume_dir()
	if dir == "up":
		_index = posmod(_index - 1, _buttons.size())
		_paint()
		Sfx.play("menu")
	elif dir == "down":
		_index = posmod(_index + 1, _buttons.size())
		_paint()
		Sfx.play("menu")
	elif Touch.consume_accept():
		_buttons[_index].call("activate")


func _add_button(box: VBoxContainer, text: String, action: Callable) -> void:
	var button := Widgets.button(text)
	button.custom_minimum_size = Vector2(180, 26)
	var slot := {"button": button, "activate": action}
	button.pressed.connect(action)
	box.add_child(button)
	_buttons.append(slot)


func _paint() -> void:
	for i in _buttons.size():
		var button: Button = _buttons[i].button
		var border := Pal.GOLD if i == _index else Pal.CREAM
		var fill := Pal.BARK if i == _index else Pal.PANEL
		button.add_theme_stylebox_override("normal", Widgets.style(border, fill))


func _new_game() -> void:
	if Save.has_save():
		if not await Ui.confirm(tr("ui.confirm_new")):
			return
	get_tree().change_scene_to_file("res://scenes/starter.tscn")


func _continue() -> void:
	if not Save.read_save():
		await Ui.lines([tr("ui.no_save")])
		return
	get_tree().change_scene_to_file("res://scenes/overworld.tscn")


func _toggle_language() -> void:
	Game.set_locale("es" if Game.locale == "en" else "en")
	get_tree().reload_current_scene()
