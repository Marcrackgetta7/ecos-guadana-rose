extends Control

const TEST_SAVE_PATH: String = "user://_sprint_1_1_test_save.json"

@onready var _world_root: Node = $PixelWorldContainer/PixelWorldViewport/WorldRoot
@onready var _fade_overlay: ColorRect = $HDInterfaceLayer/FadeOverlay


func _ready() -> void:
	SceneRouter.configure_containers(_world_root, _fade_overlay)
	print("[BOOT] MainViewport Dual-Viewport listo")
	_validate_core_systems()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_qa"):
		print("[QA] Señal F9 detectada")
		EventBus.qa_toggled.emit()
		get_viewport().set_input_as_handled()


func _validate_core_systems() -> void:
	var sanctuary_count: int = AudioManager.get_sanctuary_track_count()
	var sfx_count: int = AudioManager.get_sfx_count()
	var bgm_count: int = AudioManager.get_bgm_count()
	var audio_ok: bool = sanctuary_count == 10

	var payload: Dictionary = SaveManager.get_default_save()
	var saved: bool = SaveManager.save_game(payload, TEST_SAVE_PATH)
	var loaded: Dictionary = SaveManager.load_game(TEST_SAVE_PATH)
	var save_ok: bool = saved and int(loaded.get("schema_version", 0)) == SaveManager.SCHEMA_VERSION

	if FileAccess.file_exists(TEST_SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE_PATH))

	if audio_ok and save_ok:
		print("[SPRINT-1.1] Core systems OK (sfx=%d, bgm=%d, sanctuary=%d)" % [sfx_count, bgm_count, sanctuary_count])
	else:
		push_warning("[SPRINT-1.1] Validation issue (audio_ok=%s sanctuary=%d, save_ok=%s)" % [str(audio_ok), sanctuary_count, str(save_ok)])
