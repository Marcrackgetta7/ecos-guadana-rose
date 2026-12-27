extends Control

var _world_container: Control = null
var _world_viewport: SubViewport = null
var _entries: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_to_group("world_label_overlay")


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
	label.add_theme_constant_override("outline_size", 3)

	if style == "bubble":
		label.add_theme_font_size_override("font_size", 17)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		panel.custom_minimum_size = Vector2(80.0, 0.0)
	elif style == "prompt":
		label.add_theme_font_size_override("font_size", 18)
	else:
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


func _process(_delta: float) -> void:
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


func _build_stylebox(style: String, accent: Color) -> StyleBoxFlat:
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
	else:
		sb.bg_color = Color(0.0431373, 0.0431373, 0.0705882, 0.78)
		sb.border_color = Color(accent.r, accent.g, accent.b, 0.80)
		sb.corner_radius_top_left = 4
		sb.corner_radius_top_right = 4
		sb.corner_radius_bottom_right = 4
		sb.corner_radius_bottom_left = 4
		sb.content_margin_left = 9.0
		sb.content_margin_right = 9.0
		sb.content_margin_top = 2.0
		sb.content_margin_bottom = 2.0
		sb.border_width_left = 1
		sb.border_width_top = 1
		sb.border_width_right = 1
		sb.border_width_bottom = 1
	return sb
