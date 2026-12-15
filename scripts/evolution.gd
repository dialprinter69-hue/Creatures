extends Control

const Progress = preload("res://scripts/battle/progress.gd")
const Pal = preload("res://scripts/palette.gd")

var _sprite: TextureRect


func _ready() -> void:
	Data.apply_language()
	Game.set_mode("evolution")
	Sfx.play_music("evolution")
	var background := ColorRect.new()
	background.color = Pal.DEEP
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	_sprite = TextureRect.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_sprite.position = Vector2(160, 24)
	_sprite.size = Vector2(160, 150)
	add_child(_sprite)
	var bits := CPUParticles2D.new()
	bits.texture = load("res://assets/fx/spark.png")
	bits.amount = 16
	bits.lifetime = 0.8
	bits.explosiveness = 0.2
	bits.position = Vector2(240, 96)
	bits.direction = Vector2(0, -1)
	bits.spread = 180.0
	bits.initial_velocity_min = 10.0
	bits.initial_velocity_max = 28.0
	bits.gravity = Vector2(0, 20)
	add_child(bits)
	bits.emitting = true
	_play()


func _play() -> void:
	var index := int(Game.pending_evolution.get("index", 0))
	if index < 0 or index >= Game.party.size():
		_leave()
		return
	var inst: Dictionary = Game.party[index]
	var before := str(inst.species)
	var into := Progress.evolution_into(inst, Data.creature(before), Data.slice)
	if into == "":
		Game.pending_evolution = {}
		_leave()
		return
	_show_species(before)
	await Ui.lines([tr("evo.what") % Data.creature_name(before)])
	Sfx.play("evolve")
	await get_tree().create_timer(0.55).timeout
	var old_max := Data.max_hp_of(inst)
	var ratio := float(inst.hp) / float(maxi(1, old_max))
	inst.species = into
	var new_max := Data.max_hp_of(inst)
	inst.hp = clampi(int(round(ratio * float(new_max))), 1, new_max)
	_show_species(into)
	await Ui.lines([tr("evo.became") % [Data.creature_name(before), Data.creature_name(into)]])
	for move_id in Progress.known_moves_upto(Data.creature(into), int(inst.level)):
		await Ui.offer_move(inst, str(move_id))
	var again := Progress.evolution_into(inst, Data.creature(str(inst.species)), Data.slice)
	Game.pending_evolution = {"index": index} if again != "" else {}
	if again != "":
		get_tree().reload_current_scene()
		return
	_leave()


func _show_species(species_id: String) -> void:
	var number := int(Data.creature(species_id).number)
	_sprite.texture = load("res://assets/battle/%03d.png" % number)


func _leave() -> void:
	get_tree().change_scene_to_file("res://scenes/overworld.tscn")
