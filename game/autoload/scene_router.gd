extends Node

const FADE_COLOR: Color = Color(0.0431373, 0.0431373, 0.0705882, 1.0) # #0B0B12

var current_scene_path: String = ""

var _world_root: Node = null
var _fade_overlay: ColorRect = null
var _active_scene: Node = null
var _is_transitioning: bool = false
var _fade_tween: Tween = null


func configure_containers(world_root: Node, fade_overlay: ColorRect) -> void:
	_world_root = world_root
	_fade_overlay = fade_overlay
	if _fade_overlay != null:
		_fade_overlay.color = FADE_COLOR
		_fade_overlay.modulate.a = 0.0
		_fade_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE


func change_scene(scene_path: String, fade_sec: float = 0.35) -> void:
	if _is_transitioning:
		return

	if _world_root == null:
		push_warning("[SceneRouter] WorldRoot no configurado")
		return

	if not ResourceLoader.exists(scene_path):
		push_warning("[SceneRouter] Escena no encontrada: %s" % scene_path)
		return

	Engine.time_scale = 1.0
	get_tree().paused = false
	get_viewport().gui_release_focus()
	GameState.is_cutscene_open = false
	GameState.is_valentine_open = false
	GameState.clear_transient_ui_state()

	_is_transitioning = true
	await _run_transition(scene_path, maxf(0.0, fade_sec))
	_is_transitioning = false


func reload_current_scene(fade_sec: float = 0.35) -> void:
	if current_scene_path.is_empty():
		return
	await change_scene(current_scene_path, fade_sec)


func is_transitioning() -> bool:
	return _is_transitioning


func _run_transition(scene_path: String, fade_sec: float) -> void:
	if _fade_overlay != null:
		_fade_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
		if fade_sec > 0.0:
			await _tween_fade(1.0, fade_sec)
		else:
			_fade_overlay.modulate.a = 1.0

	_swap_world_scene(scene_path)

	if _fade_overlay != null:
		if fade_sec > 0.0:
			await _tween_fade(0.0, fade_sec)
		else:
			_fade_overlay.modulate.a = 0.0
		_fade_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _swap_world_scene(scene_path: String) -> void:
	for overlay: Node in get_tree().get_nodes_in_group("world_label_overlay"):
		if overlay.has_method("clear_all"):
			overlay.call("clear_all")
	if _active_scene != null and is_instance_valid(_active_scene):
		_active_scene.queue_free()
		_active_scene = null

	var packed: PackedScene = ResourceLoader.load(scene_path) as PackedScene
	if packed == null:
		push_warning("[SceneRouter] No se pudo cargar PackedScene: %s" % scene_path)
		return

	var instance: Node = packed.instantiate()
	_world_root.add_child(instance)
	_active_scene = instance
	current_scene_path = scene_path
	GameState.current_scene_path = scene_path
	EventBus.scene_changed.emit(scene_path)


func _tween_fade(target_alpha: float, duration: float) -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_property(_fade_overlay, "modulate:a", target_alpha, duration)
	await _fade_tween.finished
