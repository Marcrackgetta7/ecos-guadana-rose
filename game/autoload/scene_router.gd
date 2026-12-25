extends Node

var current_scene_path: String = ""


func go_to_scene(scene_path: String) -> Error:
	if not ResourceLoader.exists(scene_path):
		return ERR_FILE_NOT_FOUND

	var err: Error = get_tree().change_scene_to_file(scene_path)
	if err == OK:
		current_scene_path = scene_path
		GameState.current_scene_path = scene_path
		EventBus.scene_changed.emit(scene_path)
	return err
