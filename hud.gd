extends CanvasLayer

@onready var phone_count_label: Label = $PhoneCountLabel
@onready var next_goal_label: Label = $NextGoalLabel
@onready var time_label: Label = $TimeLabel
@onready var action_tip_label: Label = $ActionTipLabel
@onready var pursuit_border: Panel = $PursuitBorder
@onready var end_overlay: Control = $EndOverlay
@onready var end_title_label: Label = $EndOverlay/Panel/EndTitleLabel
@onready var final_score_label: Label = $EndOverlay/Panel/FinalScoreLabel
@onready var stars_earned_label: Label = $EndOverlay/Panel/StarsEarnedLabel
@onready var restart_button: Button = $EndOverlay/Panel/RestartButton
@onready var title_button: Button = $EndOverlay/Panel/TitleButton

var _pursuit_tween: Tween
var _end_zoom_tween: Tween
var _has_sprinted: bool = false
var _phones_in_range: Dictionary = {}

func _ready() -> void:
	GameManager.player_phone_count_changed.connect(_on_player_phone_count_changed)
	GameManager.player_sprinting_changed.connect(_on_player_sprinting_changed)
	GameManager.player_phone_range_changed.connect(_on_player_phone_range_changed)
	GameManager.time_updated.connect(_on_time_updated)
	GameManager.round_ended.connect(_on_round_ended)
	GameManager.harpoon_pursuit_started.connect(_on_harpoon_pursuit_started)
	restart_button.pressed.connect(_restart)
	title_button.pressed.connect(_back_to_title)

	_on_player_phone_count_changed(GameManager.player_phone_count)
	_on_time_updated(GameManager.time_left)
	_has_sprinted = GameManager.is_player_sprinting
	_update_action_tip()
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

func _on_player_sprinting_changed(is_sprinting: bool) -> void:
	if is_sprinting:
		_has_sprinted = true
		_update_action_tip()

func _on_player_phone_range_changed(phone: Area2D, is_in_range: bool) -> void:
	var phone_id := phone.get_instance_id()
	if is_in_range:
		_phones_in_range[phone_id] = true
	else:
		_phones_in_range.erase(phone_id)
	_update_action_tip()

func _update_action_tip() -> void:
	if not _phones_in_range.is_empty():
		action_tip_label.text = "Press e to collect"
		action_tip_label.show()
	elif not _has_sprinted:
		action_tip_label.text = "Press shift or control to sprint"
		action_tip_label.show()
	else:
		action_tip_label.hide()

func _star_display(filled_stars: int) -> String:
	return "★".repeat(filled_stars) + "☆".repeat(3 - filled_stars)

func _on_time_updated(seconds_left: int) -> void:
	time_label.text = "Time: %d" % seconds_left

func _on_round_ended(won: bool) -> void:
	end_title_label.text = "YOU WON!" if won else "YOU LOST!"
	final_score_label.text = "Phones collected: %d" % GameManager.player_phone_count
	stars_earned_label.text = _star_display(GameManager.stars_earned) if won else ""
	pursuit_border.visible = false
	_zoom_to_player()

func _on_harpoon_pursuit_started() -> void:
	if _pursuit_tween != null and _pursuit_tween.is_running():
		_pursuit_tween.kill()
	pursuit_border.visible = true
	pursuit_border.modulate.a = 0.0
	_pursuit_tween = create_tween()
	_pursuit_tween.tween_property(pursuit_border, "modulate:a", 1.0, 0.12)
	_pursuit_tween.tween_property(pursuit_border, "modulate:a", 0.0, 0.55)
	_pursuit_tween.finished.connect(func() -> void: pursuit_border.visible = false)

func _zoom_to_player() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var camera := player.get_node_or_null("Camera2D") as Camera2D if is_instance_valid(player) else null
	if not is_instance_valid(player) or not is_instance_valid(camera):
		push_error("Cannot zoom to the player when the round ends: player camera is missing.")
		end_overlay.visible = true
		return

	camera.position_smoothing_enabled = false
	camera.limit_enabled = false
	if _end_zoom_tween != null and _end_zoom_tween.is_running():
		_end_zoom_tween.kill()
	_end_zoom_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_end_zoom_tween.tween_method(
		_update_end_camera.bind(camera, camera.global_position, player.global_position, camera.zoom),
		0.0,
		1.0,
		5.0
	)
	_end_zoom_tween.finished.connect(func() -> void: end_overlay.visible = true)

func _update_end_camera(progress: float, camera: Camera2D, start_position: Vector2, target_position: Vector2, start_zoom: Vector2) -> void:
	camera.global_position = start_position.lerp(target_position, progress)
	camera.zoom = start_zoom.lerp(Vector2(2.4, 2.4), progress)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		_restart()

func _restart() -> void:
	get_tree().reload_current_scene()

func _back_to_title() -> void:
	get_tree().change_scene_to_file("res://title_screen.tscn")
