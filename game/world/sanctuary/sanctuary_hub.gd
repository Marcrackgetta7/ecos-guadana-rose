extends Node2D

const FxHelper = preload("res://core/fx_helper.gd")

const FLOOR_TEX: Texture2D = preload("res://assets/tilesets/mini_dungeon/tilesets/Floor.png")
const WALLS_TEX: Texture2D = preload("res://assets/tilesets/mini_dungeon/tilesets/Walls.png")
const DECOR_TEX: Texture2D = preload("res://assets/tilesets/mini_dungeon/tilesets/Decor.png")
const MARCE_IDLE_TEX: Texture2D = preload("res://assets/sprites/greybox/marce_blue/idle.png")
const LOCALIZATION_PATH: String = "res://data/localization/es_san.json"
const RIFT_SCENE: String = "res://world/rifts/Rift01.tscn"
const BOSS_SCENE: String = "res://world/bosses/BossArena01.tscn"

const TILE_SIZE: Vector2i = Vector2i(16, 16)
const ROOM_WIDTH: int = 24
const ROOM_HEIGHT: int = 15
const WORLD_WALLS_BIT: int = 1

const SOURCE_FLOOR: int = 0
const SOURCE_WALLS: int = 1
const SOURCE_DECOR: int = 2
const WALL_TILE_COORDS: Array[Vector2i] = [Vector2i(4, 1), Vector2i(5, 1), Vector2i(6, 1)]

@onready var _ground_layer: TileMapLayer = $GroundLayer
@onready var _walls_layer: TileMapLayer = $WallsLayer
@onready var _decor_layer: TileMapLayer = $DecorLayer
@onready var _player: CharacterBody2D = $PlayerTopDown
@onready var _camera: Camera2D = $PlayerTopDown/Camera2D
@onready var _marce_sprite: AnimatedSprite2D = $MarceNpc/AnimatedSprite2D
@onready var _marce_zone: Area2D = $MarceNpc/InteractZone
@onready var _save_zone: Area2D = $SaveTerminal/InteractZone
@onready var _portal_zone: Area2D = $RiftPortal/InteractZone
@onready var _boss_trophy: Node2D = $BossTrophy
@onready var _boss_trophy_zone: Area2D = $BossTrophy/InteractZone


func _ready() -> void:
	var tileset: TileSet = _build_tileset()
	_ground_layer.tile_set = tileset
	_walls_layer.tile_set = tileset
	_decor_layer.tile_set = tileset
	_populate_hub()
	_setup_marce_sprite()
	_connect_interactables()
	_place_player_and_camera()
	AudioManager.play_sanctuary_playlist()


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
	for dc: Vector2i in [Vector2i(3, 1), Vector2i(5, 1), Vector2i(4, 3), Vector2i(6, 1)]:
		decor_source.create_tile(dc)
	tileset.add_source(decor_source, SOURCE_DECOR)
	return tileset


func _populate_hub() -> void:
	_ground_layer.clear()
	_walls_layer.clear()
	_decor_layer.clear()
	for y: int in range(ROOM_HEIGHT):
		for x: int in range(ROOM_WIDTH):
			_ground_layer.set_cell(Vector2i(x, y), SOURCE_FLOOR, Vector2i((x + y) % 2, y % 2))
			if x == 0 or y == 0 or x == ROOM_WIDTH - 1 or y == ROOM_HEIGHT - 1:
				var wall_tile: Vector2i = WALL_TILE_COORDS[(x + y) % WALL_TILE_COORDS.size()]
				_walls_layer.set_cell(Vector2i(x, y), SOURCE_WALLS, wall_tile)

	_decor_layer.set_cell(Vector2i(2, 2), SOURCE_DECOR, Vector2i(3, 1))
	_decor_layer.set_cell(Vector2i(3, 2), SOURCE_DECOR, Vector2i(5, 1))
	_decor_layer.set_cell(Vector2i(20, 2), SOURCE_DECOR, Vector2i(5, 1))
	_decor_layer.set_cell(Vector2i(21, 2), SOURCE_DECOR, Vector2i(3, 1))
	_decor_layer.set_cell(Vector2i(11, 1), SOURCE_DECOR, Vector2i(4, 3))
	_decor_layer.set_cell(Vector2i(12, 1), SOURCE_DECOR, Vector2i(4, 3))


func _setup_marce_sprite() -> void:
	var frames: SpriteFrames = SpriteFrames.new()
	if frames.has_animation(&"default"):
		frames.remove_animation(&"default")
	frames.add_animation(&"idle_down")
	frames.set_animation_loop(&"idle_down", true)
	frames.set_animation_speed(&"idle_down", 3.5)
	for col: int in range(2):
		var atlas: AtlasTexture = AtlasTexture.new()
		atlas.atlas = MARCE_IDLE_TEX
		atlas.region = Rect2(col * 32, 0, 32, 32)
		frames.add_frame(&"idle_down", atlas)
	_marce_sprite.sprite_frames = frames
	_marce_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_marce_sprite.play(&"idle_down")


func _connect_interactables() -> void:
	_marce_zone.connect("interacted", _on_marce_interacted)
	_save_zone.connect("interacted", _on_save_interacted)
	_portal_zone.connect("interacted", _on_rift_portal_interacted)
	_boss_trophy_zone.connect("interacted", _on_boss_trophy_interacted)
	var unlocked: bool = GameState.is_boss_1_defeated()
	_boss_trophy.visible = unlocked
	_boss_trophy_zone.set_deferred("monitoring", unlocked)
	_boss_trophy_zone.set_deferred("monitorable", unlocked)


func _place_player_and_camera() -> void:
	var center_px: Vector2 = Vector2(
		float(ROOM_WIDTH) * float(TILE_SIZE.x) * 0.5,
		float(ROOM_HEIGHT) * float(TILE_SIZE.y) * 0.5 + 16.0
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


func _on_marce_interacted(_interactor: Node2D) -> void:
	var speaker: String = "Marce"
	var lines: Array[String] = []
	if FileAccess.file_exists(LOCALIZATION_PATH):
		var file: FileAccess = FileAccess.open(LOCALIZATION_PATH, FileAccess.READ)
		if file != null:
			var json: JSON = JSON.new()
			if json.parse(file.get_as_text()) == OK and json.data is Dictionary:
				var dict: Dictionary = json.data as Dictionary
				speaker = str(dict.get("marce_speaker", "Marce"))
				var raw_lines: Variant = dict.get("marce_intro", [])
				if raw_lines is Array:
					for entry: Variant in raw_lines as Array:
						lines.append(str(entry))
			file.close()
	EventBus.dialogue_requested.emit(speaker, lines)


func _on_save_interacted(_interactor: Node2D) -> void:
	var ok: bool = SaveManager.save_game(GameState.build_save_dict())
	AudioManager.play_sfx(&"sfx_ui_confirm")
	if ok:
		EventBus.toast_requested.emit("Partida guardada", 2.0)


func _on_rift_portal_interacted(_interactor: Node2D) -> void:
	AudioManager.play_sfx(&"sfx_ui_confirm")
	SceneRouter.change_scene(RIFT_SCENE)


func _on_boss_trophy_interacted(_interactor: Node2D) -> void:
	if not GameState.is_boss_1_defeated():
		return
	AudioManager.play_sfx(&"sfx_ui_confirm")
	SceneRouter.change_scene(BOSS_SCENE)
