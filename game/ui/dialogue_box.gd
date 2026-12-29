extends Control

const DIALOGUE_DATA_PATH: String = "res://data/dialogues/act1_dialogues.json"
const PORTRAITS_DIR: String = "res://assets/portraits/"
const CHARS_PER_SECOND: float = 45.0
const PORTRAIT_TWEEN_DURATION: float = 0.12

const SPEAKER_COLORS: Dictionary = {
	"San": Color(0.0, 0.898039, 1.0, 1.0),
	"Marce": Color(0.219608, 0.741176, 0.972549, 1.0),
	"Black": Color(1.0, 0.164706, 0.521569, 1.0),
	"Sistema": Color(0.580392, 0.639216, 0.721569, 1.0),
	"Drone": Color(0.960784, 0.721569, 0.180392, 1.0)
}

@onready var _panel: PanelContainer = $BoxAnchor/Panel
@onready var _portrait_frame: ColorRect = $BoxAnchor/Panel/HBox/PortraitFrame
@onready var _portrait_tex: TextureRect = $BoxAnchor/Panel/HBox/PortraitFrame/PortraitTex
@onready var _emblem_label: Label = $BoxAnchor/Panel/HBox/PortraitFrame/EmblemLabel
@onready var _expr_badge: Label = $BoxAnchor/Panel/HBox/PortraitFrame/ExprBadge
@onready var _speaker_label: Label = $BoxAnchor/Panel/HBox/VBox/SpeakerLabel
@onready var _text_label: Label = $BoxAnchor/Panel/HBox/VBox/TextLabel
@onready var _toast_panel: PanelContainer = $ToastAnchor/ToastPanel
@onready var _toast_label: Label = $ToastAnchor/ToastPanel/ToastLabel

var _sequences: Dictionary = {}
var _active_sequence_id: String = ""
var _lines: Array[Dictionary] = []
var _line_index: int = 0
var _is_open: bool = false
var _is_typing: bool = false
var _full_text: String = ""
var _visible_chars_f: float = 0.0
var _blip_accum: float = 0.0
var _toast_timer: float = 0.0
var _panel_style: StyleBoxFlat = null
var _last_portrait_key: String = ""
var _portrait_tween: Tween = null


func _ready() -> void:
	_panel.visible = false
	_toast_panel.visible = false
	_panel_style = (_panel.get_theme_stylebox("panel") as StyleBoxFlat).duplicate() as StyleBoxFlat
	_panel.add_theme_stylebox_override("panel", _panel_style)
	_load_sequences()
	EventBus.dialogue_requested.connect(_on_dialogue_requested)
	EventBus.toast_requested.connect(_on_toast_requested)
	EventBus.close_overlays_requested.connect(_on_close_requested)


func _load_sequences() -> void:
	_sequences.clear()
	if not FileAccess.file_exists(DIALOGUE_DATA_PATH):
		return
	var file: FileAccess = FileAccess.open(DIALOGUE_DATA_PATH, FileAccess.READ)
	if file == null:
		return
	var json: JSON = JSON.new()
	if json.parse(file.get_as_text()) == OK and json.data is Dictionary:
		var root: Dictionary = json.data as Dictionary
		var seq_var: Variant = root.get("sequences", {})
		if seq_var is Dictionary:
			_sequences = seq_var as Dictionary
	file.close()


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_panel.visible = false

	if _is_open and _is_typing:
		_visible_chars_f += CHARS_PER_SECOND * delta
		var target_chars: int = mini(_full_text.length(), int(_visible_chars_f))
		if target_chars > _text_label.visible_characters:
			_text_label.visible_characters = target_chars
			_blip_accum += delta
			if _blip_accum >= 0.065:
				_blip_accum = 0.0
				AudioManager.play_sfx(&"sfx_ui_hover")
		if target_chars >= _full_text.length():
			_is_typing = false


func _input(event: InputEvent) -> void:
	if not _is_open or GameState.is_qa_open:
		return
	var advance_pressed: bool = (
		event.is_action_pressed("interact")
		or event.is_action_pressed("ui_accept")
		or event.is_action_pressed("jump")
		or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT)
	)
	if advance_pressed:
		if _is_typing:
			_text_label.visible_characters = -1
			_is_typing = false
		else:
			_advance()
		get_viewport().set_input_as_handled()


func _on_dialogue_requested(sequence_id: String) -> void:
	if not _sequences.has(sequence_id):
		return
	var raw_arr: Variant = _sequences[sequence_id]
	if not (raw_arr is Array) or (raw_arr as Array).is_empty():
		return
	_lines.clear()
	for entry: Variant in raw_arr as Array:
		if entry is Dictionary:
			_lines.append((entry as Dictionary).duplicate(true))
	if _lines.is_empty():
		return

	_active_sequence_id = sequence_id
	_line_index = 0
	_is_open = true
	_panel.visible = true
	GameState.is_dialogue_open = true
	EventBus.dialogue_visibility_changed.emit(true)
	_show_current_line()


func _show_current_line() -> void:
	var line: Dictionary = _lines[_line_index]
	var raw_speaker: String = str(line.get("speaker", "Sistema"))
	var speaker: String = _format_text(raw_speaker)
	var expr: String = str(line.get("expression", "normal"))
	var drone_expr: String = str(line.get("drone_expression", ""))

	var color: Color = SPEAKER_COLORS["Sistema"] as Color
	if raw_speaker == "{drone_name}" or speaker == GameState.drone_name:
		color = SPEAKER_COLORS["Drone"] as Color
	elif SPEAKER_COLORS.has(raw_speaker):
		color = SPEAKER_COLORS[raw_speaker] as Color

	_panel_style.border_color = color
	_speaker_label.text = speaker
	_speaker_label.add_theme_color_override("font_color", color)
	_emblem_label.add_theme_color_override("font_color", color)
	_expr_badge.text = expr
	_portrait_frame.color = color.darkened(0.84)

	var resolved_portrait_path: String = _resolve_portrait_path(line, raw_speaker, expr)
	var current_portrait_key: String = "%s:%s:%s" % [_normalize_speaker_key(raw_speaker), expr.strip_edges().to_lower(), resolved_portrait_path]
	var portrait_changed: bool = current_portrait_key != _last_portrait_key
	_last_portrait_key = current_portrait_key

	if not resolved_portrait_path.is_empty():
		var loaded_tex: Texture2D = _load_portrait_texture(resolved_portrait_path)
		if loaded_tex != null:
			_portrait_tex.texture = loaded_tex
			_portrait_tex.visible = true
			_emblem_label.visible = false
			if portrait_changed:
				_play_portrait_tween(_portrait_tex)
		else:
			_portrait_tex.visible = false
			_emblem_label.visible = true
			_emblem_label.text = speaker.left(1).to_upper()
	else:
		_portrait_tex.texture = null
		_portrait_tex.visible = false
		_emblem_label.visible = true
		_emblem_label.text = speaker.left(1).to_upper()
		if portrait_changed:
			_play_portrait_tween(_emblem_label)

	if not drone_expr.is_empty():
		EventBus.drone_expression_changed.emit(drone_expr, 0.0)
	elif raw_speaker == "{drone_name}":
		EventBus.drone_expression_changed.emit(expr, 0.0)

	_full_text = _format_text(str(line.get("text", "")))
	_text_label.text = _full_text
	_text_label.visible_characters = 0
	_visible_chars_f = 0.0
	_blip_accum = 0.0
	_is_typing = true
	AudioManager.play_sfx(&"sfx_dialogue_blip")


func _advance() -> void:
	_line_index += 1
	if _line_index >= _lines.size():
		_close()
		return
	_show_current_line()


func _close() -> void:
	var finished_id: String = _active_sequence_id
	_active_sequence_id = ""
	_is_open = false
	_is_typing = false
	_last_portrait_key = ""
	if _portrait_tween != null and _portrait_tween.is_valid():
		_portrait_tween.kill()
		_portrait_tween = null
	_panel.visible = false
	GameState.is_dialogue_open = false
	get_viewport().gui_release_focus()
	EventBus.dialogue_visibility_changed.emit(false)
	if not finished_id.is_empty():
		EventBus.dialogue_finished.emit(finished_id)


func _on_close_requested() -> void:
	if _is_open:
		_close()


func _on_toast_requested(message: String, duration: float) -> void:
	_toast_label.text = message
	_toast_panel.visible = true
	_toast_timer = maxf(0.5, duration)


func _format_text(raw: String) -> String:
	return raw.replace("{drone_name}", GameState.drone_name)


func _normalize_speaker_key(raw_speaker: String) -> String:
	var cleaned: String = raw_speaker.strip_edges()
	if cleaned == "{drone_name}":
		return "drone"
	match cleaned:
		"San":
			return "san"
		"Marce":
			return "marce"
		"Black":
			return "black"
		"Drone":
			return "drone"
		"Sistema":
			return "sistema"
		_:
			return cleaned.to_lower().replace(" ", "_")


func _portrait_exists(res_path: String) -> bool:
	if ResourceLoader.exists(res_path):
		return true
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	return FileAccess.file_exists(abs_path)


func _load_portrait_texture(res_path: String) -> Texture2D:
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


func _resolve_portrait_path(line: Dictionary, raw_speaker: String, expr: String) -> String:
	var explicit_path: String = str(line.get("portrait_path", "")).strip_edges()
	if not explicit_path.is_empty() and _portrait_exists(explicit_path):
		return explicit_path

	var speaker_key: String = _normalize_speaker_key(raw_speaker)
	var expr_key: String = expr.strip_edges().to_lower()
	if not expr_key.is_empty():
		var expr_path: String = "%s%s_%s.webp" % [PORTRAITS_DIR, speaker_key, expr_key]
		if _portrait_exists(expr_path):
			return expr_path

	var normal_path: String = "%s%s_normal.webp" % [PORTRAITS_DIR, speaker_key]
	if _portrait_exists(normal_path):
		return normal_path

	return ""


func _play_portrait_tween(target: Control) -> void:
	if _portrait_tween != null and _portrait_tween.is_valid():
		_portrait_tween.kill()
	target.pivot_offset = target.size * 0.5
	target.modulate = Color(1.0, 1.0, 1.0, 0.0)
	target.scale = Vector2(0.94, 0.94)
	_portrait_tween = create_tween()
	_portrait_tween.set_parallel(true)
	_portrait_tween.set_ease(Tween.EASE_OUT)
	_portrait_tween.set_trans(Tween.TRANS_QUAD)
	_portrait_tween.tween_property(target, "modulate:a", 1.0, PORTRAIT_TWEEN_DURATION)
	_portrait_tween.tween_property(target, "scale", Vector2.ONE, PORTRAIT_TWEEN_DURATION)
