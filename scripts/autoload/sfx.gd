extends Node

var _players := {}


func _ready() -> void:
	for name in ["confirm", "cancel", "hit", "super", "faint", "catch", "level", "heal", "menu", "evolve"]:
		var player := AudioStreamPlayer.new()
		player.stream = load("res://assets/sfx/%s.wav" % name)
		player.volume_db = -8.0
		add_child(player)
		_players[name] = player


func play(name: String) -> void:
	var player = _players.get(name)
	if player:
		player.play()
