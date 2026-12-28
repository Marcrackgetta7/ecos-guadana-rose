extends Control

var _world_container: Control = null
var _world_viewport: SubViewport = null
var _entries: Dictionary = {}
var _ring_target: Node2D = null
var _ring_elapsed: float = 0.0
var _ring_duration: float = 0.0
var _ring_overclock: bool = false
var _ring_pulse_timer: float = 0.0
var _ring_active: bool = false
var _ring_screen_pos: Vector2 = Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group("world_label_overlay")
	EventBus.dash_cooldown_started.connect(_on_dash_cooldown_started)


func _on_dash_cooldown_started(target: Node2D, cooldown_duration: float, is_overclock: bool) -> void:
	if not is_instance_valid(target) or cooldown_duration <= 0.0:
		return
	_ring_target = target
	_ring_duration = cooldown_duration
	_ring_elapsed = 0.0
	_ring_overclock = is_overclock
	_ring_pulse_timer = 0.0
	_ring_active = true
	queue_redraw()


func configure(world_container: Control, world_viewport: SubViewport) -> void:
	_world_container = world_container
	_world_viewport = world_viewport


func register_label(
	id: String,
	target: Node2D,
	text: String,
	offset_px: Vector2 = Vector2(0.0, -16.0),
	color: Color = Color.WHITE,
	style: String = "tag"
) -> void:
	unregister_label(id)
	if not is_instance_valid(target):
		return

	var panel: PanelContainer = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _build_stylebox(style, color))

	var label: Label = Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", color if style != "bubble" else Color(0.98, 0.96, 0.92, 1.0))
	label.add_theme_color_override("font_outline_color", Color(0.0431373, 0.0431373, 0.0705882, 1.0))

	if style == "bubble":
		label.add_theme_constant_override("outline_size", 3)
		label.add_theme_font_size_override("font_size", 17)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		panel.custom_minimum_size = Vector2(80.0, 0.0)
	elif style == "prompt":
		label.add_theme_constant_override("outline_size", 3)
		label.add_theme_font_size_override("font_size", 18)
	else:
		label.add_theme_constant_override("outline_size", 5)
		label.add_theme_color_override("font_shadow_color", Color(0.0431373, 0.0431373, 0.0705882, 0.85))
		label.add_theme_constant_override("shadow_offset_x", 1)
		label.add_theme_constant_override("shadow_offset_y", 2)
		label.add_theme_font_size_override("font_size", 18)

	panel.add_child(label)
	add_child(panel)

	_entries[id] = {
		"target": target,
		"panel": panel,
		"label": label,
		"offset": offset_px,
		"style": style,
		"visible_override": true
	}


func update_label(id: String, text: String, visible_override: bool = true, color: Color = Color.WHITE) -> void:
	if not _entries.has(id):
		return
	var entry: Dictionary = _entries[id] as Dictionary
	var label: Label = entry["label"] as Label
	var panel: PanelContainer = entry["panel"] as PanelContainer
	var style: String = str(entry["style"])
	label.text = text
	if color != Color.WHITE and style != "bubble":
		label.add_theme_color_override("font_color", color)
		panel.add_theme_stylebox_override("panel", _build_stylebox(style, color))
	entry["visible_override"] = visible_override
	panel.visible = visible_override


func unregister_label(id: String) -> void:
	if not _entries.has(id):
		return
	var entry: Dictionary = _entries[id] as Dictionary
	var panel: PanelContainer = entry["panel"] as PanelContainer
	if is_instance_valid(panel):
		panel.queue_free()
	_entries.erase(id)


func clear_all() -> void:
	for key_var: Variant in _entries.keys():
		var entry: Dictionary = _entries[key_var] as Dictionary
		var panel: PanelContainer = entry["panel"] as PanelContainer
		if is_instance_valid(panel):
			panel.queue_free()
	_entries.clear()
	_ring_active = false
	_ring_target = null
	_ring_pulse_timer = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	if _world_container == null or _world_viewport == null:
		return
	var hide_all: bool = GameState.is_cutscene_open or GameState.is_on_title
	var vp_size: Vector2 = Vector2(_world_viewport.size)
	if vp_size.x <= 0.0 or vp_size.y <= 0.0:
		return
	var container_rect: Rect2 = _world_container.get_global_rect()

	var to_remove: Array[String] = []
	for key_var: Variant in _entries.keys():
		var id: String = str(key_var)
		var entry: Dictionary = _entries[id] as Dictionary
		var target_var: Variant = entry["target"]
		var panel: PanelContainer = entry["panel"] as PanelContainer
		if not is_instance_valid(target_var) or not is_instance_valid(panel):
			to_remove.append(id)
			continue
		var target: Node2D = target_var as Node2D
		var vis_override: bool = bool(entry["visible_override"])
		if hide_all or not vis_override or not target.is_visible_in_tree():
			panel.visible = false
			continue

		var offset_px: Vector2 = entry["offset"] as Vector2
		var vp_pos: Vector2 = target.get_global_transform_with_canvas().origin + offset_px
		if vp_pos.x < -12.0 or vp_pos.y < -12.0 or vp_pos.x > vp_size.x + 12.0 or vp_pos.y > vp_size.y + 12.0:
			panel.visible = false
			continue

		var norm: Vector2 = vp_pos / vp_size
		var screen_pos: Vector2 = container_rect.position + norm * container_rect.size
		panel.visible = true
		var sz: Vector2 = panel.size
		panel.position = screen_pos - Vector2(sz.x * 0.5, sz.y)

	for rem_id: String in to_remove:
		unregister_label(rem_id)

	if _ring_active:
		if hide_all or not is_instance_valid(_ring_target):
			_ring_active = false
			_ring_target = null
			queue_redraw()
		else:
			var r_vp: Vector2 = _ring_target.get_global_transform_with_canvas().origin + Vector2(14.0, -18.0)
			_ring_screen_pos = container_rect.position + (r_vp / vp_size) * container_rect.size
			if _ring_elapsed < _ring_duration:
				_ring_elapsed = minf(_ring_duration, _ring_elapsed + delta)
				if _ring_elapsed >= _ring_duration:
					_ring_pulse_timer = 0.22
			else:
				_ring_pulse_timer -= delta
				if _ring_pulse_timer <= 0.0:
					_ring_active = false
			queue_redraw()


func _draw() -> void:
	if not _ring_active:
		return
	var base_radius: float = 15.0
	var stroke_w: float = 4.5
	var progress: float = clampf(_ring_elapsed / maxf(0.01, _ring_duration), 0.0, 1.0)
	var accent: Color = Color(0.960784, 0.721569, 0.180392, 1.0) if _ring_overclock else Color(0.0, 0.898039, 1.0, 1.0)
	var alpha_mult: float = 1.0
	var r: float = base_radius
	if _ring_elapsed >= _ring_duration:
		var pt: float = 1.0 - clampf(_ring_pulse_timer / 0.22, 0.0, 1.0)
		alpha_mult = 1.0 - pt
		r = base_radius + pt * 5.0
		accent = accent.lerp(Color.WHITE, 0.55)
	draw_circle(_ring_screen_pos, r + 2.0, Color(0.0431373, 0.0431373, 0.0705882, 0.72 * alpha_mult))
	draw_arc(_ring_screen_pos, r, 0.0, TAU, 32, Color(1.0, 1.0, 1.0, 0.16 * alpha_mult), stroke_w, true)
	draw_arc(_ring_screen_pos, r, -PI * 0.5, -PI * 0.5 + TAU * progress, 32, Color(accent.r, accent.g, accent.b, alpha_mult), stroke_w, true)


func _build_stylebox(style: String, _accent: Color) -> StyleBox:
	if style != "bubble" and style != "prompt":
		return StyleBoxEmpty.new()
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	if style == "bubble":
		sb.bg_color = Color(0.055, 0.055, 0.095, 0.92)
		sb.border_color = Color(0.960784, 0.721569, 0.180392, 0.95)
		sb.corner_radius_top_left = 8
		sb.corner_radius_top_right = 8
		sb.corner_radius_bottom_right = 8
		sb.corner_radius_bottom_left = 8
		sb.content_margin_left = 14.0
		sb.content_margin_right = 14.0
		sb.content_margin_top = 8.0
		sb.content_margin_bottom = 8.0
		sb.border_width_left = 2
		sb.border_width_top = 2
		sb.border_width_right = 2
		sb.border_width_bottom = 2
	elif style == "prompt":
		sb.bg_color = Color(0.0431373, 0.0431373, 0.0705882, 0.90)
		sb.border_color = Color(0.960784, 0.721569, 0.180392, 1.0)
		sb.corner_radius_top_left = 6
		sb.corner_radius_top_right = 6
		sb.corner_radius_bottom_right = 6
		sb.corner_radius_bottom_left = 6
		sb.content_margin_left = 10.0
		sb.content_margin_right = 10.0
		sb.content_margin_top = 3.0
		sb.content_margin_bottom = 3.0
		sb.border_width_left = 2
		sb.border_width_top = 2
		sb.border_width_right = 2
		sb.border_width_bottom = 2
	return sb
