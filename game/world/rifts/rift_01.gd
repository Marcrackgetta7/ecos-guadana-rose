extends Node2D

const FxHelper = preload("res://core/fx_helper.gd")

const FLOOR_TEX: Texture2D = preload("res://assets/tilesets/mini_dungeon/tilesets/Floor.png")
const WALLS_TEX: Texture2D = preload("res://assets/tilesets/mini_dungeon/tilesets/Walls.png")
const DECOR_TEX: Texture2D = preload("res://assets/tilesets/mini_dungeon/tilesets/Decor.png")
const ENEMY_SCENE: PackedScene = preload("res://entities/enemies/EnemyBase.tscn")
const CHEST_CLOSED_TEX: Texture2D = preload("res://assets/tilesets/mini_dungeon/objects/Chest_Closed.png")
const CHEST_OPEN_TEX: Texture2D = preload("res://assets/tilesets/mini_dungeon/objects/Chest_Open_Empty.png")
const SANCTUARY_SCENE: String = "res://world/sanctuary/SanctuaryHub.tscn"
const BOSS_SCENE: String = "res://world/bosses/BossArena01.tscn"

const TILE_SIZE: Vector2i = Vector2i(16, 16)
const ROOM_WIDTH: int = 28
const ROOM_HEIGHT: int = 17
const WORLD_WALLS_BIT: int = 1
const TOTAL_WAVES: int = 3
const CHEST_FRAGMENT_REWARD: int = 25
const CHEST_HP_HEAL: int = 30
const MIN_SPAWN_DIST_FROM_PLAYER: float = 90.0

const SOURCE_FLOOR: int = 0
const SOURCE_WALLS: int = 1
const SOURCE_DECOR: int = 2
const WALL_TILE_COORDS: Array[Vector2i] = [Vector2i(4, 1), Vector2i(5, 1), Vector2i(6, 1)]

const SPAWN_POINTS: Array[Vector2] = [
	Vector2(64, 64),
	Vector2(384, 64),
	Vector2(64, 208),
	Vector2(384, 208),
	Vector2(160, 56),
	Vector2(288, 56),
	Vector2(160, 216),
	Vector2(288, 216)
]

@onready var _ground_layer: TileMapLayer = $GroundLayer
@onready var _walls_layer: TileMapLayer = $WallsLayer
@onready var _decor_layer: TileMapLayer = $DecorLayer
@onready var _player: CharacterBody2D = $PlayerTopDown
@onready var _camera: Camera2D = $PlayerTopDown/Camera2D
@onready var _enemies_root: Node2D = $EnemiesRoot
@onready var _chest_root: Node2D = $RewardChest
@onready var _chest_sprite: Sprite2D = $RewardChest/Sprite2D
@onready var _chest_zone: Area2D = $RewardChest/InteractZone
@onready var _portal_ring: Polygon2D = $ReturnPortal/OuterRing
@onready var _portal_core: Polygon2D = $ReturnPortal/Core
@onready var _portal_label: Label = $ReturnPortal/Label
@onready var _portal_zone: Area2D = $ReturnPortal/InteractZone
@onready var _boss_portal: Node2D = $BossPortal
@onready var _boss_portal_zone: Area2D = $BossPortal/InteractZone

var _current_wave: int = 0
var _enemies_alive: int = 0
var _rift_cleared: bool = false
var _chest_opened: bool = false
var _portal_unlocked: bool = false
var _run_start_msec: int = 0


func _ready() -> void:
	_run_start_msec = Time.get_ticks_msec()
	var tileset: TileSet = _build_tileset()
	_ground_layer.tile_set = tileset
	_walls_layer.tile_set = tileset
	_decor_layer.tile_set = tileset
	_populate_arena()
	_place_player_and_camera()
	_setup_reward_and_portal()
	AudioManager.play_bgm(&"bgm_rift_01")
	_start_next_wave()


func _build_tileset() -> TileSet:
	var tileset: TileSet = TileSet.new()
	tileset.tile_size = TILE_SIZE
	tileset.add_physics_layer()
	tileset.set_physics_layer_collision_layer(0, WORLD_WALLS_BIT)
	tileset.set_physics_layer_collision_mask(0, 0)

	var floor_source: TileSetAtlasSource = TileSetAtlasSource.new()
	floor_source.texture = FLOOR_TEX
	floor_source.texture_region_size = TILE_SIZE
	for y: int in range(2):
		for x: int in range(2):
			floor_source.create_tile(Vector2i(x, y))
	tileset.add_source(floor_source, SOURCE_FLOOR)

	var walls_source: TileSetAtlasSource = TileSetAtlasSource.new()
	walls_source.texture = WALLS_TEX
	walls_source.texture_region_size = TILE_SIZE
	for coords: Vector2i in WALL_TILE_COORDS:
		walls_source.create_tile(coords)
	tileset.add_source(walls_source, SOURCE_WALLS)

	var half: float = float(TILE_SIZE.x) * 0.5
	var wall_poly: PackedVector2Array = PackedVector2Array([
		Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half)
	])
	for coords: Vector2i in WALL_TILE_COORDS:
		var tile_data: TileData = walls_source.get_tile_data(coords, 0)
		if tile_data != null:
			tile_data.add_collision_polygon(0)
			tile_data.set_collision_polygon_points(0, 0, wall_poly)

	var decor_source: TileSetAtlasSource = TileSetAtlasSource.new()
	decor_source.texture = DECOR_TEX
	decor_source.texture_region_size = TILE_SIZE
	for dc: Vector2i in [Vector2i(3, 1), Vector2i(5, 1), Vector2i(4, 3)]:
		decor_source.create_tile(dc)
	tileset.add_source(decor_source, SOURCE_DECOR)
	return tileset


func _populate_arena() -> void:
	_ground_layer.clear()
	_walls_layer.clear()
	_decor_layer.clear()
	for y: int in range(ROOM_HEIGHT):
		for x: int in range(ROOM_WIDTH):
			_ground_layer.set_cell(Vector2i(x, y), SOURCE_FLOOR, Vector2i((x + y) % 2, y % 2))
			if x == 0 or y == 0 or x == ROOM_WIDTH - 1 or y == ROOM_HEIGHT - 1:
				var wall_tile: Vector2i = WALL_TILE_COORDS[(x + y) % WALL_TILE_COORDS.size()]
				_walls_layer.set_cell(Vector2i(x, y), SOURCE_WALLS, wall_tile)

	var obstacles: Array[Vector2i] = [
		Vector2i(7, 5), Vector2i(8, 5),
		Vector2i(19, 5), Vector2i(20, 5),
		Vector2i(7, 11), Vector2i(8, 11),
		Vector2i(19, 11), Vector2i(20, 11)
	]
	for cell: Vector2i in obstacles:
		_walls_layer.set_cell(cell, SOURCE_WALLS, WALL_TILE_COORDS[0])

	_decor_layer.set_cell(Vector2i(2, 1), SOURCE_DECOR, Vector2i(4, 3))
	_decor_layer.set_cell(Vector2i(25, 1), SOURCE_DECOR, Vector2i(4, 3))
	_decor_layer.set_cell(Vector2i(2, 14), SOURCE_DECOR, Vector2i(5, 1))
	_decor_layer.set_cell(Vector2i(25, 14), SOURCE_DECOR, Vector2i(3, 1))


func _place_player_and_camera() -> void:
	var center_px: Vector2 = Vector2(
		float(ROOM_WIDTH) * float(TILE_SIZE.x) * 0.5,
		float(ROOM_HEIGHT) * float(TILE_SIZE.y) * 0.5
	)
	_player.position = center_px
	if _player.has_method("set_spawn_position"):
		_player.call("set_spawn_position", center_px)
	_camera.enabled = true
	_camera.zoom = Vector2(1.0, 1.0)
	_camera.offset = Vector2.ZERO
	_camera.position_smoothing_enabled = true
	_camera.position_smoothing_speed = 8.0
	_camera.make_current()
	FxHelper.attach_camera_shaker(_camera)


func _setup_reward_and_portal() -> void:
	_chest_root.visible = false
	_chest_zone.set_deferred("monitorable", false)
	_chest_zone.set_deferred("monitoring", false)
	_chest_sprite.texture = _make_atlas(CHEST_CLOSED_TEX, Rect2(0, 16, 16, 16))
	_chest_zone.connect("interacted", _on_chest_interacted)

	_portal_unlocked = false
	_portal_zone.set_deferred("monitorable", false)
	_portal_zone.set_deferred("monitoring", false)
	_portal_ring.color = Color(0.2, 0.2, 0.28, 0.6)
	_portal_core.color = Color(0.3, 0.3, 0.4, 0.6)
	_portal_label.text = "Portal Sellado"
	_portal_zone.connect("interacted", _on_return_portal_interacted)

	_boss_portal.visible = false
	_boss_portal_zone.set_deferred("monitorable", false)
	_boss_portal_zone.set_deferred("monitoring", false)
	_boss_portal_zone.connect("interacted", _on_boss_portal_interacted)


func _start_next_wave() -> void:
	_current_wave += 1
	var base_count: int = 2 if _current_wave == 1 else 3
	var spawn_elite: bool = _current_wave == 3
	var safe_points: Array[Vector2] = _get_safe_spawn_points()

	_enemies_alive = 0
	for i: int in range(base_count):
		_spawn_enemy(safe_points[i % safe_points.size()], false)
	if spawn_elite:
		_spawn_enemy(safe_points[base_count % safe_points.size()], true)

	EventBus.rift_wave_changed.emit(_current_wave, TOTAL_WAVES, _enemies_alive)
	EventBus.hud_toast_requested.emit("Oleada %d" % _current_wave)


func _spawn_enemy(pos: Vector2, is_elite: bool) -> void:
	var enemy: Node2D = ENEMY_SCENE.instantiate() as Node2D
	if enemy == null:
		return
	enemy.position = pos
	_enemies_root.add_child(enemy)
	if is_elite and enemy.has_method("configure_as_elite"):
		enemy.call("configure_as_elite")
	_enemies_alive += 1
	enemy.tree_exited.connect(_on_enemy_removed)


func _on_enemy_removed() -> void:
	if not is_inside_tree() or _rift_cleared:
		return
	_enemies_alive = maxi(0, _enemies_alive - 1)
	EventBus.rift_wave_changed.emit(_current_wave, TOTAL_WAVES, _enemies_alive)
	if _enemies_alive <= 0:
		if _current_wave < TOTAL_WAVES:
			_start_next_wave()
		else:
			_on_rift_cleared()


func _on_rift_cleared() -> void:
	_rift_cleared = true
	AudioManager.play_sfx(&"sfx_unlock_major")
	EventBus.rift_wave_changed.emit(TOTAL_WAVES, TOTAL_WAVES, 0)
	EventBus.hud_toast_requested.emit("¡Grieta 01 despejada!")

	_chest_root.visible = true
	_chest_zone.set_deferred("monitorable", true)
	_chest_zone.set_deferred("monitoring", true)

	_portal_unlocked = true
	_portal_zone.set_deferred("monitorable", true)
	_portal_zone.set_deferred("monitoring", true)
	_portal_ring.color = Color(0.054902, 0.454902, 0.564706, 0.95)
	_portal_core.color = Color(0.0, 0.898039, 1.0, 1.0)
	_portal_label.text = "Volver al Santuario"

	_boss_portal.visible = true
	_boss_portal_zone.set_deferred("monitorable", true)
	_boss_portal_zone.set_deferred("monitoring", true)

	var duration_sec: int = int(maxf(1.0, float(Time.get_ticks_msec() - _run_start_msec) / 1000.0))
	SupabaseClient.call_deferred("submit_telemetry_run", {
		"biome_id": "rift_01",
		"rift_seed": "rift_01_static",
		"duration_seconds": duration_sec,
		"victory": true,
		"boss_name": ""
	})


func _on_chest_interacted(_interactor: Node2D) -> void:
	if _chest_opened or not _rift_cleared:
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


func _on_return_portal_interacted(_interactor: Node2D) -> void:
	if not _portal_unlocked:
		return
	SaveManager.save_game(GameState.build_save_dict())
	AudioManager.play_sfx(&"sfx_ui_confirm")
	EventBus.hud_toast_requested.emit("Partida guardada")
	SceneRouter.change_scene(SANCTUARY_SCENE)


func _on_boss_portal_interacted(_interactor: Node2D) -> void:
	if not _rift_cleared:
		return
	SaveManager.save_game(GameState.build_save_dict())
	AudioManager.play_sfx(&"sfx_ui_confirm")
	SceneRouter.change_scene(BOSS_SCENE)


func _get_safe_spawn_points() -> Array[Vector2]:
	var result: Array[Vector2] = []
	for pt: Vector2 in SPAWN_POINTS:
		if pt.distance_to(_player.position) >= MIN_SPAWN_DIST_FROM_PLAYER:
			result.append(pt)
	if result.is_empty():
		return SPAWN_POINTS.duplicate()
	return result


func _make_atlas(sheet: Texture2D, region: Rect2) -> AtlasTexture:
	var atlas: AtlasTexture = AtlasTexture.new()
	atlas.atlas = sheet
	atlas.region = region
	return atlas
