extends CharacterBody2D

const KI_BOLT_SCENE: PackedScene = preload("res://entities/projectiles/KiBolt.tscn")
const SpriteFramesHelper = preload("res://core/sprite_frames_helper.gd")

const MOVE_SPEED: float = 112.0
const GROUND_ACCEL: float = 950.0
const AIR_ACCEL: float = 650.0
const GRAVITY: float = 720.0
const JUMP_VELOCITY: float = -306.0
const JUMP_CUT_MULTIPLIER: float = 0.45
const COYOTE_TIME: float = 0.10
const JUMP_BUFFER_TIME: float = 0.10
const DROP_THROUGH_DURATION: float = 0.20

const DASH_SPEED: float = 380.0
const DASH_DURATION: float = 0.10
const DASH_MAX_DISTANCE: float = 40.0
const DASH_COOLDOWN: float = 0.45
const DASH_KI_COST: float = 10.0
const DASH_AFTERIMAGE_INTERVAL: float = 0.025
const DASH_TINT_NORMAL: Color = Color(0.0, 0.898039, 1.0, 1.0)
const DASH_TINT_OC_A: Color = Color(0.960784, 0.721569, 0.180392, 1.0)
const DASH_TINT_OC_B: Color = Color(1.0, 0.164706, 0.521569, 1.0)
const HURT_FLASH_COLOR: Color = Color(1.0, 0.301961, 0.427451, 1.0)
const INPUT_BUFFER_TIME: float = 0.14
const MELEE_DAMAGE: int = 25
const MELEE_KI_GAIN: float = 10.0
const MELEE_DURATION: float = 0.12
const MELEE_COOLDOWN: float = 0.28
const MELEE_REACH: float = 15.0
const KI_SHOT_COST: float = 15.0
const KI_REGEN_PER_SEC: float = 6.0
const HURT_INVULN_DURATION: float = 0.8

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var _hurtbox: Area2D = $Hurtbox
@onready var _hurtbox_shape: CollisionShape2D = $Hurtbox/CollisionShape2D
@onready var _melee_hitbox: Area2D = $MeleeHitbox
@onready var _melee_shape: CollisionShape2D = $MeleeHitbox/CollisionShape2D
@onready var _slash_arc: Polygon2D = $MeleeHitbox/SlashArc
@onready var _interaction_zone: Area2D = $InteractionZone
@onready var _interact_prompt: Label = $InteractPrompt

@export var handle_death_externally: bool = false

var _facing_dir: float = 1.0
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _drop_timer: float = 0.0
var _is_dashing: bool = false
var _air_dash_available: bool = true
var _dash_timer: float = 0.0
var _dash_afterimage_timer: float = 0.0
var _dash_afterimage_index: int = 0
var _dash_start_pos: Vector2 = Vector2.ZERO
var _dash_cooldown: float = 0.0
var _dash_buffer_timer: float = 0.0
var _melee_buffer_timer: float = 0.0
var _ki_buffer_timer: float = 0.0
var _melee_timer: float = 0.0
var _ki_anim_timer: float = 0.0
var _melee_cooldown: float = 0.0
var _hurtbox_grace_timer: float = 0.0
var _melee_hit_ids: Dictionary = {}
var _invuln_timer: float = 0.0
var _interactables: Array[Area2D] = []


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED
	add_to_group("player")
	_sprite.sprite_frames = SpriteFramesHelper.build_san_frames()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	FxHelper.apply_hit_flash_shader(_sprite)
	_melee_hitbox.area_entered.connect(_on_melee_area_entered)
	_hurtbox.area_entered.connect(_on_hurtbox_area_entered)
	_interaction_zone.area_entered.connect(_on_interaction_entered)
	_interaction_zone.area_exited.connect(_on_interaction_exited)
	_set_melee_active(false)
	_interact_prompt.visible = false
	_sprite.play(&"idle")
	call_deferred("_register_hd_prompt")


func _register_hd_prompt() -> void:
	var overlays: Array[Node] = get_tree().get_nodes_in_group("world_label_overlay")
	if not overlays.is_empty():
		overlays[0].call("register_label", "player_interact_prompt", self, "[E]", Vector2(0.0, -24.0), Color(0.960784, 0.721569, 0.180392, 1.0), "prompt")
		overlays[0].call("update_label", "player_interact_prompt", "[E]", false, Color(0.960784, 0.721569, 0.180392, 1.0))


func _set_hd_prompt_visible(show_flag: bool) -> void:
	var overlays: Array[Node] = get_tree().get_nodes_in_group("world_label_overlay")
	if not overlays.is_empty():
		overlays[0].call("update_label", "player_interact_prompt", "[E]", show_flag, Color.WHITE)


func set_camera_limits(left: int, top: int, right: int, bottom: int) -> void:
	var cam: Camera2D = get_node_or_null("Camera2D") as Camera2D
	if cam == null:
		return
	cam.limit_left = left
	cam.limit_top = top
	cam.limit_right = right
	cam.limit_bottom = bottom


func _input(event: InputEvent) -> void:
	if GameState.is_gameplay_blocked():
		return
	if event.is_action_pressed("jump"):
		if not (Input.is_action_pressed("move_down") and is_on_floor()):
			_jump_buffer_timer = INPUT_BUFFER_TIME
	elif event.is_action_pressed("dash"):
		_dash_buffer_timer = INPUT_BUFFER_TIME
	elif event.is_action_pressed("attack_melee"):
		_melee_buffer_timer = INPUT_BUFFER_TIME
	elif event.is_action_pressed("attack_ki"):
		_ki_buffer_timer = INPUT_BUFFER_TIME


func respawn_at(pos: Vector2) -> void:
	global_position = pos
	velocity = Vector2.ZERO
	_dash_cooldown = 0.0
	_air_dash_available = true
	_invuln_timer = HURT_INVULN_DURATION * float(GameState.get_difficulty_profile().get("iframes_mult", 1.0))


func take_hazard_damage(base_dmg: int, respawn_pos: Vector2) -> bool:
	var profile: Dictionary = GameState.get_difficulty_profile()
	var scaled_dmg: int = maxi(1, int(round(float(base_dmg) * float(profile.get("damage_taken_mult", 1.0)))))
	GameState.player_state.apply_damage(scaled_dmg)
	FxHelper.trigger_hit_flash(_sprite, HURT_FLASH_COLOR, 0.12)
	EventBus.drone_expression_changed.emit("glitch", 0.55)
	AudioManager.play_sfx(&"sfx_player_hurt")
	EventBus.camera_shake_requested.emit(4.5, 0.20)
	if GameState.player_state.hp <= 0:
		if handle_death_externally:
			EventBus.player_died.emit()
		else:
			GameState.player_state.reset_vitals()
		return true
	respawn_at(respawn_pos)
	return false


func _physics_process(delta: float) -> void:
	_tick_timers(delta)
	var ki_mult: float = float(GameState.get_difficulty_profile().get("ki_regen_mult", 1.0))
	GameState.player_state.restore_ki(KI_REGEN_PER_SEC * ki_mult * delta)

	if GameState.is_gameplay_blocked():
		velocity.x = 0.0
		_set_hd_prompt_visible(false)
		_sprite.play(&"idle")
		return

	var closest: Area2D = _get_closest_interactable()
	_set_hd_prompt_visible(closest != null)

	if is_on_floor():
		_coyote_timer = COYOTE_TIME
		_air_dash_available = true
	if Input.is_action_just_pressed("jump") and Input.is_action_pressed("move_down") and is_on_floor():
		_drop_timer = DROP_THROUGH_DURATION
		set_collision_mask_value(2, false)
		position.y += 2.0

	var axis: float = Input.get_axis("move_left", "move_right")
	if _is_dashing:
		_dash_timer -= delta
		_dash_afterimage_timer -= delta
		if _dash_afterimage_timer <= 0.0:
			_dash_afterimage_timer = DASH_AFTERIMAGE_INTERVAL
			_emit_dash_afterimage()
		velocity = Vector2(_facing_dir * DASH_SPEED, 0.0)
		if _dash_timer <= 0.0 or global_position.distance_to(_dash_start_pos) >= DASH_MAX_DISTANCE:
			_end_dash(axis)
	else:
		if Input.is_action_just_pressed("interact") and closest != null:
			closest.call("interact", self)
		else:
			_handle_actions()

		velocity.y += GRAVITY * delta
		if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
			velocity.y = JUMP_VELOCITY
			_jump_buffer_timer = 0.0
			_coyote_timer = 0.0
		if Input.is_action_just_released("jump") and velocity.y < 0.0:
			velocity.y *= JUMP_CUT_MULTIPLIER

		var accel: float = GROUND_ACCEL if is_on_floor() else AIR_ACCEL
		if absf(axis) > 0.01:
			_facing_dir = signf(axis)
			velocity.x = move_toward(velocity.x, axis * MOVE_SPEED, accel * delta)
		else:
			velocity.x = move_toward(velocity.x, 0.0, accel * delta)

	move_and_slide()
	_check_contact_overlap()
	_update_visuals(axis)


func _tick_timers(delta: float) -> void:
	_coyote_timer = maxf(0.0, _coyote_timer - delta)
	_jump_buffer_timer = maxf(0.0, _jump_buffer_timer - delta)
	_dash_buffer_timer = maxf(0.0, _dash_buffer_timer - delta)
	_melee_buffer_timer = maxf(0.0, _melee_buffer_timer - delta)
	_ki_buffer_timer = maxf(0.0, _ki_buffer_timer - delta)
	_dash_cooldown = maxf(0.0, _dash_cooldown - delta)
	_melee_cooldown = maxf(0.0, _melee_cooldown - delta)
	_invuln_timer = maxf(0.0, _invuln_timer - delta)
	if _hurtbox_grace_timer > 0.0:
		_hurtbox_grace_timer -= delta
		if _hurtbox_grace_timer <= 0.0 and not _is_dashing:
			_restore_hurtbox_layers()
	if _melee_timer > 0.0:
		_melee_timer -= delta
		if _melee_timer <= 0.0:
			_set_melee_active(false)
	if _ki_anim_timer > 0.0:
		_ki_anim_timer = maxf(0.0, _ki_anim_timer - delta)
	if _drop_timer > 0.0:
		_drop_timer -= delta
		if _drop_timer <= 0.0:
			set_collision_mask_value(2, true)


func _handle_actions() -> void:
	if _dash_buffer_timer > 0.0 and _dash_cooldown <= 0.0 and (is_on_floor() or _air_dash_available):
		var has_oc: bool = GameState.player_state.has_dash_overclock
		if has_oc or GameState.player_state.consume_ki(DASH_KI_COST):
			_dash_buffer_timer = 0.0
			_melee_timer = 0.0
			_set_melee_active(false)
			if not is_on_floor():
				_air_dash_available = false
			_start_dash()
			return
		_dash_buffer_timer = 0.0
	if _melee_buffer_timer > 0.0 and _melee_cooldown <= 0.0:
		_melee_buffer_timer = 0.0
		_start_melee()
	elif _ki_buffer_timer > 0.0:
		_ki_buffer_timer = 0.0
		_fire_ki_bolt()


func _start_dash() -> void:
	var has_oc: bool = GameState.player_state.has_dash_overclock
	_is_dashing = true
	_dash_start_pos = global_position
	_dash_timer = DASH_DURATION
	_dash_afterimage_timer = DASH_AFTERIMAGE_INTERVAL
	_dash_afterimage_index = 0
	_dash_cooldown = DASH_COOLDOWN * (0.75 if has_oc else 1.0)
	_hurtbox_grace_timer = 0.0
	set_collision_mask_value(5, false)
	_hurtbox.set_deferred("collision_layer", 0)
	_hurtbox.set_deferred("collision_mask", 0)
	AudioManager.play_sfx(&"sfx_dash_exec")
	_emit_dash_afterimage()
	FxHelper.spawn_burst(get_parent(), global_position, Color(0.96, 0.72, 0.18, 1.0) if has_oc else Color(0.0, 0.898, 1.0, 1.0), 14 if has_oc else 8)
	EventBus.player_dashed.emit()
	EventBus.dash_cooldown_started.emit(self, _dash_cooldown, has_oc)


func _end_dash(axis: float = 0.0) -> void:
	_is_dashing = false
	velocity.x = axis * MOVE_SPEED if absf(axis) > 0.01 else 0.0
	set_collision_mask_value(5, true)
	_hurtbox_grace_timer = 0.06
	_set_hurtbox_enabled(true)


func _restore_hurtbox_layers() -> void:
	_hurtbox.set_deferred("collision_layer", 256)
	_hurtbox.set_deferred("collision_mask", 128)


func _start_melee() -> void:
	_melee_timer = MELEE_DURATION
	_melee_cooldown = MELEE_COOLDOWN
	_melee_hit_ids.clear()
	_melee_hitbox.position = Vector2(_facing_dir * MELEE_REACH, 0.0)
	_melee_hitbox.rotation = 0.0 if _facing_dir > 0.0 else PI
	_set_melee_active(true)
	AudioManager.play_sfx(&"sfx_melee_slash")


func _set_melee_active(active: bool) -> void:
	_melee_hitbox.set_deferred("monitoring", active)
	_melee_shape.set_deferred("disabled", not active)
	_slash_arc.visible = active


func _fire_ki_bolt() -> void:
	if not GameState.player_state.consume_ki(KI_SHOT_COST):
		return
	var bolt: Area2D = KI_BOLT_SCENE.instantiate() as Area2D
	if bolt == null:
		return
	get_parent().add_child(bolt)
	var dir: Vector2 = Vector2(_facing_dir, 0.0)
	bolt.global_position = global_position + dir * 12.0
	if bolt.has_method("setup"):
		bolt.call("setup", dir)
	_ki_anim_timer = 0.22
	AudioManager.play_sfx(&"sfx_ki_shot")


func _on_melee_area_entered(area: Area2D) -> void:
	var target: Node = area.get_parent()
	if target == null or not target.has_method("take_damage"):
		return
	var id: int = target.get_instance_id()
	if _melee_hit_ids.has(id):
		return
	_melee_hit_ids[id] = true
	target.call("take_damage", MELEE_DAMAGE, Vector2(_facing_dir, 0.0))
	GameState.player_state.restore_ki(MELEE_KI_GAIN)
	EventBus.camera_shake_requested.emit(2.5, 0.12)
	GameState.trigger_hitstop(0.035, 0.08)


func _check_contact_overlap() -> void:
	if _is_dashing or _invuln_timer > 0.0 or GameState.player_state.hp <= 0:
		return
	if not _hurtbox.monitoring:
		return
	var areas: Array[Area2D] = _hurtbox.get_overlapping_areas()
	for area: Area2D in areas:
		if is_instance_valid(area):
			_on_hurtbox_area_entered(area)
			return


func _on_hurtbox_area_entered(area: Area2D) -> void:
	if _is_dashing or _invuln_timer > 0.0 or GameState.player_state.hp <= 0:
		return
	var dmg: int = 15
	if area.has_method("get_contact_damage"):
		dmg = int(area.call("get_contact_damage"))
	elif area.get_parent() != null and area.get_parent().has_method("get_contact_damage"):
		dmg = int(area.get_parent().call("get_contact_damage"))

	var profile: Dictionary = GameState.get_difficulty_profile()
	var scaled_dmg: int = maxi(1, int(round(float(dmg) * float(profile.get("damage_taken_mult", 1.0)))))
	GameState.player_state.apply_damage(scaled_dmg)
	FxHelper.trigger_hit_flash(_sprite, HURT_FLASH_COLOR, 0.12)
	EventBus.drone_expression_changed.emit("glitch", 0.55)
	AudioManager.play_sfx(&"sfx_player_hurt")
	EventBus.camera_shake_requested.emit(4.0, 0.18)
	GameState.trigger_hitstop(0.045, 0.08)
	if GameState.player_state.hp <= 0:
		if handle_death_externally:
			EventBus.player_died.emit()
		else:
			GameState.player_state.reset_vitals()
			SceneRouter.reload_current_scene()
		return
	_invuln_timer = HURT_INVULN_DURATION * float(profile.get("iframes_mult", 1.0))
	var push_dir: float = -1.0 if area.global_position.x > global_position.x else 1.0
	velocity = Vector2(push_dir * 120.0, -110.0)


func _on_interaction_entered(area: Area2D) -> void:
	if area.has_method("interact") and not _interactables.has(area):
		_interactables.append(area)


func _on_interaction_exited(area: Area2D) -> void:
	_interactables.erase(area)


func _get_closest_interactable() -> Area2D:
	var closest: Area2D = null
	var best_dist_sq: float = INF
	for i: int in range(_interactables.size() - 1, -1, -1):
		var c: Area2D = _interactables[i]
		if not is_instance_valid(c):
			_interactables.remove_at(i)
			continue
		var d: float = global_position.distance_squared_to(c.global_position)
		if d < best_dist_sq:
			best_dist_sq = d
			closest = c
	return closest


func _set_hurtbox_enabled(enabled: bool) -> void:
	_hurtbox.set_deferred("monitoring", enabled)
	_hurtbox.set_deferred("monitorable", enabled)
	_hurtbox_shape.set_deferred("disabled", not enabled)


func _update_visuals(axis: float) -> void:
	_sprite.flip_h = _facing_dir < 0.0
	var anim: StringName = &"idle"
	if _is_dashing:
		anim = &"dash"
	elif _melee_timer > 0.0:
		anim = &"melee"
	elif _ki_anim_timer > 0.0:
		anim = &"ki"
	elif not is_on_floor():
		anim = &"jump" if velocity.y < 0.0 else &"fall"
	elif absf(axis) > 0.01:
		anim = &"walk"
	if _sprite.animation != anim:
		_sprite.play(anim)
	if _is_dashing:
		_sprite.modulate = Color(1.0, 0.72, 0.85, 0.75)
	elif _invuln_timer > 0.0:
		_sprite.modulate = Color(1.0, 1.0, 1.0, 0.35 if int(_invuln_timer * 18.0) % 2 == 0 else 1.0)
	else:
		_sprite.modulate = Color.WHITE


func _emit_dash_afterimage() -> void:
	var has_oc: bool = GameState.player_state.has_dash_overclock
	var tint: Color = DASH_TINT_NORMAL
	if has_oc:
		tint = DASH_TINT_OC_A if (_dash_afterimage_index % 2 == 0) else DASH_TINT_OC_B
	_dash_afterimage_index += 1
	FxHelper.spawn_dash_afterimage(_sprite, tint, 0.22)
