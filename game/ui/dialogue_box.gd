extends Control

@onready var _panel: PanelContainer = $BoxAnchor/Panel
@onready var _speaker_label: Label = $BoxAnchor/Panel/VBox/SpeakerLabel
@onready var _text_label: Label = $BoxAnchor/Panel/VBox/TextLabel
@onready var _toast_panel: PanelContainer = $ToastAnchor/ToastPanel
@onready var _toast_label: Label = $ToastAnchor/ToastPanel/ToastLabel

var _lines: Array[String] = []
var _line_index: int = 0
var _is_open: bool = false
var _toast_timer: float = 0.0


func _ready() -> void:
	_panel.visible = false
	_toast_panel.visible = false
	EventBus.dialogue_requested.connect(_on_dialogue_requested)
	EventBus.toast_requested.connect(_on_toast_requested)
	EventBus.close_overlays_requested.connect(_on_close_requested)


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_panel.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not _is_open or GameState.is_qa_open:
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		_advance()
		get_viewport().set_input_as_handled()


func _on_dialogue_requested(speaker: String, lines: Array[String]) -> void:
	if lines.is_empty():
		return
	_lines = lines.duplicate()
	_line_index = 0
	_is_open = true
	_speaker_label.text = _format_text(speaker)
	_text_label.text = _format_text(_lines[0])
	_panel.visible = true
	GameState.is_dialogue_open = true
	EventBus.dialogue_visibility_changed.emit(true)
	AudioManager.play_sfx(&"sfx_dialogue_blip")


func _advance() -> void:
	_line_index += 1
	if _line_index >= _lines.size():
		_close()
		return
	_text_label.text = _format_text(_lines[_line_index])
	AudioManager.play_sfx(&"sfx_dialogue_blip")


func _format_text(raw: String) -> String:
	return raw.replace("{drone_name}", GameState.drone_name)


func _close() -> void:
	_is_open = false
	_panel.visible = false
	GameState.is_dialogue_open = false
	EventBus.dialogue_visibility_changed.emit(false)


func _on_close_requested() -> void:
	if _is_open:
		_close()


func _on_toast_requested(message: String, duration: float) -> void:
	_toast_label.text = message
	_toast_panel.visible = true
	_toast_timer = maxf(0.5, duration)
