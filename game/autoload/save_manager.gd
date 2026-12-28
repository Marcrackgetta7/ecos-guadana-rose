extends Node

const SCHEMA_VERSION: int = 1
const APP_VERSION: String = "0.1.0"
const DEFAULT_SAVE_PATH: String = "user://save_v1.json"
const DEFAULT_PROFILE_ID: String = "san_betatester_01"


func get_default_save() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"app_version": APP_VERSION,
		"profile_id": DEFAULT_PROFILE_ID,
		"updated_at": "",
		"difficulty_id": "normal",
		"drone_name": "Mini-Marce",
		"player_state": {
			"max_hp": 100,
			"current_hp": 100,
			"max_ki": 100,
			"current_ki": 100,
			"has_dash_exec": true,
			"has_dash_overclock": false,
			"materials": {
				"obsidian_scrap": 0,
				"ether_circuits": 0,
				"ki_crystals": 0
			},
			"unlocked_skills": ["dash.exec"],
			"dragon_balls": []
		},
		"story_flags": {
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
		},
		"sanctuary_grid": {
			"debris_cleared": [],
			"placed_tiles": []
		},
		"stats": {
			"playtime_seconds": 0,
			"rifts_completed": 0,
			"blocks_placed": 0,
			"deaths_boss_1": 0
		}
	}


func has_save(path: String = DEFAULT_SAVE_PATH) -> bool:
	return FileAccess.file_exists(path)


func save_game(data: Dictionary, path: String = DEFAULT_SAVE_PATH) -> bool:
	var merged: Dictionary = _merge_with_defaults(data)
	merged["schema_version"] = SCHEMA_VERSION
	merged["app_version"] = APP_VERSION
	merged["updated_at"] = Time.get_datetime_string_from_system(true, false) + "Z"

	var json_text: String = JSON.stringify(merged, "\t")
	var tmp_path: String = path + ".tmp"
	var file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		push_warning("[SaveManager] No se pudo abrir archivo temporal: %s" % tmp_path)
		EventBus.save_completed.emit(false)
		return false

	file.store_string(json_text)
	file.flush()
	file.close()

	var tmp_abs: String = ProjectSettings.globalize_path(tmp_path)
	var target_abs: String = ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path):
		var rm_err: Error = DirAccess.remove_absolute(target_abs)
		if rm_err != OK:
			push_warning("[SaveManager] No se pudo reemplazar guardado previo: %s" % str(rm_err))
			DirAccess.remove_absolute(tmp_abs)
			EventBus.save_completed.emit(false)
			return false

	var rename_err: Error = DirAccess.rename_absolute(tmp_abs, target_abs)
	var success: bool = rename_err == OK
	if not success:
		push_warning("[SaveManager] Fallo al renombrar guardado temporal: %s" % str(rename_err))
		DirAccess.remove_absolute(tmp_abs)

	EventBus.save_completed.emit(success)

	if success and path == DEFAULT_SAVE_PATH:
		_trigger_cloud_sync_async(merged)

	return success


func load_game(path: String = DEFAULT_SAVE_PATH) -> Dictionary:
	if not has_save(path):
		return get_default_save()

	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return get_default_save()

	var content: String = file.get_as_text()
	file.close()

	var json: JSON = JSON.new()
	var parse_err: Error = json.parse(content)
	if parse_err != OK or not (json.data is Dictionary):
		push_warning("[SaveManager] Guardado invalido en %s, usando defaults" % path)
		return get_default_save()

	var loaded: Dictionary = _merge_with_defaults(json.data as Dictionary)
	loaded["schema_version"] = int(loaded.get("schema_version", SCHEMA_VERSION))
	return loaded


func _merge_with_defaults(source: Dictionary) -> Dictionary:
	var base: Dictionary = get_default_save()
	_deep_merge(base, source)
	return base


func _deep_merge(target: Dictionary, source: Dictionary) -> void:
	for key_variant: Variant in source.keys():
		var incoming: Variant = source[key_variant]
		if target.has(key_variant) and target[key_variant] is Dictionary and incoming is Dictionary:
			_deep_merge(target[key_variant] as Dictionary, incoming as Dictionary)
		else:
			target[key_variant] = incoming


func _trigger_cloud_sync_async(payload: Dictionary) -> void:
	if SupabaseClient == null or not SupabaseClient.is_configured():
		return
	SupabaseClient.call_deferred("sync_save", payload)
