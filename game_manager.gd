extends Node

signal player_movement_mode_changed(is_sprinting: bool, is_sneaking: bool)

var is_player_sprinting: bool = false
var is_player_sneaking: bool = false

func set_player_movement_mode(sprinting: bool, sneaking: bool) -> void:
	if is_player_sprinting == sprinting and is_player_sneaking == sneaking:
		return

	is_player_sprinting = sprinting
	is_player_sneaking = sneaking
	player_movement_mode_changed.emit(sprinting, sneaking)
