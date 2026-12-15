extends CanvasLayer

signal closed

const Widgets = preload("res://scripts/ui/widgets.gd")
const Pal = preload("res://scripts/palette.gd")

var _page := "root"
var _index := 0
var _entries: Array = []
var _buttons: Array = []
var _lock := 0.18
var _box: VBoxContainer
var _title: Label
var _closed := false


func _ready() -> void:
	layer = 30
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var panel := Panel.new()
	panel.position = Vector2(116, 8)
	panel.size = Vector2(250, 254)
	panel.add_theme_stylebox_override("panel", Widgets.style())
	add_child(panel)
	_title = Widgets.label("", Pal.GOLD)
	_title.position = Vector2(8, 6)
	_title.size = Vector2(204, 16)
	panel.add_child(_title)
	_box = VBoxContainer.new()
	_box.position = Vector2(8, 26)
	_box.size = Vector2(230, 214)
	_box.add_theme_constant_override("separation", 4)
	panel.add_child(_box)
	Sfx.play("menu")
	_show_root()


func _process(delta: float) -> void:
	if _closed:
		return
	if _lock > 0.0:
		_lock -= delta
		Touch.consume_accept()
		Touch.consume_cancel()
		return
	if Game.mode() != "menu":
		return
	var dir := Touch.consume_dir()
	if dir == "up" and not _entries.is_empty():
		_index = posmod(_index - 1, _entries.size())
		_paint()
		Sfx.play("menu")
	elif dir == "down" and not _entries.is_empty():
		_index = posmod(_index + 1, _entries.size())
		_paint()
		Sfx.play("menu")
	elif Touch.consume_accept() and not _entries.is_empty():
		_activate(_index)
	elif Touch.consume_cancel():
		_back()


func _show_root() -> void:
	_fill(tr("menu.title"), [
		{"label": tr("menu.party"), "id": "party"},
		{"label": tr("menu.bag"), "id": "bag"},
		{"label": tr("menu.box"), "id": "box"},
		{"label": tr("menu.save"), "id": "save"},
		{"label": tr("ui.options"), "id": "options"},
		{"label": tr("menu.close"), "id": "close"},
	])


func _show_party() -> void:
	var rows: Array = []
	if Game.party.is_empty():
		rows.append({"label": tr("menu.empty"), "id": "noop"})
	for i in Game.party.size():
		var inst: Dictionary = Game.party[i]
		rows.append({
			"label": _creature_line(inst),
			"id": "summary",
			"index": i,
		})
	rows.append({"label": tr("menu.back"), "id": "back"})
	_fill(tr("menu.party"), rows)


func _show_bag() -> void:
	var rows: Array = []
	var seen := {}
	for id in ["tonic", "lurepod"]:
		seen[id] = true
		rows.append({
			"label": "%s x%d" % [_item_label(id), int(Game.bag.get(id, 0))],
			"id": "item",
			"item": id,
		})
	for id in Game.bag.keys():
		if seen.has(str(id)):
			continue
		if int(Game.bag[id]) <= 0:
			continue
		rows.append({
			"label": "%s x%d" % [_item_label(str(id)), int(Game.bag[id])],
			"id": "item",
			"item": str(id),
		})
	rows.append({"label": tr("menu.back"), "id": "back"})
	_fill(tr("menu.bag"), rows)


func _show_box() -> void:
	var rows: Array = []
	if Game.meadow.is_empty() and Game.item_box.is_empty():
		rows.append({"label": tr("menu.empty"), "id": "noop"})
	for i in Game.meadow.size():
		rows.append({"label": _creature_line(Game.meadow[i]), "id": "withdraw", "index": i})
	for id in Game.item_box.keys():
		rows.append({
			"label": "%s x%d" % [_item_label(str(id)), int(Game.item_box[id])],
			"id": "take_item",
			"item": str(id),
		})
	rows.append({"label": tr("menu.back"), "id": "back"})
	_fill(tr("menu.box"), rows)


func _show_summary(index: int) -> void:
	var inst: Dictionary = Game.party[index]
	var rows: Array = []
	for move_id in inst.moves:
		rows.append({"label": Data.move_name(str(move_id)), "id": "noop"})
	rows.append({"label": tr("menu.relearn"), "id": "relearn", "index": index})
	if Game.party.size() > 1:
		rows.append({"label": tr("menu.deposit"), "id": "deposit", "index": index})
	rows.append({"label": tr("menu.back"), "id": "party"})
	_fill(tr("menu.summary"), rows)


func _show_relearn(index: int) -> void:
	var inst: Dictionary = Game.party[index]
	var species := Data.creature(str(inst.species))
	var rows: Array = []
	var seen := {}
	for row in species.learnset:
		var move_id := str(row.move)
		if seen.has(move_id):
			continue
		seen[move_id] = true
		rows.append({"label": Data.move_name(move_id), "id": "learn", "index": index, "move": move_id})
	rows.append({"label": tr("menu.back"), "id": "summary", "index": index})
	_fill(tr("menu.relearn"), rows)


func _item_label(item_id: String) -> String:
	if Data.items.has(item_id):
		return Data.item_name(item_id)
	return item_id


func _show_tonic_targets() -> void:
	var rows: Array = []
	for i in Game.party.size():
		rows.append({"label": _creature_line(Game.party[i]), "id": "tonic", "index": i})
	rows.append({"label": tr("menu.back"), "id": "back"})
	_fill(tr("menu.which"), rows)


func _show_meadow() -> void:
	var rows: Array = []
	if Game.meadow.is_empty():
		rows.append({"label": tr("menu.empty"), "id": "noop"})
	for i in Game.meadow.size():
		rows.append({"label": _creature_line(Game.meadow[i]), "id": "withdraw", "index": i})
	rows.append({"label": tr("menu.back"), "id": "back"})
	_fill(tr("menu.meadow"), rows)


func _creature_line(inst: Dictionary) -> String:
	var max_hp := Data.max_hp_of(inst)
	return "%s %s%d  %s %d/%d" % [
		Data.creature_name(str(inst.species)),
		tr("menu.lv"),
		int(inst.level),
		tr("menu.hp"),
		int(inst.hp),
		max_hp,
	]


func _fill(title: String, rows: Array) -> void:
	_page = title
	_title.text = title
	_entries = rows
	_index = 0
	for button in _buttons:
		button.queue_free()
	_buttons.clear()
	for i in rows.size():
		var button := Widgets.button(str(rows[i].label))
		button.custom_minimum_size = Vector2(216, 28)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var index := i
		button.pressed.connect(func() -> void:
			_activate(index)
		)
		_box.add_child(button)
		_buttons.append(button)
	_paint()


func _paint() -> void:
	for i in _buttons.size():
		var button: Button = _buttons[i]
		var selected := i == _index
		button.add_theme_stylebox_override("normal", Widgets.style(Pal.GOLD if selected else Pal.CREAM, Pal.BARK if selected else Pal.PANEL))


func _activate(index: int) -> void:
	if index < 0 or index >= _entries.size() or Game.mode() != "menu":
		return
	_index = index
	var entry: Dictionary = _entries[index]
	match str(entry.id):
		"party":
			_show_party()
		"bag":
			_show_bag()
		"box":
			_show_box()
		"meadow":
			_show_meadow()
		"save":
			if Save.write_save():
				Sfx.play("confirm")
				await Ui.lines([tr("menu.saved")])
		"options":
			var menu := preload("res://scripts/ui/options.gd").new()
			add_child(menu)
			await menu.closed
		"close":
			_close()
		"back":
			_show_root()
		"item":
			await _use_item(str(entry.item))
		"tonic":
			await _apply_tonic(int(entry.index))
		"withdraw":
			if Game.withdraw_meadow(int(entry.index)):
				Sfx.play("confirm")
				_show_box()
			else:
				await Ui.lines([tr("menu.party_full")])
		"summary":
			_show_summary(int(entry.index))
		"relearn":
			_show_relearn(int(entry.index))
		"deposit":
			_deposit(int(entry.index))
		"learn":
			await _relearn(int(entry.index), str(entry.move))
		"take_item":
			_take_item(str(entry.item))
		"store":
			_store_item(str(entry.item))
		_:
			pass


func _use_item(item_id: String) -> void:
	if int(Game.bag.get(item_id, 0)) <= 0:
		await Ui.lines([tr("menu.empty")])
		return
	var choice := await Ui.choose(tr("menu.use"), [tr("menu.use"), tr("menu.store"), tr("menu.back")])
	if choice == 2:
		_show_bag()
		return
	if choice == 1:
		_store_item(item_id)
		return
	if item_id == "tonic":
		_show_tonic_targets()
		return
	if Data.items.has(item_id):
		await Ui.lines([tr("item.%s.desc" % item_id)])
	else:
		await Ui.lines([_item_label(item_id)])


func _apply_tonic(index: int) -> void:
	if int(Game.bag.get("tonic", 0)) <= 0:
		await Ui.lines([tr("menu.empty")])
		return
	var inst: Dictionary = Game.party[index]
	var max_hp := Data.max_hp_of(inst)
	if int(inst.hp) <= 0 or int(inst.hp) >= max_hp:
		await Ui.lines([tr("menu.no_effect")])
		return
	inst.hp = mini(max_hp, int(inst.hp) + int(Data.slice.tonic_heal))
	Game.bag.tonic = int(Game.bag.tonic) - 1
	Sfx.play("heal")
	_show_party()


func _deposit(index: int) -> void:
	if Game.party.size() <= 1:
		return
	var inst: Dictionary = Game.party[index]
	Game.party.remove_at(index)
	Game.meadow.append(inst)
	Sfx.play("confirm")
	_show_party()


func _store_item(item_id: String) -> void:
	if int(Game.bag.get(item_id, 0)) <= 0:
		return
	Game.bag[item_id] = int(Game.bag[item_id]) - 1
	Game.item_box[item_id] = int(Game.item_box.get(item_id, 0)) + 1
	Sfx.play("confirm")
	_show_bag()


func _take_item(item_id: String) -> void:
	if int(Game.item_box.get(item_id, 0)) <= 0:
		return
	Game.item_box[item_id] = int(Game.item_box[item_id]) - 1
	if int(Game.item_box[item_id]) <= 0:
		Game.item_box.erase(item_id)
	Game.bag[item_id] = int(Game.bag.get(item_id, 0)) + 1
	Sfx.play("confirm")
	_show_box()


func _relearn(index: int, move_id: String) -> void:
	var inst: Dictionary = Game.party[index]
	if inst.moves.has(move_id):
		await Ui.lines([tr("menu.no_effect")])
		return
	if inst.moves.size() < 4:
		inst.moves.append(move_id)
		Sfx.play("confirm")
		await Ui.lines([tr("menu.learned") % Data.move_name(move_id)])
		_show_summary(index)
		return
	var labels: Array = []
	for known in inst.moves:
		labels.append(Data.move_name(str(known)))
	labels.append(tr("menu.back"))
	var slot := await Ui.choose(tr("menu.which_move"), labels)
	if slot < 0 or slot >= inst.moves.size():
		_show_relearn(index)
		return
	inst.moves[slot] = move_id
	Sfx.play("confirm")
	await Ui.lines([tr("menu.learned") % Data.move_name(move_id)])
	_show_summary(index)


func _back() -> void:
	if _title.text == tr("menu.title"):
		_close()
	elif _title.text == tr("menu.which"):
		_show_bag()
	elif _title.text == tr("menu.summary") or _title.text == tr("menu.relearn"):
		_show_party()
	else:
		_show_root()


func _close() -> void:
	if _closed:
		return
	_closed = true
	Sfx.play("cancel")
	closed.emit()
