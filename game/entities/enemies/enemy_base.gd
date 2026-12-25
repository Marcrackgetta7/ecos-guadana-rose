extends CharacterBody2D

const FxHelper = preload("res://core/fx_helper.gd")

enum EnemyState {
	IDLE,
	CHASE,
	HURT,
	DEAD
}

const IDLE_SHEET: Texture2D = preload("res://assets/sprites/greybox/enemy_red/idle.png")
const WALK_SHEET: Texture2D = preload("res://assets/sprites/greybox/enemy_red/walk.png")
const HURT_SHEET: Texture2D = preload("res://assets/sprites/greybox/enemy_red/hurt.png")
const DEATH_SHEET: Texture2D = preload("res://assets/sprites/greybox/enemy_red/death.png")

const FRAME_SIZE: Vector2i = Vector2i(32, 32)
const MOVE_SPEED: float = 48.0
const DETECT_RANGE: float = 130.0
const HURT_DURATION: float = 0.18
const KNOCKBACK_SPEED: float = 120.0
const KNOCKBACK_FRICTION: float = 650.0
const FRAGMENT_REWARD: int = 5

@export var max_hp: int = 50
@export var contact_damage: int = 15
@export var fragment_reward: int = 5

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var _body_shape: CollisionShape2D = $CollisionShape2D
@onready var _hurtbox: Area2D = $Hurtbox
@onready var _hurtbox_shape: CollisionShape2D = $Hurtbox/CollisionShape2D
@onready var _hitbox: Area2D = $Hitbox
@onready var _hitbox_shape: CollisionShape2D = $Hitbox/CollisionShape2D

var _hp: int = 50
var _state: EnemyState = EnemyState.IDLE
var _facing: Vector2 = Vector2.DOWN
var _hurt_timer: float = 0.0
var _knockback_velocity: Vector2 = Vector2.ZERO
var _base_modulate: Color = Color.WHITE


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	_hp = max_hp
	_sprite.sprite_frames = _build_sprite_frames()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.modulate = _base_modulate
	_sprite.animation_finished.connect(_on_animation_finished)
	_play_directional(&"idle")


func configure_as_elite() -> void:
	max_hp = 90
	_hp = max_hp
	contact_damage = 20
	fragment_reward = 15
	scale = Vector2(1.15, 1.15)
	_base_modulate = Color(1.0, 0.164706, 0.521569, 1.0) # #FF2A85
	if _sprite != null:
		_sprite.modulate = _base_modulate


func _physics_process(delta: float) -> void:
	match _state:
		EnemyState.DEAD:
			return
		EnemyState.HURT:
			_hurt_timer -= delta
			_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, KNOCKBACK_FRICTION * delta)
			velocity = _knockback_velocity
			move_and_slide()
			if _hurt_timer <= 0.0:
				_sprite.modulate = _base_modulate
				_state = EnemyState.IDLE
		EnemyState.IDLE, EnemyState.CHASE:
			var player: Node2D = _find_player()
			if player != null and global_position.distance_to(player.global_position) <= DETECT_RANGE:
				_state = EnemyState.CHASE
				var to_player: Vector2 = (player.global_position - global_position).normalized()
				_facing = to_player
				velocity = to_player * MOVE_SPEED
				_play_directional(&"walk")
			else:
				_state = EnemyState.IDLE
				velocity = Vector2.ZERO
				_play_directional(&"idle")
			move_and_slide()


func take_damage(amount: int, hit_dir: Vector2) -> void:
	if _state == EnemyState.DEAD:
		return

	_hp = maxi(0, _hp - amount)
	var dir: Vector2 = hit_dir.normalized() if hit_dir.length_squared() > 0.0001 else -_facing
	_knockback_velocity = dir * KNOCKBACK_SPEED
	AudioManager.play_sfx(&"sfx_hit_enemy")
	FxHelper.spawn_burst(get_parent(), global_position, Color(0.902, 0.224, 0.337, 1.0), 8)
	EventBus.camera_shake_requested.emit(2.0, 0.10)

	if _hp <= 0:
		_die()
		return

	_state = EnemyState.HURT
	_hurt_timer = HURT_DURATION
	_sprite.modulate = Color(2.2, 2.2, 2.2, 1.0)
	_play_directional(&"hurt")


func get_contact_damage() -> int:
	return contact_damage


func _die() -> void:
	_state = EnemyState.DEAD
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
	EventBus.camera_shake_requested.emit(3.5, 0.16)
	GameState.trigger_hitstop(0.04, 0.08)
	FxHelper.spawn_burst(get_parent(), global_position, Color(1.0, 0.165, 0.522, 1.0), 14)
	EventBus.enemy_defeated.emit(global_position)
	_play_directional(&"death")


func _on_animation_finished() -> void:
	if _state == EnemyState.DEAD:
		queue_free()


func _find_player() -> Node2D:
	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return null
	return players[0] as Node2D


func _play_directional(prefix: StringName) -> void:
	var dir_suffix: StringName = &"down"
	if absf(_facing.x) > absf(_facing.y):
		dir_suffix = &"right"
		_sprite.flip_h = _facing.x < 0.0
	elif _facing.y < 0.0:
		dir_suffix = &"up"
		_sprite.flip_h = false
	else:
		dir_suffix = &"down"
		_sprite.flip_h = false

	var anim_name: StringName = StringName(String(prefix) + "_" + String(dir_suffix))
	if _sprite.animation != anim_name:
		_sprite.play(anim_name)


func _build_sprite_frames() -> SpriteFrames:
	var frames: SpriteFrames = SpriteFrames.new()
	if frames.has_animation(&"default"):
		frames.remove_animation(&"default")

	_add_sheet_row(frames, &"idle_down", IDLE_SHEET, 0, 2, 4.0, true)
	_add_sheet_row(frames, &"idle_right", IDLE_SHEET, 1, 2, 4.0, true)
	_add_sheet_row(frames, &"idle_up", IDLE_SHEET, 2, 2, 4.0, true)

	_add_sheet_row(frames, &"walk_down", WALK_SHEET, 0, 4, 7.0, true)
	_add_sheet_row(frames, &"walk_right", WALK_SHEET, 1, 4, 7.0, true)
	_add_sheet_row(frames, &"walk_up", WALK_SHEET, 2, 4, 7.0, true)

	_add_sheet_row(frames, &"hurt_down", HURT_SHEET, 0, 2, 8.0, false)
	_add_sheet_row(frames, &"hurt_right", HURT_SHEET, 1, 2, 8.0, false)
	_add_sheet_row(frames, &"hurt_up", HURT_SHEET, 2, 2, 8.0, false)

	_add_sheet_row(frames, &"death_down", DEATH_SHEET, 0, 3, 7.0, false)
	_add_sheet_row(frames, &"death_right", DEATH_SHEET, 1, 3, 7.0, false)
	_add_sheet_row(frames, &"death_up", DEATH_SHEET, 2, 3, 7.0, false)

	return frames


func _add_sheet_row(
	frames: SpriteFrames,
	anim_name: StringName,
	sheet: Texture2D,
	row: int,
	cols: int,
	fps: float,
	loop: bool
) -> void:
	frames.add_animation(anim_name)
	frames.set_animation_loop(anim_name, loop)
	frames.set_animation_speed(anim_name, fps)
	for col: int in range(cols):
		var atlas: AtlasTexture = AtlasTexture.new()
		atlas.atlas = sheet
		atlas.region = Rect2(col * FRAME_SIZE.x, row * FRAME_SIZE.y, FRAME_SIZE.x, FRAME_SIZE.y)
		frames.add_frame(anim_name, atlas)
