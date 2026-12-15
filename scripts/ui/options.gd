extends CanvasLayer

signal closed

const Widgets = preload("res://scripts/ui/widgets.gd")
const Pal = preload("res://scripts/palette.gd")

var _buttons: Array = []
var _index := 0
var _lock := 0.15


func _ready() -> void:
	layer = 35
	Game.push_mode("options")
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var panel := Panel.new()
	panel.position = Vector2(90, 48)
	panel.size = Vector2(300, 160)
	panel.add_theme_stylebox_override("panel", Widgets.style())
	add_child(panel)
	var title := Widgets.label(tr("ui.options"), Pal.GOLD)
	title.position = Vector2(12, 8)
	panel.add_child(title)
	var box := VBoxContainer.new()
	box.position = Vector2(12, 36)
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	_add(box, tr("ui.lang_en"), func() -> void: _pick("en"))
	_add(box, tr("ui.lang_es"), func() -> void: _pick("es"))
	_add(box, tr("menu.back"), _close)
	_paint()


func _process(delta: float) -> void:
	if _lock > 0.0:
		_lock -= delta
		Touch.consume_accept()
		return
	if Game.mode() != "options":
		return
	var dir := Touch.consume_dir()
	if dir == "up":
		_index = posmod(_index - 1, _buttons.size())
		_paint()
		Sfx.play("cursor")
	elif dir == "down":
		_index = posmod(_index + 1, _buttons.size())
		_paint()
		Sfx.play("cursor")
	elif Touch.consume_accept():
		_buttons[_index].call("activate")
	elif Touch.consume_cancel():
		_close()


func _add(box: VBoxContainer, text: String, action: Callable) -> void:
	var button := Widgets.button(text)
	button.custom_minimum_size = Vector2(270, 32)
	button.pressed.connect(action)
	box.add_child(button)
	_buttons.append({"button": button, "activate": action})


func _paint() -> void:
	for i in _buttons.size():
		var button: Button = _buttons[i].button
		var selected := i == _index
		button.modulate = Color(1, 1, 0.7) if selected else Color.WHITE


func _pick(code: String) -> void:
	Data.choose_language(code)
	Sfx.play("confirm")
	_close()


func _close() -> void:
	if Game.mode() == "options":
		Game.pop_mode()
	closed.emit()
	queue_free()
