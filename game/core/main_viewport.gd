extends Control

const INITIAL_SCENE: String = "res://world/sanctuary/SanctuaryHub.tscn"

@onready var _world_root: Node = $PixelWorldContainer/PixelWorldViewport/WorldRoot
@onready var _fade_overlay: ColorRect = $HDInterfaceLayer/FadeOverlay


func _ready() -> void:
	SceneRouter.configure_containers(_world_root, _fade_overlay)
	GameState.load_from_save_dict(SaveManager.load_game())
	print("[BOOT] MainViewport Dual-Viewport listo")
	SceneRouter.change_scene(INITIAL_SCENE, 0.25)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_qa"):
		print("[QA] Señal F9 detectada")
		EventBus.qa_toggled.emit()
		get_viewport().set_input_as_handled()
