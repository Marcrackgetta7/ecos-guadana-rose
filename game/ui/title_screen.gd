extends Control

const SANCTUARY_SCENE: String = "res://world/sanctuary/SanctuaryHub.tscn"

@onready var _continue_btn: Button = $Center/Panel/VBox/ContinueButton
@onready var _new_game_btn: Button = $Center/Panel/VBox/NewGameButton
@onready var _quit_btn: Button = $Center/Panel/VBox/QuitButton


func _ready() -> void:
	_continue_btn.mouse_entered.connect(_on_button_hover)
	_new_game_btn.mouse_entered.connect(_on_button_hover)
	_quit_btn.mouse_entered.connect(_on_button_hover)
	_continue_btn.pressed.connect(_on_continue_pressed)
	_new_game_btn.pressed.connect(_on_new_game_pressed)
	_quit_btn.pressed.connect(_on_quit_pressed)
	EventBus.title_screen_requested.connect(show_title)
	show_title()


func show_title() -> void:
	visible = true
	GameState.is_on_title = true
	GameState.is_build_mode = false
	GameState.set_paused(false)
	get_tree().paused = false
	EventBus.build_mode_changed.emit(false)
	EventBus.hud_visibility_requested.emit(false)
	_continue_btn.disabled = not SaveManager.has_save()
	AudioManager.play_bgm(&"bgm_title_theme")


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
