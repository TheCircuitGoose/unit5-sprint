extends CharacterBody2D

enum State { PATROL, INVESTIGATE, PURSUE, CONFUSED }

const DIRECTION_STEP: float = PI / 4.0

@export_range(0.0, 300.0, 1.0) var patrol_speed: float = 55.0
@export_range(0.0, 300.0, 1.0) var investigate_speed: float = 75.0
@export_range(0.0, 300.0, 1.0) var pursue_speed: float = 95.0
@export_range(1.0, 300.0, 1.0) var patrol_step: float = 80.0
@export_range(0.0, 5.0, 0.05) var wall_avoidance_time: float = 0.45
@export_range(0.1, 30.0, 0.1) var investigate_timeout: float = 5.0
@export_range(0.1, 10.0, 0.1) var confused_time: float = 2.5

var current_state: State = State.PATROL
var player_target: Node2D
var phone_target: Area2D

var _random := RandomNumberGenerator.new()
var _patrol_target: Vector2
var _investigate_position: Vector2
var _movement_target: Vector2
var _state_timer: float = 0.0
var _wall_avoidance_timer: float = 0.0
var _wall_avoidance_direction: Vector2 = Vector2.ZERO
var _phone_signal_handlers: Dictionary = {}
var _player_overlap_query := PhysicsShapeQueryParameters2D.new()

@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var hearing_area: Area2D = $HearingArea
@onready var targeting_area: Area2D = $TargetingArea
@onready var player_sight: RayCast2D = $PlayerSight

func _ready() -> void:
	_random.randomize()
	_choose_patrol_target()
	_player_overlap_query.shape = collision_shape.shape
	_player_overlap_query.collision_mask = 2
	_player_overlap_query.collide_with_bodies = true
	_player_overlap_query.collide_with_areas = false
	targeting_area.body_entered.connect(_on_targeting_area_body_entered)
	targeting_area.body_exited.connect(_on_targeting_area_body_exited)
	hearing_area.area_entered.connect(_on_hearing_area_area_entered)
	hearing_area.area_exited.connect(_on_hearing_area_area_exited)

func _physics_process(delta: float) -> void:
	if not GameManager.is_round_active:
		velocity = Vector2.ZERO
		return

	_wall_avoidance_timer = maxf(0.0, _wall_avoidance_timer - delta)

	if not is_instance_valid(player_target):
		player_target = null
	if not is_instance_valid(phone_target):
		phone_target = null

	if current_state == State.PATROL and _can_see_player():
		_transition_to(State.PURSUE)
	elif current_state == State.PURSUE and not _can_see_player():
		if not _player_in_targeting_range():
			player_target = null
		_transition_to(State.PATROL)

	match current_state:
		State.PATROL:
			_process_patrol()
		State.INVESTIGATE:
			_process_investigate(delta)
		State.PURSUE:
			_process_pursue()
		State.CONFUSED:
			_process_confused(delta)

	move_and_slide()
	if _player_overlaps_harpoon():
		GameManager.end_round(false)
		return

	for collision_index in get_slide_collision_count():
		var collision := get_slide_collision(collision_index)
		if collision.get_collider() is StaticBody2D:
			_handle_wall_collision(collision)
			break

func _player_overlaps_harpoon() -> bool:
	_player_overlap_query.transform = collision_shape.global_transform
	return not get_world_2d().direct_space_state.intersect_shape(_player_overlap_query, 1).is_empty()

func _process_patrol() -> void:
	_move_toward(_patrol_target, patrol_speed)
	if global_position.distance_to(_patrol_target) <= 8.0:
		_choose_patrol_target()

func _process_investigate(delta: float) -> void:
	if _is_phone_available(phone_target):
		_investigate_position = phone_target.global_position
	else:
		phone_target = null

	_move_toward(_investigate_position, investigate_speed)
	if global_position.distance_to(_investigate_position) <= 12.0:
		if _is_phone_available(phone_target):
			phone_target.call("collect_by_harpoon")
			phone_target = null
			_transition_to(State.PATROL)
		else:
			_transition_to(State.CONFUSED)
		return

	_state_timer -= delta
	if _state_timer <= 0.0:
		_transition_to(State.CONFUSED)

func _process_pursue() -> void:
	if not is_instance_valid(player_target):
		_transition_to(State.PATROL)
		return
	_move_toward(player_target.global_position, pursue_speed)

func _process_confused(delta: float) -> void:
	velocity = Vector2.ZERO
	_state_timer -= delta
	if _state_timer <= 0.0:
		_transition_to(State.PATROL)

func _move_toward(target: Vector2, speed: float) -> void:
	_movement_target = target
	var direction := _quantize_direction(global_position.direction_to(target))
	if _wall_avoidance_timer > 0.0:
		direction = _wall_avoidance_direction
	velocity = direction * speed

func _choose_patrol_target() -> void:
	var direction_index := _random.randi_range(0, 7)
	var direction := Vector2.RIGHT.rotated(direction_index * DIRECTION_STEP)
	_patrol_target = global_position + direction * patrol_step

func _quantize_direction(direction: Vector2) -> Vector2:
	if direction.is_zero_approx():
		return Vector2.ZERO
	var direction_index := roundi(direction.angle() / DIRECTION_STEP)
	return Vector2.RIGHT.rotated(direction_index * DIRECTION_STEP)

func _handle_wall_collision(collision: KinematicCollision2D) -> void:
	if current_state == State.CONFUSED:
		return

	if current_state == State.PATROL:
		_choose_patrol_target()
		_movement_target = _patrol_target

	_set_wall_avoidance(collision.get_normal())

func _set_wall_avoidance(normal: Vector2) -> void:
	var desired_direction := _quantize_direction(global_position.direction_to(_movement_target))
	var best_direction := _quantize_direction(normal)
	var best_alignment := -2.0
	for direction_index in 8:
		var candidate := Vector2.RIGHT.rotated(direction_index * DIRECTION_STEP)
		if candidate.dot(normal) <= 0.1:
			continue
		var alignment := candidate.dot(desired_direction)
		if alignment > best_alignment:
			best_alignment = alignment
			best_direction = candidate

	_wall_avoidance_direction = best_direction
	_wall_avoidance_timer = wall_avoidance_time

func _player_in_targeting_range() -> bool:
	return is_instance_valid(player_target) and targeting_area.overlaps_body(player_target)

func _is_phone_available(phone: Area2D) -> bool:
	return is_instance_valid(phone) and phone.has_method("is_available") and bool(phone.call("is_available"))

func _can_see_player() -> bool:
	if not _player_in_targeting_range():
		return false

	player_sight.target_position = player_sight.to_local(player_target.global_position)
	player_sight.force_raycast_update()
	return player_sight.is_colliding() and player_sight.get_collider() == player_target

func _transition_to(next_state: State) -> void:
	if current_state == next_state:
		return
	current_state = next_state
	match current_state:
		State.PATROL:
			_choose_patrol_target()
		State.INVESTIGATE:
			_state_timer = investigate_timeout
		State.CONFUSED:
			_state_timer = confused_time
			velocity = Vector2.ZERO

func _on_targeting_area_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_target = body

func _on_targeting_area_body_exited(body: Node2D) -> void:
	if body == player_target:
		player_target = null
		if current_state == State.PURSUE:
			_transition_to(State.PATROL)

func _on_hearing_area_area_entered(area: Area2D) -> void:
	if not area.is_in_group("phones") or not area.has_signal("notification_played"):
		return

	var handler := _on_phone_notification_played.bind(area)
	_phone_signal_handlers[area] = handler
	area.connect("notification_played", handler)

func _on_hearing_area_area_exited(area: Area2D) -> void:
	if not _phone_signal_handlers.has(area):
		return

	var handler: Callable = _phone_signal_handlers[area]
	if area.is_connected("notification_played", handler):
		area.disconnect("notification_played", handler)
	_phone_signal_handlers.erase(area)

func _on_phone_notification_played(phone: Area2D) -> void:
	if current_state == State.CONFUSED or not is_instance_valid(phone):
		return
	if not hearing_area.overlaps_area(phone):
		return

	var new_target := current_state != State.INVESTIGATE or phone_target != phone
	phone_target = phone
	_investigate_position = phone.global_position
	if current_state != State.INVESTIGATE:
		_transition_to(State.INVESTIGATE)
	elif new_target:
		_state_timer = investigate_timeout
