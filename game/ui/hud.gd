extends Control

@onready var _hp_bar: ProgressBar = $Margin/Panel/VBox/HpRow/HpBar
@onready var _hp_value: Label = $Margin/Panel/VBox/HpRow/HpValue
@onready var _ki_bar: ProgressBar = $Margin/Panel/VBox/KiRow/KiBar
@onready var _ki_value: Label = $Margin/Panel/VBox/KiRow/KiValue
@onready var _fragments_value: Label = $Margin/Panel/VBox/FragmentsRow/FragmentsValue
@onready var _dash_status_label: Label = $Margin/Panel/VBox/DashStatusLabel
@onready var _wave_badge: PanelContainer = $WaveAnchor/WaveBadge
@onready var _wave_label: Label = $WaveAnchor/WaveBadge/WaveLabel
@onready var _toast_panel: PanelContainer = $ToastAnchor/ToastPanel
@onready var _toast_label: Label = $ToastAnchor/ToastPanel/ToastLabel
@onready var _boss_panel: PanelContainer = $BossAnchor/BossPanel
@onready var _boss_name_label: Label = $BossAnchor/BossPanel/VBox/BossNameLabel
@onready var _boss_hp_bar: ProgressBar = $BossAnchor/BossPanel/VBox/BossHpBar
@onready var _boss_phase_marker: ColorRect = $BossAnchor/BossPanel/VBox/BossHpBar/PhaseMarker

var _toast_tween: Tween = null


func _ready() -> void:
	EventBus.player_hp_changed.connect(_on_hp_changed)
	EventBus.player_ki_changed.connect(_on_ki_changed)
	EventBus.player_fragments_changed.connect(_on_fragments_changed)
	EventBus.hud_visibility_requested.connect(_on_visibility_requested)
	EventBus.rift_wave_changed.connect(_on_rift_wave_changed)
	EventBus.rift_status_changed.connect(_on_rift_status_changed)
	EventBus.hud_toast_requested.connect(_on_hud_toast_requested)
	EventBus.boss_encounter_started.connect(_on_boss_started)
	EventBus.boss_hp_changed.connect(_on_boss_hp_changed)
	EventBus.boss_phase_changed.connect(_on_boss_phase_changed)
	EventBus.boss_defeated.connect(_on_boss_defeated)
	EventBus.scene_changed.connect(_on_scene_changed)

	_wave_badge.visible = false
	_toast_panel.visible = false
	_toast_panel.modulate.a = 0.0
	_boss_panel.visible = false

	var ps: PlayerState = GameState.player_state
	_on_hp_changed(ps.hp, ps.max_hp)
	_on_ki_changed(ps.ki, ps.max_ki)
	_on_fragments_changed(ps.fragments)
	_update_dash_status()


func _process(_delta: float) -> void:
	if visible:
		_update_dash_status()


func _update_dash_status() -> void:
	var has_oc: bool = GameState.player_state.has_dash_overclock
	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	var cd: float = 0.0
	if not players.is_empty():
		var val: Variant = players[0].get("_dash_cooldown")
		if val != null:
			cd = float(val)
	if cd > 0.02:
		_dash_status_label.text = "DASH: %.1fs" % cd
		_dash_status_label.modulate = Color(0.96, 0.72, 0.18, 0.95)
	elif has_oc:
		_dash_status_label.text = "DASH: OVERCLOCK"
		_dash_status_label.modulate = Color(0.96, 0.78, 0.22, 1.0)
	else:
		_dash_status_label.text = "DASH: LISTO"
		_dash_status_label.modulate = Color(0.0, 0.9, 1.0, 1.0)


func _on_visibility_requested(should_show: bool) -> void:
	visible = should_show


func _on_scene_changed(scene_path: String) -> void:
	if not scene_path.contains("/rifts/"):
		_wave_badge.visible = false
	if not scene_path.contains("/bosses/"):
		_boss_panel.visible = false


func _on_boss_started(boss_name: String, max_hp: int) -> void:
	_boss_name_label.text = boss_name
	_boss_hp_bar.max_value = maxf(1.0, float(max_hp))
	_boss_hp_bar.value = float(max_hp)
	_boss_hp_bar.modulate = Color.WHITE
	_boss_panel.modulate = Color.WHITE
	var ratio: float = 0.60 if GameState.difficulty_id == "cuphead" else 0.5
	var marker_x: float = 700.0 * ratio
	_boss_phase_marker.offset_left = marker_x - 1.5
	_boss_phase_marker.offset_right = marker_x + 1.5
	_boss_panel.visible = true


func _on_boss_phase_changed(is_phase_two: bool) -> void:
	_boss_hp_bar.modulate = Color(1.25, 0.72, 0.88, 1.0) if is_phase_two else Color.WHITE
	_boss_name_label.modulate = Color(1.0, 0.25, 0.55, 1.0) if is_phase_two else Color.WHITE


func _on_boss_hp_changed(current: int, max_hp: int) -> void:
	_boss_hp_bar.max_value = maxf(1.0, float(max_hp))
	_boss_hp_bar.value = float(current)


func _on_boss_defeated(_boss_name: String) -> void:
	_boss_panel.visible = false


func _on_rift_wave_changed(wave: int, total_waves: int, enemies_left: int) -> void:
	if wave <= 0:
		_wave_badge.visible = false
		return
	_wave_badge.visible = true
	_wave_label.text = "Oleada %d/%d · Enemigos: %d" % [wave, total_waves, enemies_left]


func _on_rift_status_changed(text: String, is_visible_flag: bool) -> void:
	_wave_badge.visible = is_visible_flag
	if is_visible_flag:
		_wave_label.text = text


func _on_hud_toast_requested(message: String) -> void:
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_label.text = message
	_toast_panel.visible = true
	_toast_panel.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(1.8)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, 0.5)
	_toast_tween.tween_callback(_hide_toast)


func _hide_toast() -> void:
	_toast_panel.visible = false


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
