extends Node2D

const FxHelper = preload("res://core/fx_helper.gd")

const KENNEY_TEX: Texture2D = preload("res://assets/tilesets/kenney_1bit_platformer_packed.png")
const SANCTUARY_SCENE: String = "res://world/sanctuary/SanctuaryHub.tscn"

const TILE_SIZE: Vector2i = Vector2i(16, 16)
const ARENA_WIDTH: int = 30
const ARENA_HEIGHT: int = 17
const WORLD_WALLS_BIT: int = 1
const WORLD_ONEWAY_BIT: int = 2

const SOLID_TILE: Vector2i = Vector2i(10, 0)
const WALL_TILE: Vector2i = Vector2i(11, 0)
const ONEWAY_TILE: Vector2i = Vector2i(5, 4)

@onready var _solid_layer: TileMapLayer = $SolidLayer
@onready var _oneway_layer: TileMapLayer = $OneWayLayer
@onready var _camera: Camera2D = $PlayerSide/Camera2D
@onready var _boss: CharacterBody2D = $Boss01Echo
@onready var _portal_root: Node2D = $ReturnPortal
@onready var _portal_zone: Area2D = $ReturnPortal/InteractZone

var _run_start_msec: int = 0


func _ready() -> void:
	_run_start_msec = Time.get_ticks_msec()
	var tileset: TileSet = _build_tileset()
	_solid_layer.tile_set = tileset
	_oneway_layer.tile_set = tileset
	_populate_arena()
	_setup_camera_and_portal()
	EventBus.boss_defeated.connect(_on_boss_defeated)
	AudioManager.play_bgm(&"bgm_boss_01")
	EventBus.boss_encounter_started.emit("Eco de la Guadaña Rosé", int(_boss.get("max_hp")))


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
	for coords: Vector2i in [SOLID_TILE, WALL_TILE]:
		var data: TileData = source.get_tile_data(coords, 0)
		if data != null:
			data.add_collision_polygon(0)
			data.set_collision_polygon_points(0, 0, full_poly)

	var oneway_poly: PackedVector2Array = PackedVector2Array([
		Vector2(-half, -half), Vector2(half, -half), Vector2(half, 0.0), Vector2(-half, 0.0)
	])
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

	# 3 elevated one-way platforms (floor top row y=15)
	for x: int in range(4, 9):
		_oneway_layer.set_cell(Vector2i(x, 12), 0, ONEWAY_TILE)
	for x: int in range(12, 18):
		_oneway_layer.set_cell(Vector2i(x, 9), 0, ONEWAY_TILE)
	for x: int in range(21, 26):
		_oneway_layer.set_cell(Vector2i(x, 12), 0, ONEWAY_TILE)


func _setup_camera_and_portal() -> void:
	_camera.enabled = true
	_camera.zoom = Vector2(1.0, 1.0)
	_camera.position_smoothing_enabled = true
	_camera.position_smoothing_speed = 8.0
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


func _on_boss_defeated(boss_name: String) -> void:
	EventBus.hud_toast_requested.emit("¡Eco de la Guadaña Rosé derrotado!")
	GameState.set_boss_1_defeated(true)
	SaveManager.save_game(GameState.build_save_dict())
	var duration_sec: int = int(maxf(1.0, float(Time.get_ticks_msec() - _run_start_msec) / 1000.0))
	SupabaseClient.call_deferred("submit_telemetry_run", {
		"biome_id": "boss_arena_01",
		"rift_seed": "boss_01",
		"duration_seconds": duration_sec,
		"victory": true,
		"boss_name": boss_name
	})
	_portal_root.visible = true
	_portal_zone.set_deferred("monitoring", true)
	_portal_zone.set_deferred("monitorable", true)


func _on_return_portal_interacted(_interactor: Node2D) -> void:
	SaveManager.save_game(GameState.build_save_dict())
	AudioManager.play_sfx(&"sfx_ui_confirm")
	EventBus.hud_toast_requested.emit("Partida guardada")
	SceneRouter.change_scene(SANCTUARY_SCENE)
