extends Area2D

@export var flight_duration: float = 0.45
@export var flight_scale: float = 3.0

var _player_in_range: bool = false
var _collecting: bool = false

@onready var pickup_audio: AudioStreamPlayer2D = $PickupAudio

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _input(event: InputEvent) -> void:
	if not _player_in_range or _collecting:
		return
	if event.is_action_pressed("interact") and not event.is_echo():
		_collect()

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_in_range = true

func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player_in_range = false

func _collect() -> void:
	_collecting = true
	set_deferred("monitoring", false)
	pickup_audio.play()

	var viewport := get_viewport()
	var viewport_center := viewport.get_visible_rect().size / 2.0
	var world_center := viewport.get_canvas_transform().affine_inverse() * viewport_center
	var tween := create_tween().set_parallel(true)
	var movement_tween := tween.tween_property(self, "global_position", world_center, flight_duration)
	movement_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	var scale_tween := tween.tween_property(self, "scale", Vector2.ONE * flight_scale, flight_duration)
	scale_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tween.finished
	queue_free()
