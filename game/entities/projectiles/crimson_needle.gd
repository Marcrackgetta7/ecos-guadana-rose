extends Area2D

const MAX_LIFETIME: float = 2.0

var _direction: Vector2 = Vector2.DOWN
var _speed: float = 280.0
var _damage: int = 15
var _lifetime: float = 0.0
var _consumed: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)


func setup(direction: Vector2, speed: float = 280.0, damage: int = 15) -> void:
	if direction.length_squared() > 0.0001:
		_direction = direction.normalized()
	_speed = speed
	_damage = damage
	rotation = _direction.angle() - PI * 0.5


func get_contact_damage() -> int:
	return _damage


func _physics_process(delta: float) -> void:
	var speed_mult: float = float(GameState.get_difficulty_profile().get("projectile_speed_mult", 1.0))
	global_position += _direction * _speed * speed_mult * delta
	_lifetime += delta
	if _lifetime >= MAX_LIFETIME:
		queue_free()


func _on_body_entered(_body: Node2D) -> void:
	_impact()


func _on_area_entered(_area: Area2D) -> void:
	_impact()


func _impact() -> void:
	if _consumed:
		return
	_consumed = true
	if get_parent() != null:
		FxHelper.spawn_burst(get_parent(), global_position, Color(1.0, 0.165, 0.522, 1.0), 6)
	queue_free()
