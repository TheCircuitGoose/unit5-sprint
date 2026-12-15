extends CharacterBody2D

enum State { PATROL, INVESTIGATE, PURSUE, CONFUSED }

const DIRECTION_STEP: float = PI / 4.0
const NAVIGATION_CLEARANCE_CELLS: int = 1
const SPRINT_WAVE_ARC_COUNT: int = 6
const SPRINT_WAVE_ARC_RADIUS: float = 11.0
const SPRINT_WAVE_ARC_SPACING: float = 24.0
const SPRINT_WAVE_TRAVEL_SPEED: float = 520.0

@export_range(0.0, 300.0, 1.0) var patrol_speed: float = 55.0
@export_range(0.0, 300.0, 1.0) var investigate_speed: float = 75.0
@export_range(0.0, 300.0, 1.0) var pursue_speed: float = 95.0
@export_range(0.0, 5.0, 0.05) var wall_avoidance_time: float = 0.45
@export_range(0.1, 30.0, 0.1) var investigate_timeout: float = 5.0
@export_range(0.1, 10.0, 0.1) var confused_time: float = 2.5
@export var preview_mode: bool = false
@export_range(0.1, 10.0, 0.1) var sprint_pursuit_memory: float = 3.0

var current_state: State = State.PATROL
var player_target: Node2D
var phone_target: Area2D

var _random := RandomNumberGenerator.new()
var _patrol_target: Vector2
var _patrol_waypoints: Array[Vector2] = []
var _last_patrol_waypoint: int = -1
var _investigate_position: Vector2
var _movement_target: Vector2
var _state_timer: float = 0.0
var _sprint_pursuit_timer: float = 0.0
var _pursuit_has_seen_player: bool = false
var _wall_avoidance_timer: float = 0.0
var _wall_avoidance_direction: Vector2 = Vector2.ZERO
var _navigation_grid := AStarGrid2D.new()
var _navigation_path: Array[Vector2i] = []
var _navigation_path_index: int = 0
var _navigation_target_cell := Vector2i(-1, -1)
var _phone_signal_handlers: Dictionary = {}
var _player_overlap_query := PhysicsShapeQueryParameters2D.new()
var _directional_wave_active: bool = false
var _directional_wave_source: Vector2
var _directional_wave_target: Vector2
var _directional_wave_elapsed: float = 0.0
var _directional_wave_duration: float = 0.0

@onready var navigation_layer: TileMapLayer = get_parent().get_node("TileMapLayer")
@onready var waypoint_root: Node2D = get_parent().get_node("PatrolWaypoints")
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var hearing_area: Area2D = $HearingArea
@onready var targeting_area: Area2D = $TargetingArea
@onready var player_sight: RayCast2D = $PlayerSight
@onready var danger_audio: AudioStreamPlayer = $DangerAudio

func _ready() -> void:
	set_process(false)
	_random.randomize()
	_build_navigation_grid()
	for waypoint in waypoint_root.get_children():
		if not waypoint is Marker2D:
			continue
		var cell := _nearest_walkable_cell(_world_to_cell(waypoint.global_position))
		if cell.x < 0:
			push_error("Harpoon patrol waypoint has no reachable floor nearby: " + waypoint.name)
			continue
		_patrol_waypoints.append(_cell_to_world(cell))
	if _patrol_waypoints.is_empty():
		push_error("Harpoon has no walkable patrol waypoints.")
	else:
		_choose_patrol_target()
	_player_overlap_query.shape = collision_shape.shape
	_player_overlap_query.collision_mask = 2
	_player_overlap_query.collide_with_bodies = true
	_player_overlap_query.collide_with_areas = false
	targeting_area.body_entered.connect(_on_targeting_area_body_entered)
	targeting_area.body_exited.connect(_on_targeting_area_body_exited)
	hearing_area.area_entered.connect(_on_hearing_area_area_entered)
	hearing_area.area_exited.connect(_on_hearing_area_area_exited)

func _process(delta: float) -> void:
	if not _directional_wave_active:
		return

	_directional_wave_elapsed += delta
	if _directional_wave_elapsed >= _directional_wave_duration:
		_directional_wave_active = false
		set_process(false)
	queue_redraw()

func _draw() -> void:
	if not _directional_wave_active:
		return

	var source_position := to_local(_directional_wave_source)
	var target_position := to_local(_directional_wave_target)
	var travel_vector := target_position - source_position
	var distance := travel_vector.length()
	if distance == 0.0:
		return

	var direction := travel_vector / distance
	var angle := direction.angle()
	var traveled_distance := _directional_wave_elapsed * SPRINT_WAVE_TRAVEL_SPEED
	var alpha := 1.0 - _directional_wave_elapsed / _directional_wave_duration
	var wave_color := Color(0.45, 0.8, 1.0, alpha)
	for arc_index in SPRINT_WAVE_ARC_COUNT:
		var arc_distance := traveled_distance - arc_index * SPRINT_WAVE_ARC_SPACING
		if arc_distance < 0.0 or arc_distance > distance:
			continue
		draw_arc(
			source_position + direction * arc_distance,
			SPRINT_WAVE_ARC_RADIUS,
			angle - PI / 2.0,
			angle + PI / 2.0,
			20,
			wave_color,
			2.0,
			true
		)

func _physics_process(delta: float) -> void:
	if not GameManager.is_round_active and not preview_mode:
		velocity = Vector2.ZERO
		return

	_wall_avoidance_timer = maxf(0.0, _wall_avoidance_timer - delta)

	if preview_mode:
		_process_patrol()
	else:
		if not is_instance_valid(player_target):
			player_target = null
		if not is_instance_valid(phone_target):
			phone_target = null

		if current_state == State.PATROL and (_can_see_player() or _player_is_sprinting_in_range()):
			_transition_to(State.PURSUE)

		match current_state:
			State.PATROL:
				_process_patrol()
			State.INVESTIGATE:
				_process_investigate(delta)
			State.PURSUE:
				_process_pursue(delta)
			State.CONFUSED:
				_process_confused(delta)

	move_and_slide()
	if not preview_mode and _player_overlaps_harpoon():
		GameManager.end_round(false)
		return

	for collision_index in get_slide_collision_count():
		var collision := get_slide_collision(collision_index)
		if collision.get_collider() is StaticBody2D or collision.get_collider() is TileMapLayer:
			_handle_wall_collision(collision)
			break

func _player_overlaps_harpoon() -> bool:
	_player_overlap_query.transform = collision_shape.global_transform
	return not get_world_2d().direct_space_state.intersect_shape(_player_overlap_query, 1).is_empty()

func _process_patrol() -> void:
	if _patrol_waypoints.is_empty():
		velocity = Vector2.ZERO
		return
	if global_position.distance_to(_patrol_target) <= 8.0:
		_choose_patrol_target()
	_move_toward(_patrol_target, patrol_speed)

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

func _process_pursue(delta: float) -> void:
	if not is_instance_valid(player_target):
		_transition_to(State.PATROL)
		return

	var can_see_player := _can_see_player()
	if can_see_player:
		_pursuit_has_seen_player = true
	elif _pursuit_has_seen_player:
		_transition_to(State.PATROL)
		return

	if GameManager.is_player_sprinting:
		_sprint_pursuit_timer = sprint_pursuit_memory
	elif not can_see_player:
		_sprint_pursuit_timer = maxf(0.0, _sprint_pursuit_timer - delta)
		if _sprint_pursuit_timer == 0.0:
			_transition_to(State.PATROL)
			return

	_move_toward(player_target.global_position, pursue_speed)

func _player_is_sprinting_in_range() -> bool:
	return (
		GameManager.is_player_sprinting
		and is_instance_valid(player_target)
		and hearing_area.overlaps_body(player_target)
	)

func _process_confused(delta: float) -> void:
	velocity = Vector2.ZERO
	_state_timer -= delta
	if _state_timer <= 0.0:
		_transition_to(State.PATROL)

func _move_toward(target: Vector2, speed: float) -> void:
	_movement_target = target
	var direction := _path_direction_to(target)
	if _wall_avoidance_timer > 0.0:
		direction = _wall_avoidance_direction
	velocity = direction * speed

func _choose_patrol_target() -> void:
	if _patrol_waypoints.is_empty():
		push_error("Harpoon has no patrol waypoint to select.")
		return

	var target_index := -1
	if preview_mode:
		target_index = _random.randi_range(0, _patrol_waypoints.size() - 1)
		if _patrol_waypoints.size() > 1 and target_index == _last_patrol_waypoint:
			target_index = (target_index + 1 + _random.randi_range(0, _patrol_waypoints.size() - 2)) % _patrol_waypoints.size()
	else:
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if not is_instance_valid(player):
			push_error("Harpoon cannot find the player to select a patrol waypoint.")
			return

		var nearest_distance := INF
		for index in _patrol_waypoints.size():
			if index == _last_patrol_waypoint and _patrol_waypoints.size() > 1:
				continue
			var distance := player.global_position.distance_squared_to(_patrol_waypoints[index])
			if distance < nearest_distance:
				target_index = index
				nearest_distance = distance

	if target_index < 0:
		push_error("Harpoon has no patrol waypoint to select.")
		return

	var target := _patrol_waypoints[target_index]
	var target_cell := _world_to_cell(target)
	var path := _navigation_grid.get_id_path(_world_to_cell(global_position), target_cell)
	if path.is_empty():
		push_error("Harpoon cannot reach the selected patrol waypoint.")
		return
	_patrol_target = target
	_last_patrol_waypoint = target_index
	_set_navigation_path(path, target_cell)

func _build_navigation_grid() -> void:
	_navigation_grid.region = navigation_layer.get_used_rect()
	_navigation_grid.cell_size = navigation_layer.tile_set.tile_size
	_navigation_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_navigation_grid.update()

	for cell in navigation_layer.get_used_cells():
		var tile_data := navigation_layer.get_cell_tile_data(cell)
		if tile_data == null or tile_data.get_collision_polygons_count(0) == 0:
			continue
		for x in range(-NAVIGATION_CLEARANCE_CELLS, NAVIGATION_CLEARANCE_CELLS + 1):
			for y in range(-NAVIGATION_CLEARANCE_CELLS, NAVIGATION_CLEARANCE_CELLS + 1):
				var blocked_cell := cell + Vector2i(x, y)
				if navigation_layer.get_used_rect().has_point(blocked_cell):
					_navigation_grid.set_point_solid(blocked_cell)

func _path_direction_to(target: Vector2) -> Vector2:
	var current_cell := _world_to_cell(global_position)
	var target_cell := _world_to_cell(target)
	if current_cell == target_cell:
		_clear_navigation_path()
		return _quantize_direction(global_position.direction_to(target))

	if target_cell != _navigation_target_cell or _navigation_path.is_empty():
		var path := _navigation_grid.get_id_path(current_cell, target_cell)
		_set_navigation_path(path, target_cell)

	if _navigation_path.size() < 2:
		return _quantize_direction(global_position.direction_to(target))

	while _navigation_path_index < _navigation_path.size():
		var waypoint := _cell_to_world(_navigation_path[_navigation_path_index])
		if global_position.distance_to(waypoint) > 5.0:
			return _quantize_direction(global_position.direction_to(waypoint))
		_navigation_path_index += 1

	return _quantize_direction(global_position.direction_to(target))

func _set_navigation_path(path: Array[Vector2i], target_cell: Vector2i) -> void:
	_navigation_path = path
	_navigation_path_index = 1
	_navigation_target_cell = target_cell

func _clear_navigation_path() -> void:
	_navigation_path.clear()
	_navigation_path_index = 0
	_navigation_target_cell = Vector2i(-1, -1)

func _world_to_cell(position: Vector2) -> Vector2i:
	return navigation_layer.local_to_map(navigation_layer.to_local(position))

func _nearest_walkable_cell(origin: Vector2i) -> Vector2i:
	var used_rect := navigation_layer.get_used_rect()
	var start := _world_to_cell(global_position)
	var max_radius := maxi(used_rect.size.x, used_rect.size.y)
	for radius in max_radius:
		for y in range(origin.y - radius, origin.y + radius + 1):
			for x in range(origin.x - radius, origin.x + radius + 1):
				if absi(x - origin.x) != radius and absi(y - origin.y) != radius:
					continue
				var cell := Vector2i(x, y)
				if not used_rect.has_point(cell) or _navigation_grid.is_point_solid(cell):
					continue
				if not _navigation_grid.get_id_path(start, cell).is_empty():
					return cell
	return Vector2i(-1, -1)

func _cell_to_world(cell: Vector2i) -> Vector2:
	return navigation_layer.to_global(navigation_layer.map_to_local(cell))

func _quantize_direction(direction: Vector2) -> Vector2:
	if direction.is_zero_approx():
		return Vector2.ZERO
	var direction_index := roundi(direction.angle() / DIRECTION_STEP)
	return Vector2.RIGHT.rotated(direction_index * DIRECTION_STEP)

func _handle_wall_collision(collision: KinematicCollision2D) -> void:
	if current_state == State.CONFUSED:
		return

	_clear_navigation_path()
	if current_state == State.PATROL:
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
	if not is_instance_valid(player_target):
		return false

	player_sight.target_position = player_sight.to_local(player_target.global_position)
	player_sight.force_raycast_update()
	return player_sight.is_colliding() and player_sight.get_collider() == player_target

func _transition_to(next_state: State) -> void:
	if current_state == next_state:
		return
	if current_state == State.PATROL:
		_last_patrol_waypoint = -1
	current_state = next_state
	if current_state == State.PURSUE:
		_sprint_pursuit_timer = sprint_pursuit_memory if GameManager.is_player_sprinting else 0.0
		_pursuit_has_seen_player = false
		if GameManager.is_player_sprinting:
			_start_directional_sprint_wave()
		GameManager.notify_harpoon_pursuit_started()
		danger_audio.play()
	elif next_state == State.PATROL:
		_sprint_pursuit_timer = 0.0
		_pursuit_has_seen_player = false
		if not _player_in_targeting_range():
			player_target = null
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
		if current_state != State.PURSUE:
			player_target = null

func _start_directional_sprint_wave() -> void:
	if not is_instance_valid(player_target):
		return

	_directional_wave_source = player_target.global_position
	_directional_wave_target = global_position
	_directional_wave_elapsed = 0.0
	_directional_wave_duration = (
	(_directional_wave_target - _directional_wave_source).length()
	+ SPRINT_WAVE_ARC_SPACING * (SPRINT_WAVE_ARC_COUNT - 1)
	) / SPRINT_WAVE_TRAVEL_SPEED
	_directional_wave_active = true
	set_process(true)
	queue_redraw()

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
