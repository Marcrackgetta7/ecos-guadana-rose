extends CharacterBody2D

enum EnemySideState {
	PATROL,
	CHASE,
	HURT,
	DEAD
}

const IDLE_SHEET: Texture2D = preload("res://assets/sprites/greybox/enemy_red/idle.png")
const WALK_SHEET: Texture2D = preload("res://assets/sprites/greybox/enemy_red/walk.png")
const HURT_SHEET: Texture2D = preload("res://assets/sprites/greybox/enemy_red/hurt.png")
const DEATH_SHEET: Texture2D = preload("res://assets/sprites/greybox/enemy_red/death.png")

const FRAME_SIZE: Vector2i = Vector2i(32, 32)
const GRAVITY: float = 680.0
const PATROL_SPEED: float = 34.0
const CHASE_SPEED: float = 56.0
const DETECT_RANGE: float = 135.0
const DETECT_HEIGHT: float = 42.0
const HURT_DURATION: float = 0.16
const RECOIL_DURATION: float = 0.22
const RECOIL_SPEED: float = 68.0
const KNOCKBACK_SPEED: float = 115.0

@export var max_hp: int = 50
@export var contact_damage: int = 15
@export var fragment_reward: int = 6

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var _body_shape: CollisionShape2D = $CollisionShape2D
@onready var _hurtbox: Area2D = $Hurtbox
@onready var _hurtbox_shape: CollisionShape2D = $Hurtbox/CollisionShape2D
@onready var _hitbox: Area2D = $Hitbox
@onready var _hitbox_shape: CollisionShape2D = $Hitbox/CollisionShape2D
@onready var _ledge_ray: RayCast2D = $LedgeRay
@onready var _wall_ray: RayCast2D = $WallRay

var _hp: int = 50
var _base_max_hp: int = 50
var _speed_mult: float = 1.0
var _knockback_mult: float = 1.0
var _hurt_duration: float = HURT_DURATION
var _detect_range: float = DETECT_RANGE
var _state: EnemySideState = EnemySideState.PATROL
var _dir: float = -1.0
var _hurt_timer: float = 0.0
var _recoil_timer: float = 0.0
var _recoil_dir: float = 1.0
var _base_modulate: Color = Color.WHITE


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED
	_base_max_hp = max_hp
	_apply_difficulty_profile()
	_hp = max_hp
	EventBus.difficulty_changed.connect(_on_difficulty_changed)
	_hitbox.area_entered.connect(_on_hitbox_area_entered)
	_sprite.sprite_frames = _build_sprite_frames()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.modulate = _base_modulate
	FxHelper.apply_hit_flash_shader(_sprite)
	_sprite.animation_finished.connect(_on_animation_finished)
	_update_rays()
	_sprite.play(&"walk_right")


func configure_as_elite() -> void:
	_base_max_hp = 90
	_apply_difficulty_profile()
	_hp = max_hp
	contact_damage = 20
	fragment_reward = 15
	scale = Vector2(1.15, 1.15)
	_base_modulate = Color(1.0, 0.164706, 0.521569, 1.0)
	if _sprite != null:
		_sprite.modulate = _base_modulate
		FxHelper.apply_ki_aura_shader(_sprite, Color(1.0, 0.164706, 0.521569, 1.0), 1.0, 4.5)


func _apply_difficulty_profile() -> void:
	var profile: Dictionary = GameState.get_difficulty_profile()
	var hp_mult: float = float(profile.get("enemy_hp_mult", 1.0))
	var cd_mult: float = float(profile.get("enemy_cooldown_mult", 1.0))
	_speed_mult = float(profile.get("enemy_speed_mult", 1.0))
	_knockback_mult = float(profile.get("enemy_knockback_mult", 1.0))
	_detect_range = DETECT_RANGE * (1.35 if GameState.difficulty_id == "cuphead" else 1.0)
	max_hp = maxi(1, int(round(float(_base_max_hp) * hp_mult)))
	_hurt_duration = HURT_DURATION * cd_mult * _knockback_mult


func _on_difficulty_changed(_difficulty_id: String) -> void:
	if _state == EnemySideState.DEAD:
		return
	var ratio: float = float(_hp) / float(maxi(1, max_hp))
	_apply_difficulty_profile()
	_hp = clampi(int(round(float(max_hp) * ratio)), 1, max_hp)


func _physics_process(delta: float) -> void:
	if _state == EnemySideState.DEAD:
		return
	if GameState.is_gameplay_blocked():
		return

	velocity.y += GRAVITY * delta
	_sprite.flip_h = _dir < 0.0

	if _state == EnemySideState.HURT:
		_hurt_timer -= delta
		velocity.x = move_toward(velocity.x, 0.0, 420.0 * delta)
		move_and_slide()
		if _hurt_timer <= 0.0:
			_sprite.modulate = _base_modulate
			_state = EnemySideState.PATROL
		return

	if _recoil_timer > 0.0:
		_recoil_timer = maxf(0.0, _recoil_timer - delta)
		velocity.x = _recoil_dir * RECOIL_SPEED
		move_and_slide()
		return

	var player: Node2D = _find_player()
	if player != null:
		var dx: float = player.global_position.x - global_position.x
		var dy: float = absf(player.global_position.y - global_position.y)
		if absf(dx) <= _detect_range and dy <= DETECT_HEIGHT:
			_state = EnemySideState.CHASE
			if absf(dx) > 6.0:
				_dir = signf(dx)
		else:
			_state = EnemySideState.PATROL
	else:
		_state = EnemySideState.PATROL

	_update_rays()
	if is_on_floor():
		if _wall_ray.is_colliding() or not _ledge_ray.is_colliding():
			if _state == EnemySideState.PATROL:
				_dir = -_dir
				_update_rays()
			else:
				velocity.x = 0.0
				_sprite.play(&"idle_right")
				move_and_slide()
				return

	var speed: float = (CHASE_SPEED if _state == EnemySideState.CHASE else PATROL_SPEED) * _speed_mult
	velocity.x = _dir * speed
	if _sprite.animation != &"walk_right":
		_sprite.play(&"walk_right")
	move_and_slide()


func take_damage(amount: int, hit_dir: Vector2) -> void:
	if _state == EnemySideState.DEAD:
		return
	_hp = maxi(0, _hp - amount)
	var push_x: float = signf(hit_dir.x) if absf(hit_dir.x) > 0.05 else -_dir
	velocity.x = push_x * KNOCKBACK_SPEED * _knockback_mult
	AudioManager.play_sfx(&"sfx_hit_enemy")
	FxHelper.spawn_burst(get_parent(), global_position, Color(0.902, 0.224, 0.337, 1.0), 8)
	EventBus.camera_shake_requested.emit(2.0, 0.10)
	if _hp <= 0:
		_die()
		return
	_state = EnemySideState.HURT
	_hurt_timer = _hurt_duration
	FxHelper.trigger_hit_flash(_sprite)
	_sprite.play(&"hurt_right")


func get_contact_damage() -> int:
	return contact_damage


func _on_hitbox_area_entered(area: Area2D) -> void:
	if _state == EnemySideState.DEAD or _state == EnemySideState.HURT:
		return
	var target: Node = area.get_parent()
	if target != null and target.is_in_group("player"):
		_recoil_dir = -1.0 if area.global_position.x >= global_position.x else 1.0
		_recoil_timer = RECOIL_DURATION


func _die() -> void:
	_state = EnemySideState.DEAD
	velocity = Vector2.ZERO
	_sprite.modulate = _base_modulate
	_body_shape.set_deferred("disabled", true)
	_hurtbox.set_deferred("monitoring", false)
	_hurtbox.set_deferred("monitorable", false)
	_hurtbox_shape.set_deferred("disabled", true)
	_hitbox.set_deferred("monitoring", false)
	_hitbox.set_deferred("monitorable", false)
	_hitbox_shape.set_deferred("disabled", true)
	GameState.player_state.add_fragments(fragment_reward)
	EventBus.camera_shake_requested.emit(3.0, 0.14)
	GameState.trigger_hitstop(0.035, 0.08)
	FxHelper.spawn_burst(get_parent(), global_position, Color(1.0, 0.165, 0.522, 1.0), 12)
	EventBus.enemy_defeated.emit(global_position)
	_sprite.play(&"death_right")


func _on_animation_finished() -> void:
	if _state == EnemySideState.DEAD:
		queue_free()


func _update_rays() -> void:
	_ledge_ray.position.x = 10.0 * _dir
	_wall_ray.target_position.x = 12.0 * _dir


func _find_player() -> Node2D:
	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return null
	return players[0] as Node2D


func _build_sprite_frames() -> SpriteFrames:
	var frames: SpriteFrames = SpriteFrames.new()
	if frames.has_animation(&"default"):
		frames.remove_animation(&"default")
	_add_row(frames, &"idle_right", IDLE_SHEET, 1, 2, 4.0, true)
	_add_row(frames, &"walk_right", WALK_SHEET, 1, 4, 7.0, true)
	_add_row(frames, &"hurt_right", HURT_SHEET, 1, 2, 8.0, false)
	_add_row(frames, &"death_right", DEATH_SHEET, 1, 3, 7.0, false)
	return frames


func _add_row(frames: SpriteFrames, anim_name: StringName, sheet: Texture2D, row: int, cols: int, fps: float, loop: bool) -> void:
	frames.add_animation(anim_name)
	frames.set_animation_loop(anim_name, loop)
	frames.set_animation_speed(anim_name, fps)
	for col: int in range(cols):
		var atlas: AtlasTexture = AtlasTexture.new()
		atlas.atlas = sheet
		atlas.region = Rect2(col * FRAME_SIZE.x, row * FRAME_SIZE.y, FRAME_SIZE.x, FRAME_SIZE.y)
		frames.add_frame(anim_name, atlas)
