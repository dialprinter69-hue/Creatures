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
	panel.position = Vector2(70, 4)
	panel.size = Vector2(340, 262)
	panel.add_theme_stylebox_override("panel", Widgets.style())
	add_child(panel)
	var title := Widgets.label(tr("ui.options"), Pal.GOLD)
	title.position = Vector2(12, 4)
	panel.add_child(title)
	var box := VBoxContainer.new()
	box.position = Vector2(12, 26)
	box.add_theme_constant_override("separation", 2)
	panel.add_child(box)
	_add(box, tr("ui.lang_en"), func() -> void: _pick("en"))
	_add(box, tr("ui.lang_es"), func() -> void: _pick("es"))
	_add(box, _text_label(), _cycle_text)
	_add(box, _battle_label(), _cycle_battle)
	_add(box, _toggle_label("opt.run", "auto_run"), func() -> void: _toggle("auto_run"))
	_add(box, _toggle_label("opt.exp", "exp_share"), func() -> void: _toggle("exp_share"))
	_add(box, _pad_label(), _cycle_pad)
	_add(box, _size_label(), _cycle_size)
	_add(box, _opacity_label(), _cycle_opacity)
	_add(box, tr("menu.back"), _close)
	for entry in _buttons:
		var button: Button = entry.button
		button.custom_minimum_size = Vector2(310, 22)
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


func _text_label() -> String:
	return "%s: %s" % [tr("opt.text"), tr("opt.speed_%s" % str(Data.options.get("text_speed", "mid")))]


func _battle_label() -> String:
	return "%s: %sx" % [tr("opt.battle"), int(Data.options.get("battle_speed", 1))]


func _toggle_label(key: String, option: String) -> String:
	var on := bool(Data.options.get(option, true))
	return "%s: %s" % [tr(key), tr("opt.on") if on else tr("opt.off")]


func _pad_label() -> String:
	var floating := str(Data.options.get("pad_mode", "fixed")) == "floating"
	var side := str(Data.options.get("pad_side", "left"))
	return "%s: %s / %s" % [tr("opt.pad"), tr("opt.float") if floating else tr("opt.fixed"), tr("opt.%s" % side)]


func _size_label() -> String:
	return "%s: %d%%" % [tr("opt.size"), int(round(float(Data.options.get("pad_scale", 1.0)) * 100.0))]


func _cycle_text() -> void:
	var order := ["slow", "mid", "fast", "instant"]
	var index := order.find(str(Data.options.get("text_speed", "mid")))
	Data.set_option("text_speed", order[posmod(index + 1, order.size())])
	_refresh_labels()


func _cycle_battle() -> void:
	var speed := int(Data.options.get("battle_speed", 1))
	Data.set_option("battle_speed", 1 if speed >= 3 else speed + 1)
	_refresh_labels()


func _toggle(option: String) -> void:
	Data.set_option(option, not bool(Data.options.get(option, true)))
	_refresh_labels()


func _cycle_pad() -> void:
	var floating := str(Data.options.get("pad_mode", "fixed")) == "floating"
	var side := str(Data.options.get("pad_side", "left"))
	if not floating and side == "left":
		Data.set_option("pad_side", "right")
	elif not floating and side == "right":
		Data.set_option("pad_mode", "floating")
		Data.set_option("pad_side", "left")
	elif floating and side == "left":
		Data.set_option("pad_side", "right")
	else:
		Data.set_option("pad_mode", "fixed")
		Data.set_option("pad_side", "left")
	_refresh_labels()


func _opacity_label() -> String:
	return "%s: %d%%" % [tr("opt.opacity"), int(round(float(Data.options.get("pad_opacity", 0.72)) * 100.0))]


func _cycle_opacity() -> void:
	var value := float(Data.options.get("pad_opacity", 0.72))
	if value < 0.5:
		value = 0.72
	elif value < 0.85:
		value = 1.0
	else:
		value = 0.4
	Data.set_option("pad_opacity", value)
	_refresh_labels()


func _cycle_size() -> void:
	var size := float(Data.options.get("pad_scale", 1.0))
	if size < 0.9:
		size = 1.0
	elif size < 1.1:
		size = 1.3
	else:
		size = 0.8
	Data.set_option("pad_scale", size)
	_refresh_labels()


func _refresh_labels() -> void:
	if _buttons.size() < 8:
		return
	_buttons[2].button.text = _text_label()
	_buttons[3].button.text = _battle_label()
	_buttons[4].button.text = _toggle_label("opt.run", "auto_run")
	_buttons[5].button.text = _toggle_label("opt.exp", "exp_share")
	_buttons[6].button.text = _pad_label()
	_buttons[7].button.text = _size_label()
	_buttons[8].button.text = _opacity_label()
	Sfx.play("confirm")


func _pick(code: String) -> void:
	Data.choose_language(code)
	Sfx.play("confirm")
	_close()


func _close() -> void:
	if Game.mode() == "options":
		Game.pop_mode()
	closed.emit()
	queue_free()
