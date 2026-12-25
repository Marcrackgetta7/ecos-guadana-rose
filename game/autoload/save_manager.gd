extends Node

const SCHEMA_VERSION: int = 1
const DEFAULT_SAVE_PATH: String = "user://save_v1.json"


func has_save(path: String = DEFAULT_SAVE_PATH) -> bool:
	return FileAccess.file_exists(path)


func save_data(_payload: Dictionary, _path: String = DEFAULT_SAVE_PATH) -> bool:
	return false


func load_data(_path: String = DEFAULT_SAVE_PATH) -> Dictionary:
	return {"schema_version": SCHEMA_VERSION}
