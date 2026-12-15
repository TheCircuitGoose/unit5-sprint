extends Node2D

const ROOM_SIZE := Vector2i(45, 30)
const FLOOR_TILE := Vector2i(1, 1)
const PHONE_SCENE: PackedScene = preload("res://phone.tscn")
const HARPOON_SCENE: PackedScene = preload("res://harpoon.tscn")

var _random := RandomNumberGenerator.new()

@onready var tilemap: TileMapLayer = $TileMapLayer

func _ready() -> void:
	_random.randomize()
	_build_room()

	var harpoon := HARPOON_SCENE.instantiate() as CharacterBody2D
	harpoon.set("preview_mode", true)
	harpoon.position = Vector2(360, 248)
	add_child(harpoon)

	await get_tree().physics_frame
	for _phone_index in 5:
		_place_phone()
		await get_tree().physics_frame

func _build_room() -> void:
	for y in ROOM_SIZE.y:
		for x in ROOM_SIZE.x:
			var atlas := FLOOR_TILE
			if y == 0:
				atlas = Vector2i(1 + x % 2, 0)
			elif y == ROOM_SIZE.y - 1:
				atlas = Vector2i(1 + x % 2, 4)
			elif x == 0:
				atlas = Vector2i(0, 1 + y % 3)
			elif x == ROOM_SIZE.x - 1:
				atlas = Vector2i(3, 1 + y % 3)
			tilemap.set_cell(Vector2i(x, y), 0, atlas)

	for x in range(11, 17):
		tilemap.set_cell(Vector2i(x, 11), 0, Vector2i(1, 0))
	for y in range(8, 13):
		tilemap.set_cell(Vector2i(30, y), 0, Vector2i(0, 1 + y % 3))

func _place_phone() -> void:
	var phone := PHONE_SCENE.instantiate() as Area2D
	var pickup_shape := phone.get_node("PickupRange") as CollisionShape2D
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = pickup_shape.shape
	query.collision_mask = 7
	query.collide_with_bodies = true
	query.collide_with_areas = true

	for _attempt in 64:
		var position := Vector2(
			_random.randf_range(48.0, 672.0),
			_random.randf_range(48.0, 432.0)
		)
		query.transform = Transform2D(0.0, position) * pickup_shape.transform
		if get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty():
			phone.position = position
			add_child(phone)
			return

	phone.free()
	push_warning("Could not find a clear spot for a title-screen phone.")
