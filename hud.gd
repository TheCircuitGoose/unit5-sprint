extends CanvasLayer

@onready var phone_count_label: Label = $PhoneCountLabel
@onready var next_goal_label: Label = $NextGoalLabel
@onready var time_label: Label = $TimeLabel
@onready var pursuit_border: Panel = $PursuitBorder
@onready var end_overlay: Control = $EndOverlay
@onready var end_title_label: Label = $EndOverlay/Panel/EndTitleLabel
@onready var final_score_label: Label = $EndOverlay/Panel/FinalScoreLabel
@onready var stars_earned_label: Label = $EndOverlay/Panel/StarsEarnedLabel
@onready var restart_button: Button = $EndOverlay/Panel/RestartButton
@onready var title_button: Button = $EndOverlay/Panel/TitleButton

var _pursuit_tween: Tween

func _ready() -> void:
	GameManager.player_phone_count_changed.connect(_on_player_phone_count_changed)
	GameManager.time_updated.connect(_on_time_updated)
	GameManager.round_ended.connect(_on_round_ended)
	GameManager.harpoon_pursuit_started.connect(_on_harpoon_pursuit_started)
	restart_button.pressed.connect(_restart)
	title_button.pressed.connect(_back_to_title)

	_on_player_phone_count_changed(GameManager.player_phone_count)
	_on_time_updated(GameManager.time_left)
	end_overlay.visible = false

func _on_player_phone_count_changed(phone_count: int) -> void:
	phone_count_label.text = "Phones: %d" % phone_count
	var current_stars := 0
	var next_goal := GameManager.one_star_goal
	if phone_count >= GameManager.three_star_goal:
		current_stars = 3
	elif phone_count >= GameManager.two_star_goal:
		current_stars = 2
		next_goal = GameManager.three_star_goal
	elif phone_count >= GameManager.one_star_goal:
		current_stars = 1
		next_goal = GameManager.two_star_goal

	if current_stars == 3:
		next_goal_label.text = _star_display(current_stars)
	else:
		next_goal_label.text = "%s; %d more until %s" % [_star_display(current_stars), next_goal - phone_count, _star_display(current_stars + 1)]

func _star_display(filled_stars: int) -> String:
	return "★".repeat(filled_stars) + "☆".repeat(3 - filled_stars)

func _on_time_updated(seconds_left: int) -> void:
	time_label.text = "Time: %d" % seconds_left

func _on_round_ended(won: bool) -> void:
	end_title_label.text = "YOU WON!" if won else "YOU LOST!"
	final_score_label.text = "Phones collected: %d" % GameManager.player_phone_count
	stars_earned_label.text = _star_display(GameManager.stars_earned) if won else ""
	end_overlay.visible = true

func _on_harpoon_pursuit_started() -> void:
	if _pursuit_tween != null and _pursuit_tween.is_running():
		_pursuit_tween.kill()
	pursuit_border.visible = true
	pursuit_border.modulate.a = 1.0
	_pursuit_tween = create_tween().set_loops(3)
	_pursuit_tween.tween_property(pursuit_border, "modulate:a", 0.1, 0.25)
	_pursuit_tween.tween_property(pursuit_border, "modulate:a", 1.0, 0.25)
	_pursuit_tween.finished.connect(func() -> void: pursuit_border.visible = false)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		_restart()

func _restart() -> void:
	get_tree().reload_current_scene()

func _back_to_title() -> void:
	get_tree().change_scene_to_file("res://title_screen.tscn")
