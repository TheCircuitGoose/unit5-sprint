extends CharacterBody2D

const SPRINT_WAVE_INTERVAL: float = 0.6
const SPRINT_WAVE_DURATION: float = 0.6
const SPRINT_WAVE_START_RADIUS: float = 0.0
const SPRINT_WAVE_MAX_RADIUS: float = 52.0

@export var speed: float = 60.0
@export var sprint_speed: float = 90.0

var facing: float = PI / 2.0 # last facing direction, starts down
var _sprint_wave_timer: float = 0.0
var _sprint_wave_age: float = -1.0

@onready var sprite: Sprite2D = $Sprite2D

func _ready() -> void:
	add_to_group("player")
	sprite.frame = facing_index()

func _process(delta: float) -> void:
	if _sprint_wave_age < 0.0:
		return

	_sprint_wave_age += delta
	if _sprint_wave_age >= SPRINT_WAVE_DURATION:
		_sprint_wave_age = -1.0
	queue_redraw()

func _draw() -> void:
	if _sprint_wave_age < 0.0:
		return

	var progress := _sprint_wave_age / SPRINT_WAVE_DURATION
	draw_arc(
		Vector2.ZERO,
		lerp(SPRINT_WAVE_START_RADIUS, SPRINT_WAVE_MAX_RADIUS, progress),
		0.0,
		TAU,
		32,
		Color(0.45, 0.8, 1.0, 1.0 - progress),
		2.0,
		true
	)

func _physics_process(delta: float) -> void:
	if not GameManager.is_round_active:
		velocity = Vector2.ZERO
		_sprint_wave_timer = 0.0
		GameManager.set_player_sprinting(false)
		return

	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var is_sprinting := direction != Vector2.ZERO and Input.is_action_pressed("sprint")
	var started_sprinting := is_sprinting and not GameManager.is_player_sprinting
	GameManager.set_player_sprinting(is_sprinting)
	if is_sprinting:
		if started_sprinting:
			_sprint_wave_timer = 0.0
			_play_sprint_wave()
		else:
			_sprint_wave_timer += delta
			if _sprint_wave_timer >= SPRINT_WAVE_INTERVAL:
				_sprint_wave_timer = 0.0
				_play_sprint_wave()
	else:
		_sprint_wave_timer = 0.0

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

func _play_sprint_wave() -> void:
	_sprint_wave_age = 0.0
	queue_redraw()
