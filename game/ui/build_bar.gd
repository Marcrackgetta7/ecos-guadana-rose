extends Control

const CATALOG_PATH: String = "res://data/sanctuary_build_catalog.json"

@onready var _buttons_row: HBoxContainer = $BottomAnchor/Panel/HBox/ItemsContainer

var _buttons: Dictionary = {}
var _selected_id: StringName = &"torch"


func _ready() -> void:
	visible = false
	_populate_buttons()
	EventBus.build_mode_changed.connect(_on_build_mode_changed)
	EventBus.build_item_selected.connect(_on_item_selected)
	EventBus.story_flag_changed.connect(_on_story_flag_changed)
	_highlight(_selected_id)


func _on_story_flag_changed(flag_key: String, _value: bool) -> void:
	if flag_key == "crimson_flower_unlocked":
		_populate_buttons()
		_highlight(_selected_id)


func _populate_buttons() -> void:
	for child: Node in _buttons_row.get_children():
		child.queue_free()
	_buttons.clear()
	if not FileAccess.file_exists(CATALOG_PATH):
		return
	var file: FileAccess = FileAccess.open(CATALOG_PATH, FileAccess.READ)
	if file == null:
		return
	var json: JSON = JSON.new()
	if json.parse(file.get_as_text()) != OK or not (json.data is Dictionary):
		file.close()
		return
	file.close()

	var items: Variant = (json.data as Dictionary).get("items", [])
	if not (items is Array):
		return
	var index: int = 1
	for raw: Variant in items as Array:
		if not (raw is Dictionary):
			continue
		var entry: Dictionary = raw as Dictionary
		var item_id: StringName = StringName(str(entry.get("id", "")))
		var label_text: String = str(entry.get("label", String(item_id)))
		var cost: int = int(entry.get("cost", 5))
		var is_solid: bool = bool(entry.get("solid", true))
		var unlock_flag: String = str(entry.get("unlock_flag", ""))
		var locked: bool = not unlock_flag.is_empty() and not bool(GameState.story_flags.get(unlock_flag, false))
		var btn: Button = Button.new()
		btn.custom_minimum_size = Vector2(130, 42)
		btn.add_theme_font_size_override("font_size", 13)
		if locked:
			btn.text = "[%d] %s · 14 Feb" % [index, label_text]
			btn.disabled = true
			btn.tooltip_text = "Desbloquea en el Cofre del Ala Este o la carta del 14 de febrero"
		else:
			var kind_tag: String = "Sól" if is_solid else "Sue"
			btn.text = "[%d] %s %s (%d)" % [index, label_text, kind_tag, cost]
			btn.tooltip_text = "%s (%s · %d frag)" % [label_text, "Sólido" if is_solid else "Suelo", cost]
		btn.pressed.connect(_select_item.bind(item_id))
		_buttons_row.add_child(btn)
		_buttons[item_id] = btn
		if index == 1:
			_selected_id = item_id
		index += 1


func _on_build_mode_changed(is_active: bool) -> void:
	visible = is_active


func _select_item(item_id: StringName) -> void:
	AudioManager.play_sfx(&"sfx_ui_confirm")
	EventBus.build_item_selected.emit(item_id)


func _on_item_selected(item_id: StringName) -> void:
	_selected_id = item_id
	_highlight(item_id)


func _highlight(item_id: StringName) -> void:
	for key_variant: Variant in _buttons.keys():
		var btn: Button = _buttons[key_variant] as Button
		btn.modulate = Color(0.0, 0.9, 1.0, 1.0) if key_variant == item_id else Color.WHITE
