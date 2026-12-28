extends Node

const PlayerStateScript = preload("res://entities/player/player_state.gd")
const APP_VERSION: String = "0.1.0"
const DEFAULT_DIFFICULTY_ID: String = "normal"
const DEFAULT_DRONE_NAME: String = "Mini-Marce"
const MAX_DRONE_NAME_LENGTH: int = 18
const DIFFICULTY_ORDER: Array[String] = ["story", "normal", "cuphead"]
const DIFFICULTY_PROFILES: Dictionary = {
	"story": {
		"label": "Historia · Fácil",
		"description": "Enemigos más lentos y escudo extra para priorizar la historia.",
		"enemy_hp_mult": 0.70,
		"damage_taken_mult": 0.55,
		"enemy_speed_mult": 0.85,
		"enemy_cooldown_mult": 1.30,
		"ki_regen_mult": 1.35,
		"iframes_mult": 1.25,
		"projectile_speed_mult": 0.85,
		"telegraph_mult": 1.25,
		"enemy_knockback_mult": 1.15
	},
	"normal": {
		"label": "Estándar",
		"description": "Desafío equilibrado con el ritmo original de combate.",
		"enemy_hp_mult": 1.00,
		"damage_taken_mult": 1.00,
		"enemy_speed_mult": 1.00,
		"enemy_cooldown_mult": 1.00,
		"ki_regen_mult": 1.00,
		"iframes_mult": 1.00,
		"projectile_speed_mult": 1.00,
		"telegraph_mult": 1.00,
		"enemy_knockback_mult": 0.90
	},
	"cuphead": {
		"label": "Experto · Cuphead",
		"description": "Desafío exigente, reflejos rápidos y gestión activa de Ki.",
		"enemy_hp_mult": 1.45,
		"damage_taken_mult": 1.95,
		"enemy_speed_mult": 1.35,
		"enemy_cooldown_mult": 0.58,
		"ki_regen_mult": 0.30,
		"iframes_mult": 0.62,
		"projectile_speed_mult": 1.35,
		"telegraph_mult": 0.68,
		"enemy_knockback_mult": 0.40
	}
}

var is_paused: bool = false
var is_dialogue_open: bool = false
var is_cutscene_open: bool = false
var is_valentine_open: bool = false
var is_qa_open: bool = false
var is_on_title: bool = true
var is_build_mode: bool = false
var current_profile_id: String = "san_betatester_01"
var current_scene_path: String = ""
var current_rift_seed: String = ""
var difficulty_id: String = DEFAULT_DIFFICULTY_ID
var drone_name: String = DEFAULT_DRONE_NAME
var player_state: PlayerStateScript = PlayerStateScript.new()
var sanctuary_placed_props: Array[Dictionary] = []
var sanctuary_debris_cleared: Array[String] = []
var story_flags: Dictionary = {
	"prologue_completed": false,
	"marce_kidnapped": false,
	"drone_wakeup_seen": false,
	"portal_1_repaired": false,
	"rift_1_intro_seen": false,
	"boss_1_intro_seen": false,
	"boss_1_victory_seen": false,
	"boss_1_defeated": false,
	"valentine_letter_read": false,
	"east_wing_chest_opened": false,
	"crimson_flower_unlocked": false
}
var feature_flags: Dictionary = {}
var last_telemetry_status: String = "pendiente"
var _hitstop_gen: int = 0


func trigger_hitstop(duration: float = 0.04, scale_value: float = 0.08) -> void:
	_hitstop_gen += 1
	var my_gen: int = _hitstop_gen
	Engine.time_scale = clampf(scale_value, 0.01, 1.0)
	var timer: SceneTreeTimer = get_tree().create_timer(maxf(0.01, duration), true, false, true)
	timer.timeout.connect(_end_hitstop.bind(my_gen))


func _end_hitstop(gen: int) -> void:
	if gen == _hitstop_gen:
		Engine.time_scale = 1.0


func clear_transient_ui_state() -> void:
	Engine.time_scale = 1.0
	is_paused = false
	is_dialogue_open = false
	is_cutscene_open = false
	is_valentine_open = false
	is_qa_open = false
	is_build_mode = false
	EventBus.game_paused.emit(false)
	EventBus.build_mode_changed.emit(false)
	EventBus.close_overlays_requested.emit()


func set_paused(paused: bool) -> void:
	is_paused = paused
	EventBus.game_paused.emit(is_paused)


func is_gameplay_blocked() -> bool:
	return is_paused or is_dialogue_open or is_cutscene_open or is_valentine_open or is_qa_open or is_on_title


func set_difficulty(id: String) -> void:
	var target_id: String = id if DIFFICULTY_PROFILES.has(id) else DEFAULT_DIFFICULTY_ID
	if difficulty_id == target_id:
		return
	difficulty_id = target_id
	EventBus.difficulty_changed.emit(difficulty_id)


func get_difficulty_profile() -> Dictionary:
	if DIFFICULTY_PROFILES.has(difficulty_id):
		return DIFFICULTY_PROFILES[difficulty_id] as Dictionary
	return DIFFICULTY_PROFILES[DEFAULT_DIFFICULTY_ID] as Dictionary


func set_drone_name(raw_name: String) -> void:
	var cleaned: String = raw_name.strip_edges().left(MAX_DRONE_NAME_LENGTH)
	if cleaned.is_empty():
		cleaned = DEFAULT_DRONE_NAME
	if drone_name == cleaned:
		return
	drone_name = cleaned
	EventBus.drone_name_changed.emit(drone_name)


func generate_new_rift_seed() -> String:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()
	current_rift_seed = "R1-%04d" % rng.randi_range(1000, 9999)
	return current_rift_seed


func ensure_rift_seed() -> String:
	if current_rift_seed.is_empty():
		return generate_new_rift_seed()
	return current_rift_seed


func set_story_flag(flag_key: String, value: bool) -> void:
	story_flags[flag_key] = value
	EventBus.story_flag_changed.emit(flag_key, value)


func is_boss_1_defeated() -> bool:
	return bool(story_flags.get("boss_1_defeated", false))


func set_boss_1_defeated(defeated: bool) -> void:
	set_story_flag("boss_1_defeated", defeated)


func load_from_save_dict(save_data: Dictionary) -> void:
	var saved_diff: String = str(save_data.get("difficulty_id", DEFAULT_DIFFICULTY_ID))
	difficulty_id = saved_diff if DIFFICULTY_PROFILES.has(saved_diff) else DEFAULT_DIFFICULTY_ID
	EventBus.difficulty_changed.emit(difficulty_id)

	var raw_drone: String = str(save_data.get("drone_name", DEFAULT_DRONE_NAME)).strip_edges().left(MAX_DRONE_NAME_LENGTH)
	drone_name = raw_drone if not raw_drone.is_empty() else DEFAULT_DRONE_NAME
	EventBus.drone_name_changed.emit(drone_name)

	var ps_data: Variant = save_data.get("player_state", {})
	if ps_data is Dictionary:
		player_state.from_dict(ps_data as Dictionary)
	var flags_data: Variant = save_data.get("story_flags", {})
	if flags_data is Dictionary:
		for key_variant: Variant in (flags_data as Dictionary).keys():
			story_flags[key_variant] = bool((flags_data as Dictionary)[key_variant])
	if bool(story_flags.get("portal_1_repaired", false)) or bool(story_flags.get("boss_1_defeated", false)):
		story_flags["marce_kidnapped"] = true
		story_flags["prologue_completed"] = true
	if bool(story_flags.get("east_wing_chest_opened", false)) or bool(story_flags.get("boss_1_defeated", false)):
		story_flags["crimson_flower_unlocked"] = true
	sanctuary_placed_props.clear()
	sanctuary_debris_cleared.clear()
	var grid_data: Variant = save_data.get("sanctuary_grid", {})
	if grid_data is Dictionary:
		var tiles: Variant = (grid_data as Dictionary).get("placed_tiles", [])
		if tiles is Array:
			for entry: Variant in tiles as Array:
				if entry is Dictionary:
					sanctuary_placed_props.append((entry as Dictionary).duplicate(true))
		var cleared: Variant = (grid_data as Dictionary).get("debris_cleared", [])
		if cleared is Array:
			for debris_id: Variant in cleared as Array:
				var sid: String = str(debris_id)
				if not sanctuary_debris_cleared.has(sid):
					sanctuary_debris_cleared.append(sid)


func build_save_dict() -> Dictionary:
	var data: Dictionary = SaveManager.load_game()
	data["difficulty_id"] = difficulty_id
	data["drone_name"] = drone_name
	var ps_dict: Dictionary = data.get("player_state", {}) as Dictionary
	ps_dict["max_hp"] = player_state.max_hp
	ps_dict["current_hp"] = player_state.hp
	ps_dict["max_ki"] = int(round(player_state.max_ki))
	ps_dict["current_ki"] = int(round(player_state.ki))
	ps_dict["fragments"] = player_state.fragments
	ps_dict["has_dash_exec"] = true
	ps_dict["has_dash_overclock"] = player_state.has_dash_overclock
	ps_dict["dragon_balls"] = player_state.dragon_balls.duplicate()
	var skills: Array = []
	var existing_skills: Variant = ps_dict.get("unlocked_skills", [])
	if existing_skills is Array:
		skills = (existing_skills as Array).duplicate()
	if not skills.has("dash.exec"):
		skills.append("dash.exec")
	if player_state.has_dash_overclock and not skills.has("overclock.sys"):
		skills.append("overclock.sys")
	elif not player_state.has_dash_overclock and skills.has("overclock.sys"):
		skills.erase("overclock.sys")
	ps_dict["unlocked_skills"] = skills
	data["player_state"] = ps_dict

	var flags_dict: Dictionary = data.get("story_flags", {}) as Dictionary
	for key_variant: Variant in story_flags.keys():
		flags_dict[key_variant] = story_flags[key_variant]
	data["story_flags"] = flags_dict

	var grid_dict: Dictionary = data.get("sanctuary_grid", {}) as Dictionary
	grid_dict["placed_tiles"] = sanctuary_placed_props.duplicate(true)
	grid_dict["debris_cleared"] = sanctuary_debris_cleared.duplicate()
	data["sanctuary_grid"] = grid_dict
	return data


func reset_session() -> void:
	is_paused = false
	is_dialogue_open = false
	is_cutscene_open = false
	is_valentine_open = false
	is_qa_open = false
	is_build_mode = false
	current_scene_path = ""
	current_rift_seed = ""
	player_state = PlayerStateScript.new()
	sanctuary_placed_props.clear()
	sanctuary_debris_cleared.clear()
	story_flags = {
		"prologue_completed": false,
		"marce_kidnapped": false,
		"drone_wakeup_seen": false,
		"portal_1_repaired": false,
		"rift_1_intro_seen": false,
		"boss_1_intro_seen": false,
		"boss_1_victory_seen": false,
		"boss_1_defeated": false,
		"valentine_letter_read": false,
		"east_wing_chest_opened": false,
		"crimson_flower_unlocked": false
	}
