extends Control

const Widgets = preload("res://scripts/ui/widgets.gd")
const Paths = preload("res://scripts/paths.gd")
const Pal = preload("res://scripts/palette.gd")

var _buttons: Array = []
var _index := 0
var _menu: Control
var _started := false
var _prompt: Label
var _blink := 0.0


func _ready() -> void:
	Data.apply_language()
	Game.set_mode("title")
	Sfx.play_music("title")
	for path in [
		"res://assets/backgrounds/title/sky.png",
		"res://assets/backgrounds/title/hills.png",
		"res://assets/backgrounds/title/ground.png",
	]:
		var layer := TextureRect.new()
		layer.texture = Paths.texture(path)
		layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		layer.stretch_mode = TextureRect.STRETCH_SCALE
		layer.set_anchors_preset(Control.PRESET_FULL_RECT)
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(layer)
	var legendary := TextureRect.new()
	legendary.texture = Paths.texture("res://assets/sprites/title/legendary.png")
	legendary.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	legendary.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	legendary.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	legendary.position = Vector2(300, 28)
	legendary.size = Vector2(128, 128)
	add_child(legendary)
	var bits := CPUParticles2D.new()
	bits.texture = Paths.texture("res://assets/fx/spark.png")
	bits.amount = 18
	bits.lifetime = 1.4
	bits.position = Vector2(240, 80)
	bits.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	bits.emission_rect_extents = Vector2(160, 40)
	bits.direction = Vector2(0, -1)
	bits.spread = 40.0
	bits.gravity = Vector2.ZERO
	bits.initial_velocity_min = 4.0
	bits.initial_velocity_max = 12.0
	add_child(bits)
	var logo := TextureRect.new()
	logo.texture = Paths.texture("res://assets/ui/logo.png")
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.position = Vector2(20, 36)
	logo.size = Vector2(220, 48)
	add_child(logo)
	var bob := create_tween()
	bob.set_loops()
	bob.tween_property(logo, "position:y", 42.0, 1.1)
	bob.tween_property(logo, "position:y", 36.0, 1.1)
	_prompt = Widgets.label(tr("ui.press_start"), Pal.GOLD)
	_prompt.position = Vector2(40, 200)
	_prompt.size = Vector2(400, 24)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_prompt)


func _process(delta: float) -> void:
	if Game.mode() != "title":
		return
	if not _started:
		_blink += delta
		_prompt.visible = fmod(_blink, 0.8) < 0.5
		if Touch.consume_accept():
			_open_menu()
		return
	var dir := Touch.consume_dir()
	if dir == "up" and not _buttons.is_empty():
		_index = posmod(_index - 1, _buttons.size())
		_paint()
		Sfx.play("cursor")
	elif dir == "down" and not _buttons.is_empty():
		_index = posmod(_index + 1, _buttons.size())
		_paint()
		Sfx.play("cursor")
	elif Touch.consume_accept() and not _buttons.is_empty():
		_buttons[_index].call("activate")


func _open_menu() -> void:
	_started = true
	_prompt.visible = false
	Sfx.play("press_start")
	_menu = VBoxContainer.new()
	_menu.position = Vector2(140, 150)
	_menu.add_theme_constant_override("separation", 6)
	add_child(_menu)
	_add(_menu, tr("ui.new_game"), _new_game)
	_add(_menu, tr("ui.continue"), _continue)
	_add(_menu, tr("ui.options"), _options)
	_paint()


func _add(box: VBoxContainer, text: String, action: Callable) -> void:
	var button := Widgets.button(text)
	button.custom_minimum_size = Vector2(200, 32)
	button.pressed.connect(action)
	box.add_child(button)
	_buttons.append({"button": button, "activate": action})


func _paint() -> void:
	for i in _buttons.size():
		var button: Button = _buttons[i].button
		button.modulate = Color(1, 1, 0.75) if i == _index else Color.WHITE


func _new_game() -> void:
	if Save.has_save():
		if not await Ui.confirm(tr("ui.confirm_new")):
			return
	Ui.go("res://scenes/intro.tscn")


func _continue() -> void:
	if not Save.read_save():
		await Ui.lines([tr("ui.no_save")])
		return
	Ui.go("res://scenes/overworld.tscn")


func _options() -> void:
	var menu := preload("res://scripts/ui/options.gd").new()
	add_child(menu)
	await menu.closed
	if is_inside_tree():
		get_tree().reload_current_scene()
