extends Node

const Paths = preload("res://scripts/paths.gd")

var _players := {}
var _music: AudioStreamPlayer
var _music_slot := ""


func _ready() -> void:
	_music = AudioStreamPlayer.new()
	_music.volume_db = -10.0
	add_child(_music)
	for slot in ["confirm", "cancel", "hit", "super", "faint", "catch", "level", "heal", "menu", "evolve", "cry", "cursor", "press_start", "battle_start", "throw"]:
		var stream := Paths.audio_file("sfx", slot)
		if stream == null:
			continue
		var player := AudioStreamPlayer.new()
		player.stream = stream
		player.volume_db = -8.0
		add_child(player)
		_players[slot] = player


func play(slot: String) -> void:
	var player = _players.get(slot)
	if player:
		player.play()


func play_cry(species_id: String) -> void:
	var species := Data.creature(species_id) if Data.creatures.has(species_id) else {}
	var type_id := ""
	if not species.is_empty():
		type_id = str(species.types[0]).to_lower()
	for slot in ["cry_%s" % species_id, "cry_%s" % type_id, "cry"]:
		if _players.has(slot) or Paths.audio_file("sfx", slot) != null:
			if not _players.has(slot):
				var stream := Paths.audio_file("sfx", slot)
				var player := AudioStreamPlayer.new()
				player.stream = stream
				player.volume_db = -6.0
				add_child(player)
				_players[slot] = player
			_players[slot].play()
			return


func play_music(slot: String) -> void:
	if slot == _music_slot and _music.playing:
		return
	var stream := Paths.audio_file("music", slot)
	_music_slot = slot
	if stream == null:
		_music.stop()
		return
	if stream is AudioStreamWAV:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_music.stream = stream
	_music.play()


func stop_music() -> void:
	_music_slot = ""
	_music.stop()
