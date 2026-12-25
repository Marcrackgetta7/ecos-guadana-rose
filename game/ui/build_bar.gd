extends Control

@onready var _btn_torch: Button = $BottomAnchor/Panel/HBox/TorchButton
@onready var _btn_chest: Button = $BottomAnchor/Panel/HBox/ChestButton
@onready var _btn_potion: Button = $BottomAnchor/Panel/HBox/PotionButton


func _ready() -> void:
	visible = false
	EventBus.build_mode_changed.connect(_on_build_mode_changed)
	EventBus.build_item_selected.connect(_on_item_selected)
	_btn_torch.pressed.connect(_select_item.bind(&"torch"))
	_btn_chest.pressed.connect(_select_item.bind(&"chest"))
	_btn_potion.pressed.connect(_select_item.bind(&"potion_decor"))
	_highlight(&"torch")


func _on_build_mode_changed(is_active: bool) -> void:
	visible = is_active


func _select_item(item_id: StringName) -> void:
	AudioManager.play_sfx(&"sfx_ui_confirm")
	EventBus.build_item_selected.emit(item_id)


func _on_item_selected(item_id: StringName) -> void:
	_highlight(item_id)


func _highlight(item_id: StringName) -> void:
	_btn_torch.modulate = Color(0.0, 0.9, 1.0, 1.0) if item_id == &"torch" else Color.WHITE
	_btn_chest.modulate = Color(0.0, 0.9, 1.0, 1.0) if item_id == &"chest" else Color.WHITE
	_btn_potion.modulate = Color(0.0, 0.9, 1.0, 1.0) if item_id == &"potion_decor" else Color.WHITE
