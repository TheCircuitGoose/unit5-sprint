extends CharacterBody2D

@export var speed: float = 60.0
@export var sprint_speed: float = 90.0

var facing: float = PI / 2.0 # last facing direction, starts down

@onready var sprite: Sprite2D = $Sprite2D

func _ready() -> void:
	add_to_group("player")
	sprite.frame = facing_index()

func _physics_process(_delta: float) -> void:
	if not GameManager.is_round_active:
		velocity = Vector2.ZERO
		GameManager.set_player_sprinting(false)
		return

	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var is_sprinting := direction != Vector2.ZERO and Input.is_action_pressed("sprint")
	GameManager.set_player_sprinting(is_sprinting)

	var current_speed := speed
	if is_sprinting:
		current_speed = sprint_speed
	velocity = (direction * current_speed).limit_length(current_speed)
	move_and_slide()
	
	if direction != Vector2.ZERO:
		facing = direction.angle()
		sprite.frame = facing_index()

func facing_index() -> int:
	return posmod(int(round(facing / (PI / 4.0))), 8)
