extends Node2D

const CATALOG_PATH: String = "res://data/sanctuary_build_catalog.json"
const TILE_SIZE: int = 16
const COLOR_VALID: Color = Color(0.0, 0.898039, 1.0, 0.85)
const COLOR_INVALID: Color = Color(0.901961, 0.223529, 0.337255, 0.85)

@export var walls_layer_path: NodePath
@export var player_path: NodePath
@export var room_width: int = 24
@export var room_height: int = 15

var _walls_layer: TileMapLayer = null
var _player: Node2D = null
var _props_root: Node2D = null
var _cursor: Line2D = null
var _catalog: Dictionary = {}
var _item_order: Array[StringName] = []
var _placed_nodes: Dictionary = {}
var _selected_id: StringName = &"torch"
var _is_active: bool = false
var _hovered_cell: Vector2i = Vector2i.ZERO


func _ready() -> void:
	_walls_layer = get_node_or_null(walls_layer_path) as TileMapLayer
	_player = get_node_or_null(player_path) as Node2D
	_load_catalog()
	_props_root = Node2D.new()
	_props_root.name = "PlacedProps"
	add_child(_props_root)
	_build_cursor()
	EventBus.build_item_selected.connect(_on_item_selected)
	_restore_saved_props()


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
	var cost: int = int(_catalog[item_id]["cost"])
	if GameState.player_state.fragments < cost:
		return false
	if _walls_layer != null and _walls_layer.get_cell_source_id(cell) != -1:
		return false

	var cell_center: Vector2 = Vector2((float(cell.x) + 0.5) * float(TILE_SIZE), (float(cell.y) + 0.5) * float(TILE_SIZE))
	if _player != null and _player.global_position.distance_to(cell_center) < 14.0:
		return false
	for zone: Node in get_tree().get_nodes_in_group("sanctuary_interactable"):
		if zone is Node2D and (zone as Node2D).global_position.distance_to(cell_center) < 20.0:
			return false
	return true


func _try_place(cell: Vector2i) -> void:
	if not _can_place_at(cell, _selected_id):
		return
	var cost: int = int(_catalog[_selected_id]["cost"])
	GameState.player_state.fragments = maxi(0, GameState.player_state.fragments - cost)
	EventBus.player_fragments_changed.emit(GameState.player_state.fragments)
	_spawn_prop_node(cell, _selected_id)
	GameState.sanctuary_placed_props.append({
		"id": String(_selected_id), "item_id": String(_selected_id),
		"cell_x": cell.x, "cell_y": cell.y, "x": cell.x, "y": cell.y, "layer": "decor"
	})
	AudioManager.play_sfx(&"sfx_build_place")


func _try_remove(cell: Vector2i) -> void:
	var key: String = _cell_key(cell)
	if not _placed_nodes.has(key):
		return
	var entry: Dictionary = _placed_nodes[key] as Dictionary
	var sprite: Node = entry["node"] as Node
	var item_id: StringName = StringName(str(entry["id"]))
	if is_instance_valid(sprite):
		sprite.queue_free()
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
	var sprite: Sprite2D = Sprite2D.new()
	sprite.texture = _catalog[item_id]["tex"] as Texture2D
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.position = Vector2((float(cell.x) + 0.5) * float(TILE_SIZE), (float(cell.y) + 0.5) * float(TILE_SIZE))
	_props_root.add_child(sprite)
	_placed_nodes[_cell_key(cell)] = {"id": String(item_id), "node": sprite}


func _restore_saved_props() -> void:
	for rec: Dictionary in GameState.sanctuary_placed_props:
		var raw_id: String = str(rec.get("id", rec.get("item_id", "")))
		if raw_id == "potion_decor":
			raw_id = "potion_purple"
		var item_id: StringName = StringName(raw_id)
		var cx: int = int(rec.get("cell_x", rec.get("x", -1)))
		var cy: int = int(rec.get("cell_y", rec.get("y", -1)))
		if cx >= 0 and cy >= 0 and _catalog.has(item_id):
			_spawn_prop_node(Vector2i(cx, cy), item_id)


func _cell_key(cell: Vector2i) -> String:
	return "%d,%d" % [cell.x, cell.y]
