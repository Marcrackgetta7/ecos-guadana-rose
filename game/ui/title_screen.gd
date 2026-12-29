extends Control

const SANCTUARY_SCENE: String = "res://world/sanctuary/SanctuaryHub.tscn"
const KEYART_PATH: String = "res://assets/ui/title_keyart.webp"
const BREATHE_HALF_SEC: float = 7.0
const BREATHE_SCALE: float = 1.035

@onready var _key_art: TextureRect = $BgClip/KeyArt
@onready var _top_vignette: TextureRect = $TopVignette
@onready var _bottom_vignette: TextureRect = $BottomVignette
@onready var _continue_btn: Button = $DockAnchor/MenuDock/DockVBox/ButtonsRow/ContinueButton
@onready var _new_game_btn: Button = $DockAnchor/MenuDock/DockVBox/ButtonsRow/NewGameButton
@onready var _options_btn: Button = $DockAnchor/MenuDock/DockVBox/ButtonsRow/OptionsButton
@onready var _quit_btn: Button = $DockAnchor/MenuDock/DockVBox/ButtonsRow/QuitButton
@onready var _save_info_label: Label = $SaveInfoLabel

@onready var _options_modal: Control = $OptionsModal
@onready var _close_options_btn: Button = $OptionsModal/Center/Card/VBox/CloseOptionsButton
@onready var _master_slider: HSlider = $OptionsModal/Center/Card/VBox/MasterRow/MasterSlider
@onready var _music_slider: HSlider = $OptionsModal/Center/Card/VBox/MusicRow/MusicSlider
@onready var _sfx_slider: HSlider = $OptionsModal/Center/Card/VBox/SfxRow/SfxSlider
@onready var _difficulty_option: OptionButton = $OptionsModal/Center/Card/VBox/DifficultyRow/DifficultyOption
@onready var _difficulty_desc: Label = $OptionsModal/Center/Card/VBox/DifficultyDesc
@onready var _drone_input: LineEdit = $OptionsModal/Center/Card/VBox/DroneRow/DroneNameInput
@onready var _drone_confirm_btn: Button = $OptionsModal/Center/Card/VBox/DroneRow/DroneConfirmButton

var _dock_buttons: Array[Button] = []
var _breathe_tween: Tween = null


func _ready() -> void:
	_load_keyart()
	_setup_vignettes()
	_dock_buttons.assign([_continue_btn, _new_game_btn, _options_btn, _quit_btn])

	for btn: Button in [_continue_btn, _new_game_btn, _options_btn, _quit_btn, _drone_confirm_btn, _close_options_btn]:
		btn.mouse_entered.connect(_on_button_hover)
		btn.focus_entered.connect(_on_button_hover)

	_continue_btn.pressed.connect(_on_continue_pressed)
	_new_game_btn.pressed.connect(_on_new_game_pressed)
	_options_btn.pressed.connect(_on_options_pressed)
	_quit_btn.pressed.connect(_on_quit_pressed)
	_close_options_btn.pressed.connect(_on_close_options_pressed)

	_master_slider.value_changed.connect(_on_master_changed)
	_music_slider.value_changed.connect(_on_music_changed)
	_sfx_slider.value_changed.connect(_on_sfx_changed)
	_populate_difficulties()
	_difficulty_option.item_selected.connect(_on_difficulty_selected)
	_drone_confirm_btn.pressed.connect(_on_drone_name_confirmed)
	_drone_input.text_submitted.connect(_on_drone_name_submitted)

	_options_modal.visible = false
	EventBus.title_screen_requested.connect(show_title)
	show_title()


func _load_keyart() -> void:
	var tex: Texture2D = null
	if ResourceLoader.exists(KEYART_PATH):
		tex = ResourceLoader.load(KEYART_PATH) as Texture2D
	else:
		var abs_path: String = ProjectSettings.globalize_path(KEYART_PATH)
		if FileAccess.file_exists(abs_path):
			var img: Image = Image.load_from_file(abs_path)
			if img != null and not img.is_empty():
				tex = ImageTexture.create_from_image(img)
	if tex != null:
		_key_art.texture = tex
		_key_art.visible = true
	else:
		_key_art.visible = false


func _setup_vignettes() -> void:
	var top_grad: Gradient = Gradient.new()
	top_grad.colors = PackedColorArray([Color(0.0431373, 0.0431373, 0.0705882, 0.82), Color(0.0431373, 0.0431373, 0.0705882, 0.0)])
	var top_tex: GradientTexture2D = GradientTexture2D.new()
	top_tex.gradient = top_grad
	top_tex.fill_from = Vector2(0.5, 0.0)
	top_tex.fill_to = Vector2(0.5, 1.0)
	_top_vignette.texture = top_tex

	var bot_grad: Gradient = Gradient.new()
	bot_grad.colors = PackedColorArray([Color(0.0431373, 0.0431373, 0.0705882, 0.0), Color(0.0431373, 0.0431373, 0.0705882, 0.90)])
	var bot_tex: GradientTexture2D = GradientTexture2D.new()
	bot_tex.gradient = bot_grad
	bot_tex.fill_from = Vector2(0.5, 0.0)
	bot_tex.fill_to = Vector2(0.5, 1.0)
	_bottom_vignette.texture = bot_tex


func _start_breathing_zoom() -> void:
	if _breathe_tween != null and _breathe_tween.is_valid():
		_breathe_tween.kill()
	if not _key_art.visible:
		return
	_key_art.pivot_offset = _key_art.size * 0.5
	_key_art.scale = Vector2.ONE
	_breathe_tween = create_tween()
	_breathe_tween.set_loops()
	_breathe_tween.set_ease(Tween.EASE_IN_OUT)
	_breathe_tween.set_trans(Tween.TRANS_SINE)
	_breathe_tween.tween_property(_key_art, "scale", Vector2(BREATHE_SCALE, BREATHE_SCALE), BREATHE_HALF_SEC)
	_breathe_tween.tween_property(_key_art, "scale", Vector2.ONE, BREATHE_HALF_SEC)


func show_title() -> void:
	visible = true
	_options_modal.visible = false
	Engine.time_scale = 1.0
	GameState.is_on_title = true
	GameState.is_build_mode = false
	GameState.set_paused(false)
	get_tree().paused = false
	EventBus.build_mode_changed.emit(false)
	EventBus.hud_visibility_requested.emit(false)

	var has_save: bool = SaveManager.has_save()
	_continue_btn.disabled = not has_save
	_update_save_summary(has_save)
	_sync_options()
	call_deferred("_start_breathing_zoom")
	call_deferred("_focus_default_button")
	AudioManager.play_bgm(&"bgm_title_theme", 0.45, -4.0)


func _focus_default_button() -> void:
	if not visible or _options_modal.visible:
		return
	if not _continue_btn.disabled:
		_continue_btn.grab_focus()
	else:
		_new_game_btn.grab_focus()


func _update_save_summary(has_save: bool) -> void:
	if not has_save:
		_save_info_label.text = ""
		return
	var data: Dictionary = SaveManager.load_game()
	var diff_id: String = str(data.get("difficulty_id", GameState.difficulty_id))
	var drone: String = str(data.get("drone_name", GameState.drone_name))
	var diff_label: String = diff_id
	if GameState.DIFFICULTY_PROFILES.has(diff_id):
		var prof: Dictionary = GameState.DIFFICULTY_PROFILES[diff_id] as Dictionary
		diff_label = str(prof.get("label", diff_id))
	_save_info_label.text = "Dificultad: %s · Dron: %s" % [diff_label, drone]


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if _options_modal.visible:
		if event.is_action_pressed("pause"):
			_on_close_options_pressed()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("move_right"):
		_shift_dock_focus(1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("move_left"):
		_shift_dock_focus(-1)
		get_viewport().set_input_as_handled()


func _shift_dock_focus(step: int) -> void:
	if _dock_buttons.is_empty():
		return
	var current: Control = get_viewport().gui_get_focus_owner()
	var idx: int = -1
	for i: int in range(_dock_buttons.size()):
		if _dock_buttons[i] == current:
			idx = i
			break
	if idx == -1:
		idx = 0
	for _attempt: int in range(_dock_buttons.size()):
		idx = (idx + step + _dock_buttons.size()) % _dock_buttons.size()
		if not _dock_buttons[idx].disabled:
			_dock_buttons[idx].grab_focus()
			return


func _populate_difficulties() -> void:
	_difficulty_option.clear()
	for diff_id: String in GameState.DIFFICULTY_ORDER:
		var profile: Dictionary = GameState.DIFFICULTY_PROFILES[diff_id] as Dictionary
		_difficulty_option.add_item(str(profile.get("label", diff_id)))


func _sync_options() -> void:
	_master_slider.set_value_no_signal(AudioManager.get_bus_volume_linear(AudioManager.BUS_MASTER))
	_music_slider.set_value_no_signal(AudioManager.get_bus_volume_linear(AudioManager.BUS_MUSIC))
	_sfx_slider.set_value_no_signal(AudioManager.get_bus_volume_linear(AudioManager.BUS_SFX))
	var idx: int = GameState.DIFFICULTY_ORDER.find(GameState.difficulty_id)
	_difficulty_option.select(maxi(0, idx))
	_update_difficulty_desc()
	_drone_input.text = GameState.drone_name


func _update_difficulty_desc() -> void:
	var profile: Dictionary = GameState.get_difficulty_profile()
	_difficulty_desc.text = str(profile.get("description", ""))


func _on_options_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_confirm")
	_sync_options()
	_options_modal.visible = true
	_close_options_btn.grab_focus()


func _on_close_options_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_confirm")
	_options_modal.visible = false
	_update_save_summary(SaveManager.has_save())
	_options_btn.grab_focus()


func _on_difficulty_selected(index: int) -> void:
	if index < 0 or index >= GameState.DIFFICULTY_ORDER.size():
		return
	GameState.set_difficulty(GameState.DIFFICULTY_ORDER[index])
	_update_difficulty_desc()
	AudioManager.play_sfx(&"sfx_ui_confirm")
	if SaveManager.has_save():
		var data: Dictionary = SaveManager.load_game()
		data["difficulty_id"] = GameState.difficulty_id
		SaveManager.save_game(data)


func _on_drone_name_submitted(_new_text: String) -> void:
	_on_drone_name_confirmed()


func _on_drone_name_confirmed() -> void:
	GameState.set_drone_name(_drone_input.text)
	_drone_input.text = GameState.drone_name
	AudioManager.play_sfx(&"sfx_ui_confirm")
	if SaveManager.has_save():
		var data: Dictionary = SaveManager.load_game()
		data["drone_name"] = GameState.drone_name
		SaveManager.save_game(data)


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
	var chosen_diff: String = GameState.difficulty_id
	var chosen_drone: String = GameState.drone_name
	GameState.reset_session()
	var defaults: Dictionary = SaveManager.get_default_save()
	defaults["difficulty_id"] = chosen_diff
	defaults["drone_name"] = chosen_drone
	SaveManager.save_game(defaults)
	GameState.load_from_save_dict(defaults)
	_enter_sanctuary()


func _enter_sanctuary() -> void:
	if _breathe_tween != null and _breathe_tween.is_valid():
		_breathe_tween.kill()
		_breathe_tween = null
	get_viewport().gui_release_focus()
	visible = false
	GameState.is_on_title = false
	EventBus.hud_visibility_requested.emit(true)
	SceneRouter.change_scene(SANCTUARY_SCENE)


func _on_quit_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_confirm")
	get_tree().quit()
