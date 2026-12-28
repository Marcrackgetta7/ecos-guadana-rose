extends CharacterBody2D

const SLIME_TEX: Texture2D = preload("res://assets/tilesets/mini_dungeon/characters/SlimeV2.png")

enum State { PATROL, TELEGRAPH, LUNGE, HURT, DEAD }

const GRAVITY: float = 680.0
const PATROL_SPEED: float = 34.0
const LUNGE_SPEED_X: float = 126.0
const LUNGE_JUMP_Y: float = -210.0
const DETECT_RANGE: float = 115.0
const DETECT_HEIGHT: float = 42.0
const TELEGRAPH_TIME: float = 0.40
const HURT_DURATION: float = 0.16
const RECOIL_DURATION: float = 0.22
const KNOCKBACK_SPEED: float = 110.0

@export var max_hp: int = 45
@export var contact_damage: int = 15
@export var fragment_reward: int = 6
@export var is_elite: bool = false

@onready var _sprite: Sprite2D = $Sprite2D
@onready var _body_shape: CollisionShape2D = $CollisionShape2D
@onready var _hurtbox: Area2D = $Hurtbox
@onready var _hurtbox_shape: CollisionShape2D = $Hurtbox/CollisionShape2D
@onready var _hitbox: Area2D = $Hitbox
@onready var _hitbox_shape: CollisionShape2D = $Hitbox/CollisionShape2D
@onready var _ledge_ray: RayCast2D = $LedgeRay
@onready var _wall_ray: RayCast2D = $WallRay

var _hp: int = 45
var _base_max_hp: int = 45
var _speed_mult: float = 1.0
var _knockback_mult: float = 1.0
var _telegraph_mult: float = 1.0
var _state: State = State.PATROL
var _dir: float = -1.0
var _timer: float = 0.0
var _cooldown: float = 0.0
var _recoil_timer: float = 0.0
var _recoil_dir: float = 1.0
var _anim_t: float = 0.0
var _frame_a: AtlasTexture = null
var _frame_b: AtlasTexture = null
var _base_tint: Color = Color(0.95, 0.35, 0.65, 1.0)


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED
	_frame_a = _make_atlas(Rect2(16, 16, 16, 16))
	_frame_b = _make_atlas(Rect2(64, 16, 16, 16))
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
	_hitbox.area_entered.connect(_on_hitbox_area_entered)
	_update_rays()


func configure_as_elite() -> void:
	is_elite = true
	_base_max_hp = int(round(float(max_hp) * 1.45))
	_apply_difficulty()
	_hp = max_hp
	contact_damage = 20
	fragment_reward += 12
	scale = Vector2(1.18, 1.18)
	_base_tint = Color(1.0, 0.164706, 0.521569, 1.0)
	if _sprite != null:
		_sprite.modulate = _base_tint
		FxHelper.apply_ki_aura_shader(_sprite, Color(1.0, 0.164706, 0.521569, 1.0), 1.0, 4.5)


func _apply_difficulty() -> void:
	var profile: Dictionary = GameState.get_difficulty_profile()
	_speed_mult = float(profile.get("enemy_speed_mult", 1.0))
	_knockback_mult = float(profile.get("enemy_knockback_mult", 1.0))
	_telegraph_mult = float(profile.get("telegraph_mult", 1.0))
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
	_cooldown = maxf(0.0, _cooldown - delta)
	_anim_t += delta
	_sprite.texture = _frame_a if int(_anim_t * 5.0) % 2 == 0 else _frame_b
	_sprite.flip_h = _dir < 0.0
	velocity.y += GRAVITY * delta

	if _recoil_timer > 0.0:
		_recoil_timer = maxf(0.0, _recoil_timer - delta)
		velocity.x = _recoil_dir * 68.0
		move_and_slide()
		return

	match _state:
		State.HURT:
			_timer -= delta
			velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
			if _timer <= 0.0:
				_sprite.scale = Vector2.ONE
				_sprite.modulate = _base_tint
				_state = State.PATROL
		State.TELEGRAPH:
			velocity.x = 0.0
			_timer -= delta
			_sprite.scale = Vector2(1.22, 0.68)
			_sprite.modulate = Color(2.2, 0.4, 0.9, 1.0)
			if _timer <= 0.0:
				_state = State.LUNGE
				_sprite.scale = Vector2(0.86, 1.2)
				_sprite.modulate = _base_tint
				velocity = Vector2(_dir * LUNGE_SPEED_X * _speed_mult, LUNGE_JUMP_Y)
		State.LUNGE:
			if is_on_floor() and velocity.y >= 0.0:
				_sprite.scale = Vector2.ONE
				_cooldown = 1.15 * float(GameState.get_difficulty_profile().get("enemy_cooldown_mult", 1.0))
				_state = State.PATROL
		State.PATROL:
			_update_rays()
			if is_on_floor() and (_wall_ray.is_colliding() or not _ledge_ray.is_colliding()):
				_dir = -_dir
				_update_rays()
			velocity.x = _dir * PATROL_SPEED * _speed_mult
			var p: Node2D = _find_player()
			if p != null and _cooldown <= 0.0 and is_on_floor():
				var dx: float = p.global_position.x - global_position.x
				var dy: float = absf(p.global_position.y - global_position.y)
				if absf(dx) <= DETECT_RANGE and dy <= DETECT_HEIGHT:
					_dir = signf(dx) if absf(dx) > 4.0 else _dir
					_state = State.TELEGRAPH
					_timer = TELEGRAPH_TIME * _telegraph_mult

	move_and_slide()


func take_damage(amount: int, hit_dir: Vector2) -> void:
	if _state == State.DEAD:
		return
	_hp = maxi(0, _hp - amount)
	velocity.x = (signf(hit_dir.x) if absf(hit_dir.x) > 0.05 else -_dir) * KNOCKBACK_SPEED * _knockback_mult
	AudioManager.play_sfx(&"sfx_hit_enemy")
	FxHelper.spawn_burst(get_parent(), global_position, Color(1.0, 0.165, 0.522, 1.0), 8)
	EventBus.camera_shake_requested.emit(2.0, 0.10)
	if _hp <= 0:
		_die()
		return
	_state = State.HURT
	_timer = HURT_DURATION * _knockback_mult
	FxHelper.trigger_hit_flash(_sprite)


func get_contact_damage() -> int:
	return contact_damage


func _on_hitbox_area_entered(area: Area2D) -> void:
	var target: Node = area.get_parent()
	if target != null and target.is_in_group("player") and _state != State.DEAD:
		_recoil_dir = -1.0 if area.global_position.x >= global_position.x else 1.0
		_recoil_timer = RECOIL_DURATION


func _die() -> void:
	_state = State.DEAD
	_body_shape.set_deferred("disabled", true)
	_hurtbox.set_deferred("monitoring", false)
	_hurtbox_shape.set_deferred("disabled", true)
	_hitbox.set_deferred("monitoring", false)
	_hitbox_shape.set_deferred("disabled", true)
	GameState.player_state.add_fragments(fragment_reward)
	EventBus.camera_shake_requested.emit(2.8, 0.14)
	FxHelper.spawn_burst(get_parent(), global_position, Color(1.0, 0.165, 0.522, 1.0), 12)
	EventBus.enemy_defeated.emit(global_position)
	queue_free()


func _update_rays() -> void:
	_ledge_ray.position.x = 10.0 * _dir
	_wall_ray.target_position.x = 12.0 * _dir


func _find_player() -> Node2D:
	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	return (players[0] as Node2D) if not players.is_empty() else null


func _make_atlas(region: Rect2) -> AtlasTexture:
	var a: AtlasTexture = AtlasTexture.new()
	a.atlas = SLIME_TEX
	a.region = region
	return a
