extends Control

const SANCTUARY_SCENE: String = "res://world/sanctuary/SanctuaryHub.tscn"

@onready var _continue_btn: Button = $Center/Panel/VBox/ContinueButton
@onready var _new_game_btn: Button = $Center/Panel/VBox/NewGameButton
@onready var _options_btn: Button = $Center/Panel/VBox/OptionsButton
@onready var _quit_btn: Button = $Center/Panel/VBox/QuitButton
@onready var _options_panel: VBoxContainer = $Center/Panel/VBox/OptionsPanel
@onready var _master_slider: HSlider = $Center/Panel/VBox/OptionsPanel/MasterRow/MasterSlider
@onready var _music_slider: HSlider = $Center/Panel/VBox/OptionsPanel/MusicRow/MusicSlider
@onready var _sfx_slider: HSlider = $Center/Panel/VBox/OptionsPanel/SfxRow/SfxSlider


func _ready() -> void:
	for btn: Button in [_continue_btn, _new_game_btn, _options_btn, _quit_btn]:
		btn.mouse_entered.connect(_on_button_hover)
	_continue_btn.pressed.connect(_on_continue_pressed)
	_new_game_btn.pressed.connect(_on_new_game_pressed)
	_options_btn.pressed.connect(_on_options_pressed)
	_quit_btn.pressed.connect(_on_quit_pressed)
	_master_slider.value_changed.connect(_on_master_changed)
	_music_slider.value_changed.connect(_on_music_changed)
	_sfx_slider.value_changed.connect(_on_sfx_changed)
	_options_panel.visible = false
	EventBus.title_screen_requested.connect(show_title)
	show_title()


func show_title() -> void:
	visible = true
	_options_panel.visible = false
	Engine.time_scale = 1.0
	GameState.is_on_title = true
	GameState.is_build_mode = false
	GameState.set_paused(false)
	get_tree().paused = false
	EventBus.build_mode_changed.emit(false)
	EventBus.hud_visibility_requested.emit(false)
	_continue_btn.disabled = not SaveManager.has_save()
	_sync_sliders()
	AudioManager.play_bgm(&"bgm_title_theme")


func _sync_sliders() -> void:
	_master_slider.set_value_no_signal(AudioManager.get_bus_volume_linear(AudioManager.BUS_MASTER))
	_music_slider.set_value_no_signal(AudioManager.get_bus_volume_linear(AudioManager.BUS_MUSIC))
	_sfx_slider.set_value_no_signal(AudioManager.get_bus_volume_linear(AudioManager.BUS_SFX))


func _on_options_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_confirm")
	_options_panel.visible = not _options_panel.visible
	if _options_panel.visible:
		_sync_sliders()


func _on_master_changed(val: float) -> void:
	AudioManager.set_bus_volume_linear(AudioManager.BUS_MASTER, val)


func _on_music_changed(val: float) -> void:
	AudioManager.set_bus_volume_linear(AudioManager.BUS_MUSIC, val)


func _on_sfx_changed(val: float) -> void:
	AudioManager.set_bus_volume_linear(AudioManager.BUS_SFX, val)


func _on_button_hover() -> void:
	AudioManager.play_sfx(&"sfx_ui_hover")


func _on_continue_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_confirm")
	GameState.load_from_save_dict(SaveManager.load_game())
	_enter_sanctuary()


func _on_new_game_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_confirm")
	GameState.reset_session()
	var defaults: Dictionary = SaveManager.get_default_save()
	SaveManager.save_game(defaults)
	GameState.load_from_save_dict(defaults)
	_enter_sanctuary()


func _enter_sanctuary() -> void:
	visible = false
	GameState.is_on_title = false
	EventBus.hud_visibility_requested.emit(true)
	SceneRouter.change_scene(SANCTUARY_SCENE)


func _on_quit_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_confirm")
	get_tree().quit()
