extends Control

const Formulas = preload("res://scripts/battle/formulas.gd")
const Progress = preload("res://scripts/battle/progress.gd")
const Widgets = preload("res://scripts/ui/widgets.gd")
const Pal = preload("res://scripts/palette.gd")

var phase := "intro"
var player_index := 0
var wild := {}
var player_stages := {}
var enemy_stages := {}
var party_pp: Array = []
var wild_pp := {}
var run_attempts := 0
var cursor := 0
var buttons: Array = []
var message: Label
var option_box: GridContainer
var bottom: Panel
var enemy_sprite: Sprite2D
var player_sprite: Sprite2D
var enemy_name: Label
var player_name: Label
var enemy_bar: ColorRect
var player_bar: ColorRect
var _reading := false
var trainer_mode := false
var trainer_meta := {}
var trainer_team: Array = []
var trainer_index := 0
var speed_button: Button


func _ready() -> void:
	Game.set_mode("battle")
	player_stages = _blank_stages()
	enemy_stages = _blank_stages()
	var enc: Dictionary = Game.pending_encounter
	if enc.is_empty():
		enc = {"species": "eyegrub", "level": 2}
	if str(enc.get("kind", "")) == "trainer":
		trainer_mode = true
		trainer_meta = enc
		var team: Variant = enc.get("team", [])
		trainer_team = team if typeof(team) == TYPE_ARRAY else []
		trainer_index = 0
		var first: Dictionary = {"species": "eyegrub", "level": 3}
		if not trainer_team.is_empty() and typeof(trainer_team[0]) == TYPE_DICTIONARY:
			var row: Dictionary = trainer_team[0]
			first = row
		wild = Data.make_instance(str(first.species), int(first.level))
	else:
		wild = Data.make_instance(str(enc.species), int(enc.level))
	player_index = maxi(0, Game.first_living())
	_init_pp()
	_build()
	_intro()


func _process(_delta: float) -> void:
	if Game.mode() != "battle" or _reading:
		return
	if phase == "busy" or phase == "intro" or phase == "done" or buttons.is_empty():
		return
	var dir := Touch.consume_dir()
	if dir == "up" or dir == "left":
		cursor = posmod(cursor - 1, buttons.size())
		_paint()
	elif dir == "down" or dir == "right":
		cursor = posmod(cursor + 1, buttons.size())
		_paint()
	elif Touch.consume_accept():
		_press(cursor)
	elif Touch.consume_cancel():
		_cancel()


func _blank_stages() -> Dictionary:
	return {"atk": 0, "def": 0, "spa": 0, "spd": 0, "spe": 0}


func _init_pp() -> void:
	party_pp.clear()
	for inst in Game.party:
		var pp := {}
		for move_id in inst.moves:
			pp[str(move_id)] = int(Data.move(str(move_id)).pp)
		party_pp.append(pp)
	wild_pp.clear()
	for move_id in wild.moves:
		wild_pp[str(move_id)] = int(Data.move(str(move_id)).pp)


func _pace(seconds: float) -> float:
	return seconds / float(maxi(1, int(Data.options.get("battle_speed", 1))))


func _build() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Pal.DEEP
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var background := TextureRect.new()
	background.texture = preload("res://scripts/paths.gd").texture("res://assets/backgrounds/battle/grass.png")
	background.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_SCALE
	background.position = Vector2.ZERO
	background.size = Vector2(480, 180)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	speed_button = Widgets.button(_speed_label())
	speed_button.position = Vector2(392, 8)
	speed_button.custom_minimum_size = Vector2(80, 24)
	speed_button.pressed.connect(_cycle_battle_speed)
	add_child(speed_button)

	var world := Node2D.new()
	world.name = "World"
	add_child(world)
	enemy_sprite = Sprite2D.new()
	enemy_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	enemy_sprite.position = Vector2(520, 64)
	world.add_child(enemy_sprite)
	player_sprite = Sprite2D.new()
	player_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	player_sprite.position = Vector2(-80, 112)
	world.add_child(player_sprite)

	var enemy_panel := Panel.new()
	enemy_panel.position = Vector2(12, 10)
	enemy_panel.size = Vector2(188, 58)
	enemy_panel.add_theme_stylebox_override("panel", Widgets.style())
	add_child(enemy_panel)
	enemy_name = Widgets.label("")
	enemy_name.position = Vector2(8, 4)
	enemy_name.size = Vector2(172, 18)
	enemy_panel.add_child(enemy_name)
	enemy_bar = _make_bar()
	enemy_bar.position = Vector2(8, 36)
	enemy_panel.add_child(enemy_bar)

	var player_panel := Panel.new()
	player_panel.position = Vector2(248, 108)
	player_panel.size = Vector2(220, 64)
	player_panel.add_theme_stylebox_override("panel", Widgets.style())
	add_child(player_panel)
	player_name = Widgets.label("")
	player_name.position = Vector2(8, 4)
	player_name.size = Vector2(204, 32)
	player_panel.add_child(player_name)
	player_bar = _make_bar()
	player_bar.position = Vector2(8, 40)
	player_panel.add_child(player_bar)

	bottom = Panel.new()
	bottom.position = Vector2(8, 178)
	bottom.size = Vector2(464, 84)
	bottom.add_theme_stylebox_override("panel", Widgets.style())
	bottom.gui_input.connect(func(event: InputEvent) -> void:
		if _reading and ((event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed)):
			_reading = false
	)
	add_child(bottom)
	message = Widgets.label("")
	message.position = Vector2(8, 6)
	message.size = Vector2(448, 20)
	bottom.add_child(message)
	option_box = GridContainer.new()
	option_box.columns = 2
	option_box.position = Vector2(8, 28)
	option_box.size = Vector2(448, 50)
	option_box.add_theme_constant_override("h_separation", 6)
	option_box.add_theme_constant_override("v_separation", 4)
	bottom.add_child(option_box)


func _make_bar() -> ColorRect:
	var back := ColorRect.new()
	back.color = Pal.INK
	back.size = Vector2(120, 8)
	back.custom_minimum_size = Vector2(120, 8)
	var fill := ColorRect.new()
	fill.name = "Fill"
	fill.color = Pal.MOSS
	fill.position = Vector2(1, 1)
	fill.size = Vector2(118, 6)
	back.add_child(fill)
	return back


func _set_bar(bar: ColorRect, hp_now: int, hp_max: int) -> void:
	var ratio := 0.0 if hp_max <= 0 else clampf(float(hp_now) / float(hp_max), 0.0, 1.0)
	var fill := bar.get_node("Fill") as ColorRect
	fill.color = Widgets.hp_color(ratio)
	var tween := create_tween()
	tween.tween_property(fill, "size:x", 118.0 * ratio, _pace(0.35))


func _refresh() -> void:
	enemy_sprite.texture = _species_texture(str(wild.species))
	enemy_name.text = "%s  %s%d" % [Data.creature_name(str(wild.species)), tr("menu.lv"), int(wild.level)]
	_set_bar(enemy_bar, int(wild.hp), Data.max_hp_of(wild))
	var inst := _active()
	player_sprite.texture = _species_texture(str(inst.species), true)
	player_name.text = "%s  %s%d\n%s %d/%d" % [
		Data.creature_name(str(inst.species)),
		tr("menu.lv"),
		int(inst.level),
		tr("menu.hp"),
		int(inst.hp),
		Data.max_hp_of(inst),
	]
	_set_bar(player_bar, int(inst.hp), Data.max_hp_of(inst))


func _species_texture(species_id: String, from_back: bool = false) -> Texture2D:
	return preload("res://scripts/paths.gd").battle_sprite(species_id, from_back)


func _active() -> Dictionary:
	return Game.party[player_index]


func _intro() -> void:
	phase = "intro"
	Sfx.play_music("battle")
	Sfx.play("battle_start")
	_refresh()
	var world := get_node("World") as Node2D
	var flash := ColorRect.new()
	flash.color = Color(1, 1, 1, 1)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(flash)
	var intro := create_tween()
	intro.tween_property(flash, "color:a", 0.0, _pace(0.25))
	intro.parallel().tween_property(enemy_sprite, "position:x", 392.0, _pace(0.35))
	intro.parallel().tween_property(player_sprite, "position:x", 92.0, _pace(0.35))
	await intro.finished
	flash.queue_free()
	Sfx.play_cry(str(wild.species))
	if trainer_mode:
		var intro_line := str(trainer_meta.get("intro", ""))
		if intro_line == "":
			intro_line = tr("battle.trainer") % str(trainer_meta.get("name", "Trainer"))
		elif intro_line.find(" ") < 0 and intro_line.find(".") >= 0:
			intro_line = tr(intro_line)
		await say(intro_line)
		await say(tr("battle.sent") % [str(trainer_meta.get("name", "Trainer")), Data.creature_name(str(wild.species))])
	else:
		await say(tr("battle.wild") % Data.creature_name(str(wild.species)))
	Sfx.play_cry(str(_active().species))
	await say(tr("battle.go") % Data.creature_name(str(_active().species)))
	_show_commands()
	world.position = Vector2.ZERO


func _show_commands() -> void:
	if phase == "done":
		return
	phase = "command"
	cursor = 0
	message.text = tr("battle.what") % Data.creature_name(str(_active().species))
	_set_buttons([tr("battle.fight"), tr("battle.bag"), tr("battle.party"), tr("battle.run")])


func _show_moves() -> void:
	phase = "moves"
	cursor = 0
	var labels: Array = []
	var pp: Dictionary = party_pp[player_index]
	for move_id in _active().moves:
		labels.append("%s  %d" % [Data.move_name(str(move_id)), int(pp.get(str(move_id), 0))])
	if labels.is_empty():
		labels.append(Data.move_name("flail"))
	message.text = tr("battle.pick_move")
	_set_buttons(labels)


func _show_bag() -> void:
	phase = "bag"
	cursor = 0
	message.text = tr("battle.bag")
	_set_buttons([
		"%s x%d" % [Data.item_name("lurepod"), int(Game.bag.get("lurepod", 0))],
		"%s x%d" % [Data.item_name("tonic"), int(Game.bag.get("tonic", 0))],
		tr("menu.back"),
	])


func _show_party(forced: bool) -> void:
	phase = "force" if forced else "party"
	cursor = 0
	var labels: Array = []
	for i in _living_indices():
		var inst: Dictionary = Game.party[i]
		labels.append("%s %s%d  %d" % [Data.creature_name(str(inst.species)), tr("menu.lv"), int(inst.level), int(inst.hp)])
	if not forced:
		labels.append(tr("menu.back"))
	message.text = tr("battle.switch")
	_set_buttons(labels)


func _show_targets() -> void:
	phase = "target"
	cursor = 0
	var labels: Array = []
	for inst in Game.party:
		labels.append("%s  %d/%d" % [Data.creature_name(str(inst.species)), int(inst.hp), Data.max_hp_of(inst)])
	labels.append(tr("menu.back"))
	message.text = tr("menu.which")
	_set_buttons(labels)


func _press(index: int) -> void:
	match phase:
		"command":
			_command(index)
		"moves":
			_pick_move(index)
		"bag":
			_pick_bag(index)
		"party":
			_pick_party(index, false)
		"force":
			_pick_party(index, true)
		"target":
			_pick_target(index)


func _command(index: int) -> void:
	match index:
		0:
			_show_moves()
		1:
			_show_bag()
		2:
			_show_party(false)
		3:
			_try_run()


func _cancel() -> void:
	if phase == "moves" or phase == "bag" or phase == "party" or phase == "target":
		_show_commands()


func _pick_move(index: int) -> void:
	var inst := _active()
	var move_id := "flail"
	if index < inst.moves.size():
		move_id = str(inst.moves[index])
	if move_id != "flail" and int(party_pp[player_index].get(move_id, 0)) <= 0:
		await say(tr("battle.no_pp"))
		_show_commands()
		return
	await _resolve_player_move(move_id)


func _pick_bag(index: int) -> void:
	if index == 0:
		await _throw_lure()
	elif index == 1:
		_show_targets()
	else:
		_show_commands()


func _pick_target(index: int) -> void:
	if index >= Game.party.size():
		_show_bag()
		return
	await _use_tonic(index)


func _pick_party(index: int, forced: bool) -> void:
	var living := _living_indices()
	if not forced and index >= living.size():
		_show_commands()
		return
	if index < 0 or index >= living.size():
		return
	var next := int(living[index])
	if next == player_index and int(_active().hp) > 0 and not forced:
		_show_commands()
		return
	phase = "busy"
	if int(_active().hp) > 0:
		await say(tr("battle.come_back") % Data.creature_name(str(_active().species)))
	player_index = next
	player_stages = _blank_stages()
	_refresh()
	await say(tr("battle.go") % Data.creature_name(str(_active().species)))
	if not forced:
		if await _perform(false, _enemy_choice()):
			await _on_player_faint()
			return
	_show_commands()


func _resolve_player_move(move_id: String) -> void:
	phase = "busy"
	var player_first := _speed(_active(), player_stages) >= _speed(wild, enemy_stages)
	if player_first:
		if await _perform(true, move_id):
			await _win()
			return
		if await _perform(false, _enemy_choice()):
			await _on_player_faint()
			return
	else:
		if await _perform(false, _enemy_choice()):
			await _on_player_faint()
			return
		if int(_active().hp) <= 0:
			return
		if await _perform(true, move_id):
			await _win()
			return
	_show_commands()


func _perform(by_player: bool, move_id: String) -> bool:
	if phase == "done":
		return false
	var attacker: Dictionary = _active() if by_player else wild
	var defender: Dictionary = wild if by_player else _active()
	if int(attacker.hp) <= 0 or int(defender.hp) <= 0:
		return int(defender.hp) <= 0
	var atk_stages: Dictionary = player_stages if by_player else enemy_stages
	var def_stages: Dictionary = enemy_stages if by_player else player_stages
	var move := Data.move(move_id)
	if move_id != "flail":
		if by_player:
			party_pp[player_index][move_id] = int(party_pp[player_index].get(move_id, 1)) - 1
		else:
			wild_pp[move_id] = int(wild_pp.get(move_id, 1)) - 1
	var atk_name := Data.creature_name(str(attacker.species))
	var def_name := Data.creature_name(str(defender.species))
	await say(tr("battle.used") % [atk_name, Data.move_name(move_id)])
	if randi() % 100 >= int(move.accuracy):
		await say(tr("battle.miss"))
		return false
	if int(move.power) <= 0:
		var text := _apply_stage(str(move.effect), atk_stages, atk_name)
		if text != "":
			await say(text)
		return false
	var atk_species := Data.creature(str(attacker.species))
	var def_species := Data.creature(str(defender.species))
	var physical := str(move.category) != "special"
	var atk_key := "atk" if physical else "spa"
	var def_key := "def" if physical else "spd"
	var attack := _staged(attacker, atk_species, atk_key, atk_stages)
	var defense := _staged(defender, def_species, def_key, def_stages)
	var stab := 1.5 if atk_species.types.has(str(move.type)) else 1.0
	var effect := Formulas.effectiveness(str(move.type), def_species.types, Data.chart)
	if effect <= 0.0:
		await say(tr("battle.immune") % def_name)
		return false
	var crit := randi() % 16 == 0
	var rolled := Formulas.damage(int(attacker.level), int(move.power), attack, defense, stab, effect, randf_range(0.85, 1.0), crit)
	defender.hp = maxi(0, int(defender.hp) - rolled)
	Sfx.play("super" if effect >= 2.0 else "hit")
	_move_burst(str(move.type), not by_player)
	if effect >= 2.0:
		_shake()
	_refresh()
	if crit:
		await say(tr("battle.crit"))
	if effect >= 2.0:
		await say(tr("battle.super"))
	elif effect < 1.0:
		await say(tr("battle.weak"))
	return int(defender.hp) <= 0


func _move_burst(type_id: String, on_player: bool) -> void:
	var bits := CPUParticles2D.new()
	var fx := preload("res://scripts/paths.gd").texture("res://assets/fx/moves/%s.png" % type_id.to_lower())
	if fx == null:
		fx = preload("res://scripts/paths.gd").texture("res://assets/fx/spark.png")
	bits.texture = fx
	bits.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bits.amount = 14
	bits.lifetime = _pace(0.35)
	bits.one_shot = true
	bits.explosiveness = 0.9
	bits.position = player_sprite.position if on_player else enemy_sprite.position
	bits.direction = Vector2(0, -1)
	bits.spread = 80.0
	bits.gravity = Vector2(0, 20)
	bits.initial_velocity_min = 20.0
	bits.initial_velocity_max = 50.0
	get_node("World").add_child(bits)
	bits.emitting = true


func _shake() -> void:
	var world := get_node("World") as Node2D
	var tween := create_tween()
	for _i in 4:
		tween.tween_property(world, "position:x", 4.0, 0.03)
		tween.tween_property(world, "position:x", -4.0, 0.03)
	tween.tween_property(world, "position:x", 0.0, 0.03)


func _apply_stage(effect: String, stages: Dictionary, name: String) -> String:
	var key := ""
	var label := ""
	match effect:
		"atk_up":
			key = "atk"
			label = "battle.atk_up"
		"def_up":
			key = "def"
			label = "battle.def_up"
		"spe_up":
			key = "spe"
			label = "battle.spe_up"
		_:
			return ""
	if int(stages.get(key, 0)) >= 6:
		return tr("battle.stat_fail")
	stages[key] = int(stages.get(key, 0)) + 1
	return tr(label) % name


func _enemy_choice() -> String:
	var options: Array = []
	var best := ""
	var best_score := -1.0
	var defending: Array = Data.creature(str(_active().species)).types
	for move_id in wild.moves:
		if int(wild_pp.get(str(move_id), 0)) <= 0:
			continue
		var move := Data.move(str(move_id))
		var power := int(move.power)
		var score: float
		if power <= 0:
			var key := str(move.effect).trim_suffix("_up")
			score = 28.0 if int(enemy_stages.get(key, 0)) < 2 else 0.0
		else:
			score = float(power) * Formulas.effectiveness(str(move.type), defending, Data.chart)
		options.append(str(move_id))
		if score > best_score:
			best_score = score
			best = str(move_id)
	if options.is_empty():
		return "flail"
	if randf() < 0.7 and best != "":
		return best
	return str(options[randi() % options.size()])


func _speed(inst: Dictionary, stages: Dictionary) -> int:
	return _staged(inst, Data.creature(str(inst.species)), "spe", stages)


func _staged(inst: Dictionary, species: Dictionary, key: String, stages: Dictionary) -> int:
	var base := Progress.stat_of(inst, species, key)
	return maxi(1, int(round(float(base) * Formulas.stage_mult(int(stages.get(key, 0))))))


func _speed_label() -> String:
	return "%sx" % int(Data.options.get("battle_speed", 1))


func _cycle_battle_speed() -> void:
	var speed := int(Data.options.get("battle_speed", 1))
	speed = 1 if speed >= 3 else speed + 1
	Data.set_option("battle_speed", speed)
	if speed_button != null:
		speed_button.text = _speed_label()


func _try_run() -> void:
	phase = "busy"
	if trainer_mode:
		await say(tr("battle.no_run"))
		_show_commands()
		return
	run_attempts += 1
	if Formulas.run_success(_speed(_active(), player_stages), _speed(wild, enemy_stages), run_attempts):
		await say(tr("battle.fled"))
		_leave(false)
		return
	await say(tr("battle.no_flee"))
	if await _perform(false, _enemy_choice()):
		await _on_player_faint()
		return
	_show_commands()


func _throw_lure() -> void:
	phase = "busy"
	if trainer_mode:
		await say(tr("battle.no_run"))
		_show_commands()
		return
	if int(Game.bag.get("lurepod", 0)) <= 0:
		await say(tr("menu.empty"))
		_show_commands()
		return
	Game.bag.lurepod = int(Game.bag.lurepod) - 1
	await say(tr("battle.throw"))
	var probability := Formulas.catch_probability(int(Data.creature(str(wild.species)).catch_rate), int(wild.hp), Data.max_hp_of(wild))
	if randf() < probability:
		Sfx.play("catch")
		var caught: Dictionary = wild.duplicate(true)
		caught.hp = maxi(1, int(caught.hp))
		var where := Game.receive_creature(caught)
		await say(tr("battle.caught") % Data.creature_name(str(wild.species)))
		if where == "meadow":
			await say(tr("battle.sent_meadow") % Data.creature_name(str(wild.species)))
		_leave(await _award_xp())
		return
	await say(tr("battle.broke"))
	if await _perform(false, _enemy_choice()):
		await _on_player_faint()
		return
	_show_commands()


func _use_tonic(index: int) -> void:
	var inst: Dictionary = Game.party[index]
	var max_hp := Data.max_hp_of(inst)
	if int(Game.bag.get("tonic", 0)) <= 0:
		await say(tr("menu.empty"))
		_show_commands()
		return
	if int(inst.hp) <= 0 or int(inst.hp) >= max_hp:
		await say(tr("menu.no_effect"))
		_show_commands()
		return
	phase = "busy"
	inst.hp = mini(max_hp, int(inst.hp) + int(Data.slice.tonic_heal))
	Game.bag.tonic = int(Game.bag.tonic) - 1
	Sfx.play("heal")
	_refresh()
	await say("%s +%d %s" % [Data.creature_name(str(inst.species)), int(Data.slice.tonic_heal), tr("menu.hp")])
	if await _perform(false, _enemy_choice()):
		await _on_player_faint()
		return
	_show_commands()


func _win() -> void:
	if phase == "done":
		return
	phase = "busy"
	Sfx.play("faint")
	await say(tr("battle.fainted") % Data.creature_name(str(wild.species)))
	var evolved := await _award_xp()
	if trainer_mode and trainer_index + 1 < trainer_team.size() and not evolved:
		trainer_index += 1
		var nxt: Dictionary = trainer_team[trainer_index]
		wild = Data.make_instance(str(nxt.species), int(nxt.level))
		wild_pp.clear()
		for move_id in wild.moves:
			wild_pp[str(move_id)] = int(Data.move(str(move_id)).pp)
		enemy_stages = _blank_stages()
		_refresh()
		Sfx.play_cry(str(wild.species))
		await say(tr("battle.sent") % [str(trainer_meta.get("name", "Trainer")), Data.creature_name(str(wild.species))])
		_show_commands()
		return
	if trainer_mode:
		Game.flags["trainer_%s" % str(trainer_meta.get("id", ""))] = true
		Game.money += int(trainer_meta.get("reward", 0))
		await say(tr("battle.defeated") % str(trainer_meta.get("name", "Trainer")))
	_leave(evolved)


func _award_xp() -> bool:
	var fighter := _active()
	if int(fighter.hp) <= 0:
		return false
	var yield_amount := Formulas.xp_gain(int(Data.creature(str(wild.species)).xp_yield), int(wild.level), int(Data.slice.xp_multiplier))
	var share := bool(Data.options.get("exp_share", true))
	var evolved := false
	for i in Game.party.size():
		var inst: Dictionary = Game.party[i]
		if int(inst.hp) <= 0:
			continue
		if not share and inst != fighter:
			continue
		var amount := yield_amount
		var species := Data.creature(str(inst.species))
		await say(tr("battle.xp") % [Data.creature_name(str(inst.species)), amount])
		for level in Progress.grant_xp(inst, amount, species):
			Sfx.play("level")
			await say(tr("battle.levelup") % [Data.creature_name(str(inst.species)), int(level)])
			_refresh()
			bottom.visible = false
			for move_id in Progress.moves_at_level(species, int(level)):
				await Ui.offer_move(inst, str(move_id))
			bottom.visible = true
		if Progress.evolution_into(inst, Data.creature(str(inst.species)), Data.slice) != "":
			Game.pending_evolution = {"index": i}
			evolved = true
			break
	return evolved


func _on_player_faint() -> void:
	if phase == "done":
		return
	phase = "busy"
	Sfx.play("faint")
	await say(tr("battle.fainted") % Data.creature_name(str(_active().species)))
	if _living_indices().is_empty():
		await _blackout()
		return
	_show_party(true)


func _blackout() -> void:
	Game.heal_party()
	var respawn: Dictionary = Game.flags.get("respawn", {})
	if respawn.has("map"):
		Game.map_id = str(respawn.get("map", "dawn_town"))
		Game.tile_x = int(respawn.get("x", 7))
		Game.tile_y = int(respawn.get("y", 43))
		Game.facing = str(respawn.get("facing", "up"))
	else:
		var ret: Dictionary = Data.map("dawn_town").heal_return
		Game.map_id = "dawn_town"
		Game.tile_x = int(ret.x)
		Game.tile_y = int(ret.y)
		Game.facing = str(ret.facing)
	Game.banner = "battle.blackout"
	Game.pending_evolution = {}
	await say(tr("battle.blackout"))
	_leave(false)


func _leave(to_evolution: bool) -> void:
	if phase == "done":
		return
	phase = "done"
	Game.just_battled = true
	if to_evolution:
		get_tree().change_scene_to_file("res://scenes/evolution.tscn")
	else:
		get_tree().change_scene_to_file("res://scenes/overworld.tscn")


func _living_indices() -> Array:
	var found: Array = []
	for i in Game.party.size():
		if int(Game.party[i].hp) > 0:
			found.append(i)
	return found


func say(text: String) -> void:
	if phase == "done":
		return
	_reading = true
	message.text = text
	_clear_buttons()
	var elapsed := 0.0
	while _reading and elapsed < Data.text_delay(1.15):
		if not is_inside_tree():
			return
		await get_tree().process_frame
		if not is_inside_tree():
			return
		elapsed += get_process_delta_time()
		if Touch.consume_accept() or Touch.consume_cancel():
			_reading = false
	_reading = false
	Touch.consume_accept()


func _set_buttons(labels: Array) -> void:
	_clear_buttons()
	var cols := 2 if labels.size() <= 4 else 1
	option_box.columns = cols
	var rows := int(ceil(float(labels.size()) / float(cols)))
	var height := 36 + rows * 44
	bottom.size = Vector2(464, height)
	bottom.position = Vector2(8, 270 - height - 4)
	var width := 218 if cols == 2 else 440
	for i in labels.size():
		var button := Widgets.button(str(labels[i]))
		button.custom_minimum_size = Vector2(width, 40)
		var index := i
		button.pressed.connect(func() -> void:
			if _reading or phase == "busy" or phase == "done":
				return
			cursor = index
			_press(index)
		)
		option_box.add_child(button)
		buttons.append(button)
	_paint()


func _paint() -> void:
	for i in buttons.size():
		var button: Button = buttons[i]
		var selected := i == cursor
		button.add_theme_stylebox_override("normal", Widgets.style(Pal.GOLD if selected else Pal.CREAM, Pal.BARK if selected else Pal.PANEL))


func _clear_buttons() -> void:
	for button in buttons:
		button.queue_free()
	buttons.clear()
