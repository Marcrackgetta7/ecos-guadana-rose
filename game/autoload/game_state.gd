extends Node

var is_paused: bool = false
var current_profile_id: String = "san_betatester_01"
var current_scene_path: String = ""


func set_paused(paused: bool) -> void:
	is_paused = paused
	EventBus.game_paused.emit(is_paused)


func reset_session() -> void:
	is_paused = false
	current_scene_path = ""
