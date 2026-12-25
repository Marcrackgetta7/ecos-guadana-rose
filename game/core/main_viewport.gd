extends Control


func _ready() -> void:
	print("[BOOT] MainViewport Dual-Viewport listo")


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_qa"):
		print("[QA] Señal F9 detectada")
		EventBus.qa_toggled.emit()
		get_viewport().set_input_as_handled()
