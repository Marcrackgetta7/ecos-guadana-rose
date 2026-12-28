extends Node2D

const KENNEY_TEX: Texture2D = preload("res://assets/tilesets/kenney_1bit_colored_packed.png")
const MARCE_IDLE_TEX: Texture2D = preload("res://assets/sprites/greybox/marce_blue/idle.png")
const DRONE_SCENE: PackedScene = preload("res://entities/player/DroneEco.tscn")
const INTERACT_SCRIPT: Script = preload("res://world/interactables/interactable_spot.gd")
const VALENTINE_TEXTS_PATH: String = "res://data/valentine/valentine_texts.json"
const LOCALIZATION_PATH: String = "res://data/localization/es_san.json"
const RIFT_SCENE: String = "res://world/rifts/Rift01.tscn"
const BOSS_SCENE: String = "res://world/bosses/BossArena01.tscn"

const TILE_SIZE: Vector2i = Vector2i(16, 16)
const ROOM_WIDTH: int = 30
const ROOM_HEIGHT: int = 22
const WORLD_WALLS_BIT: int = 1
const WORLD_GAPS_BIT: int = 4
const INTERACTABLE_BIT: int = 512
const SOURCE_KENNEY: int = 0

# Verified coordinates from kenney_1bit_colored_packed.png (49x22, 16x16)
const GRASS_TILES: Array[Vector2i] = [Vector2i(5, 0), Vector2i(6, 0), Vector2i(7, 0)]
const FLOWER_TILES: Array[Vector2i] = [Vector2i(13, 6), Vector2i(14, 6), Vector2i(15, 6)]
const STONE_PATH: Vector2i = Vector2i(3, 0)
const WOOD_TILE: Vector2i = Vector2i(16, 0)
const PLAZA_ORNAMENT: Vector2i = Vector2i(17, 0)
const PEBBLE_TILE: Vector2i = Vector2i(2, 0)
const WATER_TOP: Vector2i = Vector2i(8, 4)
const WATER_BODY: Vector2i = Vector2i(8, 5)
const WATER_RIPPLE: Vector2i = Vector2i(10, 5)
const TREE_TILES: Array[Vector2i] = [Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(4, 1), Vector2i(5, 1), Vector2i(4, 2)]
const FENCE_TILE: Vector2i = Vector2i(1, 3)
const FENCE_POST: Vector2i = Vector2i(2, 3)
const CAMPFIRE_TILE: Vector2i = Vector2i(14, 10)
const SIGN_TILE: Vector2i = Vector2i(15, 7)
const PLANT_TALL: Vector2i = Vector2i(16, 6)
const CHEST_CLOSED_TILE: Vector2i = Vector2i(8, 6)
const CHEST_OPEN_TILE: Vector2i = Vector2i(9, 6)
const DEBRIS_TILE: Vector2i = Vector2i(5, 2)

const DEBRIS_CELLS: Array[Vector2i] = [Vector2i(14, 6), Vector2i(15, 6), Vector2i(16, 6)]

@onready var _ground_layer: TileMapLayer = $GroundLayer
@onready var _gap_layer: TileMapLayer = $GapLayer
@onready var _walls_layer: TileMapLayer = $WallsLayer
@onready var _decor_layer: TileMapLayer = $DecorLayer
@onready var _debris_root: Node2D = $DebrisRoot
@onready var _player: CharacterBody2D = $PlayerTopDown
@onready var _camera: Camera2D = $PlayerTopDown/Camera2D
@onready var _marce_root: Node2D = $MarceNpc
@onready var _marce_sprite: AnimatedSprite2D = $MarceNpc/AnimatedSprite2D
@onready var _marce_zone: Area2D = $MarceNpc/InteractZone
@onready var _save_zone: Area2D = $SaveTerminal/InteractZone
@onready var _portal_root: Node2D = $RiftPortal
@onready var _portal_core: Polygon2D = $RiftPortal/Core
@onready var _portal_zone: Area2D = $RiftPortal/InteractZone
@onready var _boss_trophy: Node2D = $BossTrophy
@onready var _boss_trophy_zone: Area2D = $BossTrophy/InteractZone
@onready var _chest_root: Node2D = $EastWingChest
@onready var _chest_sprite: Sprite2D = $EastWingChest/Sprite2D
@onready var _chest_label: Label = $EastWingChest/Label
@onready var _chest_zone: Area2D = $EastWingChest/InteractZone
@onready var _east_barrier: StaticBody2D = $EastWingBarrier
@onready var _east_barrier_col: CollisionShape2D = $EastWingBarrier/CollisionShape2D
@onready var _east_barrier_wall: ColorRect = $EastWingBarrier/EnergyWall
@onready var _east_barrier_zone: Area2D = $EastWingBarrier/InteractZone

var _debris_nodes: Dictionary = {}
var _drone: Node2D = null
var _ambient_timer: float = 28.0
var _last_bubble_idx: int = -1
var _ambient_bubbles: Array[String] = []
var _east_pulse_t: float = 0.0
var _was_east_unlocked: bool = false


func _ready() -> void:
	var tileset: TileSet = _build_tileset()
	_ground_layer.tile_set = tileset
	_gap_layer.tile_set = tileset
	_walls_layer.tile_set = tileset
	_decor_layer.tile_set = tileset
	_populate_hub()
	_setup_marce_sprite()
	_setup_drone()
	_setup_east_chest()
	_connect_interactables()
	_apply_world_story_state()
	_register_hd_labels()
	_place_player_and_camera()
	GameState.player_state.reset_vitals()
	EventBus.dialogue_finished.connect(_on_dialogue_finished)
	EventBus.cutscene_finished.connect(_on_cutscene_finished)
	EventBus.story_flag_changed.connect(_on_story_flag_changed)
	_load_ambient_bubbles()
	AudioManager.play_sanctuary_playlist()


func _exit_tree() -> void:
	if EventBus.dialogue_finished.is_connected(_on_dialogue_finished):
		EventBus.dialogue_finished.disconnect(_on_dialogue_finished)
	if EventBus.cutscene_finished.is_connected(_on_cutscene_finished):
		EventBus.cutscene_finished.disconnect(_on_cutscene_finished)
	if EventBus.story_flag_changed.is_connected(_on_story_flag_changed):
		EventBus.story_flag_changed.disconnect(_on_story_flag_changed)


func _on_story_flag_changed(flag_key: String, _value: bool) -> void:
	if flag_key == "boss_1_defeated" or flag_key == "valentine_letter_read" or flag_key == "east_wing_chest_opened":
		var was_open: bool = _was_east_unlocked
		_apply_east_wing_seal()
		if not was_open and _was_east_unlocked:
			AudioManager.play_sfx(&"sfx_unlock_major")
			EventBus.toast_requested.emit("¡Sello del Ala Este desactivado! Cruza el río con Dash [Shift]", 3.5)


func _process(delta: float) -> void:
	if not _was_east_unlocked:
		_east_pulse_t += delta
		_east_barrier_wall.color.a = 0.28 + sin(_east_pulse_t * 3.2) * 0.10
	if not bool(GameState.story_flags.get("marce_kidnapped", false)):
		return
	if GameState.is_gameplay_blocked() or _ambient_bubbles.is_empty():
		return
	_ambient_timer -= delta
	if _ambient_timer <= 0.0:
		_ambient_timer = randf_range(24.0, 36.0)
		var idx: int = randi() % _ambient_bubbles.size()
		if _ambient_bubbles.size() > 1 and idx == _last_bubble_idx:
			idx = (idx + 1) % _ambient_bubbles.size()
		_last_bubble_idx = idx
		EventBus.drone_expression_changed.emit("happy" if idx % 2 == 0 else "normal", 3.6)
		EventBus.drone_bubble_requested.emit(_ambient_bubbles[idx], 3.6)


func _load_ambient_bubbles() -> void:
	_ambient_bubbles.clear()
	if not FileAccess.file_exists(VALENTINE_TEXTS_PATH):
		return
	var file: FileAccess = FileAccess.open(VALENTINE_TEXTS_PATH, FileAccess.READ)
	if file == null:
		return
	var json: JSON = JSON.new()
	if json.parse(file.get_as_text()) == OK and json.data is Dictionary:
		var raw: Variant = (json.data as Dictionary).get("drone_ambient_bubbles", [])
		if raw is Array:
			for entry: Variant in raw as Array:
				_ambient_bubbles.append(str(entry))
	file.close()


func _setup_drone() -> void:
	_drone = DRONE_SCENE.instantiate() as Node2D
	if _drone == null:
		return
	add_child(_drone)


func _apply_world_story_state() -> void:
	var kidnapped: bool = bool(GameState.story_flags.get("marce_kidnapped", false))
	# Marce physical presence
	_marce_root.visible = not kidnapped
	_marce_zone.set_deferred("monitoring", not kidnapped)
	_marce_zone.set_deferred("monitorable", not kidnapped)
	# Drone state
	if _drone != null:
		if kidnapped:
			_drone.set("resting_mode", false)
			_drone.call("set_target", _player)
			_drone.global_position = _player.global_position + Vector2(-16.0, -14.0)
			_drone.call("set_default_expression", "normal")
		else:
			_drone.set("resting_mode", true)
			_drone.call("set_target", null)
			_drone.global_position = Vector2(276.0, 152.0)
			_drone.call("set_default_expression", "normal")
	# North Zone: intact before kidnapping, portal + debris after
	_portal_root.visible = kidnapped
	if kidnapped:
		_setup_debris()
		_refresh_portal_state()
	else:
		for child: Node in _debris_root.get_children():
			child.queue_free()
		_debris_nodes.clear()
		_portal_zone.set_deferred("monitoring", false)
		_portal_zone.set_deferred("monitorable", false)
	_apply_east_wing_seal()


func _is_east_wing_unlocked() -> bool:
	var boss_done: bool = bool(GameState.story_flags.get("boss_1_defeated", false))
	var letter_read: bool = bool(GameState.story_flags.get("valentine_letter_read", false))
	var chest_open: bool = bool(GameState.story_flags.get("east_wing_chest_opened", false))
	return (boss_done and letter_read) or chest_open


func _apply_east_wing_seal() -> void:
	var unlocked: bool = _is_east_wing_unlocked()
	_was_east_unlocked = unlocked
	_east_barrier.visible = not unlocked
	_east_barrier_col.set_deferred("disabled", unlocked)
	_east_barrier_zone.set_deferred("monitoring", not unlocked)
	_east_barrier_zone.set_deferred("monitorable", not unlocked)
	var overlays: Array[Node] = get_tree().get_nodes_in_group("world_label_overlay")
	if not overlays.is_empty():
		var opened: bool = bool(GameState.story_flags.get("east_wing_chest_opened", false))
		overlays[0].call("update_label", "hub_chest", "Recuerdo 14 Feb" if opened else "Tesoro", unlocked, Color(0.960784, 0.721569, 0.180392, 1.0))


func _build_tileset() -> TileSet:
	var tileset: TileSet = TileSet.new()
	tileset.tile_size = TILE_SIZE
	tileset.add_physics_layer()
	tileset.set_physics_layer_collision_layer(0, WORLD_WALLS_BIT)
	tileset.set_physics_layer_collision_mask(0, 0)
	tileset.add_physics_layer()
	tileset.set_physics_layer_collision_layer(1, WORLD_GAPS_BIT)
	tileset.set_physics_layer_collision_mask(1, 0)

	var source: TileSetAtlasSource = TileSetAtlasSource.new()
	source.texture = KENNEY_TEX
	source.texture_region_size = TILE_SIZE

	var all_coords: Array[Vector2i] = []
	all_coords.append_array(GRASS_TILES)
	all_coords.append_array(FLOWER_TILES)
	all_coords.append_array(TREE_TILES)
	all_coords.append_array([
		STONE_PATH, WOOD_TILE, PLAZA_ORNAMENT, PEBBLE_TILE,
		WATER_TOP, WATER_BODY, WATER_RIPPLE,
		FENCE_TILE, FENCE_POST, CAMPFIRE_TILE, SIGN_TILE, PLANT_TALL
	])
	for coords: Vector2i in all_coords:
		if not source.has_tile(coords):
			source.create_tile(coords)
	tileset.add_source(source, SOURCE_KENNEY)

	var half: float = float(TILE_SIZE.x) * 0.5
	var full_poly: PackedVector2Array = PackedVector2Array([
		Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half)
	])
	for wall_c: Vector2i in TREE_TILES:
		var td: TileData = source.get_tile_data(wall_c, 0)
		if td != null:
			td.add_collision_polygon(0)
			td.set_collision_polygon_points(0, 0, full_poly)
	for water_c: Vector2i in [WATER_TOP, WATER_BODY, WATER_RIPPLE]:
		var wd: TileData = source.get_tile_data(water_c, 0)
		if wd != null:
			wd.add_collision_polygon(1)
			wd.set_collision_polygon_points(1, 0, full_poly)
	return tileset


func _populate_hub() -> void:
	_ground_layer.clear()
	_gap_layer.clear()
	_walls_layer.clear()
	_decor_layer.clear()

	# Perimeter trees (WallsLayer - layer 1: world_walls) & contained edge vegetation
	for y: int in range(ROOM_HEIGHT):
		for x: int in range(ROOM_WIDTH):
			if x == 0 or y == 0 or x == ROOM_WIDTH - 1 or y == ROOM_HEIGHT - 1:
				var tree: Vector2i = TREE_TILES[(x * 3 + y * 5) % TREE_TILES.size()]
				_walls_layer.set_cell(Vector2i(x, y), SOURCE_KENNEY, tree)
			else:
				var near_border: bool = x == 1 or x == ROOM_WIDTH - 2 or y == 1 or y == ROOM_HEIGHT - 2
				var near_river: bool = x == 20 or x == 24
				var in_west_clearing: bool = x >= 2 and x <= 11 and y >= 6 and y <= 15
				var in_plaza: bool = (x >= 13 and x <= 19 and y >= 8 and y <= 15) or (x >= 14 and x <= 16 and y >= 3 and y <= 7) or (x >= 24 and x <= 27 and y >= 9 and y <= 12)
				if (near_border or near_river) and not in_west_clearing and not in_plaza:
					if (x * 7 + y * 13) % 4 == 0:
						_ground_layer.set_cell(Vector2i(x, y), SOURCE_KENNEY, GRASS_TILES[(x + y) % GRASS_TILES.size()])
					elif (x * 11 + y * 5) % 9 == 0:
						_ground_layer.set_cell(Vector2i(x, y), SOURCE_KENNEY, FLOWER_TILES[(x + y) % FLOWER_TILES.size()])

	# Minimal plaza & path accents (flat ColorRect patches handle readability)
	_ground_layer.set_cell(Vector2i(15, 10), SOURCE_KENNEY, PLAZA_ORNAMENT)
	_ground_layer.set_cell(Vector2i(16, 10), SOURCE_KENNEY, PLAZA_ORNAMENT)
	_decor_layer.set_cell(Vector2i(11, 5), SOURCE_KENNEY, SIGN_TILE)
	_decor_layer.set_cell(Vector2i(2, 5), SOURCE_KENNEY, FENCE_POST)
	_decor_layer.set_cell(Vector2i(12, 5), SOURCE_KENNEY, FENCE_POST)
	_decor_layer.set_cell(Vector2i(13, 7), SOURCE_KENNEY, CAMPFIRE_TILE)
	_decor_layer.set_cell(Vector2i(18, 7), SOURCE_KENNEY, CAMPFIRE_TILE)
	_decor_layer.set_cell(Vector2i(12, 15), SOURCE_KENNEY, PLANT_TALL)
	_decor_layer.set_cell(Vector2i(19, 15), SOURCE_KENNEY, PLANT_TALL)

	# Straight vertical 3-tile river (x=21..23, capa 3 world_gaps) with uniform water body
	for y: int in range(1, ROOM_HEIGHT - 1):
		for x: int in range(21, 24):
			_gap_layer.set_cell(Vector2i(x, y), SOURCE_KENNEY, WATER_BODY)

	# Two clean wooden docks signaling the Dash jump across the river
	for y: int in range(10, 12):
		_decor_layer.set_cell(Vector2i(20, y), SOURCE_KENNEY, WOOD_TILE)
		_decor_layer.set_cell(Vector2i(24, y), SOURCE_KENNEY, WOOD_TILE)
	_decor_layer.set_cell(Vector2i(25, 8), SOURCE_KENNEY, PLANT_TALL)
	_decor_layer.set_cell(Vector2i(27, 13), SOURCE_KENNEY, PLANT_TALL)


func _setup_debris() -> void:
	for child: Node in _debris_root.get_children():
		child.queue_free()
	_debris_nodes.clear()
	if bool(GameState.story_flags.get("portal_1_repaired", false)):
		return
	for cell: Vector2i in DEBRIS_CELLS:
		var debris_id: String = "debris_%d_%d" % [cell.x, cell.y]
		if GameState.sanctuary_debris_cleared.has(debris_id):
			continue
		_spawn_debris(debris_id, cell)


func _spawn_debris(debris_id: String, cell: Vector2i) -> void:
	var body: StaticBody2D = StaticBody2D.new()
	body.position = Vector2((float(cell.x) + 0.5) * float(TILE_SIZE.x), (float(cell.y) + 0.5) * float(TILE_SIZE.y))
	body.collision_layer = WORLD_WALLS_BIT
	body.collision_mask = 0
	body.add_to_group("sanctuary_interactable")

	var col: CollisionShape2D = CollisionShape2D.new()
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = Vector2(14.0, 14.0)
	col.shape = rect
	body.add_child(col)

	var sprite: Sprite2D = Sprite2D.new()
	sprite.texture = _make_tile_atlas(DEBRIS_TILE)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.modulate = Color(1.0, 0.164706, 0.521569, 1.0)
	body.add_child(sprite)

	var zone: Area2D = Area2D.new()
	zone.set_script(INTERACT_SCRIPT)
	zone.collision_layer = INTERACTABLE_BIT
	zone.collision_mask = 0
	var zcol: CollisionShape2D = CollisionShape2D.new()
	var circle: CircleShape2D = CircleShape2D.new()
	circle.radius = 18.0
	zcol.shape = circle
	zone.add_child(zcol)
	zone.connect("interacted", _on_debris_interacted.bind(debris_id))
	body.add_child(zone)

	_debris_root.add_child(body)
	_debris_nodes[debris_id] = body


func _on_debris_interacted(_interactor: Node2D, debris_id: String) -> void:
	if not _debris_nodes.has(debris_id):
		return
	var node: Node2D = _debris_nodes[debris_id] as Node2D
	var burst_pos: Vector2 = node.global_position
	_debris_nodes.erase(debris_id)
	node.queue_free()

	if not GameState.sanctuary_debris_cleared.has(debris_id):
		GameState.sanctuary_debris_cleared.append(debris_id)
	GameState.player_state.add_fragments(5)
	AudioManager.play_sfx(&"sfx_build_clear")
	FxHelper.spawn_burst(self, burst_pos, Color(1.0, 0.165, 0.522, 1.0), 12)
	EventBus.drone_expression_changed.emit("happy", 2.4)
	EventBus.drone_bubble_requested.emit("¡Escombro despejado, mi amor!", 2.5)

	if _debris_nodes.is_empty():
		GameState.set_story_flag("portal_1_repaired", true)
		_refresh_portal_state()
		EventBus.toast_requested.emit("¡Portal a Grieta 01 despejado!", 3.0)
		SaveManager.save_game(GameState.build_save_dict())


func _setup_marce_sprite() -> void:
	var marce_gone: bool = bool(GameState.story_flags.get("marce_kidnapped", false))
	_marce_root.visible = not marce_gone
	_marce_zone.set_deferred("monitoring", not marce_gone)
	_marce_zone.set_deferred("monitorable", not marce_gone)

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


func _register_hd_labels() -> void:
	var overlays: Array[Node] = get_tree().get_nodes_in_group("world_label_overlay")
	if overlays.is_empty():
		return
	var ov: Node = overlays[0]
	ov.call("register_label", "hub_marce", _marce_root, "Marce", Vector2(0.0, -24.0), Color(0.55, 0.88, 1.0, 1.0), "tag")
	ov.call("register_label", "hub_core", get_node("SaveTerminal"), "Núcleo", Vector2(0.0, -18.0), Color(0.0, 0.898039, 1.0, 1.0), "tag")
	ov.call("register_label", "hub_portal", _portal_root, "Grieta 01", Vector2(0.0, -20.0), Color(1.0, 0.45, 0.72, 1.0), "tag")
	ov.call("register_label", "hub_trophy", _boss_trophy, "Anclaje 01 · Revancha", Vector2(0.0, -22.0), Color(1.0, 0.45, 0.72, 1.0), "tag")
	var opened: bool = bool(GameState.story_flags.get("east_wing_chest_opened", false))
	ov.call("register_label", "hub_chest", _chest_root, "Recuerdo 14 Feb" if opened else "Tesoro", Vector2(0.0, -16.0), Color(0.960784, 0.721569, 0.180392, 1.0), "tag")
	ov.call("update_label", "hub_chest", "Recuerdo 14 Feb" if opened else "Tesoro", _is_east_wing_unlocked(), Color(0.960784, 0.721569, 0.180392, 1.0))


func _setup_east_chest() -> void:
	var opened: bool = bool(GameState.story_flags.get("east_wing_chest_opened", false))
	_chest_sprite.texture = _make_tile_atlas(CHEST_OPEN_TILE if opened else CHEST_CLOSED_TILE)
	_chest_sprite.modulate = Color(0.85, 0.9, 1.0, 0.75) if opened else Color(1.0, 0.92, 0.55, 1.0)
	_chest_label.text = "Recuerdo 14 Feb" if opened else "Tesoro"
	var overlays: Array[Node] = get_tree().get_nodes_in_group("world_label_overlay")
	if not overlays.is_empty():
		overlays[0].call("update_label", "hub_chest", "Recuerdo 14 Feb" if opened else "Tesoro", true, Color(0.960784, 0.721569, 0.180392, 1.0))


func _connect_interactables() -> void:
	_marce_zone.connect("interacted", _on_marce_interacted)
	_save_zone.connect("interacted", _on_save_interacted)
	_portal_zone.connect("interacted", _on_rift_portal_interacted)
	_boss_trophy_zone.connect("interacted", _on_boss_trophy_interacted)
	_chest_zone.connect("interacted", _on_east_chest_interacted)
	_east_barrier_zone.connect("interacted", _on_east_barrier_interacted)
	_refresh_portal_state()


func _on_east_barrier_interacted(_interactor: Node2D) -> void:
	AudioManager.play_sfx(&"sfx_ui_hover")
	EventBus.toast_requested.emit("Ala Este sellada · Derrota al Anclaje 01 y abre sorpresa_14feb_2027.exe", 3.0)

	var boss_done: bool = GameState.is_boss_1_defeated()
	_boss_trophy.visible = boss_done
	_boss_trophy_zone.set_deferred("monitoring", boss_done)
	_boss_trophy_zone.set_deferred("monitorable", boss_done)


func _refresh_portal_state() -> void:
	var repaired: bool = bool(GameState.story_flags.get("portal_1_repaired", false))
	_portal_zone.set_deferred("monitoring", repaired)
	_portal_zone.set_deferred("monitorable", repaired)
	_portal_core.color = Color(1.0, 0.164706, 0.521569, 1.0) if repaired else Color(0.28, 0.22, 0.34, 0.8)


func _place_player_and_camera() -> void:
	var spawn_px: Vector2 = Vector2(15.5 * float(TILE_SIZE.x), 12.5 * float(TILE_SIZE.y))
	_player.position = spawn_px
	if _player.has_method("set_spawn_position"):
		_player.call("set_spawn_position", spawn_px)
	_camera.enabled = true
	_camera.zoom = Vector2(1.0, 1.0)
	_camera.offset = Vector2.ZERO
	_camera.limit_left = 0
	_camera.limit_top = 0
	_camera.limit_right = ROOM_WIDTH * TILE_SIZE.x
	_camera.limit_bottom = ROOM_HEIGHT * TILE_SIZE.y
	_camera.position_smoothing_enabled = true
	_camera.position_smoothing_speed = 8.0
	_camera.make_current()
	FxHelper.attach_camera_shaker(_camera)


func _make_tile_atlas(coords: Vector2i) -> AtlasTexture:
	var atlas: AtlasTexture = AtlasTexture.new()
	atlas.atlas = KENNEY_TEX
	atlas.region = Rect2(coords.x * TILE_SIZE.x, coords.y * TILE_SIZE.y, TILE_SIZE.x, TILE_SIZE.y)
	return atlas


func _on_marce_interacted(_interactor: Node2D) -> void:
	if bool(GameState.story_flags.get("prologue_completed", false)):
		EventBus.dialogue_requested.emit("sanctuary_idle_marce")
	else:
		EventBus.dialogue_requested.emit("scene_1_1_prologue")


func _on_dialogue_finished(sequence_id: String) -> void:
	if sequence_id == "scene_1_1_prologue":
		GameState.set_story_flag("prologue_completed", true)
		SaveManager.save_game(GameState.build_save_dict())


func _on_cutscene_finished(cutscene_id: String) -> void:
	if cutscene_id != "cutscene_01_tajo":
		return
	GameState.set_story_flag("prologue_completed", true)
	GameState.set_story_flag("marce_kidnapped", true)
	_apply_world_story_state()
	EventBus.camera_shake_requested.emit(4.5, 0.25)
	if not bool(GameState.story_flags.get("drone_wakeup_seen", false)):
		GameState.set_story_flag("drone_wakeup_seen", true)
		EventBus.dialogue_requested.emit("scene_1_3_drone_wakeup")
	SaveManager.save_game(GameState.build_save_dict())


func _on_save_interacted(_interactor: Node2D) -> void:
	if not bool(GameState.story_flags.get("marce_kidnapped", false)):
		EventBus.toast_requested.emit("Ejecutando sorpresa_14feb.exe... [ERROR FATAL: FISURA DETECTADA]", 2.2)
		EventBus.cutscene_requested.emit("cutscene_01_tajo")
		return
	AudioManager.play_sfx(&"sfx_ui_confirm")
	EventBus.valentine_overlay_requested.emit("terminal")


func _on_rift_portal_interacted(_interactor: Node2D) -> void:
	if not bool(GameState.story_flags.get("portal_1_repaired", false)):
		EventBus.toast_requested.emit("Despeja los 3 escombros del norte", 2.0)
		return
	AudioManager.play_sfx(&"sfx_ui_confirm")
	SceneRouter.change_scene(RIFT_SCENE)


func _on_boss_trophy_interacted(_interactor: Node2D) -> void:
	if not GameState.is_boss_1_defeated():
		return
	AudioManager.play_sfx(&"sfx_ui_confirm")
	SceneRouter.change_scene(BOSS_SCENE)


func _on_east_chest_interacted(_interactor: Node2D) -> void:
	if bool(GameState.story_flags.get("east_wing_chest_opened", false)):
		AudioManager.play_sfx(&"sfx_ui_confirm")
		EventBus.valentine_overlay_requested.emit("east_wing_note")
		return
	GameState.set_story_flag("east_wing_chest_opened", true)
	GameState.set_story_flag("crimson_flower_unlocked", true)
	GameState.player_state.add_fragments(40)
	AudioManager.play_sfx(&"sfx_unlock_major")
	FxHelper.spawn_burst(self, _chest_sprite.global_position, Color(0.961, 0.722, 0.180, 1.0), 18)
	EventBus.drone_expression_changed.emit("happy", 3.4)
	_setup_east_chest()
	EventBus.toast_requested.emit("¡Tesoro del Ala Este + Flor Carmesí desbloqueada!", 3.0)
	SaveManager.save_game(GameState.build_save_dict())
	EventBus.valentine_overlay_requested.emit("east_wing_note")
