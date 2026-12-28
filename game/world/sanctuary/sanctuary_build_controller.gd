extends Node2D

const CATALOG_PATH: String = "res://data/sanctuary_build_catalog.json"
const VALENTINE_TEXTS_PATH: String = "res://data/valentine/valentine_texts.json"
const BUILD_BUBBLES: Array[String] = [
	"¡Qué bien te quedó eso, mi amor!",
	"Sin bugs visuales... ¡puro arte!",
	"¿Hacemos un commit después?",
	"Mi ingeniera favorita en acción ^_^",
	"Aquí vigilando tus cables, mi vida."
]
const TILE_SIZE: int = 16
const COLOR_VALID: Color = Color(0.0, 0.898039, 1.0, 0.85)
const COLOR_INVALID: Color = Color(0.901961, 0.223529, 0.337255, 0.85)

@export var walls_layer_path: NodePath
@export var gap_layer_path: NodePath
@export var player_path: NodePath
@export var room_width: int = 30
@export var room_height: int = 22

const WORLD_WALLS_BIT: int = 1
const LEGACY_ID_MAP: Dictionary = {
	"potion_decor": "flower_pot",
	"potion_purple": "flower_pot",
	"potion_red": "flower_pot",
	"lever": "workshop_fence",
	"trapdoor": "wood_floor",
	"neon_lamp_crimson": "torch"
}

var _walls_layer: TileMapLayer = null
var _gap_layer: TileMapLayer = null
var _player: Node2D = null
var _props_root: Node2D = null
var _ground_props_root: Node2D = null
var _cursor: Line2D = null
var _catalog: Dictionary = {}
var _item_order: Array[StringName] = []
var _placed_nodes: Dictionary = {}
var _selected_id: StringName = &"wood_floor"
var _is_active: bool = false
var _hovered_cell: Vector2i = Vector2i.ZERO


func _ready() -> void:
	add_to_group("build_controller")
	_walls_layer = get_node_or_null(walls_layer_path) as TileMapLayer
	_gap_layer = get_node_or_null(gap_layer_path) as TileMapLayer
	_player = get_node_or_null(player_path) as Node2D
	_load_catalog()
	_ground_props_root = Node2D.new()
	_ground_props_root.name = "PlacedGroundProps"
	_ground_props_root.z_index = -1
	add_child(_ground_props_root)
	_props_root = Node2D.new()
	_props_root.name = "PlacedProps"
	add_child(_props_root)
	_build_cursor()
	EventBus.build_item_selected.connect(_on_item_selected)
	call_deferred("_restore_saved_props")


func _exit_tree() -> void:
	if _is_active:
		_set_active(false, false)


func _unhandled_input(event: InputEvent) -> void:
	if GameState.is_gameplay_blocked():
		return

	if event.is_action_pressed("toggle_build"):
		_set_active(not _is_active, true)
		get_viewport().set_input_as_handled()
		return

	if not _is_active:
		return

	if event.is_action_pressed("pause"):
		_set_active(false, true)
		get_viewport().set_input_as_handled()
		return

	if event is InputEventKey and event.pressed and not event.echo:
		var key_ev: InputEventKey = event as InputEventKey
		var idx: int = key_ev.physical_keycode - KEY_1
		if idx >= 0 and idx < _item_order.size():
			_select_item(_item_order[idx])

	if event is InputEventMouseButton and event.pressed:
		var mouse_ev: InputEventMouseButton = event as InputEventMouseButton
		_update_hovered_cell()
		if mouse_ev.button_index == MOUSE_BUTTON_LEFT:
			_try_place(_hovered_cell)
			get_viewport().set_input_as_handled()
		elif mouse_ev.button_index == MOUSE_BUTTON_RIGHT:
			_try_remove(_hovered_cell)
			get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if not _is_active or GameState.is_gameplay_blocked():
		_cursor.visible = false
		return
	_update_hovered_cell()
	_cursor.visible = true
	_cursor.position = Vector2(_hovered_cell.x * TILE_SIZE, _hovered_cell.y * TILE_SIZE)
	_cursor.default_color = COLOR_VALID if _can_place_at(_hovered_cell, _selected_id) else COLOR_INVALID


func _load_catalog() -> void:
	_catalog.clear()
	_item_order.clear()
	if not FileAccess.file_exists(CATALOG_PATH):
		push_warning("[BUILD] Catalogo no encontrado: %s" % CATALOG_PATH)
		return
	var file: FileAccess = FileAccess.open(CATALOG_PATH, FileAccess.READ)
	if file == null:
		return
	var json: JSON = JSON.new()
	if json.parse(file.get_as_text()) != OK or not (json.data is Dictionary):
		file.close()
		return
	file.close()

	var items: Variant = (json.data as Dictionary).get("items", [])
	if not (items is Array):
		return
	for raw: Variant in items as Array:
		if not (raw is Dictionary):
			continue
		var entry: Dictionary = raw as Dictionary
		var item_id: StringName = StringName(str(entry.get("id", "")))
		var tex_path: String = str(entry.get("texture", ""))
		if item_id.is_empty() or not ResourceLoader.exists(tex_path):
			continue
		var tex: Texture2D = ResourceLoader.load(tex_path) as Texture2D
		var reg: Array = entry.get("region", [0, 0, 16, 16]) as Array
		var rect: Rect2 = Rect2(float(reg[0]), float(reg[1]), float(reg[2]), float(reg[3]))
		_catalog[item_id] = {
			"cost": int(entry.get("cost", 5)),
			"label": str(entry.get("label", String(item_id))),
			"layer": str(entry.get("layer", "decor")),
			"solid": bool(entry.get("solid", true)),
			"unlock_flag": str(entry.get("unlock_flag", "")),
			"tex": _make_atlas(tex, rect)
		}
		_item_order.append(item_id)
	if not _item_order.is_empty():
		_selected_id = _item_order[0]
	print("[BUILD] Catalogo cargado (%d items)" % _item_order.size())


func _make_atlas(sheet: Texture2D, region: Rect2) -> AtlasTexture:
	var atlas: AtlasTexture = AtlasTexture.new()
	atlas.atlas = sheet
	atlas.region = region
	return atlas


func _build_cursor() -> void:
	_cursor = Line2D.new()
	_cursor.width = 1.5
	_cursor.default_color = COLOR_VALID
	_cursor.closed = true
	_cursor.visible = false
	_cursor.points = PackedVector2Array([
		Vector2(0, 0), Vector2(TILE_SIZE, 0), Vector2(TILE_SIZE, TILE_SIZE), Vector2(0, TILE_SIZE)
	])
	add_child(_cursor)


func _set_active(active: bool, autosave_on_exit: bool) -> void:
	_is_active = active
	GameState.is_build_mode = active
	_cursor.visible = active
	EventBus.build_mode_changed.emit(active)
	if not active and autosave_on_exit:
		SaveManager.save_game(GameState.build_save_dict())


func _select_item(item_id: StringName) -> void:
	if _catalog.has(item_id):
		_selected_id = item_id
		EventBus.build_item_selected.emit(item_id)


func _on_item_selected(item_id: StringName) -> void:
	if _catalog.has(item_id):
		_selected_id = item_id


func _update_hovered_cell() -> void:
	var local_pos: Vector2 = get_local_mouse_position()
	_hovered_cell = Vector2i(int(floor(local_pos.x / float(TILE_SIZE))), int(floor(local_pos.y / float(TILE_SIZE))))


func _can_place_at(cell: Vector2i, item_id: StringName) -> bool:
	if not _catalog.has(item_id):
		return false
	if cell.x <= 0 or cell.y <= 0 or cell.x >= room_width - 1 or cell.y >= room_height - 1:
		return false
	if _placed_nodes.has(_cell_key(cell)):
		return false
	var unlock_flag: String = str(_catalog[item_id].get("unlock_flag", ""))
	if not unlock_flag.is_empty() and not bool(GameState.story_flags.get(unlock_flag, false)):
		return false
	var cost: int = int(_catalog[item_id]["cost"])
	if GameState.player_state.fragments < cost:
		return false
	if _walls_layer != null and _walls_layer.get_cell_source_id(cell) != -1:
		return false
	if _gap_layer != null and _gap_layer.get_cell_source_id(cell) != -1:
		return false

	var is_solid: bool = bool(_catalog[item_id]["solid"])
	var cell_center: Vector2 = Vector2((float(cell.x) + 0.5) * float(TILE_SIZE), (float(cell.y) + 0.5) * float(TILE_SIZE))
	if is_solid and _player != null:
		var player_cell: Vector2i = Vector2i(int(floor(_player.global_position.x / float(TILE_SIZE))), int(floor(_player.global_position.y / float(TILE_SIZE))))
		if player_cell == cell or _player.global_position.distance_to(cell_center) < 14.0:
			return false
	for zone: Node in get_tree().get_nodes_in_group("sanctuary_interactable"):
		if is_instance_valid(zone) and zone is Node2D and (zone as Node2D).global_position.distance_to(cell_center) < 20.0:
			return false
	return true


func _try_place(cell: Vector2i) -> void:
	if not _can_place_at(cell, _selected_id):
		return
	var cost: int = int(_catalog[_selected_id]["cost"])
	var layer_name: String = str(_catalog[_selected_id]["layer"])
	GameState.player_state.fragments = maxi(0, GameState.player_state.fragments - cost)
	EventBus.player_fragments_changed.emit(GameState.player_state.fragments)
	_spawn_prop_node(cell, _selected_id)
	GameState.sanctuary_placed_props.append({
		"id": String(_selected_id), "item_id": String(_selected_id),
		"cell_x": cell.x, "cell_y": cell.y, "x": cell.x, "y": cell.y, "layer": layer_name
	})
	if _selected_id == &"crimson_flower":
		AudioManager.play_sfx(&"sfx_unlock_major")
		EventBus.drone_expression_changed.emit("happy", 3.2)
		EventBus.drone_bubble_requested.emit(_pick_flower_bubble(), 3.2)
	else:
		AudioManager.play_sfx(&"sfx_build_place")
		if GameState.sanctuary_placed_props.size() == 1 or randf() < 0.25:
			EventBus.drone_expression_changed.emit("happy", 2.2)
			EventBus.drone_bubble_requested.emit(BUILD_BUBBLES[randi() % BUILD_BUBBLES.size()], 2.8)


func _pick_flower_bubble() -> String:
	if FileAccess.file_exists(VALENTINE_TEXTS_PATH):
		var file: FileAccess = FileAccess.open(VALENTINE_TEXTS_PATH, FileAccess.READ)
		if file != null:
			var json: JSON = JSON.new()
			if json.parse(file.get_as_text()) == OK and json.data is Dictionary:
				var arr: Variant = (json.data as Dictionary).get("flower_placed_bubbles", [])
				if arr is Array and not (arr as Array).is_empty():
					file.close()
					return str((arr as Array)[randi() % (arr as Array).size()])
			file.close()
	return "¡Qué hermosa Flor Carmesí, mi amor!"


func _try_remove(cell: Vector2i) -> void:
	var key: String = _cell_key(cell)
	if not _placed_nodes.has(key):
		return
	var entry: Dictionary = _placed_nodes[key] as Dictionary
	var prop_node: Node = entry["node"] as Node
	var item_id: StringName = StringName(str(entry["id"]))
	if is_instance_valid(prop_node):
		prop_node.queue_free()
	_placed_nodes.erase(key)
	for i: int in range(GameState.sanctuary_placed_props.size() - 1, -1, -1):
		var rec: Dictionary = GameState.sanctuary_placed_props[i]
		if int(rec.get("cell_x", rec.get("x", -1))) == cell.x and int(rec.get("cell_y", rec.get("y", -1))) == cell.y:
			GameState.sanctuary_placed_props.remove_at(i)
	if _catalog.has(item_id):
		GameState.player_state.add_fragments(int(_catalog[item_id]["cost"]))
	AudioManager.play_sfx(&"sfx_build_clear")


func _spawn_prop_node(cell: Vector2i, item_id: StringName) -> void:
	if not _catalog.has(item_id):
		return
	var def: Dictionary = _catalog[item_id] as Dictionary
	var is_solid: bool = bool(def["solid"])
	var layer_name: String = str(def["layer"])
	var pos: Vector2 = Vector2((float(cell.x) + 0.5) * float(TILE_SIZE), (float(cell.y) + 0.5) * float(TILE_SIZE))

	var sprite: Sprite2D = Sprite2D.new()
	sprite.texture = def["tex"] as Texture2D
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.position = pos

	var container: Node = sprite
	if item_id == &"crimson_flower":
		var flower_root: Node2D = Node2D.new()
		flower_root.position = pos
		var stem: Polygon2D = Polygon2D.new()
		stem.color = Color(0.0, 0.898039, 1.0, 0.95)
		stem.polygon = PackedVector2Array([Vector2(-1, 0), Vector2(1, 0), Vector2(1, 6), Vector2(-1, 6)])
		flower_root.add_child(stem)
		var petals: Polygon2D = Polygon2D.new()
		petals.color = Color(1.0, 0.164706, 0.521569, 1.0)
		petals.polygon = PackedVector2Array([Vector2(0, -6), Vector2(5, -2), Vector2(3, 2), Vector2(-3, 2), Vector2(-5, -2)])
		flower_root.add_child(petals)
		var core: Polygon2D = Polygon2D.new()
		core.color = Color(0.960784, 0.721569, 0.180392, 1.0)
		core.polygon = PackedVector2Array([Vector2(0, -3.5), Vector2(2, -1.5), Vector2(0, 0.5), Vector2(-2, -1.5)])
		flower_root.add_child(core)
		var sparks: CPUParticles2D = CPUParticles2D.new()
		sparks.amount = 4
		sparks.lifetime = 1.6
		sparks.gravity = Vector2(0.0, -10.0)
		sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
		sparks.emission_sphere_radius = 4.0
		sparks.color = Color(1.0, 0.35, 0.65, 0.75)
		flower_root.add_child(sparks)
		sprite.queue_free()
		container = flower_root
	elif is_solid:
		var body: StaticBody2D = StaticBody2D.new()
		body.position = pos
		body.collision_layer = WORLD_WALLS_BIT
		body.collision_mask = 0
		var col: CollisionShape2D = CollisionShape2D.new()
		var rect_shape: RectangleShape2D = RectangleShape2D.new()
		rect_shape.size = Vector2(14.0, 14.0)
		col.shape = rect_shape
		body.add_child(col)
		sprite.position = Vector2.ZERO
		body.add_child(sprite)
		container = body

	if layer_name == "ground" and not is_solid:
		_ground_props_root.add_child(container)
	else:
		_props_root.add_child(container)
	_placed_nodes[_cell_key(cell)] = {"id": String(item_id), "node": container}


func _is_cell_valid_for_restore(cell: Vector2i) -> bool:
	if cell.x <= 0 or cell.y <= 0 or cell.x >= room_width - 1 or cell.y >= room_height - 1:
		return false
	if _walls_layer != null and _walls_layer.get_cell_source_id(cell) != -1:
		return false
	if _gap_layer != null and _gap_layer.get_cell_source_id(cell) != -1:
		return false
	var cell_center: Vector2 = Vector2((float(cell.x) + 0.5) * float(TILE_SIZE), (float(cell.y) + 0.5) * float(TILE_SIZE))
	for zone: Node in get_tree().get_nodes_in_group("sanctuary_interactable"):
		if is_instance_valid(zone) and zone is Node2D and (zone as Node2D).global_position.distance_to(cell_center) < 20.0:
			return false
	return true


func clear_all_props() -> void:
	for key_variant: Variant in _placed_nodes.keys():
		var entry: Dictionary = _placed_nodes[key_variant] as Dictionary
		var prop_node: Node = entry.get("node") as Node
		if is_instance_valid(prop_node):
			prop_node.queue_free()
	_placed_nodes.clear()
	GameState.sanctuary_placed_props.clear()
	SaveManager.save_game(GameState.build_save_dict())


func _restore_saved_props() -> void:
	var kept: Array[Dictionary] = []
	var discarded_any: bool = false
	for rec: Dictionary in GameState.sanctuary_placed_props:
		var raw_id: String = str(rec.get("id", rec.get("item_id", "")))
		if LEGACY_ID_MAP.has(raw_id):
			raw_id = str(LEGACY_ID_MAP[raw_id])
		var item_id: StringName = StringName(raw_id)
		var cx: int = int(rec.get("cell_x", rec.get("x", -1)))
		var cy: int = int(rec.get("cell_y", rec.get("y", -1)))
		var cell: Vector2i = Vector2i(cx, cy)
		if cx >= 0 and cy >= 0 and _catalog.has(item_id) and _is_cell_valid_for_restore(cell) and not _placed_nodes.has(_cell_key(cell)):
			_spawn_prop_node(cell, item_id)
			var clean_rec: Dictionary = rec.duplicate(true)
			clean_rec["id"] = raw_id
			clean_rec["item_id"] = raw_id
			clean_rec["cell_x"] = cx
			clean_rec["cell_y"] = cy
			clean_rec["x"] = cx
			clean_rec["y"] = cy
			kept.append(clean_rec)
		else:
			discarded_any = true
			if _catalog.has(item_id):
				GameState.player_state.add_fragments(int(_catalog[item_id]["cost"]))
	if discarded_any:
		GameState.sanctuary_placed_props = kept
		SaveManager.save_game(GameState.build_save_dict())


func _cell_key(cell: Vector2i) -> String:
	return "%d,%d" % [cell.x, cell.y]
