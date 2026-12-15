extends Node

signal player_sprinting_changed(is_sprinting: bool)
signal player_phone_range_changed(phone: Area2D, is_in_range: bool)
signal player_phone_count_changed(phone_count: int)
signal time_updated(seconds_left: int)
signal round_ended(won: bool)
signal harpoon_pursuit_started

var is_player_sprinting: bool = false
var player_phone_count: int = 0
var one_star_goal: int = 4
var two_star_goal: int = 7
var three_star_goal: int = 10
var stars_earned: int = 0
var round_duration_seconds: int = 60
var time_left: int = 60
var is_round_active: bool = false
var _has_selected_round: bool = false

var _round_timer: Timer

func _ready() -> void:
	_round_timer = Timer.new()
	_round_timer.name = "RoundTimer"
	_round_timer.wait_time = 1.0
	_round_timer.timeout.connect(_on_round_timer_timeout)
	add_child(_round_timer)
	get_tree().scene_changed.connect(_on_scene_changed)
	if get_tree().current_scene != null:
		_start_round_for_scene(get_tree().current_scene)

func _on_scene_changed() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		_round_timer.stop()
		is_round_active = false
		return
	_start_round_for_scene(scene)

func _start_round_for_scene(scene: Node) -> void:
	if (
		not scene.has_meta("round_duration_seconds")
		or not scene.has_meta("one_star_goal")
		or not scene.has_meta("two_star_goal")
		or not scene.has_meta("three_star_goal")
	):
		_round_timer.stop()
		is_round_active = false
		return

	if _has_selected_round:
		start_round(round_duration_seconds, one_star_goal, two_star_goal, three_star_goal)
		return

	var duration_seconds := int(scene.get_meta("round_duration_seconds"))
	var one_star_threshold := int(scene.get_meta("one_star_goal"))
	var two_star_threshold := int(scene.get_meta("two_star_goal"))
	var three_star_threshold := int(scene.get_meta("three_star_goal"))
	start_round(
		duration_seconds,
		one_star_threshold,
		two_star_threshold,
		three_star_threshold
	)

func collect_player_phone() -> void:
	if not is_round_active:
		return
	player_phone_count += 1
	player_phone_count_changed.emit(player_phone_count)

func start_round(duration_seconds: int, one_star_threshold: int, two_star_threshold: int, three_star_threshold: int) -> void:
	_round_timer.stop()
	round_duration_seconds = duration_seconds
	one_star_goal = one_star_threshold
	two_star_goal = two_star_threshold
	three_star_goal = three_star_threshold
	_has_selected_round = true
	player_phone_count = 0
	stars_earned = 0
	time_left = round_duration_seconds
	is_player_sprinting = false
	is_round_active = true
	player_phone_count_changed.emit(player_phone_count)
	time_updated.emit(time_left)
	player_sprinting_changed.emit(false)
	_round_timer.start()

func _on_round_timer_timeout() -> void:
	if not is_round_active:
		return

	time_left = maxi(0, time_left - 1)
	time_updated.emit(time_left)
	if time_left == 0:
		var stars := _get_stars_for_score()
		end_round(stars > 0, stars)

func _get_stars_for_score() -> int:
	if player_phone_count >= three_star_goal:
		return 3
	if player_phone_count >= two_star_goal:
		return 2
	if player_phone_count >= one_star_goal:
		return 1
	return 0

func end_round(won: bool, earned_stars: int = 0) -> void:
	if not is_round_active:
		return
	is_round_active = false
	stars_earned = earned_stars if won else 0
	_round_timer.stop()
	round_ended.emit(won)

func reset_game() -> void:
	start_round(
		round_duration_seconds,
		one_star_goal,
		two_star_goal,
		three_star_goal
	)

func set_player_sprinting(sprinting: bool) -> void:
	if is_player_sprinting == sprinting:
		return

	is_player_sprinting = sprinting
	player_sprinting_changed.emit(sprinting)

func configure_round(duration_seconds: int, one_star_threshold: int, two_star_threshold: int, three_star_threshold: int) -> void:
	round_duration_seconds = duration_seconds
	one_star_goal = one_star_threshold
	two_star_goal = two_star_threshold
	three_star_goal = three_star_threshold
	_has_selected_round = true

func notify_harpoon_pursuit_started() -> void:
	harpoon_pursuit_started.emit()
