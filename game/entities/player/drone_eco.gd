extends Node2D

const EXPRESSIONS: Array[String] = ["normal", "happy", "alert", "glitch", "debug"]
const SpriteFramesHelper = preload("res://core/sprite_frames_helper.gd")

@export var follow_offset: Vector2 = Vector2(-18.0, -16.0)
@export var follow_speed: float = 6.5

var target: Node2D = null
var resting_mode: bool = false

@onready var _chassis: Node2D = $ChassisRoot
@onready var _sprite: AnimatedSprite2D = $ChassisRoot/AnimatedSprite2D
@onready var _bubble_panel: PanelContainer = $BubblePanel

var _expression: String = "normal"
var _default_expression: String = "normal"
var _expr_timer: float = 0.0
var _bubble_timer: float = 0.0
var _bob_t: float = 0.0
var _was_qa_open: bool = false
var _manual_qa_override: bool = false


func _ready() -> void:
	_bubble_panel.visible = false
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.sprite_frames = SpriteFramesHelper.build_drone_frames()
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
	_animate_expression(active_expr)

	if _bubble_timer > 0.0:
		_bubble_timer -= delta
		if _bubble_timer <= 0.0:
			var overlays: Array[Node] = get_tree().get_nodes_in_group("world_label_overlay")
			if not overlays.is_empty():
				overlays[0].call("update_label", "drone_bubble", "", false, Color.WHITE)


func _animate_expression(active_expr: String) -> void:
	_chassis.position = Vector2(0.0, sin(_bob_t * 3.8) * 2.0)
	_chassis.rotation = 0.0
	match active_expr:
		"happy":
			_chassis.position.y = -absf(sin(_bob_t * 6.5)) * 3.5
		"alert":
			_chassis.rotation = sin(_bob_t * 16.0) * 0.08
		"glitch":
			_chassis.position.x = sin(_bob_t * 72.0) * 1.8
			_chassis.position.y = cos(_bob_t * 55.0) * 1.2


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
	var anim_name: StringName = StringName(expr if EXPRESSIONS.has(expr) else "normal")
	if _sprite.animation != anim_name or not _sprite.is_playing():
		_sprite.play(anim_name)
