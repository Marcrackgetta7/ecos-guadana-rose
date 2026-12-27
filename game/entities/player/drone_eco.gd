extends Node2D

const EXPRESSIONS: Array[String] = ["normal", "happy", "alert", "glitch", "debug"]

@export var follow_offset: Vector2 = Vector2(-18.0, -16.0)
@export var follow_speed: float = 6.5

var target: Node2D = null
var resting_mode: bool = false

@onready var _chassis: Node2D = $ChassisRoot
@onready var _thruster: Polygon2D = $ChassisRoot/Thruster
@onready var _eye_left: ColorRect = $ChassisRoot/EyeLeft
@onready var _eye_right: ColorRect = $ChassisRoot/EyeRight
@onready var _expr_label: Label = $ChassisRoot/ExprLabel
@onready var _bubble_panel: PanelContainer = $BubblePanel
@onready var _bubble_label: Label = $BubblePanel/BubbleLabel

var _expression: String = "normal"
var _default_expression: String = "normal"
var _expr_timer: float = 0.0
var _bubble_timer: float = 0.0
var _bob_t: float = 0.0
var _blink_timer: float = 2.6
var _was_qa_open: bool = false


func _ready() -> void:
	_bubble_panel.visible = false
	_style_bubble()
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
		if _expr_timer <= 0.0:
			_expression = expr
			_apply_expression_visuals(_expression)


func set_expression(expr: String, duration: float = 0.0) -> void:
	_on_expression_requested(expr, duration)


func show_bubble(text: String, duration: float = 3.0) -> void:
	_on_bubble_requested(text, duration)


func _style_bubble() -> void:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.06, 0.11, 0.90)
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_color = Color(0.960784, 0.721569, 0.180392, 0.95)
	sb.corner_radius_top_left = 4
	sb.corner_radius_top_right = 4
	sb.corner_radius_bottom_right = 4
	sb.corner_radius_bottom_left = 4
	sb.content_margin_left = 6.0
	sb.content_margin_right = 6.0
	sb.content_margin_top = 3.0
	sb.content_margin_bottom = 3.0
	_bubble_panel.add_theme_stylebox_override("panel", sb)


func _process(delta: float) -> void:
	_bob_t += delta
	if GameState.is_qa_open:
		if not _was_qa_open:
			_was_qa_open = true
			_apply_expression_visuals("debug")
	elif _was_qa_open:
		_was_qa_open = false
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

	_chassis.position = Vector2(0.0, sin(_bob_t * 3.8) * 2.2)
	_thruster.scale.y = 0.8 + absf(sin(_bob_t * 18.0)) * 0.45

	if _expr_timer > 0.0:
		_expr_timer -= delta
		if _expr_timer <= 0.0:
			_expression = _default_expression
			if not GameState.is_qa_open:
				_apply_expression_visuals(_expression)

	if _expression == "glitch" and not GameState.is_qa_open:
		_chassis.position.x = sin(_bob_t * 58.0) * 1.4
	elif _expression == "normal" and not GameState.is_qa_open:
		_blink_timer -= delta
		if _blink_timer <= 0.0:
			_eye_left.scale.y = 0.2
			_eye_right.scale.y = 0.2
			if _blink_timer <= -0.10:
				_blink_timer = 2.8
				_eye_left.scale.y = 1.0
				_eye_right.scale.y = 1.0

	if _bubble_timer > 0.0:
		_bubble_timer -= delta
		if _bubble_timer <= 0.0:
			_bubble_panel.visible = false
			var overlays: Array[Node] = get_tree().get_nodes_in_group("world_label_overlay")
			if not overlays.is_empty():
				overlays[0].call("update_label", "drone_bubble", "", false, Color.WHITE)


func _on_expression_requested(expr: String, duration: float) -> void:
	var key: String = expr if EXPRESSIONS.has(expr) else "normal"
	_expression = key
	_expr_timer = maxf(0.0, duration)
	if not GameState.is_qa_open:
		_apply_expression_visuals(key)


func _on_bubble_requested(text: String, duration: float) -> void:
	var formatted: String = text.replace("{drone_name}", GameState.drone_name)
	_bubble_panel.visible = false
	_bubble_timer = clampf(duration, 1.0, 5.0)
	var overlays: Array[Node] = get_tree().get_nodes_in_group("world_label_overlay")
	if not overlays.is_empty():
		overlays[0].call("register_label", "drone_bubble", self, formatted, Vector2(0.0, -18.0), Color(0.960784, 0.721569, 0.180392, 1.0), "bubble")
	else:
		_bubble_label.text = formatted
		_bubble_panel.visible = true


func _apply_expression_visuals(expr: String) -> void:
	_eye_left.scale.y = 1.0
	_eye_right.scale.y = 1.0
	match expr:
		"happy":
			_eye_left.visible = false
			_eye_right.visible = false
			_expr_label.visible = true
			_expr_label.text = "^_^"
			_expr_label.add_theme_color_override("font_color", Color(0.960784, 0.721569, 0.180392, 1.0))
		"alert":
			_eye_left.visible = false
			_eye_right.visible = false
			_expr_label.visible = true
			_expr_label.text = "!"
			_expr_label.add_theme_color_override("font_color", Color(0.901961, 0.223529, 0.337255, 1.0))
		"glitch":
			_eye_left.visible = true
			_eye_right.visible = true
			_eye_left.color = Color(1.0, 0.164706, 0.521569, 1.0)
			_eye_right.color = Color(1.0, 0.164706, 0.521569, 1.0)
			_expr_label.visible = false
		"debug":
			_eye_left.visible = false
			_eye_right.visible = false
			_expr_label.visible = true
			_expr_label.text = "<>"
			_expr_label.add_theme_color_override("font_color", Color(0.25, 0.96, 0.65, 1.0))
		_:
			_eye_left.visible = true
			_eye_right.visible = true
			_eye_left.color = Color(0.0, 0.898039, 1.0, 1.0)
			_eye_right.color = Color(0.0, 0.898039, 1.0, 1.0)
			_expr_label.visible = false
