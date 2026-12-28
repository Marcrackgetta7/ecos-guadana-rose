extends Control

const REPORT_LOG_PATH: String = "user://qa_reports.jsonl"
const SANCTUARY_SCENE: String = "res://world/sanctuary/SanctuaryHub.tscn"
const RIFT_SCENE: String = "res://world/rifts/Rift01.tscn"
const BOSS_SCENE: String = "res://world/bosses/BossArena01.tscn"

@onready var _scene_label: Label = $Panel/VBox/SceneLabel
@onready var _fps_label: Label = $Panel/VBox/FpsLabel
@onready var _pos_label: Label = $Panel/VBox/PosLabel
@onready var _stats_label: Label = $Panel/VBox/StatsLabel
@onready var _category_opt: OptionButton = $Panel/VBox/CategoryOption
@onready var _note_input: LineEdit = $Panel/VBox/NoteInput
@onready var _status_label: Label = $Panel/VBox/StatusLabel

@onready var _btn_heal: Button = $Panel/VBox/ActionsGrid/HealButton
@onready var _btn_frag: Button = $Panel/VBox/ActionsGrid/FragmentsButton
@onready var _btn_sanctuary: Button = $Panel/VBox/ActionsGrid/SanctuaryButton
@onready var _btn_rift: Button = $Panel/VBox/ActionsGrid/RiftButton
@onready var _btn_boss: Button = $Panel/VBox/ActionsGrid/BossButton
@onready var _btn_reset_boss: Button = $Panel/VBox/ActionsGrid/ResetBossButton
@onready var _btn_toggle_dash: Button = $Panel/VBox/ActionsGrid/ToggleDashButton
@onready var _btn_cycle_diff: Button = $Panel/VBox/ActionsGrid/CycleDifficultyButton
@onready var _btn_clear_builds: Button = $Panel/VBox/ActionsGrid/ClearBuildsButton
@onready var _btn_new_seed: Button = $Panel/VBox/ActionsGrid/NewSeedButton
@onready var _btn_cycle_expr: Button = $Panel/VBox/ActionsGrid/CycleDroneExprButton
@onready var _btn_preview_dlg: Button = $Panel/VBox/ActionsGrid/PreviewDialogueButton
@onready var _btn_play_cutscene: Button = $Panel/VBox/ActionsGrid/PlayCutsceneButton
@onready var _btn_reset_prologue: Button = $Panel/VBox/ActionsGrid/ResetPrologueButton
@onready var _btn_valentine_letter: Button = $Panel/VBox/ActionsGrid/ValentineLetterButton
@onready var _btn_drone_bubble: Button = $Panel/VBox/ActionsGrid/DroneBubbleButton
@onready var _flags_label: Label = $Panel/VBox/FlagsLabel

const VALENTINE_TEXTS_PATH: String = "res://data/valentine/valentine_texts.json"

const DRONE_EXPRS: Array[String] = ["normal", "happy", "alert", "glitch", "debug"]
const DLG_SEQS: Array[String] = [
	"scene_1_1_prologue", "scene_1_2_black_invasion", "scene_1_3_drone_wakeup",
	"scene_1_4_rift_entry", "scene_1_5_boss_intro", "scene_1_6_boss_victory",
	"sanctuary_idle_marce", "sanctuary_idle_drone"
]
var _expr_idx: int = 0
var _dlg_idx: int = 0
@onready var _telemetry_label: Label = $Panel/VBox/TelemetryLabel
@onready var _btn_report: Button = $Panel/VBox/SaveReportButton


func _ready() -> void:
	visible = false
	GameState.is_qa_open = false
	_populate_categories()
	EventBus.qa_toggled.connect(_on_qa_toggled)
	EventBus.close_overlays_requested.connect(_on_close_requested)
	_btn_heal.pressed.connect(_on_heal_pressed)
	_btn_frag.pressed.connect(_on_fragments_pressed)
	_btn_sanctuary.pressed.connect(_on_go_sanctuary_pressed)
	_btn_rift.pressed.connect(_on_go_rift_pressed)
	_btn_boss.pressed.connect(_on_go_boss_pressed)
	_btn_reset_boss.pressed.connect(_on_reset_boss_pressed)
	_btn_toggle_dash.pressed.connect(_on_toggle_dash_pressed)
	_btn_cycle_diff.pressed.connect(_on_cycle_difficulty_pressed)
	_btn_clear_builds.pressed.connect(_on_clear_builds_pressed)
	_btn_new_seed.pressed.connect(_on_new_seed_pressed)
	_btn_cycle_expr.pressed.connect(_on_cycle_drone_expr_pressed)
	_btn_preview_dlg.pressed.connect(_on_preview_dialogue_pressed)
	_btn_play_cutscene.pressed.connect(_on_play_cutscene_pressed)
	_btn_reset_prologue.pressed.connect(_on_reset_prologue_pressed)
	_btn_valentine_letter.pressed.connect(_on_valentine_letter_pressed)
	_btn_drone_bubble.pressed.connect(_on_drone_bubble_pressed)
	_btn_report.pressed.connect(_on_save_report_pressed)


func _process(_delta: float) -> void:
	if visible:
		_refresh_stats()


func _populate_categories() -> void:
	_category_opt.clear()
	_category_opt.add_item("Gameplay")
	_category_opt.add_item("Visual")
	_category_opt.add_item("Audio")
	_category_opt.add_item("Colision")
	_category_opt.add_item("UI")


func _on_qa_toggled() -> void:
	visible = not visible
	GameState.is_qa_open = visible
	if visible:
		_status_label.text = ""
		_refresh_stats()
	else:
		get_viewport().gui_release_focus()


func _on_close_requested() -> void:
	if visible:
		visible = false
		GameState.is_qa_open = false
		get_viewport().gui_release_focus()


func _refresh_stats() -> void:
	var ps: PlayerState = GameState.player_state
	var scene_name: String = SceneRouter.current_scene_path.get_file()
	_scene_label.text = "Escena: %s" % (scene_name if not scene_name.is_empty() else "-")
	_fps_label.text = "FPS: %d" % Engine.get_frames_per_second()

	var player: Node2D = _find_player()
	if player != null:
		_pos_label.text = "San: (%.0f, %.0f)" % [player.global_position.x, player.global_position.y]
	else:
		_pos_label.text = "San: (-, -)"

	_stats_label.text = "HP: %d/%d | Ki: %d/%d | Frag: %d | Dron: %s" % [
		ps.hp, ps.max_hp, int(round(ps.ki)), int(round(ps.max_ki)), ps.fragments, GameState.drone_name
	]
	_flags_label.text = "Dif: %s | overclock=%s | Seed: %s | Story: %s | FF(%d): %s" % [
		GameState.difficulty_id,
		str(ps.has_dash_overclock),
		GameState.current_rift_seed if not GameState.current_rift_seed.is_empty() else "-",
		_format_story_flags(),
		GameState.feature_flags.size(),
		_format_flags()
	]
	_telemetry_label.text = "Telemetría: %s" % GameState.last_telemetry_status


func _format_story_flags() -> String:
	var active: Array[String] = []
	for key_variant: Variant in GameState.story_flags.keys():
		if bool(GameState.story_flags[key_variant]):
			active.append(str(key_variant))
	return ", ".join(active) if not active.is_empty() else "ninguno"


func _format_flags() -> String:
	if GameState.feature_flags.is_empty():
		return "offline"
	var active: Array[String] = []
	for key_variant: Variant in GameState.feature_flags.keys():
		if bool(GameState.feature_flags[key_variant]):
			active.append(str(key_variant))
	return ", ".join(active) if not active.is_empty() else "ninguno"


func _find_player() -> Node2D:
	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return null
	return players[0] as Node2D


func _on_heal_pressed() -> void:
	GameState.player_state.reset_vitals()
	_status_label.text = "HP/Ki restaurados al 100%"


func _on_fragments_pressed() -> void:
	GameState.player_state.add_fragments(50)
	_status_label.text = "+50 fragmentos agregados"


func _on_go_sanctuary_pressed() -> void:
	visible = false
	GameState.is_qa_open = false
	SceneRouter.change_scene(SANCTUARY_SCENE)


func _on_go_rift_pressed() -> void:
	visible = false
	GameState.is_qa_open = false
	SceneRouter.change_scene(RIFT_SCENE)


func _on_go_boss_pressed() -> void:
	visible = false
	GameState.is_qa_open = false
	SceneRouter.change_scene(BOSS_SCENE)


func _on_reset_boss_pressed() -> void:
	GameState.set_boss_1_defeated(false)
	SaveManager.save_game(GameState.build_save_dict())
	_status_label.text = "Progreso de Jefe 01 reiniciado"


func _on_toggle_dash_pressed() -> void:
	GameState.player_state.has_dash_overclock = not GameState.player_state.has_dash_overclock
	_status_label.text = "overclock.sys = %s" % str(GameState.player_state.has_dash_overclock)
	_refresh_stats()


func _on_cycle_difficulty_pressed() -> void:
	var idx: int = GameState.DIFFICULTY_ORDER.find(GameState.difficulty_id)
	var next_idx: int = (idx + 1) % GameState.DIFFICULTY_ORDER.size()
	GameState.set_difficulty(GameState.DIFFICULTY_ORDER[next_idx])
	_status_label.text = "Dificultad = %s" % GameState.difficulty_id
	_refresh_stats()


func _on_clear_builds_pressed() -> void:
	var controllers: Array[Node] = get_tree().get_nodes_in_group("build_controller")
	if not controllers.is_empty() and controllers[0].has_method("clear_all_props"):
		controllers[0].call("clear_all_props")
	else:
		GameState.sanctuary_placed_props.clear()
		SaveManager.save_game(GameState.build_save_dict())
	_status_label.text = "Construcciones del Santuario limpiadas"


func _on_new_seed_pressed() -> void:
	var next_seed: String = GameState.generate_new_rift_seed()
	_status_label.text = "Seed generada: %s" % next_seed
	visible = false
	GameState.is_qa_open = false
	get_viewport().gui_release_focus()
	SceneRouter.change_scene(RIFT_SCENE)


func _on_cycle_drone_expr_pressed() -> void:
	var expr: String = DRONE_EXPRS[_expr_idx % DRONE_EXPRS.size()]
	_expr_idx += 1
	EventBus.drone_expression_changed.emit(expr, 3.0)
	EventBus.drone_bubble_requested.emit("Visor: %s" % expr, 2.2)
	_status_label.text = "Visor dron = %s" % expr


func _on_preview_dialogue_pressed() -> void:
	var seq: String = DLG_SEQS[_dlg_idx % DLG_SEQS.size()]
	_dlg_idx += 1
	visible = false
	GameState.is_qa_open = false
	get_viewport().gui_release_focus()
	EventBus.dialogue_requested.emit(seq)


func _on_play_cutscene_pressed() -> void:
	visible = false
	GameState.is_qa_open = false
	get_viewport().gui_release_focus()
	EventBus.cutscene_requested.emit("cutscene_01_tajo")


func _on_reset_prologue_pressed() -> void:
	GameState.set_story_flag("prologue_completed", false)
	GameState.set_story_flag("marce_kidnapped", false)
	GameState.set_story_flag("drone_wakeup_seen", false)
	GameState.set_story_flag("portal_1_repaired", false)
	GameState.sanctuary_debris_cleared.clear()
	SaveManager.save_game(GameState.build_save_dict())
	visible = false
	GameState.is_qa_open = false
	get_viewport().gui_release_focus()
	SceneRouter.change_scene(SANCTUARY_SCENE)


func _on_valentine_letter_pressed() -> void:
	visible = false
	GameState.is_qa_open = false
	get_viewport().gui_release_focus()
	EventBus.valentine_overlay_requested.emit("main_letter")


func _on_drone_bubble_pressed() -> void:
	var msg: String = "Feliz 14 de febrero, mi amor ^_^"
	if FileAccess.file_exists(VALENTINE_TEXTS_PATH):
		var file: FileAccess = FileAccess.open(VALENTINE_TEXTS_PATH, FileAccess.READ)
		if file != null:
			var json: JSON = JSON.new()
			if json.parse(file.get_as_text()) == OK and json.data is Dictionary:
				var arr: Variant = (json.data as Dictionary).get("drone_ambient_bubbles", [])
				if arr is Array and not (arr as Array).is_empty():
					msg = str((arr as Array)[randi() % (arr as Array).size()])
			file.close()
	EventBus.drone_expression_changed.emit("happy", 3.2)
	EventBus.drone_bubble_requested.emit(msg, 3.4)
	_status_label.text = "Burbuja: %s" % msg


func _on_save_report_pressed() -> void:
	var category: String = _category_opt.get_item_text(_category_opt.selected)
	var note: String = _note_input.text.strip_edges()
	var player: Node2D = _find_player()
	var pos: Vector2 = player.global_position if player != null else Vector2.ZERO
	var report: Dictionary = {
		"timestamp": Time.get_datetime_string_from_system(true, false) + "Z",
		"scene": SceneRouter.current_scene_path,
		"category": category,
		"note": note,
		"player_pos": [snappedf(pos.x, 0.1), snappedf(pos.y, 0.1)],
		"hp": GameState.player_state.hp,
		"ki": int(round(GameState.player_state.ki)),
		"fragments": GameState.player_state.fragments,
		"rift_seed": GameState.current_rift_seed
	}

	var ok: bool = _append_jsonl(report)
	if ok:
		_note_input.text = ""
		_status_label.text = "Reporte guardado en qa_reports.jsonl"
		_notify_supabase_async(report)
	else:
		_status_label.text = "Error al guardar reporte"


func _append_jsonl(payload: Dictionary) -> bool:
	var file: FileAccess = null
	if FileAccess.file_exists(REPORT_LOG_PATH):
		file = FileAccess.open(REPORT_LOG_PATH, FileAccess.READ_WRITE)
		if file != null:
			file.seek_end()
	else:
		file = FileAccess.open(REPORT_LOG_PATH, FileAccess.WRITE)

	if file == null:
		return false

	file.store_line(JSON.stringify(payload))
	file.close()
	return true


func _notify_supabase_async(report: Dictionary) -> void:
	if SupabaseClient == null or not SupabaseClient.is_configured():
		return
	SupabaseClient.call_deferred("submit_qa_report", report)
