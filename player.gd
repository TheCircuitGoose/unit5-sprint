extends CharacterBody2D

@export var speed: float = 90.0

var facing: float = PI / 2.0 # last facing direction, starts down

func _physics_process(_delta: float) -> void:
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = direction * speed
	move_and_slide()
	
	if direction != Vector2.ZERO:
		facing = direction.angle()
		
#	_update_animation(direction != Vector.ZERO)
	
func facing_name() -> int:
	var names := ["right", "down_right", "down", "down_left", "left", "up_left", "up", "up_right"]
	return names[posmod(int(round(facing / (PI / 4.0))), 8)]
	
#func _update_animation(moving: bool) -> void:
	# placeholder for sprite animation to face direction
