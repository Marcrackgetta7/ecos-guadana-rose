extends Node

const PlayerStateScript = preload("res://entities/player/player_state.gd")

var is_paused: bool = false
var is_dialogue_open: bool = false
var is_qa_open: bool = false
var is_on_title: bool = true
var is_build_mode: bool = false
var current_profile_id: String = "san_betatester_01"
var current_scene_path: String = ""
var player_state: PlayerStateScript = PlayerStateScript.new()
var sanctuary_placed_props: Array[Dictionary] = []
var story_flags: Dictionary = {
	"prologue_completed": false,
	"portal_1_repaired": false,
	"boss_1_defeated": false,
	"valentine_letter_read": false,
	"east_wing_chest_opened": false
}
var feature_flags: Dictionary = {}
var last_telemetry_status: String = "pendiente"


func set_paused(paused: bool) -> void:
	is_paused = paused
	EventBus.game_paused.emit(is_paused)


func is_gameplay_blocked() -> bool:
	return is_paused or is_dialogue_open or is_qa_open or is_on_title


func is_boss_1_defeated() -> bool:
	return bool(story_flags.get("boss_1_defeated", false))


func set_boss_1_defeated(defeated: bool) -> void:
	story_flags["boss_1_defeated"] = defeated


func load_from_save_dict(save_data: Dictionary) -> void:
	var ps_data: Variant = save_data.get("player_state", {})
	if ps_data is Dictionary:
		player_state.from_dict(ps_data as Dictionary)
	var flags_data: Variant = save_data.get("story_flags", {})
	if flags_data is Dictionary:
		for key_variant: Variant in (flags_data as Dictionary).keys():
			story_flags[key_variant] = (flags_data as Dictionary)[key_variant]
	sanctuary_placed_props.clear()
	var grid_data: Variant = save_data.get("sanctuary_grid", {})
	if grid_data is Dictionary:
		var tiles: Variant = (grid_data as Dictionary).get("placed_tiles", [])
		if tiles is Array:
			for entry: Variant in tiles as Array:
				if entry is Dictionary:
					sanctuary_placed_props.append((entry as Dictionary).duplicate(true))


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

	var flags_dict: Dictionary = data.get("story_flags", {}) as Dictionary
	for key_variant: Variant in story_flags.keys():
		flags_dict[key_variant] = story_flags[key_variant]
	data["story_flags"] = flags_dict

	var grid_dict: Dictionary = data.get("sanctuary_grid", {}) as Dictionary
	grid_dict["placed_tiles"] = sanctuary_placed_props.duplicate(true)
	data["sanctuary_grid"] = grid_dict
	return data


func reset_session() -> void:
	is_paused = false
	is_dialogue_open = false
	is_qa_open = false
	is_build_mode = false
	current_scene_path = ""
	player_state = PlayerStateScript.new()
	sanctuary_placed_props.clear()
	story_flags = {
		"prologue_completed": false,
		"portal_1_repaired": false,
		"boss_1_defeated": false,
		"valentine_letter_read": false,
		"east_wing_chest_opened": false
	}
