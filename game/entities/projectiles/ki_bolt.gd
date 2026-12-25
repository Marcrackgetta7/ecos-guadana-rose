extends Area2D

const FxHelper = preload("res://core/fx_helper.gd")

const SPEED: float = 260.0
const DAMAGE: int = 20
const MAX_LIFETIME: float = 1.5

var _direction: Vector2 = Vector2.RIGHT
var _lifetime: float = 0.0
var _consumed: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)


func setup(direction: Vector2) -> void:
	if direction.length_squared() > 0.0001:
		_direction = direction.normalized()
	rotation = _direction.angle()


func _physics_process(delta: float) -> void:
	global_position += _direction * SPEED * delta
	_lifetime += delta
	if _lifetime >= MAX_LIFETIME:
		queue_free()


func _on_body_entered(_body: Node2D) -> void:
	if _consumed:
		return
	_consumed = true
	FxHelper.spawn_burst(get_parent(), global_position, Color(0.0, 0.898, 1.0, 1.0), 6)
	queue_free()


func _on_area_entered(area: Area2D) -> void:
	if _consumed:
		return
	var target: Node = area.get_parent()
	if target != null and target.has_method("take_damage"):
		_consumed = true
		FxHelper.spawn_burst(get_parent(), global_position, Color(0.0, 0.898, 1.0, 1.0), 8)
		target.call("take_damage", DAMAGE, _direction)
		queue_free()
