extends Control

@onready var _resume_btn: Button = $Center/Panel/VBox/ResumeButton
@onready var _save_btn: Button = $Center/Panel/VBox/SaveButton
@onready var _title_btn: Button = $Center/Panel/VBox/TitleButton
@onready var _quit_btn: Button = $Center/Panel/VBox/QuitButton
@onready var _master_slider: HSlider = $Center/Panel/VBox/AudioBox/MasterRow/MasterSlider
@onready var _music_slider: HSlider = $Center/Panel/VBox/AudioBox/MusicRow/MusicSlider
@onready var _sfx_slider: HSlider = $Center/Panel/VBox/AudioBox/SfxRow/SfxSlider
@onready var _difficulty_option: OptionButton = $Center/Panel/VBox/SettingsBox/DifficultyRow/DifficultyOption
@onready var _drone_input: LineEdit = $Center/Panel/VBox/SettingsBox/DroneRow/DroneNameInput
@onready var _drone_confirm_btn: Button = $Center/Panel/VBox/SettingsBox/DroneRow/DroneConfirmButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	for btn: Button in [_resume_btn, _save_btn, _title_btn, _quit_btn, _drone_confirm_btn]:
		btn.mouse_entered.connect(_on_button_hover)
		btn.focus_entered.connect(_on_button_hover)
	_resume_btn.pressed.connect(_on_resume_pressed)
	_save_btn.pressed.connect(_on_save_pressed)
	_title_btn.pressed.connect(_on_title_pressed)
	_quit_btn.pressed.connect(_on_quit_pressed)
	_master_slider.value_changed.connect(_on_master_changed)
	_music_slider.value_changed.connect(_on_music_changed)
	_sfx_slider.value_changed.connect(_on_sfx_changed)
	_populate_difficulties()
	_difficulty_option.item_selected.connect(_on_difficulty_selected)
	_drone_confirm_btn.pressed.connect(_on_drone_name_confirmed)
	_drone_input.text_submitted.connect(_on_drone_name_submitted)
	_sync_controls()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("pause"):
		return
	if GameState.is_on_title or GameState.is_cutscene_open or GameState.is_valentine_open or GameState.is_build_mode:
		return
	if GameState.is_qa_open or GameState.is_dialogue_open:
		EventBus.close_overlays_requested.emit()
		get_viewport().set_input_as_handled()
		return
	_toggle_pause()
	get_viewport().set_input_as_handled()


func _toggle_pause() -> void:
	var next_paused: bool = not get_tree().paused
	get_tree().paused = next_paused
	visible = next_paused
	GameState.set_paused(next_paused)
	if next_paused:
		_sync_controls()
	else:
		get_viewport().gui_release_focus()
	AudioManager.play_sfx(&"sfx_ui_confirm")


func _populate_difficulties() -> void:
	_difficulty_option.clear()
	for diff_id: String in GameState.DIFFICULTY_ORDER:
		var profile: Dictionary = GameState.DIFFICULTY_PROFILES[diff_id] as Dictionary
		_difficulty_option.add_item(str(profile.get("label", diff_id)))


func _sync_controls() -> void:
	_master_slider.set_value_no_signal(AudioManager.get_bus_volume_linear(AudioManager.BUS_MASTER))
	_music_slider.set_value_no_signal(AudioManager.get_bus_volume_linear(AudioManager.BUS_MUSIC))
	_sfx_slider.set_value_no_signal(AudioManager.get_bus_volume_linear(AudioManager.BUS_SFX))
	var idx: int = GameState.DIFFICULTY_ORDER.find(GameState.difficulty_id)
	_difficulty_option.select(maxi(0, idx))
	_drone_input.text = GameState.drone_name


func _on_difficulty_selected(index: int) -> void:
	if index < 0 or index >= GameState.DIFFICULTY_ORDER.size():
		return
	GameState.set_difficulty(GameState.DIFFICULTY_ORDER[index])
	SaveManager.save_game(GameState.build_save_dict())
	AudioManager.play_sfx(&"sfx_ui_confirm")


func _on_drone_name_submitted(_new_text: String) -> void:
	_on_drone_name_confirmed()


func _on_drone_name_confirmed() -> void:
	GameState.set_drone_name(_drone_input.text)
	_drone_input.text = GameState.drone_name
	SaveManager.save_game(GameState.build_save_dict())
	AudioManager.play_sfx(&"sfx_ui_confirm")


func _on_master_changed(val: float) -> void:
	AudioManager.set_bus_volume_linear(AudioManager.BUS_MASTER, val)


func _on_music_changed(val: float) -> void:
	AudioManager.set_bus_volume_linear(AudioManager.BUS_MUSIC, val)


func _on_sfx_changed(val: float) -> void:
	AudioManager.set_bus_volume_linear(AudioManager.BUS_SFX, val)


func _on_button_hover() -> void:
	AudioManager.play_sfx(&"sfx_ui_hover")


func _on_resume_pressed() -> void:
	_toggle_pause()


func _on_save_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_confirm")
	if SaveManager.save_game(GameState.build_save_dict()):
		EventBus.toast_requested.emit("Partida guardada", 2.0)


func _on_title_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_confirm")
	Engine.time_scale = 1.0
	get_tree().paused = false
	visible = false
	GameState.set_paused(false)
	EventBus.title_screen_requested.emit()


func _on_quit_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_confirm")
	get_tree().quit()
