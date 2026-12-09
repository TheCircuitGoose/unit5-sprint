extends Node2D

@onready var restart_button: Button = $CanvasLayer/RestartButton

func _ready() -> void:
	GameManager.reset_player_phone_count()
	restart_button.pressed.connect(_restart)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		_restart()

func _restart() -> void:
	get_tree().reload_current_scene()
