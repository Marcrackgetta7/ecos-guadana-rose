extends CharacterBody2D

const KENNEY_TEX: Texture2D = preload("res://assets/tilesets/kenney_1bit_colored_packed.png")
const ORB_SCENE: PackedScene = preload("res://entities/projectiles/EnemyOrb.tscn")

enum State { HOVER, CHARGE, BURST, DEAD }

const DETECT_RANGE: float = 210.0
const CHARGE_TIME: float = 0.55
const FIRE_COOLDOWN: float = 2.0

@export var max_hp: int = 50
@export var contact_damage: int = 14
@export var fragment_reward: int = 8
@export var is_elite: bool = false

@onready var _sprite: Sprite2D = $Sprite2D
@onready var _body_shape: CollisionShape2D = $CollisionShape2D
@onready var _hurtbox: Area2D = $Hurtbox
@onready var _hurtbox_shape: CollisionShape2D = $Hurtbox/CollisionShape2D
@onready var _hitbox: Area2D = $Hitbox
@onready var _hitbox_shape: CollisionShape2D = $Hitbox/CollisionShape2D

var _hp: int = 50
var _base_max_hp: int = 50
var _telegraph_mult: float = 1.0
var _cooldown_mult: float = 1.0
var _knockback_mult: float = 1.0
var _state: State = State.HOVER
var _timer: float = 0.0
var _cooldown: float = 0.8
var _shots_left: int = 0
var _bob_t: float = 0.0
var _origin_y: float = 0.0
var _frame_a: AtlasTexture = null
var _frame_b: AtlasTexture = null
var _base_tint: Color = Color(0.0, 0.898039, 1.0, 1.0)


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	_origin_y = position.y
	_frame_a = _make_atlas(Rect2(18 * 16, 7 * 16, 16, 16))
	_frame_b = _make_atlas(Rect2(19 * 16, 7 * 16, 16, 16))
	_sprite.texture = _frame_a
	_sprite.modulate = _base_tint
	_base_max_hp = max_hp
	if is_elite:
		configure_as_elite()
	else:
		_apply_difficulty()
		_hp = max_hp
		FxHelper.apply_hit_flash_shader(_sprite)
	EventBus.difficulty_changed.connect(_on_difficulty_changed)


func configure_as_elite() -> void:
	is_elite = true
	_base_max_hp = int(round(float(max_hp) * 1.45))
	_apply_difficulty()
	_hp = max_hp
	contact_damage = 18
	fragment_reward += 12
	scale = Vector2(1.18, 1.18)
	_base_tint = Color(1.0, 0.164706, 0.521569, 1.0)
	if _sprite != null:
		_sprite.modulate = _base_tint
		FxHelper.apply_ki_aura_shader(_sprite, Color(1.0, 0.164706, 0.521569, 1.0), 1.0, 4.5)


func _apply_difficulty() -> void:
	var profile: Dictionary = GameState.get_difficulty_profile()
	_telegraph_mult = float(profile.get("telegraph_mult", 1.0))
	_cooldown_mult = float(profile.get("enemy_cooldown_mult", 1.0))
	_knockback_mult = float(profile.get("enemy_knockback_mult", 1.0))
	max_hp = maxi(1, int(round(float(_base_max_hp) * float(profile.get("enemy_hp_mult", 1.0)))))


func _on_difficulty_changed(_id: String) -> void:
	if _state == State.DEAD:
		return
	var ratio: float = float(_hp) / float(maxi(1, max_hp))
	_apply_difficulty()
	_hp = clampi(int(round(float(max_hp) * ratio)), 1, max_hp)


func _physics_process(delta: float) -> void:
	if _state == State.DEAD or GameState.is_gameplay_blocked():
		return
	_bob_t += delta
	_sprite.texture = _frame_a if int(_bob_t * 4.5) % 2 == 0 else _frame_b
	var target_y: float = _origin_y + sin(_bob_t * 2.6) * 8.0
	velocity.y = (target_y - position.y) * 3.0
	velocity.x = move_toward(velocity.x, 0.0, 180.0 * delta)
	_cooldown = maxf(0.0, _cooldown - delta)

	var p: Node2D = _find_player()
	if p != null:
		_sprite.flip_h = p.global_position.x < global_position.x

	match _state:
		State.HOVER:
			_sprite.modulate = _base_tint
			if p != null and _cooldown <= 0.0 and global_position.distance_to(p.global_position) <= DETECT_RANGE:
				_state = State.CHARGE
				_timer = CHARGE_TIME * _telegraph_mult
		State.CHARGE:
			_timer -= delta
			_sprite.modulate = Color(2.4, 2.4, 2.4, 1.0) if int(_timer * 18.0) % 2 == 0 else Color(0.2, 1.0, 1.0, 1.0)
			if _timer <= 0.0:
				_shots_left = 2 if GameState.difficulty_id == "cuphead" else 1
				_state = State.BURST
				_timer = 0.0
		State.BURST:
			_timer -= delta
			if _timer <= 0.0 and _shots_left > 0:
				_fire_orb(p)
				_shots_left -= 1
				_timer = 0.22
			if _shots_left <= 0:
				_cooldown = FIRE_COOLDOWN * _cooldown_mult
				_state = State.HOVER

	move_and_slide()


func _fire_orb(player: Node2D) -> void:
	var orb: Area2D = ORB_SCENE.instantiate() as Area2D
	if orb == null:
		return
	var dir: Vector2 = Vector2.LEFT
	if player != null:
		dir = (player.global_position - global_position).normalized()
	get_parent().add_child(orb)
	orb.global_position = global_position + dir * 10.0
	if orb.has_method("setup"):
		orb.call("setup", dir, 145.0, 15, Color(0.0, 0.898039, 1.0, 1.0))
	AudioManager.play_sfx(&"sfx_ki_shot")


func take_damage(amount: int, hit_dir: Vector2) -> void:
	if _state == State.DEAD:
		return
	_hp = maxi(0, _hp - amount)
	velocity.x = (signf(hit_dir.x) if absf(hit_dir.x) > 0.05 else 0.0) * 90.0 * _knockback_mult
	AudioManager.play_sfx(&"sfx_hit_enemy")
	FxHelper.spawn_burst(get_parent(), global_position, Color(0.0, 0.898, 1.0, 1.0), 8)
	EventBus.camera_shake_requested.emit(2.0, 0.10)
	if _hp <= 0:
		_die()
		return
	FxHelper.trigger_hit_flash(_sprite)


func get_contact_damage() -> int:
	return contact_damage


func _die() -> void:
	_state = State.DEAD
	_body_shape.set_deferred("disabled", true)
	_hurtbox.set_deferred("monitoring", false)
	_hurtbox_shape.set_deferred("disabled", true)
	_hitbox.set_deferred("monitoring", false)
	_hitbox_shape.set_deferred("disabled", true)
	GameState.player_state.add_fragments(fragment_reward)
	EventBus.camera_shake_requested.emit(3.0, 0.14)
	FxHelper.spawn_burst(get_parent(), global_position, Color(0.0, 0.898, 1.0, 1.0), 14)
	EventBus.enemy_defeated.emit(global_position)
	queue_free()


func _find_player() -> Node2D:
	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	return (players[0] as Node2D) if not players.is_empty() else null


func _make_atlas(region: Rect2) -> AtlasTexture:
	var a: AtlasTexture = AtlasTexture.new()
	a.atlas = KENNEY_TEX
	a.region = region
	return a
