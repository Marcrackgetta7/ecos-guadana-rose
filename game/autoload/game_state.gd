extends Node

const PlayerStateScript = preload("res://entities/player/player_state.gd")

var is_paused: bool = false
var is_dialogue_open: bool = false
var is_qa_open: bool = false
var current_profile_id: String = "san_betatester_01"
var current_scene_path: String = ""
var player_state: PlayerStateScript = PlayerStateScript.new()


func set_paused(paused: bool) -> void:
	is_paused = paused
	EventBus.game_paused.emit(is_paused)


func is_gameplay_blocked() -> bool:
	return is_paused or is_dialogue_open or is_qa_open


func load_from_save_dict(save_data: Dictionary) -> void:
	var ps_data: Variant = save_data.get("player_state", {})
	if ps_data is Dictionary:
		player_state.from_dict(ps_data as Dictionary)


func build_save_dict() -> Dictionary:
	var data: Dictionary = SaveManager.load_game()
	var ps_dict: Dictionary = data.get("player_state", {}) as Dictionary
	ps_dict["max_hp"] = player_state.max_hp
	ps_dict["current_hp"] = player_state.hp
	ps_dict["max_ki"] = int(round(player_state.max_ki))
	ps_dict["current_ki"] = int(round(player_state.ki))
	ps_dict["fragments"] = player_state.fragments
	ps_dict["has_dash_exec"] = player_state.has_dash_exec
	data["player_state"] = ps_dict
	return data


func reset_session() -> void:
	is_paused = false
	is_dialogue_open = false
	is_qa_open = false
	current_scene_path = ""
	player_state = PlayerStateScript.new()
