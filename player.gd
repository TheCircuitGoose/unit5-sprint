extends CharacterBody2D

@export var speed: float = 90.0
@export var sprint_speed: float = 150.0
@export var sneak_speed: float = 45.0

var facing: float = PI / 2.0 # last facing direction, starts down

@onready var sprite: Sprite2D = $Sprite2D

func _ready() -> void:
	add_to_group("player")
	sprite.frame = facing_index()

func _physics_process(_delta: float) -> void:
	if not GameManager.is_round_active:
		velocity = Vector2.ZERO
		GameManager.set_player_movement_mode(false, false)
		return

	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var is_sneaking := direction != Vector2.ZERO and Input.is_action_pressed("sneak")
	var is_sprinting := direction != Vector2.ZERO and Input.is_action_pressed("sprint") and not is_sneaking
	GameManager.set_player_movement_mode(is_sprinting, is_sneaking)

	var current_speed := speed
	if is_sprinting:
		current_speed = sprint_speed
	if is_sneaking:
		current_speed = sneak_speed
	velocity = (direction * current_speed).limit_length(current_speed)
	move_and_slide()
	
	if direction != Vector2.ZERO:
		facing = direction.angle()
		sprite.frame = facing_index()

func facing_index() -> int:
	return posmod(int(round(facing / (PI / 4.0))), 8)
