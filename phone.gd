extends Area2D

signal notification_played
signal picked_up

@export var flight_duration: float = 0.45
@export var flight_scale: float = 3.0
@export_range(0.0, 0.01, 0.0001) var frequency: float = 0.001

var _player_in_range: bool = false
var _collecting: bool = false
var _player: Node2D
var _random := RandomNumberGenerator.new()
var _wave_elapsed: float = 0.0
var _wave_active: bool = false
var _shake_tween: Tween

@onready var pickup_audio: AudioStreamPlayer2D = $PickupAudio
@onready var notification_audio: AudioStreamPlayer2D = $NotificationAudio
@onready var phone_visual: ColorRect = $ColorRect

func _ready() -> void:
	_random.randomize()
	add_to_group("phones")
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	GameManager.round_ended.connect(_on_round_ended)

func _physics_process(_delta: float) -> void:
	if not GameManager.is_round_active or _collecting:
		return
	if not _is_on_screen():
		notification_audio.stop()
		return
	if _random.randf() < frequency:
		_play_notification()

func _process(delta: float) -> void:
	if not _wave_active:
		return

	_wave_elapsed += delta
	_wave_active = _wave_elapsed < 0.6
	queue_redraw()

func _draw() -> void:
	if not _wave_active:
		return

	for wave_index in 3:
		var progress := (_wave_elapsed - wave_index * 0.16) / 0.28
		if progress < 0.0 or progress > 1.0:
			continue
		var radius: float = lerp(6.0, 38.0, progress)
		var wave_color := Color(0.45, 0.8, 1.0, 1.0 - progress)
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, wave_color, 2.0, true)

func _input(event: InputEvent) -> void:
	if not _player_in_range or _collecting:
		return
	if event.is_action_pressed("interact") and not event.is_echo():
		_collect()

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		_player = body
		_set_player_in_range(true)

func _on_body_exited(body: Node2D) -> void:
	if body == _player:
		_set_player_in_range(false)
		_player = null

func _set_player_in_range(is_in_range: bool) -> void:
	if _player_in_range == is_in_range:
		return
	_player_in_range = is_in_range
	GameManager.player_phone_range_changed.emit(self, is_in_range)

func _play_notification() -> void:
	if not GameManager.is_round_active or not _is_on_screen():
		return
	notification_audio.play()
	notification_played.emit()
	_wave_elapsed = 0.0
	_wave_active = true
	queue_redraw()

	if _shake_tween != null and _shake_tween.is_running():
		_shake_tween.kill()
	phone_visual.position = Vector2.ZERO
	_shake_tween = create_tween()
	_shake_tween.tween_property(phone_visual, "position", Vector2(-3.0, 0.0), 0.04)
	_shake_tween.tween_property(phone_visual, "position", Vector2(3.0, 0.0), 0.08)
	_shake_tween.tween_property(phone_visual, "position", Vector2.ZERO, 0.04)

func _is_on_screen() -> bool:
	var viewport := get_viewport()
	var screen_position := viewport.get_canvas_transform() * global_position
	return viewport.get_visible_rect().has_point(screen_position)

func is_available() -> bool:
	return not _collecting

func collect_by_harpoon() -> void:
	if not GameManager.is_round_active or _collecting:
		return
	_collecting = true
	set_deferred("monitoring", false)
	_set_player_in_range(false)
	_player = null
	picked_up.emit()
	pickup_audio.play()
	var tween := create_tween()
	var scale_tween := tween.tween_property(self, "scale", Vector2.ONE * flight_scale, flight_duration)
	scale_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tween.finished
	queue_free()

func _collect() -> void:
	if not GameManager.is_round_active:
		return
	_collecting = true
	set_deferred("monitoring", false)
	_set_player_in_range(false)
	picked_up.emit()
	if is_instance_valid(_player):
		GameManager.collect_player_phone()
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

func _on_round_ended(_won: bool) -> void:
	notification_audio.stop()
	pickup_audio.stop()
