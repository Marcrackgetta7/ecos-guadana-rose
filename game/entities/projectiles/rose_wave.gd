extends Area2D

const SPEED: float = 210.0
const DAMAGE: int = 18
const MAX_LIFETIME: float = 2.2

var _direction: Vector2 = Vector2.LEFT
var _lifetime: float = 0.0
var _consumed: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)


func setup(direction: Vector2) -> void:
	if direction.length_squared() > 0.0001:
		_direction = direction.normalized()
	rotation = _direction.angle()


func get_contact_damage() -> int:
	return DAMAGE


func _physics_process(delta: float) -> void:
	var speed_mult: float = float(GameState.get_difficulty_profile().get("projectile_speed_mult", 1.0))
	global_position += _direction * SPEED * speed_mult * delta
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
