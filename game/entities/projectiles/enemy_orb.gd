extends Area2D

const MAX_LIFETIME: float = 2.6

var _direction: Vector2 = Vector2.LEFT
var _speed: float = 150.0
var _damage: int = 16
var _lifetime: float = 0.0
var _consumed: bool = false

@onready var _outer: Polygon2D = $OuterGlow


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)


func setup(direction: Vector2, speed: float = 150.0, damage: int = 16, orb_color: Color = Color(1.0, 0.164706, 0.521569, 1.0)) -> void:
	if direction.length_squared() > 0.0001:
		_direction = direction.normalized()
	_speed = speed
	_damage = damage
	if _outer != null:
		_outer.color = orb_color
	else:
		call_deferred("_apply_color", orb_color)


func _apply_color(orb_color: Color) -> void:
	if _outer != null:
		_outer.color = orb_color


func get_contact_damage() -> int:
	return _damage


func _physics_process(delta: float) -> void:
	var speed_mult: float = float(GameState.get_difficulty_profile().get("projectile_speed_mult", 1.0))
	global_position += _direction * _speed * speed_mult * delta
	_lifetime += delta
	if _lifetime >= MAX_LIFETIME:
		queue_free()


func _on_body_entered(_body: Node2D) -> void:
	if _consumed:
		return
	_consumed = true
	queue_free()


func _on_area_entered(_area: Area2D) -> void:
	if _consumed:
		return
	_consumed = true
	queue_free()
