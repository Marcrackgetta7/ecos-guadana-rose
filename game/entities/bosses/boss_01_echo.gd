extends CharacterBody2D

const ROSE_WAVE_SCENE: PackedScene = preload("res://entities/projectiles/RoseWave.tscn")
const SpriteFramesHelper = preload("res://core/sprite_frames_helper.gd")
const NEEDLE_SCENE: PackedScene = preload("res://entities/projectiles/CrimsonNeedle.tscn")

enum BossState {
	INTRO,
	IDLE,
	GROUND_SLASH,
	PLATFORM_LEAP_SLASH,
	ROSE_WAVE,
	AIMED_ROSE_WAVE,
	LEAP_SLAM,
	PHASE_TRANSITION,
	DOUBLE_CROSS_WAVE,
	CRIMSON_NEEDLES,
	ANTI_CAMP_NEEDLES,
	DEAD
}

const BOSS_NAME: String = "El Centinela del Tajo"
const BASE_TINT: Color = Color(1.0, 1.0, 1.0, 1.0)
const PHASE2_TINT: Color = Color(1.12, 0.88, 0.98, 1.0)
const TELEGRAPH_TINT: Color = Color(1.35, 0.82, 1.05, 1.0)
const GRAVITY: float = 680.0
const ARENA_CENTER_X: float = 240.0
const FLOOR_Y: float = 216.0
const NEEDLE_CAST_Y: float = 104.0
const DROP_THROUGH_DURATION: float = 0.22
const HIGH_CAMP_THRESHOLD: float = 1.6

@export var max_hp: int = 320
@export var contact_damage: int = 16
@export var slash_damage: int = 20

@onready var _body_sprite: AnimatedSprite2D = $BodySprite
@onready var _scythe_pivot: Node2D = $ScythePivot
@onready var _aura: CPUParticles2D = $AuraParticles
@onready var _body_shape: CollisionShape2D = $CollisionShape2D
@onready var _hurtbox: Area2D = $Hurtbox
@onready var _hurtbox_shape: CollisionShape2D = $Hurtbox/CollisionShape2D
@onready var _hitbox: Area2D = $Hitbox
@onready var _hitbox_shape: CollisionShape2D = $Hitbox/CollisionShape2D
@onready var _slash_hitbox: Area2D = $SlashHitbox
@onready var _slash_shape: CollisionShape2D = $SlashHitbox/CollisionShape2D
@onready var _slash_arc: Polygon2D = $SlashHitbox/SlashArc

var _hp: int = 320
var _base_max_hp: int = 320
var _speed_mult: float = 1.0
var _cooldown_mult: float = 1.0
var _telegraph_mult: float = 1.0
var _state: BossState = BossState.INTRO
var _state_timer: float = 0.9
var _phase_two: bool = false
var _transition_done: bool = false
var _attack_step: int = 0
var _did_strike: bool = false
var _shots_left: int = 0
var _facing_dir: float = -1.0
var _flash_timer: float = 0.0
var _attack_index: int = 0
var _drop_timer: float = 0.0
var _player_high_time: float = 0.0
var _leap_target: Vector2 = Vector2(ARENA_CENTER_X, FLOOR_Y)
var _warning_lines: Array[Line2D] = []
var _needle_xs: Array[float] = []


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED
	set_collision_mask_value(1, true)
	set_collision_mask_value(2, true)
	_body_sprite.sprite_frames = SpriteFramesHelper.build_boss_01_frames()
	_body_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_body_sprite.modulate = BASE_TINT
	_body_sprite.play(&"idle")
	FxHelper.apply_ki_aura_shader(_body_sprite, Color(0.901961, 0.223529, 0.337255, 1.0), 1.0, 3.5)

	_base_max_hp = max_hp
	_apply_difficulty_profile()
	_hp = max_hp
	EventBus.difficulty_changed.connect(_on_difficulty_changed)
	_set_slash_active(false)


func _apply_difficulty_profile() -> void:
	var profile: Dictionary = GameState.get_difficulty_profile()
	_speed_mult = float(profile.get("enemy_speed_mult", 1.0))
	_cooldown_mult = float(profile.get("enemy_cooldown_mult", 1.0))
	_telegraph_mult = float(profile.get("telegraph_mult", 1.0))
	max_hp = maxi(1, int(round(float(_base_max_hp) * float(profile.get("enemy_hp_mult", 1.0)))))


func _on_difficulty_changed(_difficulty_id: String) -> void:
	if _state == BossState.DEAD:
		return
	var ratio: float = float(_hp) / float(maxi(1, max_hp))
	_apply_difficulty_profile()
	_hp = clampi(int(round(float(max_hp) * ratio)), 1, max_hp)
	EventBus.boss_hp_changed.emit(_hp, max_hp)


func _physics_process(delta: float) -> void:
	if _state == BossState.DEAD or GameState.is_gameplay_blocked():
		return

	if _drop_timer > 0.0:
		_drop_timer = maxf(0.0, _drop_timer - delta)
		if _drop_timer <= 0.0:
			set_collision_mask_value(2, true)

	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		if _flash_timer <= 0.0 and _attack_step != 0:
			_body_sprite.modulate = _current_tint()

	_track_player_elevation(delta)

	if _state != BossState.CRIMSON_NEEDLES and _state != BossState.ANTI_CAMP_NEEDLES and _state != BossState.PHASE_TRANSITION:
		velocity.y += GRAVITY * delta
	else:
		velocity.y = 0.0

	_state_timer -= delta
	_body_sprite.flip_h = _facing_dir < 0.0
	_scythe_pivot.scale.x = _facing_dir
	_sync_boss_animation()

	match _state:
		BossState.INTRO:
			velocity.x = 0.0
			if _state_timer <= 0.0:
				_enter_idle(0.75)
		BossState.IDLE:
			_face_player()
			velocity.x = move_toward(velocity.x, 0.0, 500.0 * delta)
			_scythe_pivot.rotation = move_toward(_scythe_pivot.rotation, 0.0, 5.0 * delta)
			if _state_timer <= 0.0:
				_choose_next_attack()
		BossState.GROUND_SLASH:
			_process_ground_slash()
		BossState.PLATFORM_LEAP_SLASH:
			_process_platform_leap_slash()
		BossState.ROSE_WAVE:
			_process_rose_wave()
		BossState.AIMED_ROSE_WAVE:
			_process_aimed_rose_wave()
		BossState.LEAP_SLAM:
			_process_leap_slam()
		BossState.PHASE_TRANSITION:
			_process_phase_transition()
		BossState.DOUBLE_CROSS_WAVE:
			_process_double_cross_wave()
		BossState.CRIMSON_NEEDLES:
			_process_needles(1.0 * _cooldown_mult, true)
		BossState.ANTI_CAMP_NEEDLES:
			_process_needles(0.65 * _cooldown_mult, false)

	move_and_slide()


func _track_player_elevation(delta: float) -> void:
	var p: Node2D = _find_player()
	if p == null:
		return
	var is_elevated: bool = p.global_position.y < FLOOR_Y - 26.0 or p.global_position.y < global_position.y - 26.0
	if is_elevated:
		_player_high_time += delta
	else:
		_player_high_time = maxf(0.0, _player_high_time - delta * 2.0)


func _drop_through_platform() -> void:
	_drop_timer = DROP_THROUGH_DURATION
	set_collision_mask_value(2, false)
	velocity.y = maxf(velocity.y, 45.0)
	position.y += 2.0


func take_damage(amount: int, _hit_dir: Vector2) -> void:
	if _state == BossState.DEAD or _state == BossState.PHASE_TRANSITION:
		return
	_hp = maxi(0, _hp - amount)
	_flash_timer = 0.10
	FxHelper.trigger_hit_flash(_body_sprite)
	AudioManager.play_sfx(&"sfx_hit_enemy")
	FxHelper.spawn_burst(get_parent(), global_position, Color(1.0, 0.165, 0.522, 1.0), 8)
	EventBus.camera_shake_requested.emit(2.0, 0.09)
	EventBus.boss_hp_changed.emit(_hp, max_hp)

	if _hp <= 0:
		_die()
		return

	var p2_ratio: float = 0.60 if GameState.difficulty_id == "cuphead" else 0.50
	if not _transition_done and _hp <= int(round(float(max_hp) * p2_ratio)):
		_start_phase_transition()


func get_contact_damage() -> int:
	return slash_damage if _slash_hitbox.monitoring else contact_damage


func _start_phase_transition() -> void:
	_transition_done = true
	_phase_two = true
	_state = BossState.PHASE_TRANSITION
	_state_timer = 1.5
	_attack_step = 0
	_attack_index = 0
	velocity = Vector2.ZERO
	_set_slash_active(false)
	_clear_warning_lines()
	_hurtbox.set_deferred("monitoring", false)
	_hurtbox_shape.set_deferred("disabled", true)
	global_position = Vector2(ARENA_CENTER_X, FLOOR_Y)
	_body_sprite.modulate = Color(2.5, 0.5, 1.0, 1.0)
	var aura_mat: ShaderMaterial = _body_sprite.material as ShaderMaterial
	if aura_mat != null:
		aura_mat.set_shader_parameter(&"outline_color", PHASE2_TINT)
		aura_mat.set_shader_parameter(&"outline_width", 1.5)
		aura_mat.set_shader_parameter(&"pulse_speed", 7.0)
	_aura.amount = 28
	_aura.color = Color(1.0, 0.22, 0.6, 0.9)
	AudioManager.play_sfx(&"sfx_rose_slash")
	EventBus.camera_shake_requested.emit(6.5, 0.35)
	FxHelper.spawn_burst(get_parent(), global_position, Color(1.0, 0.165, 0.522, 1.0), 26)
	EventBus.boss_phase_changed.emit(true)
	EventBus.hud_toast_requested.emit("¡Sobrecarga del Anclaje · Fase 2!")
	var p: Node2D = _find_player()
	if p != null and p is CharacterBody2D:
		var push_x: float = 180.0 if p.global_position.x >= global_position.x else -180.0
		(p as CharacterBody2D).velocity = Vector2(push_x, -90.0)


func _process_phase_transition() -> void:
	velocity = Vector2.ZERO
	_scythe_pivot.rotation += 0.22
	if _state_timer <= 0.0:
		_hurtbox.set_deferred("monitoring", true)
		_hurtbox_shape.set_deferred("disabled", false)
		_body_sprite.modulate = PHASE2_TINT
		_scythe_pivot.rotation = 0.0
		_enter_idle(0.70)


func _enter_idle(base_window: float = 0.80) -> void:
	_state = BossState.IDLE
	_attack_step = 0
	_did_strike = false
	_set_slash_active(false)
	_clear_warning_lines()
	_body_sprite.modulate = _current_tint()
	var window_min: float = 0.55 if GameState.difficulty_id == "cuphead" else 0.65
	var window_max: float = 0.70 if GameState.difficulty_id == "cuphead" else 0.90
	_state_timer = clampf(base_window, window_min, window_max) * _cooldown_mult


func _choose_next_attack() -> void:
	_face_player()
	_attack_step = 0
	_did_strike = false
	_body_sprite.modulate = TELEGRAPH_TINT
	var p: Node2D = _find_player()
	var dy: float = (p.global_position.y - global_position.y) if p != null else 0.0

	# Anti-camping override when San lingers on platforms
	var camp_threshold: float = 1.15 if GameState.difficulty_id == "cuphead" else HIGH_CAMP_THRESHOLD
	if _player_high_time >= camp_threshold and p != null:
		_player_high_time = 0.0
		if _attack_index % 2 == 0:
			_start_platform_leap_slash(p)
		else:
			_prepare_anti_camp_needles(p)
		return

	if not _phase_two:
		# Phase 1 tactical cycle: SLASH_PRESSURE -> WAVE_ATTACK -> LEAP_PURSUIT
		var slot: int = _attack_index % 3
		_attack_index += 1
		if slot == 0:
			_start_slash_pressure(p, dy)
		elif slot == 1:
			if absf(dy) <= 28.0:
				_state = BossState.ROSE_WAVE
				_state_timer = 0.55 * _telegraph_mult
				_scythe_pivot.rotation = 0.85
			else:
				_state = BossState.AIMED_ROSE_WAVE
				_state_timer = 0.48 * _telegraph_mult
				_scythe_pivot.rotation = 0.65
		else:
			_start_leap_slam(p, dy)
	else:
		# Phase 2 tactical cycle: PLATFORM_OR_GROUND_SLASH -> DOUBLE_CROSS_WAVE -> CRIMSON_NEEDLES -> LEAP_SLAM
		var slot: int = _attack_index % 4
		_attack_index += 1
		if slot == 0:
			_start_slash_pressure(p, dy)
		elif slot == 1:
			_state = BossState.DOUBLE_CROSS_WAVE
			_state_timer = 0.48 * _telegraph_mult
			_scythe_pivot.rotation = 0.85
		elif slot == 2:
			_prepare_crimson_needles(p)
		else:
			_start_leap_slam(p, dy)


func _start_slash_pressure(p: Node2D, dy: float) -> void:
	if absf(dy) <= 28.0:
		_state = BossState.GROUND_SLASH
		_state_timer = 0.52 * _telegraph_mult
		_scythe_pivot.rotation = -1.1
	elif dy < -28.0 and p != null:
		_start_platform_leap_slash(p)
	else:
		_drop_through_platform()
		_start_leap_slam(p, dy)


func _start_platform_leap_slash(p: Node2D) -> void:
	_state = BossState.PLATFORM_LEAP_SLASH
	_attack_step = 0
	_leap_target = p.global_position
	_state_timer = 0.42 * _telegraph_mult
	_scythe_pivot.rotation = -1.25


func _start_leap_slam(p: Node2D, dy: float) -> void:
	if dy > 28.0:
		_drop_through_platform()
	_state = BossState.LEAP_SLAM
	_attack_step = 0
	_leap_target = p.global_position if p != null else Vector2(ARENA_CENTER_X, FLOOR_Y)
	_state_timer = 0.45 * _telegraph_mult
	_scythe_pivot.rotation = -1.3


func _process_ground_slash() -> void:
	if _attack_step == 0:
		velocity.x = 0.0
		if _state_timer <= 0.0:
			_attack_step = 1
			_state_timer = 0.26
			_body_sprite.modulate = _current_tint()
			_scythe_pivot.rotation = 1.0
			_slash_hitbox.position = Vector2(_facing_dir * 20.0, 0.0)
			_slash_hitbox.rotation = 0.0 if _facing_dir > 0.0 else PI
			_set_slash_active(true)
			AudioManager.play_sfx(&"sfx_rose_slash")
	else:
		var spd: float = (280.0 if _phase_two else 245.0) * _speed_mult
		velocity.x = _facing_dir * spd
		if _state_timer <= 0.0:
			_enter_idle(0.80 if _phase_two else 0.85)


func _process_platform_leap_slash() -> void:
	if _attack_step == 0:
		velocity.x = 0.0
		if _state_timer <= 0.0:
			_attack_step = 1
			_state_timer = 0.72
			_body_sprite.modulate = _current_tint()
			set_collision_mask_value(2, true)
			var dx: float = _leap_target.x - global_position.x
			var climb_y: float = maxf(24.0, global_position.y - _leap_target.y)
			var jump_v: float = -sqrt(2.0 * GRAVITY * (climb_y + 28.0))
			velocity = Vector2(clampf(dx * 2.0, -240.0, 240.0) * _speed_mult, clampf(jump_v, -410.0, -240.0))
	elif _attack_step == 1:
		if (is_on_floor() and velocity.y >= 0.0) or _state_timer <= 0.0:
			_attack_step = 2
			_state_timer = 0.24
			_face_player()
			_scythe_pivot.rotation = 1.05
			_slash_hitbox.position = Vector2(_facing_dir * 20.0, 0.0)
			_slash_hitbox.rotation = 0.0 if _facing_dir > 0.0 else PI
			_set_slash_active(true)
			AudioManager.play_sfx(&"sfx_rose_slash")
	else:
		velocity.x = _facing_dir * 160.0 * _speed_mult
		if _state_timer <= 0.0:
			_enter_idle(0.75)


func _process_rose_wave() -> void:
	velocity.x = 0.0
	if _attack_step == 0 and _state_timer <= 0.0:
		_attack_step = 1
		_state_timer = 0.30 * _cooldown_mult
		_body_sprite.modulate = _current_tint()
		_spawn_rose_wave_dir(Vector2(_facing_dir, 0.0), 6.0)
		if GameState.difficulty_id == "cuphead":
			var p: Node2D = _find_player()
			if p != null:
				_spawn_rose_wave_dir((p.global_position - global_position).normalized(), -2.0)
		AudioManager.play_sfx(&"sfx_rose_slash")
	elif _attack_step == 1 and _state_timer <= 0.0:
		_enter_idle(0.80)


func _process_aimed_rose_wave() -> void:
	velocity.x = 0.0
	if _attack_step == 0 and _state_timer <= 0.0:
		_attack_step = 1
		_state_timer = 0.35 * _cooldown_mult
		_body_sprite.modulate = _current_tint()
		velocity.y = -150.0
		var p: Node2D = _find_player()
		var aim_dir: Vector2 = (p.global_position - global_position).normalized() if p != null else Vector2(_facing_dir, -0.3).normalized()
		_spawn_rose_wave_dir(aim_dir, -2.0)
		if _phase_two or GameState.difficulty_id == "cuphead":
			_spawn_rose_wave_dir(aim_dir.rotated(0.16), -2.0)
		AudioManager.play_sfx(&"sfx_rose_slash")
	elif _attack_step == 1 and _state_timer <= 0.0:
		_enter_idle(0.78)


func _process_double_cross_wave() -> void:
	velocity.x = 0.0
	if _attack_step == 0 and _state_timer <= 0.0:
		_attack_step = 1
		_shots_left = 3 if GameState.difficulty_id == "cuphead" else 2
		_state_timer = 0.0
		_body_sprite.modulate = _current_tint()
	elif _attack_step == 1 and _state_timer <= 0.0:
		if _shots_left > 0:
			if _shots_left % 2 == 0:
				_spawn_rose_wave_dir(Vector2(_facing_dir, 0.0), 6.0)
			else:
				var p: Node2D = _find_player()
				var aim: Vector2 = (p.global_position - global_position).normalized() if p != null else Vector2(_facing_dir, -0.25).normalized()
				_spawn_rose_wave_dir(aim, -2.0)
			AudioManager.play_sfx(&"sfx_rose_slash")
			_shots_left -= 1
			_state_timer = 0.24 * _cooldown_mult
		else:
			_enter_idle(0.72)


func _process_leap_slam() -> void:
	if _attack_step == 0:
		velocity.x = 0.0
		if _state_timer <= 0.0:
			_attack_step = 1
			_state_timer = 0.78
			_body_sprite.modulate = _current_tint()
			var dx: float = _leap_target.x - global_position.x
			var target_higher: bool = _leap_target.y < global_position.y - 20.0
			set_collision_mask_value(2, target_higher)
			var jump_y: float = -345.0 if target_higher else -290.0
			velocity = Vector2(clampf(dx * 1.8, -220.0, 220.0) * _speed_mult, jump_y)
	elif is_on_floor() and velocity.y >= 0.0 and not _did_strike:
		_did_strike = true
		set_collision_mask_value(2, true)
		_scythe_pivot.rotation = 1.2
		AudioManager.play_sfx(&"sfx_rose_slash")
		EventBus.camera_shake_requested.emit(5.0, 0.22)
		FxHelper.spawn_burst(get_parent(), global_position + Vector2(0, 10), Color(1.0, 0.165, 0.522, 1.0), 16)
		_spawn_rose_wave_dir(Vector2.RIGHT, 6.0)
		_spawn_rose_wave_dir(Vector2.LEFT, 6.0)
		_state_timer = 0.24 * _cooldown_mult
	elif _did_strike and _state_timer <= 0.0:
		_enter_idle(0.85)


func _prepare_crimson_needles(p: Node2D) -> void:
	_state = BossState.CRIMSON_NEEDLES
	_attack_step = 0
	global_position = Vector2(ARENA_CENTER_X, NEEDLE_CAST_Y)
	velocity = Vector2.ZERO
	_state_timer = 0.65 * _telegraph_mult
	_clear_warning_lines()
	_needle_xs.clear()
	var px: float = clampf(p.global_position.x, 40.0, 440.0) if p != null else ARENA_CENTER_X
	var xs: Array[float] = []
	if GameState.difficulty_id == "cuphead":
		xs.assign([96.0, 240.0, 384.0, px])
	else:
		xs.assign([96.0, 384.0, px])
	_needle_xs.assign(xs)
	_spawn_warning_lines()


func _prepare_anti_camp_needles(p: Node2D) -> void:
	_state = BossState.ANTI_CAMP_NEEDLES
	_attack_step = 0
	velocity = Vector2.ZERO
	_state_timer = 0.52 * _telegraph_mult
	_clear_warning_lines()
	_needle_xs.clear()
	var px: float = clampf(p.global_position.x, 40.0, 440.0)
	var xs: Array[float] = []
	xs.assign([px, clampf(px + (32.0 if px < 240.0 else -32.0), 40.0, 440.0)])
	_needle_xs.assign(xs)
	_spawn_warning_lines()


func _spawn_warning_lines() -> void:
	for nx: float in _needle_xs:
		var line: Line2D = Line2D.new()
		line.width = 2.0
		line.default_color = Color(1.0, 0.164706, 0.521569, 0.72)
		line.points = PackedVector2Array([Vector2(nx, 16.0), Vector2(nx, 244.0)])
		get_parent().add_child(line)
		_warning_lines.append(line)


func _process_needles(recovery: float, descend_to_floor: bool) -> void:
	velocity = Vector2.ZERO
	if _attack_step == 0:
		for line: Line2D in _warning_lines:
			line.visible = int(_state_timer * 20.0) % 2 == 0
		if _state_timer <= 0.0:
			_clear_warning_lines()
			_attack_step = 1
			_state_timer = recovery
			AudioManager.play_sfx(&"sfx_rose_slash")
			for nx: float in _needle_xs:
				var needle: Area2D = NEEDLE_SCENE.instantiate() as Area2D
				if needle != null:
					get_parent().add_child(needle)
					needle.global_position = Vector2(nx, 24.0)
					if needle.has_method("setup"):
						needle.call("setup", Vector2.DOWN, 280.0, 15)
			if descend_to_floor:
				global_position = Vector2(ARENA_CENTER_X, FLOOR_Y)
			_body_sprite.modulate = _current_tint()
	elif _state_timer <= 0.0:
		_enter_idle(0.85 if descend_to_floor else 0.70)


func _spawn_rose_wave_dir(direction: Vector2, y_offset: float) -> void:
	var wave: Area2D = ROSE_WAVE_SCENE.instantiate() as Area2D
	if wave == null:
		return
	get_parent().add_child(wave)
	var dir_norm: Vector2 = direction.normalized() if direction.length_squared() > 0.0001 else Vector2(_facing_dir, 0.0)
	wave.global_position = global_position + Vector2(dir_norm.x * 16.0, y_offset)
	if wave.has_method("setup"):
		wave.call("setup", dir_norm)


func _clear_warning_lines() -> void:
	for line: Line2D in _warning_lines:
		if is_instance_valid(line):
			line.queue_free()
	_warning_lines.clear()


func _die() -> void:
	_state = BossState.DEAD
	velocity = Vector2.ZERO
	_set_slash_active(false)
	_clear_warning_lines()
	_body_shape.set_deferred("disabled", true)
	_hurtbox.set_deferred("monitoring", false)
	_hurtbox_shape.set_deferred("disabled", true)
	_hitbox.set_deferred("monitoring", false)
	_hitbox_shape.set_deferred("disabled", true)
	AudioManager.play_sfx(&"sfx_unlock_major")
	EventBus.camera_shake_requested.emit(7.5, 0.35)
	GameState.trigger_hitstop(0.08, 0.06)
	FxHelper.spawn_burst(get_parent(), global_position, Color(1.0, 0.165, 0.522, 1.0), 28)
	EventBus.boss_defeated.emit(BOSS_NAME)
	queue_free()


func _face_player() -> void:
	var p: Node2D = _find_player()
	if p != null:
		_facing_dir = 1.0 if p.global_position.x >= global_position.x else -1.0


func _find_player() -> Node2D:
	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	return (players[0] as Node2D) if not players.is_empty() else null


func _sync_boss_animation() -> void:
	var target_anim: StringName = &"idle"
	match _state:
		BossState.GROUND_SLASH:
			target_anim = &"telegraph" if _attack_step == 0 else &"slash"
		BossState.PLATFORM_LEAP_SLASH:
			target_anim = &"telegraph" if _attack_step == 0 else (&"leap" if _attack_step == 1 else &"slash")
		BossState.LEAP_SLAM:
			target_anim = &"telegraph" if _attack_step == 0 else (&"leap" if not _did_strike else &"slash")
		BossState.ROSE_WAVE, BossState.AIMED_ROSE_WAVE, BossState.DOUBLE_CROSS_WAVE:
			target_anim = &"telegraph" if _attack_step == 0 else &"slash"
		BossState.CRIMSON_NEEDLES, BossState.ANTI_CAMP_NEEDLES, BossState.PHASE_TRANSITION:
			target_anim = &"telegraph"
		_:
			target_anim = &"idle"
	if _body_sprite.animation != target_anim:
		_body_sprite.play(target_anim)


func _current_tint() -> Color:
	return PHASE2_TINT if _phase_two else BASE_TINT


func _set_slash_active(active: bool) -> void:
	_slash_hitbox.set_deferred("monitoring", active)
	_slash_hitbox.set_deferred("monitorable", active)
	_slash_shape.set_deferred("disabled", not active)
	_slash_arc.visible = active
