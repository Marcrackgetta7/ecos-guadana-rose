extends Node2D

const EXPRESSIONS: Array[String] = ["normal", "happy", "alert", "glitch", "debug"]

@export var follow_offset: Vector2 = Vector2(-18.0, -16.0)
@export var follow_speed: float = 6.5

var target: Node2D = null
var resting_mode: bool = false

@onready var _chassis: Node2D = $ChassisRoot
@onready var _halo: Polygon2D = $ChassisRoot/Halo
@onready var _thruster: Polygon2D = $ChassisRoot/Thruster
@onready var _visor: Sprite2D = $ChassisRoot/VisorSprite
@onready var _heart: Polygon2D = $ChassisRoot/HappyHeart
@onready var _bubble_panel: PanelContainer = $BubblePanel

var _expression: String = "normal"
var _default_expression: String = "normal"
var _expr_timer: float = 0.0
var _bubble_timer: float = 0.0
var _bob_t: float = 0.0
var _blink_timer: float = 2.6
var _was_qa_open: bool = false
var _manual_qa_override: bool = false
var _textures: Dictionary = {}


func _ready() -> void:
	_bubble_panel.visible = false
	_visor.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build_visor_textures()
	EventBus.drone_expression_changed.connect(_on_expression_requested)
	EventBus.drone_bubble_requested.connect(_on_bubble_requested)
	_apply_expression_visuals("normal")
	call_deferred("_register_hd_bubble")


func _register_hd_bubble() -> void:
	var overlays: Array[Node] = get_tree().get_nodes_in_group("world_label_overlay")
	if not overlays.is_empty():
		overlays[0].call("register_label", "drone_bubble", self, "", Vector2(0.0, -18.0), Color(0.960784, 0.721569, 0.180392, 1.0), "bubble")
		overlays[0].call("update_label", "drone_bubble", "", false, Color.WHITE)


func set_target(node: Node2D) -> void:
	target = node


func set_default_expression(expr: String) -> void:
	if EXPRESSIONS.has(expr):
		_default_expression = expr
		if _expr_timer <= 0.0 and not _manual_qa_override:
			_expression = expr
			_apply_expression_visuals(_expression)


func set_expression(expr: String, duration: float = 0.0) -> void:
	_on_expression_requested(expr, duration)


func show_bubble(text: String, duration: float = 3.0) -> void:
	_on_bubble_requested(text, duration)


func _process(delta: float) -> void:
	_bob_t += delta
	if GameState.is_qa_open:
		if not _was_qa_open:
			_was_qa_open = true
			if not _manual_qa_override:
				_apply_expression_visuals("debug")
	elif _was_qa_open:
		_was_qa_open = false
		_manual_qa_override = false
		_expression = _default_expression
		_expr_timer = 0.0
		_apply_expression_visuals(_expression)

	if not resting_mode and is_instance_valid(target):
		var facing_x: float = 1.0
		var face_var: Variant = target.get("_facing_dir")
		if face_var != null:
			facing_x = float(face_var)
		else:
			var fvec: Variant = target.get("_facing")
			if fvec is Vector2 and absf((fvec as Vector2).x) > 0.1:
				facing_x = signf((fvec as Vector2).x)
		var desired: Vector2 = target.global_position + Vector2(follow_offset.x * facing_x, follow_offset.y)
		global_position = global_position.lerp(desired, minf(1.0, delta * follow_speed))

	if _expr_timer > 0.0:
		_expr_timer -= delta
		if _expr_timer <= 0.0:
			_manual_qa_override = false
			if GameState.is_qa_open:
				_apply_expression_visuals("debug")
			else:
				_expression = _default_expression
				_apply_expression_visuals(_expression)

	var active_expr: String = "debug" if (GameState.is_qa_open and not _manual_qa_override) else _expression
	_animate_expression(active_expr, delta)

	if _bubble_timer > 0.0:
		_bubble_timer -= delta
		if _bubble_timer <= 0.0:
			var overlays: Array[Node] = get_tree().get_nodes_in_group("world_label_overlay")
			if not overlays.is_empty():
				overlays[0].call("update_label", "drone_bubble", "", false, Color.WHITE)


func _animate_expression(active_expr: String, delta: float) -> void:
	_chassis.position = Vector2(0.0, sin(_bob_t * 3.8) * 2.0)
	_chassis.rotation = 0.0
	_thruster.visible = true
	_thruster.scale.y = 0.8 + absf(sin(_bob_t * 18.0)) * 0.45
	_heart.visible = active_expr == "happy"

	match active_expr:
		"happy":
			_chassis.position.y = -absf(sin(_bob_t * 6.5)) * 3.5
			_heart.position.y = -13.0 + sin(_bob_t * 5.0) * 1.5
		"alert":
			_chassis.rotation = sin(_bob_t * 16.0) * 0.08
			var flash_red: bool = int(_bob_t * 10.0) % 2 == 0
			_halo.color = Color(1.0, 0.165, 0.294, 1.0) if flash_red else Color(0.75, 0.1, 0.22, 1.0)
			_thruster.color = _halo.color
		"glitch":
			_chassis.position.x = sin(_bob_t * 72.0) * 1.8
			_chassis.position.y = cos(_bob_t * 55.0) * 1.2
			var frame_idx: int = int(_bob_t * 12.0) % 2
			_visor.texture = _textures["glitch_a" if frame_idx == 0 else "glitch_b"] as Texture2D
			_thruster.visible = int(_bob_t * 16.0) % 3 != 0
		"debug":
			var show_cursor: bool = int(_bob_t / 0.35) % 2 == 0
			_visor.texture = _textures["debug_on" if show_cursor else "debug_off"] as Texture2D
		_:
			_blink_timer -= delta
			if _blink_timer <= 0.0:
				_visor.texture = _textures["normal_blink"] as Texture2D
				if _blink_timer <= -0.12:
					_blink_timer = 2.8
					_visor.texture = _textures["normal"] as Texture2D


func _on_expression_requested(expr: String, duration: float) -> void:
	var key: String = expr if EXPRESSIONS.has(expr) else "normal"
	_expression = key
	_expr_timer = maxf(0.0, duration)
	if GameState.is_qa_open:
		_manual_qa_override = true
	_apply_expression_visuals(key)


func _on_bubble_requested(text: String, duration: float) -> void:
	var formatted: String = text.replace("{drone_name}", GameState.drone_name)
	_bubble_timer = clampf(duration, 1.0, 5.0)
	var overlays: Array[Node] = get_tree().get_nodes_in_group("world_label_overlay")
	if not overlays.is_empty():
		overlays[0].call("register_label", "drone_bubble", self, formatted, Vector2(0.0, -20.0), Color(0.960784, 0.721569, 0.180392, 1.0), "bubble")


func _apply_expression_visuals(expr: String) -> void:
	_heart.visible = expr == "happy"
	match expr:
		"happy":
			_visor.texture = _textures["happy"] as Texture2D
			_halo.color = Color(0.960784, 0.721569, 0.180392, 1.0)
			_thruster.color = Color(0.960784, 0.721569, 0.180392, 0.95)
		"alert":
			_visor.texture = _textures["alert"] as Texture2D
			_halo.color = Color(1.0, 0.165, 0.294, 1.0)
			_thruster.color = Color(1.0, 0.165, 0.294, 0.95)
		"glitch":
			_visor.texture = _textures["glitch_a"] as Texture2D
			_halo.color = Color(1.0, 0.164706, 0.521569, 1.0)
			_thruster.color = Color(1.0, 0.164706, 0.521569, 0.95)
		"debug":
			_visor.texture = _textures["debug_on"] as Texture2D
			_halo.color = Color(0.133333, 0.772549, 0.368627, 1.0)
			_thruster.color = Color(0.290196, 0.870588, 0.501961, 0.95)
		_:
			_visor.texture = _textures["normal"] as Texture2D
			_halo.color = Color(0.960784, 0.721569, 0.180392, 0.95)
			_thruster.color = Color(0.0, 0.898039, 1.0, 0.9)


func _build_visor_textures() -> void:
	_textures["normal"] = _make_pixel_tex(Color("0A1624"), {
		"C": Color("00E5FF")
	}, [
		"............",
		"............",
		".CCC....CCC.",
		".CCC....CCC.",
		".CCC....CCC.",
		".CCC....CCC.",
		"............",
		"............"
	])
	_textures["normal_blink"] = _make_pixel_tex(Color("0A1624"), {
		"C": Color("00E5FF")
	}, [
		"............",
		"............",
		"............",
		".CCC....CCC.",
		"............",
		"............",
		"............",
		"............"
	])
	_textures["happy"] = _make_pixel_tex(Color("1F1424"), {
		"Y": Color("FFE066"),
		"R": Color("FF2A85")
	}, [
		"............",
		"..Y......Y..",
		".YYY....YYY.",
		"Y...Y..Y...Y",
		"............",
		"RR........RR",
		"............",
		"............"
	])
	_textures["alert"] = _make_pixel_tex(Color("2A0810"), {
		"W": Color("FFFFFF"),
		"R": Color("FF2A4B")
	}, [
		"....RWWWR...",
		"....RWWWR...",
		"....RWWWR...",
		"....RWWWR...",
		".....RWR....",
		"............",
		"....RWWWR...",
		"....RWWWR..."
	])
	_textures["glitch_a"] = _make_pixel_tex(Color("140818"), {
		"R": Color("FF2A85"),
		"C": Color("00E5FF"),
		"W": Color("FFFFFF")
	}, [
		"RRRRR..CC...",
		"..WWWWWW..RR",
		"CC..RRRRRRRR",
		"RRR...CCC...",
		"....WWWWWWW.",
		"CCCC..RRRR..",
		"..RR..WWWW..",
		"RRRR....CCCC"
	])
	_textures["glitch_b"] = _make_pixel_tex(Color("140818"), {
		"R": Color("FF2A85"),
		"C": Color("00E5FF"),
		"W": Color("FFFFFF")
	}, [
		"..CCCC..RRR.",
		"RRRR....CCCC",
		"..WWWWWWW...",
		"CCC..RRRRR..",
		"RR..CC...WW.",
		"WWWW....RRRR",
		"CCCC.RR..CC.",
		"..RR..WWWW.."
	])
	_textures["debug_on"] = _make_pixel_tex(Color("071F10"), {
		"G": Color("4ADE80")
	}, [
		"............",
		".G..........",
		"..G.........",
		"...G........",
		"..G.........",
		".G...GGGGGG.",
		"............",
		"............"
	])
	_textures["debug_off"] = _make_pixel_tex(Color("071F10"), {
		"G": Color("4ADE80")
	}, [
		"............",
		".G..........",
		"..G.........",
		"...G........",
		"..G.........",
		".G..........",
		"............",
		"............"
	])


func _make_pixel_tex(bg: Color, palette: Dictionary, rows: Array[String]) -> ImageTexture:
	var img: Image = Image.create(12, 8, false, Image.FORMAT_RGBA8)
	img.fill(bg)
	for y: int in range(mini(8, rows.size())):
		var row: String = rows[y]
		for x: int in range(mini(12, row.length())):
			var ch: String = row[x]
			if palette.has(ch):
				img.set_pixel(x, y, palette[ch] as Color)
	return ImageTexture.create_from_image(img)
