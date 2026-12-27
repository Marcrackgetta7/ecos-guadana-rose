extends Control

@onready var _world_container: SubViewportContainer = $PixelWorldContainer
@onready var _world_viewport: SubViewport = $PixelWorldContainer/PixelWorldViewport
@onready var _world_root: Node = $PixelWorldContainer/PixelWorldViewport/WorldRoot
@onready var _world_labels: Control = $HDInterfaceLayer/WorldLabelOverlay
@onready var _fade_overlay: ColorRect = $HDInterfaceLayer/FadeOverlay


func _ready() -> void:
	_world_labels.call("configure", _world_container, _world_viewport)
	SceneRouter.configure_containers(_world_root, _fade_overlay)
	GameState.load_from_save_dict(SaveManager.load_game())
	var slash_ok: bool = AudioManager.verify_sfx_loaded(&"sfx_melee_slash")
	print("[BOOT] MainViewport Dual-Viewport listo")
	print("[AUDIO] sfx_melee_slash loaded=%s" % str(slash_ok))
	SupabaseClient.call_deferred("fetch_feature_flags")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_qa") and not GameState.is_on_title:
		print("[QA] Señal F9 detectada")
		EventBus.qa_toggled.emit()
		get_viewport().set_input_as_handled()
