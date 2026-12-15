extends Control

func _ready() -> void:
	$CenterContainer/Menu/OneMinuteButton.pressed.connect(_start_round.bind(60, 4, 7, 10))
	$CenterContainer/Menu/TwoMinuteButton.pressed.connect(_start_round.bind(120, 7, 16, 23))
	$CenterContainer/Menu/ThreeMinuteButton.pressed.connect(_start_round.bind(180, 11, 21, 35))

func _start_round(duration: int, one_star: int, two_stars: int, three_stars: int) -> void:
	GameManager.configure_round(duration, one_star, two_stars, three_stars)
	get_tree().change_scene_to_file("res://main.tscn")
