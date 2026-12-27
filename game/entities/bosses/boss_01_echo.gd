extends CharacterBody2D

enum BossState {
	INTRO,
	IDLE,
	DASH_SLASH,
	ROSE_WAVE,
	LEAP_SLAM,
	DEAD
}

const IDLE_SHEET: Texture2D = preload("res://assets/sprites/greybox/enemy_red/idle.png")
const WALK_SHEET: Texture2D = preload("res://assets/sprites/greybox/enemy_red/walk.png")
const HURT_SHEET: Texture2D = preload("res://assets/sprites/greybox/enemy_red/hurt.png")
const DEATH_SHEET: Texture2D = preload("res://assets/sprites/greybox/enemy_red/death.png")
const ROSE_WAVE_SCENE: PackedScene = preload("res://entities/projectiles/RoseWave.tscn")

const BOSS_NAME: String = "Eco de la Guadaña Rosé"
const BASE_TINT: Color = Color(1.0, 0.164706, 0.521569, 1.0) # #FF2A85
const TELEGRAPH_TINT: Color = Color(2.2, 0.55, 1.15, 1.0)
const GRAVITY: float = 680.0
const TELEGRAPH_TIME: float = 0.45
const REWARD_FRAGMENTS: int = 50

@export var max_hp: int = 260
@export var contact_damage: int = 15
@export var slash_damage: int = 22

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var _body_shape: CollisionShape2D = $CollisionShape2D
@onready var _hurtbox: Area2D = $Hurtbox
@onready var _hurtbox_shape: CollisionShape2D = $Hurtbox/CollisionShape2D
@onready var _hitbox: Area2D = $Hitbox
@onready var _hitbox_shape: CollisionShape2D = $Hitbox/CollisionShape2D
@onready var _slash_hitbox: Area2D = $SlashHitbox
@onready var _slash_shape: CollisionShape2D = $SlashHitbox/CollisionShape2D
@onready var _slash_arc: Polygon2D = $SlashHitbox/SlashArc

var _hp: int = 260
var _base_max_hp: int = 260
var _speed_mult: float = 1.0
var _cooldown_mult: float = 1.0
var _telegraph_mult: float = 1.0
var _state: BossState = BossState.INTRO
var _state_timer: float = 0.8
var _phase_two: bool = false
var _attack_step: int = 0
var _did_strike: bool = false
var _facing_dir: float = -1.0
var _flash_timer: float = 0.0
var _attack_index: int = 0


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED
	_base_max_hp = max_hp
	_apply_difficulty_profile()
	_hp = max_hp
	EventBus.difficulty_changed.connect(_on_difficulty_changed)
	scale = Vector2(1.35, 1.35)
	_sprite.sprite_frames = _build_sprite_frames()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.modulate = BASE_TINT
	_sprite.animation_finished.connect(_on_animation_finished)
	_set_slash_active(false)
	_sprite.play(&"idle_right")


func _apply_difficulty_profile() -> void:
	var profile: Dictionary = GameState.get_difficulty_profile()
	var hp_mult: float = float(profile.get("enemy_hp_mult", 1.0))
	_speed_mult = float(profile.get("enemy_speed_mult", 1.0))
	_cooldown_mult = float(profile.get("enemy_cooldown_mult", 1.0))
	_telegraph_mult = float(profile.get("telegraph_mult", 1.0))
	max_hp = maxi(1, int(round(float(_base_max_hp) * hp_mult)))


func _on_difficulty_changed(_difficulty_id: String) -> void:
	if _state == BossState.DEAD:
		return
	var ratio: float = float(_hp) / float(maxi(1, max_hp))
	_apply_difficulty_profile()
	_hp = clampi(int(round(float(max_hp) * ratio)), 1, max_hp)
	EventBus.boss_hp_changed.emit(_hp, max_hp)


func _physics_process(delta: float) -> void:
	if _state == BossState.DEAD:
		return
	if GameState.is_gameplay_blocked():
		return

	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		if _flash_timer <= 0.0 and _attack_step != 0:
			_sprite.modulate = BASE_TINT

	velocity.y += GRAVITY * delta
	_state_timer -= delta
	_sprite.flip_h = _facing_dir < 0.0

	match _state:
		BossState.INTRO:
			velocity.x = 0.0
			if _state_timer <= 0.0:
				_enter_idle()
		BossState.IDLE:
			_face_player()
			velocity.x = move_toward(velocity.x, 0.0, 500.0 * delta)
			if _state_timer <= 0.0:
				_choose_next_attack()
		BossState.DASH_SLASH:
			_process_dash_slash()
		BossState.ROSE_WAVE:
			_process_rose_wave()
		BossState.LEAP_SLAM:
			_process_leap_slam()

	move_and_slide()


func take_damage(amount: int, _hit_dir: Vector2) -> void:
	if _state == BossState.DEAD:
		return
	_hp = maxi(0, _hp - amount)
	_flash_timer = 0.12
	_sprite.modulate = Color(2.5, 2.5, 2.5, 1.0)
	AudioManager.play_sfx(&"sfx_hit_enemy")
	FxHelper.spawn_burst(get_parent(), global_position, Color(1.0, 0.165, 0.522, 1.0), 10)
	EventBus.camera_shake_requested.emit(2.2, 0.10)
	EventBus.boss_hp_changed.emit(_hp, max_hp)
	var phase_two_ratio: float = 0.65 if GameState.difficulty_id == "cuphead" else 0.5
	if not _phase_two and _hp <= int(round(float(max_hp) * phase_two_ratio)):
		_phase_two = true
	if _hp <= 0:
		_die()


func get_contact_damage() -> int:
	return slash_damage if _slash_hitbox.monitoring else contact_damage


func _enter_idle() -> void:
	_state = BossState.IDLE
	_attack_step = 0
	_did_strike = false
	_set_slash_active(false)
	_sprite.modulate = BASE_TINT
	_sprite.play(&"idle_right")
	_state_timer = (0.55 if _phase_two else 0.95) * _cooldown_mult


func _choose_next_attack() -> void:
	_face_player()
	_attack_step = 0
	_did_strike = false
	_sprite.modulate = TELEGRAPH_TINT
	_state_timer = TELEGRAPH_TIME * _telegraph_mult
	var cycle: Array[BossState] = [BossState.DASH_SLASH, BossState.ROSE_WAVE, BossState.LEAP_SLAM]
	_state = cycle[_attack_index % cycle.size()]
	_attack_index += 1


func _process_dash_slash() -> void:
	if _attack_step == 0:
		velocity.x = 0.0
		if _state_timer <= 0.0:
			_attack_step = 1
			_state_timer = 0.28
			_sprite.modulate = BASE_TINT
			_sprite.play(&"walk_right")
			_slash_hitbox.position = Vector2(_facing_dir * 16.0, 0.0)
			_slash_hitbox.rotation = 0.0 if _facing_dir > 0.0 else PI
			_set_slash_active(true)
			AudioManager.play_sfx(&"sfx_rose_slash")
	else:
		velocity.x = _facing_dir * (250.0 if _phase_two else 210.0) * _speed_mult
		if _state_timer <= 0.0:
			_enter_idle()


func _process_rose_wave() -> void:
	velocity.x = 0.0
	if _attack_step == 0:
		if _state_timer <= 0.0:
			_attack_step = 1
			_state_timer = 0.35 * _cooldown_mult
			_sprite.modulate = BASE_TINT
			_spawn_rose_wave(0.0)
			if _phase_two:
				_spawn_rose_wave(-10.0)
				if GameState.difficulty_id == "cuphead":
					_spawn_rose_wave(-20.0)
			AudioManager.play_sfx(&"sfx_rose_slash")
	elif _state_timer <= 0.0:
		_enter_idle()


func _process_leap_slam() -> void:
	if _attack_step == 0:
		velocity.x = 0.0
		if _state_timer <= 0.0:
			_attack_step = 1
			_state_timer = 0.75
			_sprite.modulate = BASE_TINT
			velocity = Vector2(_facing_dir * 150.0 * _speed_mult, -290.0)
			_sprite.play(&"walk_right")
	else:
		if is_on_floor() and velocity.y >= 0.0 and not _did_strike:
			_did_strike = true
			AudioManager.play_sfx(&"sfx_rose_slash")
			EventBus.camera_shake_requested.emit(5.0, 0.22)
			FxHelper.spawn_burst(get_parent(), global_position + Vector2(0, 8), Color(1.0, 0.165, 0.522, 1.0), 16)
			_spawn_rose_wave(0.0)
			_spawn_rose_wave(0.0, -1.0)
			_state_timer = 0.2
		if _state_timer <= 0.0:
			_enter_idle()


func _spawn_rose_wave(y_offset: float, dir_override: float = 0.0) -> void:
	var wave: Area2D = ROSE_WAVE_SCENE.instantiate() as Area2D
	if wave == null:
		return
	get_parent().add_child(wave)
	var dir_x: float = dir_override if dir_override != 0.0 else _facing_dir
	wave.global_position = global_position + Vector2(dir_x * 16.0, y_offset)
	if wave.has_method("setup"):
		wave.call("setup", Vector2(dir_x, 0.0))


func _die() -> void:
	_state = BossState.DEAD
	velocity = Vector2.ZERO
	_set_slash_active(false)
	_sprite.modulate = BASE_TINT
	_body_shape.set_deferred("disabled", true)
	_hurtbox.set_deferred("monitoring", false)
	_hurtbox.set_deferred("monitorable", false)
	_hurtbox_shape.set_deferred("disabled", true)
	_hitbox.set_deferred("monitoring", false)
	_hitbox.set_deferred("monitorable", false)
	_hitbox_shape.set_deferred("disabled", true)
	GameState.player_state.add_fragments(REWARD_FRAGMENTS)
	GameState.player_state.unlock_dash_exec()
	GameState.player_state.add_dragon_ball(1)
	GameState.set_story_flag("boss_1_defeated", true)
	AudioManager.play_sfx(&"sfx_unlock_major")
	EventBus.camera_shake_requested.emit(7.0, 0.35)
	GameState.trigger_hitstop(0.08, 0.06)
	FxHelper.spawn_burst(get_parent(), global_position, Color(1.0, 0.165, 0.522, 1.0), 24)
	EventBus.boss_defeated.emit(BOSS_NAME)
	_sprite.play(&"death_right")


func _on_animation_finished() -> void:
	if _state == BossState.DEAD:
		queue_free()


func _face_player() -> void:
	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	if not players.is_empty():
		var p: Node2D = players[0] as Node2D
		if p != null:
			_facing_dir = 1.0 if p.global_position.x >= global_position.x else -1.0


func _set_slash_active(active: bool) -> void:
	_slash_hitbox.set_deferred("monitoring", active)
	_slash_hitbox.set_deferred("monitorable", active)
	_slash_shape.set_deferred("disabled", not active)
	_slash_arc.visible = active


func _build_sprite_frames() -> SpriteFrames:
	var frames: SpriteFrames = SpriteFrames.new()
	if frames.has_animation(&"default"):
		frames.remove_animation(&"default")
	_add_row(frames, &"idle_right", IDLE_SHEET, 1, 2, 4.0, true)
	_add_row(frames, &"walk_right", WALK_SHEET, 1, 4, 8.0, true)
	_add_row(frames, &"hurt_right", HURT_SHEET, 1, 2, 8.0, false)
	_add_row(frames, &"death_right", DEATH_SHEET, 1, 3, 6.0, false)
	return frames


func _add_row(frames: SpriteFrames, anim_name: StringName, sheet: Texture2D, row: int, cols: int, fps: float, loop: bool) -> void:
	frames.add_animation(anim_name)
	frames.set_animation_loop(anim_name, loop)
	frames.set_animation_speed(anim_name, fps)
	for col: int in range(cols):
		var atlas: AtlasTexture = AtlasTexture.new()
		atlas.atlas = sheet
		atlas.region = Rect2(col * 32, row * 32, 32, 32)
		frames.add_frame(anim_name, atlas)
