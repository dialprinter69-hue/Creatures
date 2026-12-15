extends Control

const Widgets = preload("res://scripts/ui/widgets.gd")
const Pal = preload("res://scripts/palette.gd")
var _ids: Array = []
var _index := 0
var _sprite: TextureRect
var _name: Label
var _type: Label
var _blurb: Label


func _ready() -> void:
	Data.apply_language()
	var listed: Variant = Data.slice.get("starters", [])
	if typeof(listed) == TYPE_ARRAY and not listed.is_empty():
		_ids = listed
	else:
		_ids = ["mosslet", "xolspark", "capybub"]
	Game.set_mode("starter")
	var background := ColorRect.new()
	background.color = Pal.DEEP
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var heading := Widgets.label(tr("starter.title"), Pal.GOLD)
	heading.position = Vector2(8, 4)
	heading.size = Vector2(464, 20)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(heading)

	_sprite = TextureRect.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_sprite.position = Vector2(168, 24)
	_sprite.size = Vector2(144, 128)
	add_child(_sprite)

	_name = Widgets.label("", Pal.GOLD)
	_name.position = Vector2(8, 154)
	_name.size = Vector2(464, 16)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_name)
	_type = Widgets.label("")
	_type.position = Vector2(8, 170)
	_type.size = Vector2(464, 16)
	_type.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_type)
	_blurb = Widgets.label("")
	_blurb.position = Vector2(16, 186)
	_blurb.size = Vector2(340, 40)
	_blurb.clip_text = true
	_blurb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_blurb)

	var take := Widgets.button(tr("starter.take"))
	take.position = Vector2(176, 232)
	take.size = Vector2(128, 32)
	take.pressed.connect(_confirm)
	add_child(take)
	var back := Widgets.button(tr("starter.back"))
	back.position = Vector2(16, 234)
	back.size = Vector2(88, 28)
	back.pressed.connect(_back)
	add_child(back)
	_refresh()


func _process(_delta: float) -> void:
	if Game.mode() != "starter":
		return
	var dir := Touch.consume_dir()
	if dir == "left":
		_index = posmod(_index - 1, _ids.size())
		_refresh()
		Sfx.play("menu")
	elif dir == "right":
		_index = posmod(_index + 1, _ids.size())
		_refresh()
		Sfx.play("menu")
	elif Touch.consume_accept():
		_confirm()
	elif Touch.consume_cancel():
		_back()


func _refresh() -> void:
	var id := str(_ids[_index])
	var species: Dictionary = Data.creature(id)
	var number := int(species.number)
	_sprite.texture = load("res://assets/battle/%03d.png" % number)
	_name.text = Data.creature_name(id)
	var types: Array = []
	for type_id in species.types:
		types.append(Data.type_name(str(type_id)))
	_type.text = "%s %s" % [tr("type.line"), " / ".join(types)]
	_blurb.text = tr("starter." + id)


func _confirm() -> void:
	var id := str(_ids[_index])
	if not await Ui.confirm(tr("starter.ask") % Data.creature_name(id)):
		return
	Game.new_game(id)
	Sfx.play("confirm")
	get_tree().change_scene_to_file("res://scenes/overworld.tscn")


func _back() -> void:
	Sfx.play("cancel")
	get_tree().change_scene_to_file("res://scenes/title.tscn")
