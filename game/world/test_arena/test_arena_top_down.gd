extends Node2D

const FLOOR_TEX: Texture2D = preload("res://assets/tilesets/mini_dungeon/tilesets/Floor.png")
const WALLS_TEX: Texture2D = preload("res://assets/tilesets/mini_dungeon/tilesets/Walls.png")
const SANCTUARY_SCENE: String = "res://world/sanctuary/SanctuaryHub.tscn"

const TILE_SIZE: Vector2i = Vector2i(16, 16)
const ROOM_WIDTH: int = 28
const ROOM_HEIGHT: int = 17
const WORLD_WALLS_BIT: int = 1

const SOURCE_FLOOR: int = 0
const SOURCE_WALLS: int = 1
const WALL_TILE_COORDS: Array[Vector2i] = [Vector2i(4, 1), Vector2i(5, 1), Vector2i(6, 1)]

@onready var _ground_layer: TileMapLayer = $GroundLayer
@onready var _walls_layer: TileMapLayer = $WallsLayer
@onready var _player: CharacterBody2D = $PlayerTopDown
@onready var _camera: Camera2D = $PlayerTopDown/Camera2D
@onready var _return_zone: Area2D = $ReturnPortal/InteractZone


func _ready() -> void:
	var tileset: TileSet = _build_tileset()
	_ground_layer.tile_set = tileset
	_walls_layer.tile_set = tileset
	_populate_arena()
	_place_player_and_camera()
	_return_zone.connect("interacted", _on_return_portal_interacted)
	AudioManager.play_bgm(&"bgm_rift_01")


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
	return tileset


func _populate_arena() -> void:
	_ground_layer.clear()
	_walls_layer.clear()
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
		Vector2i(19, 11), Vector2i(20, 11),
		Vector2i(13, 4), Vector2i(14, 4),
		Vector2i(13, 12), Vector2i(14, 12)
	]
	for cell: Vector2i in obstacles:
		_walls_layer.set_cell(cell, SOURCE_WALLS, WALL_TILE_COORDS[0])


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


func _on_return_portal_interacted(_interactor: Node2D) -> void:
	SaveManager.save_game(GameState.build_save_dict())
	AudioManager.play_sfx(&"sfx_ui_confirm")
	SceneRouter.change_scene(SANCTUARY_SCENE)
