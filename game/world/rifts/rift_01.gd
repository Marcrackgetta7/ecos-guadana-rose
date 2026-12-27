extends Node2D

const KENNEY_TEX: Texture2D = preload("res://assets/tilesets/kenney_1bit_platformer_packed.png")
const ENEMY_SIDE_SCENE: PackedScene = preload("res://entities/enemies/EnemySide.tscn")
const HAZARD_SCRIPT: Script = preload("res://world/interactables/hazard_spikes.gd")
const CHEST_CLOSED_TEX: Texture2D = preload("res://assets/tilesets/mini_dungeon/objects/Chest_Closed.png")
const CHEST_OPEN_TEX: Texture2D = preload("res://assets/tilesets/mini_dungeon/objects/Chest_Open_Empty.png")
const SANCTUARY_SCENE: String = "res://world/sanctuary/SanctuaryHub.tscn"
const BOSS_SCENE: String = "res://world/bosses/BossArena01.tscn"

const TILE_SIZE: Vector2i = Vector2i(16, 16)
const LEVEL_WIDTH: int = 120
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

const CHECKPOINTS: Array[Vector2] = [
	Vector2(48, 200),
	Vector2(480, 200),
	Vector2(1024, 200),
	Vector2(1536, 200)
]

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
@onready var _player: CharacterBody2D = $PlayerSide
@onready var _camera: Camera2D = $PlayerSide/Camera2D
@onready var _chest_sprite: Sprite2D = $RewardChest/Sprite2D
@onready var _chest_zone: Area2D = $RewardChest/InteractZone
@onready var _boss_portal_zone: Area2D = $BossPortal/InteractZone
@onready var _return_portal_zone: Area2D = $ReturnPortal/InteractZone

var _checkpoint_pos: Vector2 = CHECKPOINTS[0]
var _highest_checkpoint: int = 0
var _ambush_started: bool = false
var _ambush_cleared: bool = false
var _ambush_alive: int = 0
var _chest_opened: bool = false
var _goal_reported: bool = false
var _run_start_msec: int = 0


func _ready() -> void:
	_run_start_msec = Time.get_ticks_msec()
	var tileset: TileSet = _build_tileset()
	_walls_layer.tile_set = tileset
	_oneway_layer.tile_set = tileset
	_decor_layer.tile_set = tileset
	_build_corrupted_background()
	_populate_level()
	_build_ambush_barrier()
	_spawn_initial_enemies()
	_setup_camera_and_interactables()
	AudioManager.play_bgm(&"bgm_rift_01")
	EventBus.rift_status_changed.emit("Grieta 01 · Progreso 0%", true)


func _exit_tree() -> void:
	EventBus.rift_status_changed.emit("", false)


func _process(_delta: float) -> void:
	if not is_instance_valid(_player):
		return

	_update_checkpoints()
	if not _ambush_started and _player.global_position.x >= 68.0 * 16.0:
		_start_ambush()

	if _player.global_position.y > PIT_KILL_Y:
		var died: bool = bool(_player.call("take_hazard_damage", 18, _checkpoint_pos))
		if died:
			_send_telemetry(false)
			SceneRouter.reload_current_scene()
			return

	if _ambush_started and not _ambush_cleared:
		EventBus.rift_status_changed.emit("Emboscada · Enemigos: %d" % _ambush_alive, true)
	else:
		var pct: int = clampi(int(round((_player.global_position.x / float((LEVEL_WIDTH - 6) * TILE_SIZE.x)) * 100.0)), 0, 100)
		EventBus.rift_status_changed.emit("Grieta 01 · Progreso %d%%" % pct, true)
		if not _goal_reported and _player.global_position.x >= 100.0 * 16.0:
			_goal_reported = true
			_send_telemetry(true)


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
	var full_poly: PackedVector2Array = PackedVector2Array([
		Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half)
	])
	for c: Vector2i in [SOLID_TILE, WALL_TILE]:
		var td: TileData = source.get_tile_data(c, 0)
		if td != null:
			td.add_collision_polygon(0)
			td.set_collision_polygon_points(0, 0, full_poly)

	var oneway_poly: PackedVector2Array = PackedVector2Array([
		Vector2(-half, -half), Vector2(half, -half), Vector2(half, 0.0), Vector2(-half, 0.0)
	])
	var pd: TileData = source.get_tile_data(ONEWAY_TILE, 0)
	if pd != null:
		pd.add_collision_polygon(1)
		pd.set_collision_polygon_points(1, 0, oneway_poly)
		pd.set_collision_polygon_one_way(1, 0, true)
	return tileset


func _build_corrupted_background() -> void:
	# Sky gradient (Obsidiana #0B0B12 -> Violeta #1A1026) attached to camera later via Canvas/Node
	var grad: Gradient = Gradient.new()
	grad.colors = PackedColorArray([Color(0.043137, 0.043137, 0.070588, 1.0), Color(0.101961, 0.062745, 0.149020, 1.0)])
	var grad_tex: GradientTexture2D = GradientTexture2D.new()
	grad_tex.gradient = grad
	grad_tex.fill_from = Vector2(0.0, 0.0)
	grad_tex.fill_to = Vector2(0.0, 1.0)
	var sky: Sprite2D = Sprite2D.new()
	sky.texture = grad_tex
	sky.centered = false
	sky.scale = Vector2(float(LEVEL_WIDTH * TILE_SIZE.x) / 64.0, 5.0)
	_backdrop.add_child(sky)

	# Far Parallax: fractured monoliths + diagonal #FF2A85 rift crack
	var monolith_xs: Array[float] = [40.0, 150.0, 290.0, 410.0]
	for mx: float in monolith_xs:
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

	# Mid Parallax: circuit pillars with subtle #00E5FF / #FF2A85 traces
	var pillar_xs: Array[float] = [80.0, 240.0, 390.0]
	for px: float in pillar_xs:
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


func _populate_level() -> void:
	_walls_layer.clear()
	_oneway_layer.clear()
	_decor_layer.clear()
	_walls_layer.modulate = Color(0.16, 0.45, 0.62, 1.0)
	_oneway_layer.modulate = Color(0.95, 0.24, 0.56, 1.0)

	# Side boundary walls
	for y: int in range(LEVEL_HEIGHT):
		_walls_layer.set_cell(Vector2i(0, y), 0, WALL_TILE)
		_walls_layer.set_cell(Vector2i(LEVEL_WIDTH - 1, y), 0, WALL_TILE)

	# Tramo 1 (x=1..28): gap at x=18..19 (2 tiles)
	_fill_floor(1, 17)
	_fill_floor(20, 28)
	for x: int in range(10, 14):
		_walls_layer.set_cell(Vector2i(x, 12), 0, SOLID_TILE)
		_walls_layer.set_cell(Vector2i(x, 13), 0, SOLID_TILE)

	# Tramo 2 (x=29..62): short gaps (2-3 tiles) + spikes + one-way platforms
	_fill_floor(29, 34)
	_fill_floor(38, 46)
	_fill_floor(50, 56)
	_fill_floor(59, 62)
	_fill_oneway(31, 33, 11)
	_fill_oneway(40, 44, 11)
	_fill_oneway(46, 48, 12)
	_fill_oneway(51, 55, 11)
	_spawn_spikes(41)
	_spawn_spikes(42)
	_spawn_spikes(52)
	_spawn_spikes(53)

	# Tramo 3 (x=63..95): Firewall Ambush arena
	_fill_floor(63, 95)
	_fill_oneway(69, 74, 11)
	_fill_oneway(80, 85, 11)

	# Tramo 4 (x=96..119): Pre-Anchor Safe Goal
	_fill_floor(96, 118)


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
	poly.polygon = PackedVector2Array([
		Vector2(-7, 5), Vector2(-4, -5), Vector2(-1, 5),
		Vector2(0, -6), Vector2(2, 5), Vector2(5, -5), Vector2(7, 5)
	])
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
	_ambush_barrier.add_child(glow)


func _spawn_initial_enemies() -> void:
	var positions: Array[Vector2] = [
		Vector2(12.0 * 16.0, 176.0),
		Vector2(25.0 * 16.0, 208.0),
		Vector2(33.0 * 16.0, 208.0),
		Vector2(45.0 * 16.0, 208.0),
		Vector2(55.0 * 16.0, 208.0)
	]
	for pos: Vector2 in positions:
		var enemy: Node2D = ENEMY_SIDE_SCENE.instantiate() as Node2D
		if enemy != null:
			enemy.position = pos
			_enemies_root.add_child(enemy)


func _start_ambush() -> void:
	_ambush_started = true
	_ambush_alive = 0
	var spawns: Array[Vector2] = [
		Vector2(76.0 * 16.0, 208.0),
		Vector2(84.0 * 16.0, 208.0),
		Vector2(82.0 * 16.0, 160.0)
	]
	if GameState.difficulty_id == "cuphead":
		spawns.append(Vector2(72.0 * 16.0, 160.0))
	for i: int in range(spawns.size()):
		var enemy: Node2D = ENEMY_SIDE_SCENE.instantiate() as Node2D
		if enemy == null:
			continue
		enemy.position = spawns[i]
		_ambush_root.add_child(enemy)
		if i == 2 and enemy.has_method("configure_as_elite"):
			enemy.call("configure_as_elite")
		_ambush_alive += 1
		enemy.tree_exited.connect(_on_ambush_enemy_removed)
	EventBus.hud_toast_requested.emit("¡Emboscada del Firewall!")


func _on_ambush_enemy_removed() -> void:
	if not is_inside_tree() or _ambush_cleared:
		return
	_ambush_alive = maxi(0, _ambush_alive - 1)
	if _ambush_alive <= 0:
		_ambush_cleared = true
		_ambush_barrier.queue_free()
		AudioManager.play_sfx(&"sfx_unlock_major")
		EventBus.hud_toast_requested.emit("¡Firewall derribado!")


func _update_checkpoints() -> void:
	for i: int in range(_highest_checkpoint + 1, CHECKPOINTS.size()):
		if _player.global_position.x >= CHECKPOINTS[i].x:
			_highest_checkpoint = i
			_checkpoint_pos = CHECKPOINTS[i]


func _setup_camera_and_interactables() -> void:
	_camera.enabled = true
	_camera.zoom = Vector2(1.0, 1.0)
	_camera.make_current()
	if _player.has_method("set_camera_limits"):
		_player.call("set_camera_limits", 0, 0, LEVEL_WIDTH * TILE_SIZE.x, LEVEL_HEIGHT * TILE_SIZE.y)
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
		"rift_seed": "rift_01_run_and_gun",
		"duration_seconds": duration_sec,
		"victory": victory,
		"boss_name": ""
	})


func _make_atlas(sheet: Texture2D, region: Rect2) -> AtlasTexture:
	var atlas: AtlasTexture = AtlasTexture.new()
	atlas.atlas = sheet
	atlas.region = region
	return atlas
