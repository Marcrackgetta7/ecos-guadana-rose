extends Control

@onready var _hp_bar: ProgressBar = $Margin/Panel/VBox/HpRow/HpBar
@onready var _hp_value: Label = $Margin/Panel/VBox/HpRow/HpValue
@onready var _ki_bar: ProgressBar = $Margin/Panel/VBox/KiRow/KiBar
@onready var _ki_value: Label = $Margin/Panel/VBox/KiRow/KiValue
@onready var _fragments_value: Label = $Margin/Panel/VBox/FragmentsRow/FragmentsValue


func _ready() -> void:
	EventBus.player_hp_changed.connect(_on_hp_changed)
	EventBus.player_ki_changed.connect(_on_ki_changed)
	EventBus.player_fragments_changed.connect(_on_fragments_changed)
	EventBus.hud_visibility_requested.connect(_on_visibility_requested)

	var ps: PlayerState = GameState.player_state
	_on_hp_changed(ps.hp, ps.max_hp)
	_on_ki_changed(ps.ki, ps.max_ki)
	_on_fragments_changed(ps.fragments)


func _on_visibility_requested(should_show: bool) -> void:
	visible = should_show


func _on_hp_changed(current: int, max_hp: int) -> void:
	_hp_bar.max_value = maxf(1.0, float(max_hp))
	_hp_bar.value = float(current)
	_hp_value.text = "%d / %d" % [current, max_hp]


func _on_ki_changed(current: float, max_ki: float) -> void:
	_ki_bar.max_value = maxf(1.0, max_ki)
	_ki_bar.value = current
	_ki_value.text = "%d / %d" % [int(round(current)), int(round(max_ki))]


func _on_fragments_changed(total: int) -> void:
	_fragments_value.text = str(total)
