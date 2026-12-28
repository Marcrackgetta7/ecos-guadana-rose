extends Node2D

const KENNEY_TEX: Texture2D = preload("res://assets/tilesets/kenney_1bit_platformer_packed.png")
const DRONE_SCENE: PackedScene = preload("res://entities/player/DroneEco.tscn")
const SLIME_SCENE: PackedScene = preload("res://entities/enemies/EnemyGlitchSlime.tscn")
const SENTINEL_SCENE: PackedScene = preload("res://entities/enemies/EnemyKiSentinel.tscn")
const TURRET_SCENE: PackedScene = preload("res://entities/enemies/EnemyRiftTurret.tscn")
const HAZARD_SCRIPT: Script = preload("res://world/interactables/hazard_spikes.gd")
const CHEST_CLOSED_TEX: Texture2D = preload("res://assets/tilesets/mini_dungeon/objects/Chest_Closed.png")
const CHEST_OPEN_TEX: Texture2D = preload("res://assets/tilesets/mini_dungeon/objects/Chest_Open_Empty.png")
const SANCTUARY_SCENE: String = "res://world/sanctuary/SanctuaryHub.tscn"
const BOSS_SCENE: String = "res://world/bosses/BossArena01.tscn"

const TILE_SIZE: Vector2i = Vector2i(16, 16)
const LEVEL_HEIGHT: int = 18
const WORLD_WALLS_BIT: int = 1
const WORLD_ONEWAY_BIT: int = 2
const ENEMY_HITBOX_BIT: int = 128
const PLAYER_HURTBOX_BIT: int = 256
const PIT_KILL_Y: float = 304.0
const CHEST_FRAGMENT_REWARD: int = 25
const CHEST_HP_HEAL: int = 30

const SOLID_TILE: Vector2i = Vector2i(10, 0)
const WALL_TILE: Vector2i = Vector2i(11, 0)
const ONEWAY_TILE: Vector2i = Vector2i(5, 4)
const MODULE_POOL: Array[String] = ["spike_bridge", "double_catwalk", "void_gaps", "circuit_bunker", "corrupt_stairs"]

@onready var _backdrop: Node2D = $BackdropLayer
@onready var _far_parallax: Parallax2D = $FarParallax
@onready var _mid_parallax: Parallax2D = $MidParallax
@onready var _walls_layer: TileMapLayer = $WallsLayer
@onready var _oneway_layer: TileMapLayer = $OnewayLayer
@onready var _decor_layer: TileMapLayer = $DecorLayer
@onready var _hazards_root: Node2D = $HazardsRoot
@onready var _enemies_root: Node2D = $EnemiesRoot
@onready var _ambush_root: Node2D = $AmbushRoot
@onready var _ambush_barrier: StaticBody2D = $AmbushBarrier
@onready var _chest_root: Node2D = $RewardChest
@onready var _chest_sprite: Sprite2D = $RewardChest/Sprite2D
@onready var _chest_zone: Area2D = $RewardChest/InteractZone
@onready var _boss_portal: Node2D = $BossPortal
@onready var _boss_portal_zone: Area2D = $BossPortal/InteractZone
@onready var _return_portal: Node2D = $ReturnPortal
@onready var _return_portal_zone: Area2D = $ReturnPortal/InteractZone
@onready var _player: CharacterBody2D = $PlayerSide
@onready var _camera: Camera2D = $PlayerSide/Camera2D

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _seed_str: String = ""
var _level_width: int = 130
var _checkpoints: Array[Vector2] = []
var _checkpoint_pos: Vector2 = Vector2(48, 200)
var _highest_checkpoint: int = 0
var _ambush_trigger_x: float = 0.0
var _ambush_start_x: int = 0
var _ambush_variant: int = 0
var _goal_x: float = 0.0
var _ambush_started: bool = false
var _ambush_cleared: bool = false
var _ambush_alive: int = 0
var _chest_opened: bool = false
var _goal_reported: bool = false
var _run_start_msec: int = 0


func _ready() -> void:
	_run_start_msec = Time.get_ticks_msec()
	_seed_str = GameState.ensure_rift_seed()
	_rng.seed = hash(_seed_str)

	var tileset: TileSet = _build_tileset()
	_walls_layer.tile_set = tileset
	_oneway_layer.tile_set = tileset
	_decor_layer.tile_set = tileset
	_generate_procedural_rift()
	_build_corrupted_background()
	_build_ambush_barrier()
	_setup_camera_and_interactables()
	_spawn_drone()
	AudioManager.play_bgm(&"bgm_rift_01")
	EventBus.rift_status_changed.emit("Grieta 01 [%s] · 0%%" % _seed_str, true)
	if not bool(GameState.story_flags.get("rift_1_intro_seen", false)):
		GameState.set_story_flag("rift_1_intro_seen", true)
		EventBus.dialogue_requested.emit("scene_1_4_rift_entry")


func _spawn_drone() -> void:
	var drone: Node2D = DRONE_SCENE.instantiate() as Node2D
	if drone == null:
		return
	add_child(drone)
	drone.call("set_target", _player)
	drone.global_position = _player.global_position + Vector2(-16.0, -16.0)


func _exit_tree() -> void:
	EventBus.rift_status_changed.emit("", false)


func _process(_delta: float) -> void:
	if not is_instance_valid(_player):
		return
	_update_checkpoints()
	if not _ambush_started and _player.global_position.x >= _ambush_trigger_x:
		_start_ambush()

	if _player.global_position.y > PIT_KILL_Y:
		var died: bool = bool(_player.call("take_hazard_damage", 18, _checkpoint_pos))
		if died:
			_send_telemetry(false)
			SceneRouter.reload_current_scene()
			return

	if _ambush_started and not _ambush_cleared:
		EventBus.rift_status_changed.emit("Emboscada [%s] · Enemigos: %d" % [_seed_str, _ambush_alive], true)
	else:
		var pct: int = clampi(int(round((_player.global_position.x / maxf(1.0, _goal_x)) * 100.0)), 0, 100)
		EventBus.rift_status_changed.emit("Grieta 01 [%s] · %d%%" % [_seed_str, pct], true)
		if not _goal_reported and _player.global_position.x >= _goal_x:
			_goal_reported = true
			_send_telemetry(true)


func _generate_procedural_rift() -> void:
	_walls_layer.clear()
	_oneway_layer.clear()
	_decor_layer.clear()
	_walls_layer.modulate = Color(0.16, 0.45, 0.62, 1.0)
	_oneway_layer.modulate = Color(0.95, 0.24, 0.56, 1.0)
	_checkpoints.clear()

	# Left boundary wall
	for y: int in range(LEVEL_HEIGHT):
		_walls_layer.set_cell(Vector2i(0, y), 0, WALL_TILE)

	var cursor_x: int = 1
	# Segment 0 (Fixed Entry: 20 tiles)
	_checkpoints.append(Vector2((cursor_x + 2) * 16.0, 200.0))
	_fill_floor(cursor_x, cursor_x + 19)
	_spawn_enemy(SLIME_SCENE, cursor_x + 14, 13, false)
	cursor_x += 20

	# Segments 1 & 2 (2 unique modules from pool of 5, 28 tiles each)
	var pool: Array[String] = MODULE_POOL.duplicate()
	for _seg: int in range(2):
		var pick_idx: int = _rng.randi_range(0, pool.size() - 1)
		var mod_name: String = pool[pick_idx]
		pool.remove_at(pick_idx)
		_checkpoints.append(Vector2((cursor_x + 1) * 16.0, 200.0))
		_build_module(mod_name, cursor_x)
		cursor_x += 28

	# Segment 3 (Procedural Ambush: 30 tiles, 2 arena variants)
	_ambush_start_x = cursor_x
	_ambush_variant = _rng.randi_range(0, 1)
	_checkpoints.append(Vector2((cursor_x + 1) * 16.0, 200.0))
	_fill_floor(cursor_x, cursor_x + 29)
	if _ambush_variant == 0:
		_fill_oneway(cursor_x + 6, cursor_x + 11, 11)
		_fill_oneway(cursor_x + 17, cursor_x + 22, 11)
	else:
		_fill_oneway(cursor_x + 5, cursor_x + 9, 12)
		_fill_oneway(cursor_x + 12, cursor_x + 17, 10)
		_fill_oneway(cursor_x + 20, cursor_x + 24, 12)
	_ambush_trigger_x = float(cursor_x + 5) * 16.0
	_ambush_barrier.position = Vector2(float(cursor_x + 27) * 16.0, 160.0)
	cursor_x += 30

	# Segment 4 (Fixed Pre-Anchor Goal: 22 tiles)
	_checkpoints.append(Vector2((cursor_x + 1) * 16.0, 200.0))
	_fill_floor(cursor_x, cursor_x + 21)
	_chest_root.position = Vector2(float(cursor_x + 5) * 16.0, 216.0)
	_boss_portal.position = Vector2(float(cursor_x + 12) * 16.0, 200.0)
	_return_portal.position = Vector2(float(cursor_x + 17) * 16.0, 200.0)
	_goal_x = float(cursor_x + 4) * 16.0
	cursor_x += 22

	# Right boundary wall
	for y: int in range(LEVEL_HEIGHT):
		_walls_layer.set_cell(Vector2i(cursor_x, y), 0, WALL_TILE)
	_level_width = cursor_x + 1
	_checkpoint_pos = _checkpoints[0]
	_player.position = _checkpoints[0]


func _build_module(mod_name: String, x0: int) -> void:
	# Standard 2-tile seam floor at both ends guaranteeing smooth transitions
	_fill_floor(x0, x0 + 2)
	_fill_floor(x0 + 25, x0 + 27)
	match mod_name:
		"spike_bridge":
			_fill_floor(x0 + 5, x0 + 11)
			_fill_floor(x0 + 14, x0 + 22)
			_fill_oneway(x0 + 7, x0 + 10, 11)
			_spawn_spikes(x0 + 8)
			_spawn_spikes(x0 + 17)
			_spawn_spikes(x0 + 18)
			_spawn_enemy(SLIME_SCENE, x0 + 6, 13, false)
			_spawn_enemy(SLIME_SCENE, x0 + 20, 13, false)
			_spawn_enemy(SENTINEL_SCENE, x0 + 13, 8, false)
		"double_catwalk":
			_fill_floor(x0 + 3, x0 + 24)
			_fill_oneway(x0 + 6, x0 + 13, 11)
			_fill_oneway(x0 + 15, x0 + 22, 9)
			_spawn_enemy(SLIME_SCENE, x0 + 10, 13, false)
			_spawn_enemy(TURRET_SCENE, x0 + 19, 8, false)
		"void_gaps":
			_fill_floor(x0 + 6, x0 + 11)
			_fill_floor(x0 + 15, x0 + 21)
			_fill_oneway(x0 + 12, x0 + 14, 12)
			_spawn_enemy(SENTINEL_SCENE, x0 + 9, 8, false)
			_spawn_enemy(SENTINEL_SCENE, x0 + 18, 8, false)
		"circuit_bunker":
			_fill_floor(x0 + 3, x0 + 24)
			_walls_layer.set_cell(Vector2i(x0 + 9, 13), 0, SOLID_TILE)
			_walls_layer.set_cell(Vector2i(x0 + 17, 12), 0, SOLID_TILE)
			_walls_layer.set_cell(Vector2i(x0 + 17, 13), 0, SOLID_TILE)
			_spawn_enemy(TURRET_SCENE, x0 + 12, 13, false)
			_spawn_enemy(TURRET_SCENE, x0 + 21, 13, false)
			_spawn_enemy(SLIME_SCENE, x0 + 6, 13, false)
		"corrupt_stairs":
			_fill_floor(x0 + 3, x0 + 24)
			_fill_oneway(x0 + 5, x0 + 8, 12)
			_fill_oneway(x0 + 10, x0 + 14, 10)
			_fill_oneway(x0 + 16, x0 + 20, 12)
			_spawn_spikes(x0 + 11)
			_spawn_spikes(x0 + 12)
			_spawn_enemy(SLIME_SCENE, x0 + 6, 13, false)
			_spawn_enemy(SENTINEL_SCENE, x0 + 13, 6, false)
			_spawn_enemy(TURRET_SCENE, x0 + 19, 11, false)


func _start_ambush() -> void:
	_ambush_started = true
	_ambush_alive = 0
	var x0: int = _ambush_start_x
	_spawn_ambush_enemy(SLIME_SCENE, x0 + 10, 13, false)
	_spawn_ambush_enemy(SENTINEL_SCENE, x0 + 15, 7, false)
	_spawn_ambush_enemy(TURRET_SCENE, x0 + 22, 13, true)
	if GameState.difficulty_id == "cuphead":
		_spawn_ambush_enemy(SLIME_SCENE, x0 + 18, 10, false)
	EventBus.drone_expression_changed.emit("alert", 0.0)
	EventBus.hud_toast_requested.emit("¡Emboscada del Firewall!")


func _spawn_ambush_enemy(scene: PackedScene, tx: int, ty: int, elite: bool) -> void:
	var enemy: Node2D = _spawn_enemy(scene, tx, ty, elite, _ambush_root)
	if enemy != null:
		_ambush_alive += 1
		enemy.tree_exited.connect(_on_ambush_enemy_removed)


func _spawn_enemy(scene: PackedScene, tx: int, ty: int, elite: bool, parent_node: Node2D = null) -> Node2D:
	var enemy: Node2D = scene.instantiate() as Node2D
	if enemy == null:
		return null
	enemy.position = Vector2((float(tx) + 0.5) * 16.0, (float(ty) + 0.5) * 16.0)
	if parent_node != null:
		parent_node.add_child(enemy)
	else:
		_enemies_root.add_child(enemy)
	if elite and enemy.has_method("configure_as_elite"):
		enemy.call("configure_as_elite")
	return enemy


func _on_ambush_enemy_removed() -> void:
	if not is_inside_tree() or _ambush_cleared:
		return
	_ambush_alive = maxi(0, _ambush_alive - 1)
	if _ambush_alive <= 0:
		_ambush_cleared = true
		_ambush_barrier.queue_free()
		AudioManager.play_sfx(&"sfx_unlock_major")
		EventBus.drone_expression_changed.emit("happy", 3.0)
		EventBus.hud_toast_requested.emit("¡Firewall derribado!")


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
	for c: Vector2i in [SOLID_TILE, WALL_TILE, ONEWAY_TILE]:
		source.create_tile(c)
	tileset.add_source(source, 0)
	var half: float = float(TILE_SIZE.x) * 0.5
	var full_poly: PackedVector2Array = PackedVector2Array([Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half)])
	for c: Vector2i in [SOLID_TILE, WALL_TILE]:
		var td: TileData = source.get_tile_data(c, 0)
		if td != null:
			td.add_collision_polygon(0)
			td.set_collision_polygon_points(0, 0, full_poly)
	var ow_poly: PackedVector2Array = PackedVector2Array([Vector2(-half, -half), Vector2(half, -half), Vector2(half, 0.0), Vector2(-half, 0.0)])
	var pd: TileData = source.get_tile_data(ONEWAY_TILE, 0)
	if pd != null:
		pd.add_collision_polygon(1)
		pd.set_collision_polygon_points(1, 0, ow_poly)
		pd.set_collision_polygon_one_way(1, 0, true)
	return tileset


func _build_corrupted_background() -> void:
	var grad: Gradient = Gradient.new()
	grad.colors = PackedColorArray([Color(0.043137, 0.043137, 0.070588, 1.0), Color(0.101961, 0.062745, 0.149020, 1.0)])
	var grad_tex: GradientTexture2D = GradientTexture2D.new()
	grad_tex.gradient = grad
	grad_tex.fill_from = Vector2(0.0, 0.0)
	grad_tex.fill_to = Vector2(0.0, 1.0)
	var sky: Sprite2D = Sprite2D.new()
	sky.texture = grad_tex
	sky.centered = false
	sky.scale = Vector2(float(_level_width * TILE_SIZE.x) / 64.0, 5.0)
	_backdrop.add_child(sky)

	for mx: float in [40.0, 150.0, 290.0, 410.0]:
		var m: ColorRect = ColorRect.new()
		m.position = Vector2(mx, 70.0)
		m.size = Vector2(38.0, 220.0)
		m.color = Color(0.085, 0.065, 0.135, 0.72)
		_far_parallax.add_child(m)
	var crack: Line2D = Line2D.new()
	crack.width = 2.5
	crack.default_color = Color(1.0, 0.164706, 0.521569, 0.38)
	crack.points = PackedVector2Array([Vector2(180, 0), Vector2(215, 65), Vector2(205, 115), Vector2(250, 195)])
	_far_parallax.add_child(crack)

	for px: float in [80.0, 240.0, 390.0]:
		var p: ColorRect = ColorRect.new()
		p.position = Vector2(px, 90.0)
		p.size = Vector2(22.0, 200.0)
		p.color = Color(0.086275, 0.086275, 0.164706, 0.85)
		_mid_parallax.add_child(p)
		var trace: Line2D = Line2D.new()
		trace.width = 1.0
		trace.default_color = Color(0.0, 0.898039, 1.0, 0.24) if int(px) % 160 == 80 else Color(1.0, 0.164706, 0.521569, 0.24)
		trace.points = PackedVector2Array([Vector2(px + 11.0, 96.0), Vector2(px + 11.0, 260.0)])
		_mid_parallax.add_child(trace)


func _fill_floor(x_start: int, x_end: int) -> void:
	for x: int in range(x_start, x_end + 1):
		for y: int in range(14, LEVEL_HEIGHT):
			_walls_layer.set_cell(Vector2i(x, y), 0, SOLID_TILE if y == 14 else WALL_TILE)


func _fill_oneway(x_start: int, x_end: int, y: int) -> void:
	for x: int in range(x_start, x_end + 1):
		_oneway_layer.set_cell(Vector2i(x, y), 0, ONEWAY_TILE)


func _spawn_spikes(tile_x: int) -> void:
	var area: Area2D = Area2D.new()
	area.set_script(HAZARD_SCRIPT)
	area.collision_layer = ENEMY_HITBOX_BIT
	area.collision_mask = PLAYER_HURTBOX_BIT
	area.position = Vector2((float(tile_x) + 0.5) * 16.0, 14.0 * 16.0 - 5.0)
	var col: CollisionShape2D = CollisionShape2D.new()
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = Vector2(14.0, 8.0)
	col.shape = rect
	area.add_child(col)
	var poly: Polygon2D = Polygon2D.new()
	poly.color = Color(1.0, 0.164706, 0.521569, 1.0)
	poly.polygon = PackedVector2Array([Vector2(-7, 5), Vector2(-4, -5), Vector2(-1, 5), Vector2(0, -6), Vector2(2, 5), Vector2(5, -5), Vector2(7, 5)])
	area.add_child(poly)
	_hazards_root.add_child(area)


func _build_ambush_barrier() -> void:
	var col: CollisionShape2D = CollisionShape2D.new()
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = Vector2(12.0, 130.0)
	col.shape = rect
	_ambush_barrier.add_child(col)
	var glow: ColorRect = ColorRect.new()
	glow.position = Vector2(-5.0, -65.0)
	glow.size = Vector2(10.0, 130.0)
	glow.color = Color(1.0, 0.164706, 0.521569, 0.72)
	FxHelper.apply_glitch_rift_shader(glow, Color(1.0, 0.164706, 0.521569, 1.0), 0.42, 0.22)
	_ambush_barrier.add_child(glow)


func _update_checkpoints() -> void:
	for i: int in range(_highest_checkpoint + 1, _checkpoints.size()):
		if _player.global_position.x >= _checkpoints[i].x:
			_highest_checkpoint = i
			_checkpoint_pos = _checkpoints[i]


func _setup_camera_and_interactables() -> void:
	_camera.enabled = true
	_camera.zoom = Vector2(1.0, 1.0)
	_camera.make_current()
	if _player.has_method("set_camera_limits"):
		_player.call("set_camera_limits", 0, 0, _level_width * TILE_SIZE.x, LEVEL_HEIGHT * TILE_SIZE.y)
	FxHelper.attach_camera_shaker(_camera)

	var sparks: CPUParticles2D = CPUParticles2D.new()
	sparks.amount = 18
	sparks.lifetime = 2.6
	sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	sparks.emission_rect_extents = Vector2(240.0, 130.0)
	sparks.gravity = Vector2(-8.0, -6.0)
	sparks.initial_velocity_min = 4.0
	sparks.initial_velocity_max = 12.0
	sparks.color = Color(1.0, 0.25, 0.6, 0.45)
	_camera.add_child(sparks)

	_chest_sprite.texture = _make_atlas(CHEST_CLOSED_TEX, Rect2(0, 16, 16, 16))
	_chest_zone.connect("interacted", _on_chest_interacted)
	_boss_portal_zone.connect("interacted", _on_boss_portal_interacted)
	_return_portal_zone.connect("interacted", _on_return_portal_interacted)
	_apply_portal_glitch(_boss_portal, Color(1.0, 0.164706, 0.521569, 1.0))
	_apply_portal_glitch(_return_portal, Color(0.0, 0.898039, 1.0, 1.0))
	var overlays: Array[Node] = get_tree().get_nodes_in_group("world_label_overlay")
	if not overlays.is_empty():
		var ov: Node = overlays[0]
		ov.call("register_label", "rift_chest", _chest_root, "Cofre", Vector2(0.0, -18.0), Color(0.960784, 0.721569, 0.180392, 1.0), "tag")
		ov.call("register_label", "rift_boss", _boss_portal, "Anclaje 01 · Jefe", Vector2(0.0, -22.0), Color(1.0, 0.45, 0.72, 1.0), "tag")
		ov.call("register_label", "rift_return", _return_portal, "Volver al Santuario", Vector2(0.0, -22.0), Color(0.0, 0.898039, 1.0, 1.0), "tag")


func _on_chest_interacted(_interactor: Node2D) -> void:
	if _chest_opened:
		return
	_chest_opened = true
	_chest_sprite.texture = _make_atlas(CHEST_OPEN_TEX, Rect2(48, 0, 16, 32))
	_chest_sprite.position = Vector2(0, -8)
	_chest_zone.set_deferred("monitorable", false)
	_chest_zone.set_deferred("monitoring", false)
	GameState.player_state.add_fragments(CHEST_FRAGMENT_REWARD)
	GameState.player_state.heal(CHEST_HP_HEAL)
	AudioManager.play_sfx(&"sfx_ui_confirm")
	EventBus.hud_toast_requested.emit("+%d Fragmentos · +%d HP" % [CHEST_FRAGMENT_REWARD, CHEST_HP_HEAL])


func _on_boss_portal_interacted(_interactor: Node2D) -> void:
	SaveManager.save_game(GameState.build_save_dict())
	AudioManager.play_sfx(&"sfx_ui_confirm")
	SceneRouter.change_scene(BOSS_SCENE)


func _on_return_portal_interacted(_interactor: Node2D) -> void:
	SaveManager.save_game(GameState.build_save_dict())
	AudioManager.play_sfx(&"sfx_ui_confirm")
	EventBus.hud_toast_requested.emit("Partida guardada")
	SceneRouter.change_scene(SANCTUARY_SCENE)


func _send_telemetry(victory: bool) -> void:
	var duration_sec: int = int(maxf(1.0, float(Time.get_ticks_msec() - _run_start_msec) / 1000.0))
	SupabaseClient.call_deferred("submit_telemetry_run", {
		"biome_id": "rift_01",
		"rift_seed": _seed_str,
		"duration_seconds": duration_sec,
		"victory": victory,
		"boss_name": ""
	})


func _apply_portal_glitch(portal_root: Node2D, tint: Color) -> void:
	if portal_root == null:
		return
	for child: Node in portal_root.get_children():
		if child is Polygon2D or child is ColorRect or child is Sprite2D:
			FxHelper.apply_glitch_rift_shader(child as CanvasItem, tint, 0.35, 0.16)


func _make_atlas(sheet: Texture2D, region: Rect2) -> AtlasTexture:
	var atlas: AtlasTexture = AtlasTexture.new()
	atlas.atlas = sheet
	atlas.region = region
	return atlas
