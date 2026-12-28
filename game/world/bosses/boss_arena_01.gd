extends Node2D

const KENNEY_TEX: Texture2D = preload("res://assets/tilesets/kenney_1bit_platformer_packed.png")
const DRONE_SCENE: PackedScene = preload("res://entities/player/DroneEco.tscn")
const INTERACT_SCRIPT: Script = preload("res://world/interactables/interactable_spot.gd")
const SANCTUARY_SCENE: String = "res://world/sanctuary/SanctuaryHub.tscn"
const BOSS_SCENE: String = "res://world/bosses/BossArena01.tscn"

const TILE_SIZE: Vector2i = Vector2i(16, 16)
const ARENA_WIDTH: int = 30
const ARENA_HEIGHT: int = 17
const WORLD_WALLS_BIT: int = 1
const WORLD_ONEWAY_BIT: int = 2
const INTERACTABLE_BIT: int = 512

const SOLID_TILE: Vector2i = Vector2i(10, 0)
const WALL_TILE: Vector2i = Vector2i(11, 0)
const ONEWAY_TILE: Vector2i = Vector2i(5, 4)

@onready var _backdrop: Node2D = $BackdropLayer
@onready var _outer_beam: ColorRect = $AnchorPillar/OuterBeam
@onready var _core_beam: ColorRect = $AnchorPillar/CoreBeam
@onready var _solid_layer: TileMapLayer = $SolidLayer
@onready var _oneway_layer: TileMapLayer = $OneWayLayer
@onready var _pickups_root: Node2D = $PickupsRoot
@onready var _camera: Camera2D = $PlayerSide/Camera2D
@onready var _boss: CharacterBody2D = $Boss01Echo
@onready var _portal_root: Node2D = $ReturnPortal
@onready var _portal_zone: Area2D = $ReturnPortal/InteractZone
@onready var _retry_layer: CanvasLayer = $RetryLayer
@onready var _retry_btn: Button = $RetryLayer/Center/Panel/VBox/RetryButton
@onready var _sanctuary_btn: Button = $RetryLayer/Center/Panel/VBox/SanctuaryButton

var _run_start_msec: int = 0
var _anchor_active: bool = true
var _pulse_t: float = 0.0
var _got_dash_pickup: bool = false
var _got_ball_pickup: bool = false


func _ready() -> void:
	_run_start_msec = Time.get_ticks_msec()
	var tileset: TileSet = _build_tileset()
	_solid_layer.tile_set = tileset
	_oneway_layer.tile_set = tileset
	_build_anchor_background()
	FxHelper.apply_glitch_rift_shader(_outer_beam, Color(1.0, 0.164706, 0.521569, 1.0), 0.30, 0.16)
	FxHelper.apply_glitch_rift_shader(_core_beam, Color(1.0, 0.164706, 0.521569, 1.0), 0.42, 0.18)
	_populate_arena()
	_setup_camera_portal_and_retry()
	_spawn_drone()
	EventBus.boss_defeated.connect(_on_boss_defeated)
	EventBus.player_died.connect(_on_player_died)
	AudioManager.play_bgm(&"bgm_boss_01")
	EventBus.boss_encounter_started.emit("El Centinela del Tajo", int(_boss.get("max_hp")))
	if not bool(GameState.story_flags.get("boss_1_intro_seen", false)):
		GameState.set_story_flag("boss_1_intro_seen", true)
		EventBus.dialogue_requested.emit("scene_1_5_boss_intro")
	else:
		EventBus.hud_toast_requested.emit("ALERTA: COMPRESIÓN DIMENSIONAL 2D")


func _spawn_drone() -> void:
	var drone: Node2D = DRONE_SCENE.instantiate() as Node2D
	if drone == null:
		return
	add_child(drone)
	var player: Node2D = get_node_or_null("PlayerSide") as Node2D
	if player != null:
		drone.call("set_target", player)
		drone.global_position = player.global_position + Vector2(-16.0, -16.0)
	drone.call("set_default_expression", "alert")


func _exit_tree() -> void:
	if EventBus.player_died.is_connected(_on_player_died):
		EventBus.player_died.disconnect(_on_player_died)


func _process(delta: float) -> void:
	if _anchor_active:
		_pulse_t += delta
		var alpha_pulse: float = 0.14 + sin(_pulse_t * 3.0) * 0.06
		_outer_beam.color.a = alpha_pulse
		_core_beam.color.a = 0.28 + sin(_pulse_t * 4.5) * 0.10


func _build_anchor_background() -> void:
	var grad: Gradient = Gradient.new()
	grad.colors = PackedColorArray([Color(0.043137, 0.043137, 0.070588, 1.0), Color(0.117647, 0.058824, 0.160784, 1.0)])
	var grad_tex: GradientTexture2D = GradientTexture2D.new()
	grad_tex.gradient = grad
	grad_tex.fill_from = Vector2(0.0, 0.0)
	grad_tex.fill_to = Vector2(0.0, 1.0)
	var sky: Sprite2D = Sprite2D.new()
	sky.texture = grad_tex
	sky.centered = false
	sky.scale = Vector2(8.0, 4.5)
	_backdrop.add_child(sky)

	for px: float in [64.0, 152.0, 328.0, 416.0]:
		var pillar: ColorRect = ColorRect.new()
		pillar.position = Vector2(px - 10.0, 24.0)
		pillar.size = Vector2(20.0, 232.0)
		pillar.color = Color(0.086, 0.078, 0.145, 0.65)
		_backdrop.add_child(pillar)
		var line: ColorRect = ColorRect.new()
		line.position = Vector2(px - 1.0, 32.0)
		line.size = Vector2(2.0, 210.0)
		line.color = Color(0.0, 0.898039, 1.0, 0.20)
		_backdrop.add_child(line)

	var sparks: CPUParticles2D = CPUParticles2D.new()
	sparks.amount = 18
	sparks.lifetime = 2.4
	sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	sparks.emission_rect_extents = Vector2(230.0, 120.0)
	sparks.position = Vector2(240.0, 140.0)
	sparks.gravity = Vector2(0.0, -18.0)
	sparks.color = Color(1.0, 0.22, 0.56, 0.42)
	_backdrop.add_child(sparks)


func _build_tileset() -> TileSet:
	var tileset: TileSet = TileSet.new()
	tileset.tile_size = TILE_SIZE
	tileset.add_physics_layer()
	tileset.set_physics_layer_collision_layer(0, WORLD_WALLS_BIT)
	tileset.set_physics_layer_collision_mask(0, 0)
	tileset.add_physics_layer()
	tileset.set_physics_layer_collision_layer(1, WORLD_ONEWAY_BIT)
	tileset.set_physics_layer_collision_mask(1, 0)

	var source: TileSetAtlasSource = TileSetAtlasSource.new()
	source.texture = KENNEY_TEX
	source.texture_region_size = TILE_SIZE
	for coords: Vector2i in [SOLID_TILE, WALL_TILE, ONEWAY_TILE]:
		source.create_tile(coords)
	tileset.add_source(source, 0)

	var half: float = float(TILE_SIZE.x) * 0.5
	var full_poly: PackedVector2Array = PackedVector2Array([Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half)])
	for coords: Vector2i in [SOLID_TILE, WALL_TILE]:
		var data: TileData = source.get_tile_data(coords, 0)
		if data != null:
			data.add_collision_polygon(0)
			data.set_collision_polygon_points(0, 0, full_poly)

	var oneway_poly: PackedVector2Array = PackedVector2Array([Vector2(-half, -half), Vector2(half, -half), Vector2(half, 0.0), Vector2(-half, 0.0)])
	var plat_data: TileData = source.get_tile_data(ONEWAY_TILE, 0)
	if plat_data != null:
		plat_data.add_collision_polygon(1)
		plat_data.set_collision_polygon_points(1, 0, oneway_poly)
		plat_data.set_collision_polygon_one_way(1, 0, true)
	return tileset


func _populate_arena() -> void:
	_solid_layer.clear()
	_oneway_layer.clear()
	_solid_layer.modulate = Color(0.055, 0.55, 0.72, 1.0)
	_oneway_layer.modulate = Color(1.0, 0.165, 0.522, 1.0)

	for x: int in range(ARENA_WIDTH):
		_solid_layer.set_cell(Vector2i(x, ARENA_HEIGHT - 1), 0, SOLID_TILE)
		_solid_layer.set_cell(Vector2i(x, ARENA_HEIGHT - 2), 0, SOLID_TILE)
		_solid_layer.set_cell(Vector2i(x, 0), 0, WALL_TILE)
	for y: int in range(ARENA_HEIGHT):
		_solid_layer.set_cell(Vector2i(0, y), 0, WALL_TILE)
		_solid_layer.set_cell(Vector2i(ARENA_WIDTH - 1, y), 0, WALL_TILE)

	# Preserved exact platform heights (48 px side, 96 px center)
	for x: int in range(4, 9):
		_oneway_layer.set_cell(Vector2i(x, 12), 0, ONEWAY_TILE)
	for x: int in range(12, 18):
		_oneway_layer.set_cell(Vector2i(x, 9), 0, ONEWAY_TILE)
	for x: int in range(21, 26):
		_oneway_layer.set_cell(Vector2i(x, 12), 0, ONEWAY_TILE)


func _setup_camera_portal_and_retry() -> void:
	_camera.enabled = true
	_camera.zoom = Vector2(1.0, 1.0)
	_camera.limit_left = 0
	_camera.limit_top = 0
	_camera.limit_right = ARENA_WIDTH * TILE_SIZE.x
	_camera.limit_bottom = ARENA_HEIGHT * TILE_SIZE.y
	_camera.make_current()
	FxHelper.attach_camera_shaker(_camera)

	_portal_root.visible = false
	_portal_zone.set_deferred("monitoring", false)
	_portal_zone.set_deferred("monitorable", false)
	_portal_zone.connect("interacted", _on_return_portal_interacted)
	var overlays: Array[Node] = get_tree().get_nodes_in_group("world_label_overlay")
	if not overlays.is_empty():
		overlays[0].call("register_label", "boss_return_portal", _portal_root, "Volver al Santuario", Vector2(0.0, -24.0), Color(0.0, 0.898039, 1.0, 1.0), "tag")

	_retry_layer.visible = false
	_retry_btn.pressed.connect(_on_retry_pressed)
	_sanctuary_btn.pressed.connect(_on_retry_sanctuary_pressed)


func _on_boss_defeated(boss_name: String) -> void:
	_anchor_active = false
	_outer_beam.material = null
	_core_beam.material = null
	_outer_beam.color = Color(0.25, 0.22, 0.3, 0.08)
	_core_beam.color = Color(0.35, 0.32, 0.4, 0.12)
	_send_telemetry(true, boss_name)

	if GameState.is_boss_1_defeated():
		GameState.player_state.add_fragments(50)
		EventBus.hud_toast_requested.emit("¡Revancha superada! +50 Fragmentos")
		_unlock_return_portal()
	else:
		EventBus.hud_toast_requested.emit("Recoge las recompensas del Anclaje")
		_spawn_reward_pickup(Vector2(204.0, 224.0), "overclock", Color(0.0, 0.898039, 1.0, 1.0), "overclock.sys")
		_spawn_reward_pickup(Vector2(276.0, 224.0), "ball", Color(0.960784, 0.721569, 0.180392, 1.0), "Esfera #1")


func _spawn_reward_pickup(pos: Vector2, kind: String, tint: Color, label_text: String) -> void:
	var root: Node2D = Node2D.new()
	root.position = pos
	var poly: Polygon2D = Polygon2D.new()
	poly.color = tint
	poly.polygon = PackedVector2Array([Vector2(0, -9), Vector2(8, 0), Vector2(0, 9), Vector2(-8, 0)])
	root.add_child(poly)
	if kind == "ball":
		var star: Polygon2D = Polygon2D.new()
		star.color = Color(1.0, 0.165, 0.522, 1.0)
		star.polygon = PackedVector2Array([Vector2(0, -4), Vector2(3, 0), Vector2(0, 4), Vector2(-3, 0)])
		root.add_child(star)
	var lbl: Label = Label.new()
	lbl.text = label_text
	lbl.position = Vector2(-28.0, -24.0)
	lbl.scale = Vector2(0.7, 0.7)
	lbl.add_theme_color_override("font_color", tint)
	lbl.add_theme_color_override("font_outline_color", Color(0.043, 0.043, 0.071, 1.0))
	lbl.add_theme_constant_override("outline_size", 2)
	lbl.add_theme_font_size_override("font_size", 11)
	root.add_child(lbl)

	var zone: Area2D = Area2D.new()
	zone.set_script(INTERACT_SCRIPT)
	zone.collision_layer = INTERACTABLE_BIT
	zone.collision_mask = 0
	var col: CollisionShape2D = CollisionShape2D.new()
	var c: CircleShape2D = CircleShape2D.new()
	c.radius = 18.0
	col.shape = c
	zone.add_child(col)
	zone.connect("interacted", _on_pickup_collected.bind(kind, root))
	root.add_child(zone)
	_pickups_root.add_child(root)
	lbl.visible = false
	var overlays: Array[Node] = get_tree().get_nodes_in_group("world_label_overlay")
	if not overlays.is_empty():
		overlays[0].call("register_label", "pickup_%s" % kind, root, label_text, Vector2(0.0, -16.0), tint, "tag")


func _on_pickup_collected(_interactor: Node2D, kind: String, root: Node2D) -> void:
	if is_instance_valid(root):
		FxHelper.spawn_burst(self, root.global_position, Color(0.96, 0.85, 0.4, 1.0), 14)
		root.queue_free()
	if kind == "overclock":
		_got_dash_pickup = true
		GameState.player_state.unlock_dash_overclock()
	else:
		_got_ball_pickup = true
		GameState.player_state.add_dragon_ball(1)
	AudioManager.play_sfx(&"sfx_unlock_major")

	if _got_dash_pickup and _got_ball_pickup:
		GameState.set_story_flag("boss_1_defeated", true)
		SaveManager.save_game(GameState.build_save_dict())
		EventBus.drone_expression_changed.emit("happy", 4.0)
		EventBus.hud_toast_requested.emit("¡overclock.sys compilado (Dash sin coste de Ki) + Esfera #1!")
		if not bool(GameState.story_flags.get("boss_1_victory_seen", false)):
			GameState.set_story_flag("boss_1_victory_seen", true)
			EventBus.dialogue_requested.emit("scene_1_6_boss_victory")
		_unlock_return_portal()


func _unlock_return_portal() -> void:
	_portal_root.visible = true
	_portal_zone.set_deferred("monitoring", true)
	_portal_zone.set_deferred("monitorable", true)


func _on_player_died() -> void:
	_send_telemetry(false, "El Centinela del Tajo")
	get_tree().paused = true
	_retry_layer.visible = true


func _on_retry_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_confirm")
	get_viewport().gui_release_focus()
	get_tree().paused = false
	GameState.player_state.reset_vitals()
	SceneRouter.change_scene(BOSS_SCENE)


func _on_retry_sanctuary_pressed() -> void:
	AudioManager.play_sfx(&"sfx_ui_confirm")
	get_viewport().gui_release_focus()
	get_tree().paused = false
	GameState.player_state.reset_vitals()
	SceneRouter.change_scene(SANCTUARY_SCENE)


func _on_return_portal_interacted(_interactor: Node2D) -> void:
	SaveManager.save_game(GameState.build_save_dict())
	AudioManager.play_sfx(&"sfx_ui_confirm")
	EventBus.hud_toast_requested.emit("Partida guardada")
	SceneRouter.change_scene(SANCTUARY_SCENE)


func _send_telemetry(victory: bool, boss_name: String) -> void:
	var duration_sec: int = int(maxf(1.0, float(Time.get_ticks_msec() - _run_start_msec) / 1000.0))
	SupabaseClient.call_deferred("submit_telemetry_run", {
		"biome_id": "boss_arena_01",
		"rift_seed": "boss_01",
		"duration_seconds": duration_sec,
		"victory": victory,
		"boss_name": boss_name
	})
