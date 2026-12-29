extends Control

const CUTSCENE_DIR: String = "res://data/cutscenes/"
const CHARS_PER_SECOND: float = 48.0

const SPEAKER_COLORS: Dictionary = {
	"San": Color(0.0, 0.898039, 1.0, 1.0),
	"Marce": Color(0.219608, 0.741176, 0.972549, 1.0),
	"Black": Color(1.0, 0.164706, 0.521569, 1.0),
	"Sistema": Color(0.580392, 0.639216, 0.721569, 1.0),
	"Drone": Color(0.960784, 0.721569, 0.180392, 1.0)
}

@onready var _panel_frame: PanelContainer = $PanelAnchor/PanelFrame
@onready var _video: VideoStreamPlayer = $PanelAnchor/PanelFrame/MediaRoot/VideoPlayer
@onready var _image: TextureRect = $PanelAnchor/PanelFrame/MediaRoot/ImageRect
@onready var _storyboard_root: Control = $PanelAnchor/PanelFrame/MediaRoot/StoryboardRoot
@onready var _storyboard_bg: ColorRect = $PanelAnchor/PanelFrame/MediaRoot/StoryboardRoot/StoryboardBg
@onready var _art_layer: Node2D = $PanelAnchor/PanelFrame/MediaRoot/StoryboardRoot/ArtLayer
@onready var _slash_fx: Line2D = $PanelAnchor/PanelFrame/MediaRoot/SlashFx
@onready var _slash_core: Line2D = $PanelAnchor/PanelFrame/MediaRoot/SlashCore
@onready var _flash: ColorRect = $PanelAnchor/PanelFrame/MediaRoot/FlashOverlay
@onready var _badge: Label = $PanelBadge
@onready var _skip_btn: Button = $SkipButton
@onready var _dlg_panel: PanelContainer = $DialoguePanel
@onready var _speaker_label: Label = $DialoguePanel/VBox/SpeakerLabel
@onready var _text_label: Label = $DialoguePanel/VBox/TextLabel

var _active_id: String = ""
var _panels: Array[Dictionary] = []
var _panel_idx: int = 0
var _is_open: bool = false
var _is_typing: bool = false
var _full_text: String = ""
var _visible_chars_f: float = 0.0
var _active_tween: Tween = null
var _frame_style: StyleBoxFlat = null
var _dlg_style: StyleBoxFlat = null
var _base_frame_pos: Vector2 = Vector2.ZERO


func _ready() -> void:
	visible = false
	_frame_style = (_panel_frame.get_theme_stylebox("panel") as StyleBoxFlat).duplicate() as StyleBoxFlat
	_panel_frame.add_theme_stylebox_override("panel", _frame_style)
	_dlg_style = (_dlg_panel.get_theme_stylebox("panel") as StyleBoxFlat).duplicate() as StyleBoxFlat
	_dlg_panel.add_theme_stylebox_override("panel", _dlg_style)
	_base_frame_pos = _panel_frame.position
	_skip_btn.pressed.connect(_finish_cutscene)
	EventBus.cutscene_requested.connect(_on_cutscene_requested)
	EventBus.close_overlays_requested.connect(_on_close_requested)


func _process(delta: float) -> void:
	if not _is_open or not _is_typing:
		return
	_visible_chars_f += CHARS_PER_SECOND * delta
	var target: int = mini(_full_text.length(), int(_visible_chars_f))
	if target > _text_label.visible_characters:
		_text_label.visible_characters = target
	if target >= _full_text.length():
		_is_typing = false


func _input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event.is_action_pressed("pause"):
		_finish_cutscene()
		get_viewport().set_input_as_handled()
		return
	var advance: bool = (
		event.is_action_pressed("interact")
		or event.is_action_pressed("ui_accept")
		or event.is_action_pressed("jump")
		or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT)
	)
	if advance:
		if _is_typing:
			_text_label.visible_characters = -1
			_is_typing = false
		else:
			_next_panel()
		get_viewport().set_input_as_handled()


func _on_cutscene_requested(cutscene_id: String) -> void:
	var path: String = "%s%s.json" % [CUTSCENE_DIR, cutscene_id]
	if not FileAccess.file_exists(path):
		push_warning("[CUTSCENE] No encontrada: %s" % path)
		return
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return
	var json: JSON = JSON.new()
	if json.parse(file.get_as_text()) != OK or not (json.data is Dictionary):
		file.close()
		return
	file.close()

	var raw_panels: Variant = (json.data as Dictionary).get("panels", [])
	if not (raw_panels is Array) or (raw_panels as Array).is_empty():
		return
	_panels.clear()
	for entry: Variant in raw_panels as Array:
		if entry is Dictionary:
			_panels.append((entry as Dictionary).duplicate(true))
	if _panels.is_empty():
		return

	_active_id = cutscene_id
	_panel_idx = 0
	_is_open = true
	visible = true
	GameState.is_cutscene_open = true
	_show_panel()


func _show_panel() -> void:
	_stop_active_media()
	var data: Dictionary = _panels[_panel_idx]
	var total: int = _panels.size()
	_badge.text = "VIÑETA %02d / %02d" % [_panel_idx + 1, total]

	var theme_hex: String = str(data.get("theme_color", "#FF2A85"))
	var theme_col: Color = Color.from_string(theme_hex, Color(1.0, 0.164706, 0.521569, 1.0))
	_frame_style.border_color = theme_col

	var video_path: String = str(data.get("video_path", "")).strip_edges()
	var image_path: String = str(data.get("image_path", "")).strip_edges()
	var loaded_media: bool = false
	var mode_label: String = "storyboard"
	var chosen_path: String = ""
	var is_playing_flag: bool = false

	var has_video: bool = not video_path.is_empty() and (ResourceLoader.exists(video_path) or FileAccess.file_exists(video_path))
	if has_video:
		var stream: VideoStream = null
		if ResourceLoader.exists(video_path):
			stream = ResourceLoader.load(video_path) as VideoStream
		if stream == null:
			var theora: VideoStreamTheora = VideoStreamTheora.new()
			theora.file = video_path
			stream = theora
		if stream != null:
			_image.visible = false
			_storyboard_root.visible = false
			_video.process_mode = Node.PROCESS_MODE_ALWAYS
			_video.expand = true
			_video.loop = bool(data.get("loop", true))
			_video.volume_db = -80.0
			_video.stop()
			_video.stream = stream
			_video.visible = true
			_video.play()
			is_playing_flag = _video.is_playing()
			loaded_media = true
			mode_label = "video"
			chosen_path = video_path

	if not loaded_media and not image_path.is_empty():
		var tex: Texture2D = _load_texture_safe(image_path)
		if tex != null:
			_video.stop()
			_video.visible = false
			_storyboard_root.visible = false
			_image.texture = tex
			_image.visible = true
			_play_motion_comic(data)
			loaded_media = true
			mode_label = "image"
			chosen_path = image_path

	if not loaded_media:
		_show_storyboard(data, theme_col)

	print("[CUTSCENE] panel=%d mode=%s path=%s playing=%s" % [_panel_idx + 1, mode_label, chosen_path, str(is_playing_flag)])

	var bgm_key: String = str(data.get("bgm", ""))
	if not bgm_key.is_empty():
		AudioManager.play_bgm(StringName(bgm_key))
	var sfx_key: String = str(data.get("sfx", ""))
	if not sfx_key.is_empty():
		AudioManager.play_sfx(StringName(sfx_key))

	var fx_var: Variant = data.get("fx", [])
	if fx_var is Array:
		_play_fx(fx_var as Array)

	_show_dialogue_line(data)


func _show_storyboard(data: Dictionary, theme_col: Color) -> void:
	_storyboard_root.visible = true
	_storyboard_bg.color = theme_col.darkened(0.86)
	for child: Node in _art_layer.get_children():
		child.queue_free()
	var tag: String = str(data.get("storyboard_tag", ""))
	var accent: Polygon2D = Polygon2D.new()
	accent.color = Color(theme_col.r, theme_col.g, theme_col.b, 0.22)
	match tag:
		"tajo_rose":
			accent.polygon = PackedVector2Array([Vector2(0, 680), Vector2(1680, 0), Vector2(1680, 120), Vector2(140, 740)])
		"black_descenso":
			accent.polygon = PackedVector2Array([Vector2(760, 40), Vector2(920, 40), Vector2(890, 560), Vector2(790, 560)])
		"marce_escudo":
			accent.polygon = PackedVector2Array([Vector2(840, 120), Vector2(1060, 260), Vector2(980, 560), Vector2(700, 560), Vector2(620, 260)])
		"grieta_succion":
			accent.polygon = PackedVector2Array([Vector2(840, 80), Vector2(960, 340), Vector2(840, 620), Vector2(720, 340)])
		"dron_respaldo":
			accent.polygon = PackedVector2Array([Vector2(720, 210), Vector2(960, 210), Vector2(1010, 340), Vector2(960, 470), Vector2(720, 470), Vector2(670, 340)])
		_:
			accent.polygon = PackedVector2Array([Vector2(200, 560), Vector2(1480, 560), Vector2(1380, 240), Vector2(300, 240)])
	_art_layer.add_child(accent)
	var tag_lbl: Label = Label.new()
	tag_lbl.text = tag.replace("_", " ").to_upper()
	tag_lbl.position = Vector2(40.0, 28.0)
	tag_lbl.add_theme_color_override("font_color", Color(theme_col.r, theme_col.g, theme_col.b, 0.55))
	tag_lbl.add_theme_font_size_override("font_size", 28)
	_art_layer.add_child(tag_lbl)


func _play_motion_comic(data: Dictionary) -> void:
	_image.scale = Vector2.ONE
	_image.position = Vector2.ZERO
	_image.modulate.a = 0.0
	call_deferred("_start_motion_comic_tween", data)


func _start_motion_comic_tween(data: Dictionary) -> void:
	if not _is_open or not _image.visible:
		return
	var zoom_from: float = float(data.get("zoom_from", 1.0))
	var zoom_to: float = float(data.get("zoom_to", 1.08))
	var pan_x: float = 16.0 if (_panel_idx % 2 == 0) else -16.0
	var pan_y: float = -8.0 if (_panel_idx % 3 == 0) else 8.0
	_image.pivot_offset = _image.size * 0.5
	_image.scale = Vector2(zoom_from, zoom_from)
	_image.position = Vector2(-pan_x * 0.5, -pan_y * 0.5)
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	_active_tween = create_tween()
	_active_tween.set_parallel(true)
	_active_tween.set_ease(Tween.EASE_IN_OUT)
	_active_tween.set_trans(Tween.TRANS_SINE)
	_active_tween.tween_property(_image, "modulate:a", 1.0, 0.35)
	_active_tween.tween_property(_image, "scale", Vector2(zoom_to, zoom_to), 5.0)
	_active_tween.tween_property(_image, "position", Vector2(pan_x * 0.5, pan_y * 0.5), 5.0)


func _load_texture_safe(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var loaded: Texture2D = ResourceLoader.load(res_path) as Texture2D
		if loaded != null:
			return loaded
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img: Image = Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


func _play_fx(fx_list: Array) -> void:
	for fx_var: Variant in fx_list:
		var fx_name: String = str(fx_var)
		if fx_name == "rose_slash":
			AudioManager.play_sfx(&"sfx_rose_slash")
			_slash_fx.visible = true
			_slash_core.visible = true
			_slash_fx.modulate.a = 1.0
			_slash_core.modulate.a = 1.0
			var st: Tween = create_tween()
			st.tween_interval(0.18)
			st.tween_property(_slash_fx, "modulate:a", 0.0, 0.25)
			st.parallel().tween_property(_slash_core, "modulate:a", 0.0, 0.20)
		elif fx_name == "flash_rose":
			_trigger_flash(Color(1.0, 0.164706, 0.521569, 0.85))
		elif fx_name == "flash_white":
			_trigger_flash(Color(1.0, 1.0, 1.0, 0.90))
		elif fx_name == "shake":
			var sht: Tween = create_tween()
			for i: int in range(6):
				var ox: float = 12.0 if i % 2 == 0 else -12.0
				sht.tween_property(_panel_frame, "position", _base_frame_pos + Vector2(ox, 4.0 if i % 3 == 0 else -4.0), 0.04)
			sht.tween_property(_panel_frame, "position", _base_frame_pos, 0.04)


func _trigger_flash(color: Color) -> void:
	_flash.color = color
	_flash.modulate.a = 0.85
	var ft: Tween = create_tween()
	ft.tween_property(_flash, "modulate:a", 0.0, 0.35)


func _show_dialogue_line(data: Dictionary) -> void:
	var raw_speaker: String = str(data.get("speaker", "Sistema"))
	var speaker: String = raw_speaker.replace("{drone_name}", GameState.drone_name)
	var col: Color = SPEAKER_COLORS["Sistema"] as Color
	if raw_speaker == "{drone_name}" or speaker == GameState.drone_name:
		col = SPEAKER_COLORS["Drone"] as Color
	elif SPEAKER_COLORS.has(raw_speaker):
		col = SPEAKER_COLORS[raw_speaker] as Color
	_dlg_style.border_color = col
	_speaker_label.text = speaker
	_speaker_label.add_theme_color_override("font_color", col)
	_full_text = str(data.get("text", "")).replace("{drone_name}", GameState.drone_name)
	_text_label.text = _full_text
	_text_label.visible_characters = 0
	_visible_chars_f = 0.0
	_is_typing = true


func _next_panel() -> void:
	_panel_idx += 1
	if _panel_idx >= _panels.size():
		_finish_cutscene()
		return
	_show_panel()


func _stop_active_media() -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	_video.stop()
	_video.stream = null
	_video.visible = false
	_image.visible = false
	_image.scale = Vector2.ONE
	_image.position = Vector2.ZERO
	_storyboard_root.visible = false
	_slash_fx.visible = false
	_slash_core.visible = false
	_flash.modulate.a = 0.0
	_panel_frame.position = _base_frame_pos


func _finish_cutscene() -> void:
	var done_id: String = _active_id
	_active_id = ""
	_is_open = false
	_is_typing = false
	_stop_active_media()
	visible = false
	GameState.is_cutscene_open = false
	get_viewport().gui_release_focus()
	if not done_id.is_empty():
		EventBus.cutscene_finished.emit(done_id)


func _on_close_requested() -> void:
	if _is_open:
		_finish_cutscene()
