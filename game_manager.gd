extends Node

signal player_movement_mode_changed(is_sprinting: bool, is_sneaking: bool)
signal player_phone_count_changed(phone_count: int)

var is_player_sprinting: bool = false
var is_player_sneaking: bool = false
var player_phone_count: int = 0

func collect_player_phone() -> void:
	player_phone_count += 1
	player_phone_count_changed.emit(player_phone_count)

func reset_player_phone_count() -> void:
	if player_phone_count == 0:
		return
	player_phone_count = 0
	player_phone_count_changed.emit(player_phone_count)

func set_player_movement_mode(sprinting: bool, sneaking: bool) -> void:
	if is_player_sprinting == sprinting and is_player_sneaking == sneaking:
		return

	is_player_sprinting = sprinting
	is_player_sneaking = sneaking
	player_movement_mode_changed.emit(sprinting, sneaking)
