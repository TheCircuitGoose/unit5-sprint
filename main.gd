extends Node2D

const PHONE_SCENE: PackedScene = preload("res://phone.tscn")
const PHONE_SPAWN_MARGIN: float = 24.0

@export_range(1, 100, 1) var phone_spawn_count: int = 10
@export_range(0, 100, 1) var starting_phone_count: int = 5

var _random := RandomNumberGenerator.new()

@onready var player_camera: Camera2D = $Player/Camera2D

func _ready() -> void:
	_random.randomize()
	await get_tree().physics_frame
	for _phone_index in starting_phone_count:
		place_phone()

	var round_duration := float(GameManager.round_duration_seconds)
	for _spawn_index in phone_spawn_count:
		get_tree().create_timer(_random.randf_range(0.0, round_duration)).timeout.connect(_spawn_phone_if_active)

func place_phone() -> void:
	var phone := PHONE_SCENE.instantiate() as Area2D
	var pickup_shape := phone.get_node("PickupRange") as CollisionShape2D
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = pickup_shape.shape
	query.collision_mask = 7
	query.collide_with_bodies = true
	query.collide_with_areas = true

	var spawn_position: Vector2
	while true:
		spawn_position = Vector2(
			_random.randf_range(
				player_camera.limit_left + PHONE_SPAWN_MARGIN,
				player_camera.limit_right - PHONE_SPAWN_MARGIN
			),
			_random.randf_range(
				player_camera.limit_top + PHONE_SPAWN_MARGIN,
				player_camera.limit_bottom - PHONE_SPAWN_MARGIN
			)
		)
		query.transform = Transform2D(0.0, spawn_position) * pickup_shape.transform
		if get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty():
			break

	add_child(phone)
	phone.global_position = spawn_position

func _spawn_phone_if_active() -> void:
	if GameManager.is_round_active:
		place_phone()
