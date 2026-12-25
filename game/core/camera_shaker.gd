class_name CameraShaker
extends Node

var _camera: Camera2D = null
var _intensity: float = 0.0
var _duration: float = 0.0
var _time_left: float = 0.0


func _ready() -> void:
	_camera = get_parent() as Camera2D
	EventBus.camera_shake_requested.connect(_on_shake_requested)


func _exit_tree() -> void:
	if _camera != null and is_instance_valid(_camera):
		_camera.offset = Vector2.ZERO


func _on_shake_requested(intensity: float, duration: float) -> void:
	if intensity >= _intensity or _time_left <= 0.0:
		_intensity = maxf(0.0, intensity)
		_duration = maxf(0.01, duration)
		_time_left = _duration


func _process(delta: float) -> void:
	if _camera == null or _time_left <= 0.0:
		return
	_time_left -= delta
	if _time_left <= 0.0:
		_time_left = 0.0
		_intensity = 0.0
		_camera.offset = Vector2.ZERO
		return
	var falloff: float = _time_left / maxf(0.01, _duration)
	var amp: float = _intensity * falloff
	_camera.offset = Vector2(randf_range(-amp, amp), randf_range(-amp, amp))
