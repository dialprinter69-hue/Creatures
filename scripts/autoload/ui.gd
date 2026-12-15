extends CanvasLayer

const Widgets = preload("res://scripts/ui/widgets.gd")
const Pal = preload("res://scripts/palette.gd")

var _panel: Panel
var _blocker: ColorRect
var _text: Label
var _choice_box: VBoxContainer
var _choice_buttons: Array = []
var _choice_index := 0
var _ack := false
var _choice_result := -1
var _choosing := false
var _going := false


func _ready() -> void:
	layer = 40
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.name = "Root"
	add_child(root)
	_blocker = ColorRect.new()
	_blocker.color = Color(0, 0, 0, 0)
	_blocker.set_anchors_preset(Control.PRESET_FULL_RECT)
	_blocker.mouse_filter = Control.MOUSE_FILTER_STOP
	_blocker.visible = false
	_blocker.gui_input.connect(_on_panel_input)
	root.add_child(_blocker)

	_panel = Panel.new()
	_panel.visible = false
	_panel.position = Vector2(70, 176)
	_panel.size = Vector2(340, 86)
	_panel.add_theme_stylebox_override("panel", Widgets.style())
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.gui_input.connect(_on_panel_input)
	root.add_child(_panel)

	_text = Widgets.label("")
	_text.position = Vector2(8, 6)
	_text.size = Vector2(324, 74)
	_panel.add_child(_text)

	_choice_box = VBoxContainer.new()
	_choice_box.visible = false
	_choice_box.position = Vector2(150, 40)
	_choice_box.add_theme_constant_override("separation", 4)
	root.add_child(_choice_box)


func go(path: String) -> void:
	if _going:
		return
	_going = true
	var fade := ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(fade)
	var tween := create_tween()
	tween.tween_property(fade, "color:a", 1.0, 0.16)
	await tween.finished
	get_tree().change_scene_to_file(path)
	var back := create_tween()
	back.tween_property(fade, "color:a", 0.0, 0.18)
	await back.finished
	fade.queue_free()
	_going = false


func lines(texts: Array) -> bool:
	if texts.is_empty():
		return false
	Game.push_mode("dialogue")
	_blocker.visible = true
	_panel.visible = true
	var skipped := false
	for entry in texts:
		_text.text = str(entry)
		_ack = false
		var elapsed := 0.0
		var limit := Data.text_delay(1.35)
		while not _ack and elapsed < limit:
			await get_tree().process_frame
			elapsed += get_process_delta_time()
			if Touch.consume_cancel():
				skipped = true
				_ack = true
			elif Touch.consume_accept():
				_ack = true
		if skipped:
			break
		Touch.consume_accept()
	_panel.visible = false
	_blocker.visible = false
	Game.pop_mode()
	return skipped


func choose(prompt: String, options: Array) -> int:
	Game.push_mode("dialogue")
	_blocker.visible = true
	_panel.visible = true
	_text.text = prompt
	_choosing = true
	_choice_result = -1
	_choice_index = 0
	_rebuild_choices(options)
	_choice_box.visible = true
	while _choice_result < 0:
		await get_tree().process_frame
		var dir := Touch.consume_dir()
		if dir == "up":
			_choice_index = posmod(_choice_index - 1, options.size())
			_paint_choices()
			Sfx.play("menu")
		elif dir == "down":
			_choice_index = posmod(_choice_index + 1, options.size())
			_paint_choices()
			Sfx.play("menu")
		elif Touch.consume_accept():
			_choice_result = _choice_index
		elif Touch.consume_cancel():
			_choice_result = options.size() - 1
	_choice_box.visible = false
	_clear_choices()
	_panel.visible = false
	_blocker.visible = false
	_choosing = false
	Touch.consume_accept()
	Game.pop_mode()
	return _choice_result


func confirm(prompt: String) -> bool:
	return await choose(prompt, [tr("ui.yes"), tr("ui.no")]) == 0


func offer_move(inst: Dictionary, move_id: String) -> void:
	var known: Array = inst.moves
	if known.has(move_id):
		return
	var creature := Data.creature_name(str(inst.species))
	var move := Data.move_name(move_id)
	if known.size() < 4:
		known.append(move_id)
		await lines([tr("battle.learned") % [creature, move]])
		return
	await lines([tr("battle.learn") % [creature, move]])
	var options: Array = []
	for id in known:
		options.append(Data.move_name(str(id)))
	options.append(tr("battle.give_up"))
	var pick := await choose(tr("battle.which_move"), options)
	if pick >= 0 and pick < known.size():
		known[pick] = move_id
		await lines([tr("battle.learned") % [creature, move]])


func _rebuild_choices(options: Array) -> void:
	_clear_choices()
	for i in options.size():
		var button := Widgets.button(str(options[i]))
		button.custom_minimum_size = Vector2(200, 32)
		var index := i
		button.pressed.connect(func() -> void:
			_choice_result = index
		)
		_choice_box.add_child(button)
		_choice_buttons.append(button)
	_paint_choices()


func _paint_choices() -> void:
	for i in _choice_buttons.size():
		var button: Button = _choice_buttons[i]
		var border := Pal.GOLD if i == _choice_index else Pal.CREAM
		var fill := Pal.BARK if i == _choice_index else Pal.PANEL
		button.add_theme_stylebox_override("normal", Widgets.style(border, fill))


func _clear_choices() -> void:
	for button in _choice_buttons:
		button.queue_free()
	_choice_buttons.clear()


func _on_panel_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_ack = true
		if _choosing:
			_choice_result = _choice_index
	elif event is InputEventScreenTouch and event.pressed:
		_ack = true
		if _choosing:
			_choice_result = _choice_index
