extends Control

@onready var _resume_btn: Button = $Center/Panel/VBox/ResumeButton
@onready var _save_btn: Button = $Center/Panel/VBox/SaveButton
@onready var _title_btn: Button = $Center/Panel/VBox/TitleButton
@onready var _quit_btn: Button = $Center/Panel/VBox/QuitButton
@onready var _master_slider: HSlider = $Center/Panel/VBox/AudioBox/MasterRow/MasterSlider
@onready var _music_slider: HSlider = $Center/Panel/VBox/AudioBox/MusicRow/MusicSlider
@onready var _sfx_slider: HSlider = $Center/Panel/VBox/AudioBox/SfxRow/SfxSlider


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	for btn: Button in [_resume_btn, _save_btn, _title_btn, _quit_btn]:
		btn.mouse_entered.connect(_on_button_hover)
	_resume_btn.pressed.connect(_on_resume_pressed)
	_save_btn.pressed.connect(_on_save_pressed)
	_title_btn.pressed.connect(_on_title_pressed)
	_quit_btn.pressed.connect(_on_quit_pressed)
	_master_slider.value_changed.connect(_on_master_changed)
	_music_slider.value_changed.connect(_on_music_changed)
	_sfx_slider.value_changed.connect(_on_sfx_changed)
	_sync_sliders()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("pause"):
		return
	if GameState.is_on_title:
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
		_sync_sliders()
	AudioManager.play_sfx(&"sfx_ui_confirm")


func _sync_sliders() -> void:
	_master_slider.set_value_no_signal(AudioManager.get_bus_volume_linear(AudioManager.BUS_MASTER))
	_music_slider.set_value_no_signal(AudioManager.get_bus_volume_linear(AudioManager.BUS_MUSIC))
	_sfx_slider.set_value_no_signal(AudioManager.get_bus_volume_linear(AudioManager.BUS_SFX))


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
