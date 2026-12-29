extends Control

const TEXTS_PATH: String = "res://data/valentine/valentine_texts.json"

@onready var _terminal_view: VBoxContainer = $Center/Card/TerminalView
@onready var _status_line: Label = $Center/Card/TerminalView/StatusLine
@onready var _save_btn: Button = $Center/Card/TerminalView/SaveBtn
@onready var _main_exe_btn: Button = $Center/Card/TerminalView/MainExeBtn
@onready var _east_note_btn: Button = $Center/Card/TerminalView/EastNoteBtn
@onready var _feedback_label: Label = $Center/Card/TerminalView/FeedbackLabel
@onready var _close_terminal_btn: Button = $Center/Card/TerminalView/CloseTerminalBtn

@onready var _letter_view: VBoxContainer = $Center/Card/LetterView
@onready var _letter_title: Label = $Center/Card/LetterView/LetterTitle
@onready var _letter_subtitle: Label = $Center/Card/LetterView/LetterSubtitle
@onready var _letter_body: Label = $Center/Card/LetterView/BodyScroll/LetterBody
@onready var _letter_signature: Label = $Center/Card/LetterView/LetterSignature
@onready var _close_letter_btn: Button = $Center/Card/LetterView/CloseLetterBtn

var _texts: Dictionary = {}
var _mode: String = ""
var _return_to_terminal: bool = false


func _ready() -> void:
	visible = false
	_load_texts()
	for btn: Button in [_save_btn, _main_exe_btn, _east_note_btn, _close_terminal_btn, _close_letter_btn]:
		btn.mouse_entered.connect(_on_button_hover)
		btn.focus_entered.connect(_on_button_hover)
	_save_btn.pressed.connect(_on_save_pressed)
	_main_exe_btn.pressed.connect(_on_main_exe_pressed)
	_east_note_btn.pressed.connect(_on_east_note_pressed)
	_close_terminal_btn.pressed.connect(_close_with_sfx)
	_close_letter_btn.pressed.connect(_on_letter_close_pressed)
	EventBus.valentine_overlay_requested.connect(_on_requested)
	EventBus.close_overlays_requested.connect(_on_close_all)


func _on_button_hover() -> void:
	AudioManager.play_sfx(&"sfx_ui_hover")


func _close_with_sfx() -> void:
	AudioManager.play_sfx(&"sfx_ui_confirm")
	_close()


func _load_texts() -> void:
	_texts.clear()
	if not FileAccess.file_exists(TEXTS_PATH):
		return
	var file: FileAccess = FileAccess.open(TEXTS_PATH, FileAccess.READ)
	if file == null:
		return
	var json: JSON = JSON.new()
	if json.parse(file.get_as_text()) == OK and json.data is Dictionary:
		_texts = json.data as Dictionary
	file.close()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("pause"):
		if _letter_view.visible and _return_to_terminal:
			_show_terminal()
		else:
			_close()
		get_viewport().set_input_as_handled()


func _on_requested(mode: String) -> void:
	_load_texts()
	_mode = mode
	visible = true
	GameState.is_valentine_open = true
	_return_to_terminal = false
	if mode == "terminal":
		_show_terminal()
	elif mode == "main_letter":
		_show_letter("main_letter")
	elif mode == "east_wing_note":
		_show_letter("east_wing_note")
	else:
		_show_terminal()


func _show_terminal() -> void:
	_mode = "terminal"
	_terminal_view.visible = true
	_letter_view.visible = false
	_feedback_label.text = ""
	var balls: int = GameState.player_state.dragon_balls.size()
	_status_line.text = "Esferas: %d/7 · Dificultad: %s · Dron: %s" % [balls, GameState.difficulty_id, GameState.drone_name]
	var east_open: bool = bool(GameState.story_flags.get("east_wing_chest_opened", false))
	_east_note_btn.disabled = not east_open
	_east_note_btn.text = "Nota del Ala Este" if east_open else "Nota del Ala Este (Explora más allá del río al Este)"


func _show_letter(key: String) -> void:
	_mode = key
	_terminal_view.visible = false
	_letter_view.visible = true
	var entry_var: Variant = _texts.get(key, {})
	var entry: Dictionary = (entry_var as Dictionary) if entry_var is Dictionary else {}
	_letter_title.text = _fmt(str(entry.get("title", key)))
	_letter_subtitle.text = _fmt(str(entry.get("subtitle", "")))
	_letter_body.text = _fmt(str(entry.get("body", "")))
	_letter_signature.text = _fmt(str(entry.get("signature", "")))


func _on_save_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_confirm")
	var ok: bool = SaveManager.save_game(GameState.build_save_dict())
	_feedback_label.add_theme_color_override("font_color", Color(0.0, 0.898, 1.0, 1.0) if ok else Color(1.0, 0.165, 0.522, 1.0))
	_feedback_label.text = "Partida guardada y sincronizada." if ok else "Error al guardar partida."


func _on_main_exe_pressed() -> void:
	var unlocked: bool = bool(GameState.story_flags.get("boss_1_defeated", false)) or bool(GameState.story_flags.get("valentine_letter_read", false))
	if unlocked:
		var first_read: bool = not bool(GameState.story_flags.get("valentine_letter_read", false))
		GameState.set_story_flag("valentine_letter_read", true)
		GameState.set_story_flag("crimson_flower_unlocked", true)
		if first_read:
			AudioManager.play_sfx(&"sfx_unlock_major")
			SaveManager.save_game(GameState.build_save_dict())
		else:
			AudioManager.play_sfx(&"sfx_ui_confirm")
		_return_to_terminal = true
		_show_letter("main_letter")
	else:
		AudioManager.play_sfx(&"sfx_ui_hover")
		_feedback_label.add_theme_color_override("font_color", Color(1.0, 0.165, 0.522, 1.0))
		_feedback_label.text = _fmt(str(_texts.get("corrupted_preview", "Archivo fragmentado.")))


func _on_east_note_pressed() -> void:
	if not bool(GameState.story_flags.get("east_wing_chest_opened", false)):
		return
	AudioManager.play_sfx(&"sfx_ui_confirm")
	_return_to_terminal = true
	_show_letter("east_wing_note")


func _on_letter_close_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_confirm")
	if _return_to_terminal:
		_return_to_terminal = false
		_show_terminal()
	else:
		_close()


func _close() -> void:
	var closed_mode: String = _mode
	_mode = ""
	_return_to_terminal = false
	visible = false
	GameState.is_valentine_open = false
	get_viewport().gui_release_focus()
	if not closed_mode.is_empty():
		EventBus.valentine_overlay_closed.emit(closed_mode)


func _on_close_all() -> void:
	if visible:
		_close()


func _fmt(raw: String) -> String:
	return raw.replace("{drone_name}", GameState.drone_name)
