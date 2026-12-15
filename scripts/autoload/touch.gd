extends CanvasLayer

const Pal = preload("res://scripts/palette.gd")

const DIRS := ["up", "down", "left", "right"]

var queued_dir := ""
var queued_accept := false
var queued_cancel := false
var queued_menu := false
var turn_dir := ""
var world_tap := Vector2(-1, -1)
var _root: Control
var stick: Control
var face_a: Button
var face_b: Button
var menu_button: Button
var _used_frame := {"accept": -1, "cancel": -1, "dir": -1}
var _stick_down := false
var _stick_id := -1
var _origin := Vector2.ZERO
var _vector := Vector2.ZERO
var _stick_dir := ""
var _press_at := 0
var _max_reach := 0.0
var _repeat_at := 0.0


func _ready() -> void:
	layer = 20
	_bind_inputs()
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	stick = Control.new()
	stick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stick.draw.connect(_draw_stick)
	_root.add_child(stick)
	face_a = _add_face_button("A", Pal.EMBER, "ui_accept", true)
	face_b = _add_face_button("B", Pal.TIDE, "ui_cancel", false)
	menu_button = _add_face_button("Menu", Pal.GOLD, "menu", false)
	menu_button.add_theme_font_size_override("font_size", 8)
	apply_layout()
	set_process_input(true)


func _process(delta: float) -> void:
	var current := Game.mode()
	var show := current == "overworld" or current == "title" or current == "starter" or current == "menu" or current == "evolution"
	_root.visible = show
	if not show:
		return
	if _stick_dir != "" and Time.get_ticks_msec() / 1000.0 > _repeat_at:
		queued_dir = _stick_dir
		_repeat_at = Time.get_ticks_msec() / 1000.0 + 0.18
	if delta < 0.0:
		pass


func _input(event: InputEvent) -> void:
	if _root == null or not _root.visible:
		return
	if event is InputEventScreenTouch:
		_stick_touch(event.index, event.position, event.pressed)
	elif event is InputEventScreenDrag:
		if event.index == _stick_id and _stick_down:
			_drag(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_stick_touch(0, event.position, event.pressed)
	elif event is InputEventMouseMotion and _stick_down and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		_drag(event.position)


func preview_stick(at: Vector2) -> void:
	_stick_down = true
	_origin = at
	_vector = Vector2(0, -28)
	_place_stick(at)
	stick.visible = true
	_stick_dir = ""
	stick.queue_redraw()


func apply_layout() -> void:
	if stick == null or face_a == null or face_b == null:
		return
	var scale := clampf(float(Data.options.get("pad_scale", 1.0)), 0.8, 1.4)
	var side := str(Data.options.get("pad_side", "left"))
	var floating := str(Data.options.get("pad_mode", "floating")) == "floating"
	var opacity := clampf(float(Data.options.get("pad_opacity", 0.72)), 0.35, 1.0)
	var button := 56.0 * scale
	face_a.size = Vector2(button, button)
	face_b.size = Vector2(button, button)
	menu_button.size = Vector2(44, 32)
	menu_button.position = Vector2(428, 6) if side == "left" else Vector2(8, 6)
	var alpha := opacity
	face_a.modulate.a = alpha
	face_b.modulate.a = alpha
	menu_button.modulate.a = alpha
	if side == "right":
		face_a.position = Vector2(8, 168)
		face_b.position = Vector2(8 + button + 8, 198)
	else:
		face_a.position = Vector2(480.0 - 8.0 - button, 168)
		face_b.position = Vector2(480.0 - 16.0 - button * 2.0, 198)
	stick.size = Vector2(120.0 * scale, 120.0 * scale)
	stick.visible = not floating
	if not floating:
		if side == "right":
			stick.position = Vector2(480.0 - 16.0 - stick.size.x, 270.0 - 12.0 - stick.size.y)
		else:
			stick.position = Vector2(12, 270.0 - 12.0 - stick.size.y)
	stick.queue_redraw()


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
	if queued_cancel or Input.is_action_just_pressed("ui_cancel"):
		queued_cancel = false
		_mark("cancel")
		return true
	return false


func consume_menu() -> bool:
	if queued_menu or Input.is_action_just_pressed("menu"):
		queued_menu = false
		return true
	return false


func consume_turn() -> String:
	var dir := turn_dir
	turn_dir = ""
	return dir


func consume_world_tap() -> Vector2:
	var at := world_tap
	world_tap = Vector2(-1, -1)
	return at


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


func held_dir() -> String:
	if _stick_dir != "":
		return _stick_dir
	for dir in DIRS:
		if Input.is_action_pressed("move_" + dir) or Input.is_action_pressed("ui_" + dir):
			return dir
	var joy := Input.get_vector("joy_left", "joy_right", "joy_up", "joy_down")
	return _dir_from_vector(joy, true)


func buzz(ms: int) -> void:
	Input.vibrate_handheld(ms)


func _already(kind: String) -> bool:
	return int(_used_frame.get(kind, -1)) == Engine.get_process_frames()


func _mark(kind: String) -> void:
	_used_frame[kind] = Engine.get_process_frames()


func _stick_zone(pos: Vector2) -> bool:
	var right := str(Data.options.get("pad_side", "left")) == "right"
	if right:
		return pos.x > 250.0 and pos.y > 36.0
	return pos.x < 230.0 and pos.y > 36.0


func _stick_touch(index: int, pos: Vector2, pressed: bool) -> void:
	if _over_button(pos):
		return
	if pressed and not _stick_zone(pos):
		world_tap = pos
		return
	if pressed:
		if not _stick_zone(pos):
			return
		_stick_down = true
		_stick_id = index
		_press_at = Time.get_ticks_msec()
		_max_reach = 0.0
		var floating := str(Data.options.get("pad_mode", "floating")) == "floating"
		if floating:
			_origin = pos
			_place_stick(pos)
			stick.visible = true
		else:
			_origin = stick.position + stick.size * 0.5
		_drag(pos)
		return
	if not _stick_down or index != _stick_id:
		return
	var elapsed := Time.get_ticks_msec() - _press_at
	var radius := stick.size.x * 0.42
	if elapsed < 160 and _max_reach < radius * 0.55 and _stick_dir != "":
		turn_dir = _stick_dir
	_stick_down = false
	_stick_id = -1
	_vector = Vector2.ZERO
	_set_stick_dir("")
	if str(Data.options.get("pad_mode", "floating")) == "floating":
		stick.visible = false
	stick.queue_redraw()


func _drag(pos: Vector2) -> void:
	var radius := stick.size.x * 0.42
	var delta := pos - _origin
	if delta.length() > radius:
		delta = delta.normalized() * radius
	_vector = delta
	_max_reach = maxf(_max_reach, delta.length())
	_set_stick_dir(_dir_from_vector(delta / radius, false))
	stick.queue_redraw()


func _place_stick(at: Vector2) -> void:
	var half := stick.size * 0.5
	stick.position = Vector2(clampf(at.x - half.x, 0, 480 - stick.size.x), clampf(at.y - half.y, 36, 270 - stick.size.y))
	_origin = stick.position + half


func _set_stick_dir(dir: String) -> void:
	if dir == _stick_dir:
		return
	for old in DIRS:
		Input.action_release("move_" + old)
		Input.action_release("ui_" + old)
	_stick_dir = dir
	if dir != "":
		Input.action_press("move_" + dir)
		Input.action_press("ui_" + dir)
		queued_dir = dir
		_repeat_at = Time.get_ticks_msec() / 1000.0 + 0.28


func _dir_from_vector(v: Vector2, digital: bool) -> String:
	var dead := 0.22 if digital else 0.28
	if v.length() < dead:
		return ""
	var angle := rad_to_deg(v.angle())
	var dir := _sector(angle, 45.0)
	if _stick_dir != "" and _sector(angle, 62.0) == _stick_dir:
		return _stick_dir
	return dir


func _sector(angle: float, span: float) -> String:
	# +x is right, +y is down.
	if absf(angle) <= span:
		return "right"
	if absf(angle) >= 180.0 - span:
		return "left"
	if angle > 0.0:
		return "down"
	return "up"


func _over_button(pos: Vector2) -> bool:
	for button in [face_a, face_b, menu_button]:
		if button == null:
			continue
		var rect := Rect2(button.position, button.size)
		if rect.grow(6).has_point(pos):
			return true
	return false


func _draw_stick() -> void:
	var alpha := clampf(float(Data.options.get("pad_opacity", 0.72)), 0.35, 1.0)
	var center := stick.size * 0.5
	var radius := stick.size.x * 0.42
	stick.draw_circle(center, radius, Color(Pal.INK, 0.35 * alpha))
	stick.draw_arc(center, radius, 0, TAU, 32, Color(Pal.CREAM, 0.85 * alpha), 3.0, true)
	var knob := center + _vector
	stick.draw_circle(knob, radius * 0.42, Color(Pal.CREAM, 0.9 * alpha))
	stick.draw_arc(knob, radius * 0.42, 0, TAU, 24, Color(Pal.GOLD, alpha), 2.0, true)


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
	_axis("joy_left", JOY_AXIS_LEFT_X, -1.0)
	_axis("joy_right", JOY_AXIS_LEFT_X, 1.0)
	_axis("joy_up", JOY_AXIS_LEFT_Y, -1.0)
	_axis("joy_down", JOY_AXIS_LEFT_Y, 1.0)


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


func _axis(action: String, axis: JoyAxis, direction: float) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for existing in InputMap.action_get_events(action):
		if existing is InputEventJoypadMotion and existing.axis == axis and existing.axis_value == direction:
			return
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = direction
	InputMap.action_add_event(action, event)


func _add_face_button(letter: String, color: Color, action: String, is_accept: bool) -> Button:
	var button := Button.new()
	button.text = letter
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_override("font", Data.font)
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_color_override("font_color", Pal.INK)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(color, 0.55)
	box.border_color = Color(Pal.PAPER, 0.9)
	box.set_border_width_all(3)
	box.set_corner_radius_all(8)
	button.add_theme_stylebox_override("normal", box)
	button.add_theme_stylebox_override("hover", box)
	button.add_theme_stylebox_override("pressed", box)
	button.set_meta("face_action", action)
	button.set_meta("face_accept", is_accept)
	button.button_down.connect(_on_face_down.bind(button))
	button.button_up.connect(func() -> void:
		Input.action_release(action)
	)
	_root.add_child(button)
	return button


func _on_face_down(button: Button) -> void:
	var action := str(button.get_meta("face_action"))
	var is_accept := bool(button.get_meta("face_accept"))
	if action == "menu":
		queued_menu = true
	elif is_accept:
		queued_accept = true
	else:
		queued_cancel = true
	Input.action_press(action)
	buzz(12)
