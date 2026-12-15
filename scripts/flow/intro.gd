extends Control

const Widgets = preload("res://scripts/ui/widgets.gd")
const Pal = preload("res://scripts/palette.gd")
const Paths = preload("res://scripts/paths.gd")

var _field: LineEdit
var _panel: Panel
var _asking := false
var _named := false
var _skipped := false


func _ready() -> void:
	Data.apply_language()
	Game.set_mode("intro")
	Sfx.play_music("intro")
	var background := ColorRect.new()
	background.color = Pal.DEEP
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var floor := ColorRect.new()
	floor.color = Color("1e3a28")
	floor.position = Vector2(0, 168)
	floor.size = Vector2(480, 102)
	floor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(floor)
	var portrait := TextureRect.new()
	portrait.texture = _professor_frame()
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.position = Vector2(28, 36)
	portrait.size = Vector2(64, 96)
	add_child(portrait)
	var hint := Widgets.label(tr("intro.skip"), Pal.CREAM)
	hint.position = Vector2(16, 8)
	hint.size = Vector2(448, 16)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(hint)
	var curtain := ColorRect.new()
	curtain.color = Color(0, 0, 0, 1)
	curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(curtain)
	var fade := create_tween()
	fade.tween_property(curtain, "color:a", 0.0, 0.45)
	fade.finished.connect(curtain.queue_free)
	_talk()


func _professor_frame() -> Texture2D:
	var sheet := Paths.npc_sheet("professor")
	if sheet == null:
		return null
	var atlas := AtlasTexture.new()
	atlas.atlas = sheet
	var frame := 16
	if sheet.get_width() >= frame and sheet.get_height() >= 24:
		atlas.region = Rect2(0, 0, frame, 24)
	else:
		atlas.region = Rect2(0, 0, sheet.get_width(), sheet.get_height())
	return atlas


func _talk() -> void:
	var skipped: bool = await Ui.lines([
		tr("intro.prof1"),
		tr("intro.prof2"),
		tr("intro.prof3"),
		tr("intro.prof4"),
		tr("intro.prof5"),
		tr("intro.prof6"),
	])
	if skipped or _skipped or not is_inside_tree():
		_skip()
		return
	_show_name_entry()


func _show_name_entry() -> void:
	_asking = true
	_panel = Panel.new()
	_panel.position = Vector2(108, 48)
	_panel.size = Vector2(340, 132)
	_panel.add_theme_stylebox_override("panel", Widgets.style())
	add_child(_panel)
	var prompt := Widgets.label(tr("intro.name"))
	prompt.position = Vector2(12, 8)
	prompt.size = Vector2(316, 20)
	_panel.add_child(prompt)
	_field = LineEdit.new()
	_field.position = Vector2(12, 36)
	_field.size = Vector2(316, 32)
	_field.max_length = 12
	_field.placeholder_text = tr("intro.name_hint")
	_field.caret_blink = true
	_field.add_theme_font_override("font", Data.font)
	_field.add_theme_font_size_override("font_size", Widgets.FONT_SIZE)
	_field.virtual_keyboard_enabled = true
	_field.text_submitted.connect(func(_text: String) -> void: _confirm_name())
	_panel.add_child(_field)
	var ok := Widgets.button(tr("ui.yes"))
	ok.position = Vector2(12, 84)
	ok.size = Vector2(140, 36)
	ok.pressed.connect(_confirm_name)
	_panel.add_child(ok)
	_field.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if _skipped or Game.mode() == "dialogue":
		return
	if event.is_action_pressed("ui_cancel"):
		_skip()
		return
	if _asking and event.is_action_pressed("ui_accept"):
		_confirm_name()


func _process(_delta: float) -> void:
	if _skipped or not _asking or Game.mode() == "dialogue":
		return
	if Touch.consume_accept():
		_confirm_name()


func _confirm_name() -> void:
	if _named or _skipped or _field == null or Game.mode() == "dialogue":
		return
	var typed := _field.text.strip_edges()
	if typed == "":
		typed = tr("intro.name_hint")
	_named = true
	var accepted := await Ui.confirm(tr("intro.confirm") % typed)
	if _skipped or not is_inside_tree():
		return
	if not accepted:
		_named = false
		if _field != null:
			_field.grab_focus()
		return
	Game.player_name = typed
	_asking = false
	if _panel != null:
		_panel.visible = false
	await Ui.lines([tr("intro.ready") % Game.player_name])
	if is_inside_tree() and not _skipped:
		Ui.go("res://scenes/starter.tscn")


func _skip() -> void:
	if _skipped:
		return
	_skipped = true
	_asking = false
	if Game.player_name == "":
		Game.player_name = tr("intro.name_hint")
	Ui.go("res://scenes/starter.tscn")
