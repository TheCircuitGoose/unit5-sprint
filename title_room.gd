extends Node2D

const PHONE_SCENE: PackedScene = preload("res://phone.tscn")
const HARPOON_SCENE: PackedScene = preload("res://harpoon.tscn")

var _random := RandomNumberGenerator.new()

func _ready() -> void:
	_random.randomize()

	var harpoon := HARPOON_SCENE.instantiate() as CharacterBody2D
	harpoon.set("preview_mode", true)
	harpoon.position = Vector2(360, 248)
	add_child(harpoon)

	await get_tree().physics_frame
	for _phone_index in 5:
		_place_phone()
		await get_tree().physics_frame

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
