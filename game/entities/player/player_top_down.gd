extends CharacterBody2D

const IDLE_SHEET: Texture2D = preload("res://assets/sprites/greybox/san_default/idle.png")
const WALK_SHEET: Texture2D = preload("res://assets/sprites/greybox/san_default/walk.png")

const FRAME_SIZE: Vector2i = Vector2i(32, 32)
const MOVE_SPEED: float = 96.0
const ACCELERATION: float = 820.0
const FRICTION: float = 920.0

const DASH_SPEED: float = 240.0
const DASH_DURATION: float = 0.16
const DASH_COOLDOWN: float = 0.45

const IDLE_FPS: float = 4.0
const WALK_FPS: float = 8.0

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var _hurtbox: Area2D = $Hurtbox
@onready var _hurtbox_shape: CollisionShape2D = $Hurtbox/CollisionShape2D

var _facing: Vector2 = Vector2.DOWN
var _is_dashing: bool = false
var _dash_timer: float = 0.0
var _dash_cooldown: float = 0.0
var _dash_direction: Vector2 = Vector2.DOWN


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	add_to_group("player")
	_sprite.sprite_frames = _build_sprite_frames()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_update_animation(Vector2.ZERO)


func _physics_process(delta: float) -> void:
	if _dash_cooldown > 0.0:
		_dash_cooldown = maxf(0.0, _dash_cooldown - delta)

	var input_vec: Vector2 = _get_move_input()

	if _is_dashing:
		_dash_timer -= delta
		velocity = _dash_direction * DASH_SPEED
		if _dash_timer <= 0.0:
			_end_dash()
	else:
		if Input.is_action_just_pressed("dash") and _can_dash():
			_start_dash(input_vec)
		elif input_vec != Vector2.ZERO:
			_facing = input_vec
			velocity = velocity.move_toward(input_vec * MOVE_SPEED, ACCELERATION * delta)
		else:
			velocity = velocity.move_toward(Vector2.ZERO, FRICTION * delta)

	move_and_slide()
	_update_animation(input_vec)


func _get_move_input() -> Vector2:
	var vec: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if vec.length_squared() > 1.0:
		return vec.normalized()
	return vec


func _can_dash() -> bool:
	return GameState.player_state.has_dash_exec and _dash_cooldown <= 0.0


func _start_dash(input_vec: Vector2) -> void:
	_is_dashing = true
	_dash_timer = DASH_DURATION
	_dash_cooldown = DASH_COOLDOWN
	_dash_direction = input_vec if input_vec != Vector2.ZERO else _facing
	if _dash_direction == Vector2.ZERO:
		_dash_direction = Vector2.DOWN
	_dash_direction = _dash_direction.normalized()
	_facing = _dash_direction

	_hurtbox.set_deferred("monitoring", false)
	_hurtbox.set_deferred("monitorable", false)
	_hurtbox_shape.set_deferred("disabled", true)

	_sprite.modulate = Color(1.0, 0.72, 0.85, 0.75)
	AudioManager.play_sfx(&"sfx_dash_exec")
	EventBus.player_dashed.emit()


func _end_dash() -> void:
	_is_dashing = false
	_hurtbox.set_deferred("monitoring", true)
	_hurtbox.set_deferred("monitorable", true)
	_hurtbox_shape.set_deferred("disabled", false)
	_sprite.modulate = Color.WHITE


func _update_animation(input_vec: Vector2) -> void:
	var is_moving: bool = input_vec != Vector2.ZERO or _is_dashing
	var prefix: StringName = &"walk_" if is_moving else &"idle_"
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

	var anim_name: StringName = StringName(String(prefix) + String(dir_suffix))
	if _sprite.animation != anim_name:
		_sprite.play(anim_name)


func _build_sprite_frames() -> SpriteFrames:
	var frames: SpriteFrames = SpriteFrames.new()
	if frames.has_animation(&"default"):
		frames.remove_animation(&"default")

	_add_sheet_row(frames, &"idle_down", IDLE_SHEET, 0, 2, IDLE_FPS)
	_add_sheet_row(frames, &"idle_right", IDLE_SHEET, 1, 2, IDLE_FPS)
	_add_sheet_row(frames, &"idle_up", IDLE_SHEET, 2, 2, IDLE_FPS)

	_add_sheet_row(frames, &"walk_down", WALK_SHEET, 0, 4, WALK_FPS)
	_add_sheet_row(frames, &"walk_right", WALK_SHEET, 1, 4, WALK_FPS)
	_add_sheet_row(frames, &"walk_up", WALK_SHEET, 2, 4, WALK_FPS)

	return frames


func _add_sheet_row(frames: SpriteFrames, anim_name: StringName, sheet: Texture2D, row: int, cols: int, fps: float) -> void:
	frames.add_animation(anim_name)
	frames.set_animation_loop(anim_name, true)
	frames.set_animation_speed(anim_name, fps)
	for col: int in range(cols):
		var atlas: AtlasTexture = AtlasTexture.new()
		atlas.atlas = sheet
		atlas.region = Rect2(col * FRAME_SIZE.x, row * FRAME_SIZE.y, FRAME_SIZE.x, FRAME_SIZE.y)
		frames.add_frame(anim_name, atlas)
