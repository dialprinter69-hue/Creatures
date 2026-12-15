extends CanvasLayer

const Pal = preload("res://scripts/palette.gd")

const DIRS := ["up", "down", "left", "right"]

var queued_dir := ""
var queued_accept := false
var queued_cancel := false
var _root: Control
var pad: Control
var face_a: Button
var face_b: Button
var floater: Control
var _used_frame := {"accept": -1, "cancel": -1, "dir": -1}


func _ready() -> void:
	layer = 20
	_bind_inputs()
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	floater = Control.new()
	floater.set_anchors_preset(Control.PRESET_FULL_RECT)
	floater.mouse_filter = Control.MOUSE_FILTER_IGNORE
	floater.gui_input.connect(_float_input)
	_root.add_child(floater)
	_add_dpad()
	face_a = _add_face_button("A", Pal.EMBER, "ui_accept", true)
	face_b = _add_face_button("B", Pal.TIDE, "ui_cancel", false)
	apply_layout()


func _process(_delta: float) -> void:
	var current := Game.mode()
	_root.visible = current == "overworld" or current == "title" or current == "starter" or current == "menu" or current == "evolution"


func consume_accept() -> bool:
	if _already("accept"):
		return false
	if queued_accept or Input.is_action_just_pressed("ui_accept"):
		queued_accept = false
		_mark("accept")
		return true
	return false


func consume_cancel() -> bool:
	if _already("cancel"):
		return false
	if queued_cancel or Input.is_action_just_pressed("ui_cancel") or Input.is_action_just_pressed("menu"):
		queued_cancel = false
		_mark("cancel")
		return true
	return false


func consume_dir() -> String:
	if _already("dir"):
		return ""
	if queued_dir != "":
		var dir := queued_dir
		queued_dir = ""
		_mark("dir")
		return dir
	for dir in DIRS:
		if Input.is_action_just_pressed("move_" + dir) or Input.is_action_just_pressed("ui_" + dir):
			_mark("dir")
			return dir
	return ""


func _already(kind: String) -> bool:
	return int(_used_frame.get(kind, -1)) == Engine.get_process_frames()


func _mark(kind: String) -> void:
	_used_frame[kind] = Engine.get_process_frames()


func held_dir() -> String:
	if queued_dir != "":
		var dir := queued_dir
		queued_dir = ""
		return dir
	for dir in DIRS:
		if Input.is_action_pressed("move_" + dir) or Input.is_action_pressed("ui_" + dir):
			return dir
	return ""


func _bind_inputs() -> void:
	_key("move_up", KEY_UP)
	_key("move_up", KEY_W)
	_key("move_down", KEY_DOWN)
	_key("move_down", KEY_S)
	_key("move_left", KEY_LEFT)
	_key("move_left", KEY_A)
	_key("move_right", KEY_RIGHT)
	_key("move_right", KEY_D)
	_key("ui_accept", KEY_Z)
	_key("ui_accept", KEY_ENTER)
	_key("ui_accept", KEY_SPACE)
	_key("ui_cancel", KEY_X)
	_key("ui_cancel", KEY_BACKSPACE)
	_key("ui_cancel", KEY_ESCAPE)
	_key("ui_cancel", KEY_BACK)
	_key("menu", KEY_C)
	_key("menu", KEY_ESCAPE)
	_joy_button("ui_accept", JOY_BUTTON_A)
	_joy_button("ui_cancel", JOY_BUTTON_B)
	_joy_button("menu", JOY_BUTTON_START)
	_joy_button("move_up", JOY_BUTTON_DPAD_UP)
	_joy_button("move_down", JOY_BUTTON_DPAD_DOWN)
	_joy_button("move_left", JOY_BUTTON_DPAD_LEFT)
	_joy_button("move_right", JOY_BUTTON_DPAD_RIGHT)


func _key(action: String, keycode: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for existing in InputMap.action_get_events(action):
		if existing is InputEventKey and existing.physical_keycode == keycode:
			return
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	InputMap.action_add_event(action, event)


func _joy_button(action: String, button: JoyButton) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for existing in InputMap.action_get_events(action):
		if existing is InputEventJoypadButton and existing.button_index == button:
			return
	var event := InputEventJoypadButton.new()
	event.button_index = button
	InputMap.action_add_event(action, event)


func apply_layout() -> void:
	if pad == null or face_a == null or face_b == null:
		return
	var scale := clampf(float(Data.options.get("pad_scale", 1.0)), 0.8, 1.4)
	var side := str(Data.options.get("pad_side", "left"))
	var floating := str(Data.options.get("pad_mode", "fixed")) == "floating"
	var pad_size := 84.0 * scale
	var button := 40.0 * scale
	pad.size = Vector2(pad_size, pad_size)
	face_a.size = Vector2(button, button)
	face_b.size = Vector2(button, button)
	if not floating:
		if side == "right":
			pad.position = Vector2(480.0 - 6.0 - pad_size, 270.0 - 8.0 - pad_size)
			face_a.position = Vector2(8, 168)
			face_b.position = Vector2(8 + button + 6, 206)
		else:
			pad.position = Vector2(6, 270.0 - 8.0 - pad_size)
			face_a.position = Vector2(480.0 - 8.0 - button, 168)
			face_b.position = Vector2(480.0 - 16.0 - button * 2.0, 206)
	pad.queue_redraw()
	if floater != null:
		floater.mouse_filter = Control.MOUSE_FILTER_STOP if floating else Control.MOUSE_FILTER_IGNORE


func _float_input(event: InputEvent) -> void:
	if str(Data.options.get("pad_mode", "fixed")) != "floating":
		return
	var pressed := false
	var pos := Vector2.ZERO
	if event is InputEventScreenTouch:
		pressed = event.pressed
		pos = event.position
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		pressed = event.pressed
		pos = event.position
	else:
		return
	if not pressed:
		return
	var on_right := str(Data.options.get("pad_side", "left")) == "right"
	var in_zone := pos.x > 240.0 if on_right else pos.x < 240.0
	if not in_zone or pos.y < 80.0:
		return
	var pad_size := pad.size
	pad.position = Vector2(clampf(pos.x - pad_size.x * 0.5, 0, 480 - pad_size.x), clampf(pos.y - pad_size.y * 0.5, 0, 270 - pad_size.y))


func _add_dpad() -> void:
	pad = Control.new()
	pad.position = Vector2(6, 168)
	pad.size = Vector2(84, 84)
	pad.gui_input.connect(func(event: InputEvent) -> void:
		_dpad_event(pad, event)
	)
	pad.draw.connect(func() -> void:
		_draw_dpad(pad)
	)
	_root.add_child(pad)


func _dpad_event(pad: Control, event: InputEvent) -> void:
	var pressed := false
	var pos := Vector2.ZERO
	if event is InputEventScreenTouch:
		pressed = event.pressed
		pos = event.position
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		pressed = event.pressed
		pos = event.position
	elif event is InputEventScreenDrag or event is InputEventMouseMotion:
		if (event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0):
			return
		_release_dirs()
		_press_dir(_dir_from_local(event.position, pad.size))
		return
	else:
		return
	if not pressed:
		_release_dirs()
		return
	_release_dirs()
	_press_dir(_dir_from_local(pos, pad.size))


func _dir_from_local(pos: Vector2, size: Vector2) -> String:
	var center := size * 0.5
	var delta := pos - center
	if delta.length() < 10.0:
		return ""
	if absf(delta.x) > absf(delta.y):
		return "right" if delta.x > 0.0 else "left"
	return "down" if delta.y > 0.0 else "up"


func _press_dir(dir: String) -> void:
	if dir == "":
		return
	queued_dir = dir
	Input.action_press("move_" + dir)
	Input.action_press("ui_" + dir)


func _release_dirs() -> void:
	for dir in DIRS:
		Input.action_release("move_" + dir)
		Input.action_release("ui_" + dir)


func _draw_dpad(node: Control) -> void:
	var color := Color(Pal.INK, 0.55)
	var edge := Color(Pal.CREAM, 0.9)
	var s := node.size.x / 84.0
	node.draw_rect(Rect2(30.0 * s, 0, 24.0 * s, node.size.y), color)
	node.draw_rect(Rect2(0, 30.0 * s, node.size.x, 24.0 * s), color)
	node.draw_rect(Rect2(30.0 * s, 0, 24.0 * s, node.size.y), edge, false, 2.0)
	node.draw_rect(Rect2(0, 30.0 * s, node.size.x, 24.0 * s), edge, false, 2.0)


func _add_face_button(letter: String, color: Color, action: String, is_accept: bool) -> Button:
	var button := Button.new()
	button.text = letter
	button.position = Vector2(424, 168) if is_accept else Vector2(384, 206)
	button.size = Vector2(40, 40)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_override("font", Data.font)
	button.add_theme_font_size_override("font_size", 8)
	button.add_theme_color_override("font_color", Pal.INK)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(color, 0.85)
	box.border_color = Pal.PAPER
	box.set_border_width_all(3)
	button.add_theme_stylebox_override("normal", box)
	button.add_theme_stylebox_override("hover", box)
	button.add_theme_stylebox_override("pressed", box)
	button.button_down.connect(func() -> void:
		if is_accept:
			queued_accept = true
		else:
			queued_cancel = true
		Input.action_press(action)
	)
	button.button_up.connect(func() -> void:
		Input.action_release(action)
	)
	_root.add_child(button)
	return button
