extends CharacterBody2D

const IDLE_SHEET: Texture2D = preload("res://assets/sprites/greybox/san_default/idle.png")
const WALK_SHEET: Texture2D = preload("res://assets/sprites/greybox/san_default/walk.png")
const KI_BOLT_SCENE: PackedScene = preload("res://entities/projectiles/KiBolt.tscn")

const FRAME_SIZE: Vector2i = Vector2i(32, 32)
const MOVE_SPEED: float = 96.0
const ACCELERATION: float = 820.0
const FRICTION: float = 920.0
const DASH_SPEED: float = 460.0
const DASH_DURATION: float = 0.12
const DASH_MAX_DISTANCE: float = 55.2
const DASH_COOLDOWN: float = 0.45
const DASH_KI_COST: float = 10.0
const INPUT_BUFFER_TIME: float = 0.14

const MELEE_DAMAGE: int = 25
const MELEE_KI_GAIN: float = 10.0
const MELEE_DURATION: float = 0.12
const MELEE_COOLDOWN: float = 0.30
const MELEE_REACH: float = 14.0
const KI_SHOT_COST: float = 15.0
const KI_REGEN_PER_SEC: float = 6.0

const HURT_INVULN_DURATION: float = 0.8
const HURT_KNOCKBACK_DURATION: float = 0.14
const HURT_KNOCKBACK_SPEED: float = 140.0

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var _hurtbox: Area2D = $Hurtbox
@onready var _hurtbox_shape: CollisionShape2D = $Hurtbox/CollisionShape2D
@onready var _melee_hitbox: Area2D = $MeleeHitbox
@onready var _melee_shape: CollisionShape2D = $MeleeHitbox/CollisionShape2D
@onready var _slash_arc: Polygon2D = $MeleeHitbox/SlashArc
@onready var _interaction_zone: Area2D = $InteractionZone
@onready var _interact_prompt: Label = $InteractPrompt

var _spawn_position: Vector2 = Vector2.ZERO
var _last_safe_position: Vector2 = Vector2.ZERO
var _facing: Vector2 = Vector2.DOWN
var _is_dashing: bool = false
var _dash_timer: float = 0.0
var _dash_start_pos: Vector2 = Vector2.ZERO
var _dash_cooldown: float = 0.0
var _dash_buffer_timer: float = 0.0
var _melee_buffer_timer: float = 0.0
var _ki_buffer_timer: float = 0.0
var _dash_direction: Vector2 = Vector2.DOWN
var _melee_timer: float = 0.0
var _melee_cooldown: float = 0.0
var _melee_hit_ids: Dictionary = {}
var _invuln_timer: float = 0.0
var _hurtbox_grace_timer: float = 0.0
var _knockback_timer: float = 0.0
var _knockback_velocity: Vector2 = Vector2.ZERO
var _interactables: Array[Area2D] = []


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	add_to_group("player")
	set_collision_mask_value(1, true)
	set_collision_mask_value(3, true)
	_spawn_position = global_position
	_last_safe_position = global_position
	_sprite.sprite_frames = _build_sprite_frames()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_melee_hitbox.area_entered.connect(_on_melee_area_entered)
	_hurtbox.area_entered.connect(_on_hurtbox_area_entered)
	_interaction_zone.area_entered.connect(_on_interaction_entered)
	_interaction_zone.area_exited.connect(_on_interaction_exited)
	_set_melee_active(false)
	_interact_prompt.visible = false
	_update_animation(Vector2.ZERO)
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


func _input(event: InputEvent) -> void:
	if GameState.is_gameplay_blocked():
		return
	if event.is_action_pressed("dash"):
		_dash_buffer_timer = INPUT_BUFFER_TIME
	elif not GameState.is_build_mode:
		if event.is_action_pressed("attack_melee"):
			_melee_buffer_timer = INPUT_BUFFER_TIME
		elif event.is_action_pressed("attack_ki"):
			_ki_buffer_timer = INPUT_BUFFER_TIME


func set_spawn_position(pos: Vector2) -> void:
	_spawn_position = pos


func _physics_process(delta: float) -> void:
	_tick_timers(delta)
	var ki_mult: float = float(GameState.get_difficulty_profile().get("ki_regen_mult", 1.0))
	GameState.player_state.restore_ki(KI_REGEN_PER_SEC * ki_mult * delta)

	if GameState.is_gameplay_blocked():
		velocity = Vector2.ZERO
		_set_hd_prompt_visible(false)
		_update_animation(Vector2.ZERO)
		return

	var closest: Area2D = _get_closest_interactable()
	_set_hd_prompt_visible(closest != null)

	var input_vec: Vector2 = _get_move_input()
	if _knockback_timer > 0.0:
		velocity = _knockback_velocity
		_knockback_velocity = _knockback_velocity.move_toward(Vector2.ZERO, FRICTION * delta)
	elif _is_dashing:
		_dash_timer -= delta
		velocity = _dash_direction * DASH_SPEED
		if _dash_timer <= 0.0 or global_position.distance_to(_dash_start_pos) >= DASH_MAX_DISTANCE:
			_end_dash(input_vec)
	else:
		if Input.is_action_just_pressed("interact") and closest != null:
			closest.call("interact", self)
		else:
			_handle_actions(input_vec)
		if input_vec != Vector2.ZERO:
			_facing = input_vec.normalized()
			velocity = velocity.move_toward(input_vec * MOVE_SPEED, ACCELERATION * delta)
		else:
			velocity = velocity.move_toward(Vector2.ZERO, FRICTION * delta)

	move_and_slide()
	_check_contact_overlap()
	_update_animation(input_vec)
	_update_visual_feedback()


func _tick_timers(delta: float) -> void:
	_dash_cooldown = maxf(0.0, _dash_cooldown - delta)
	_dash_buffer_timer = maxf(0.0, _dash_buffer_timer - delta)
	_melee_buffer_timer = maxf(0.0, _melee_buffer_timer - delta)
	_ki_buffer_timer = maxf(0.0, _ki_buffer_timer - delta)
	_melee_cooldown = maxf(0.0, _melee_cooldown - delta)
	if _melee_timer > 0.0:
		_melee_timer -= delta
		if _melee_timer <= 0.0:
			_set_melee_active(false)
	_invuln_timer = maxf(0.0, _invuln_timer - delta)
	if _hurtbox_grace_timer > 0.0:
		_hurtbox_grace_timer -= delta
		if _hurtbox_grace_timer <= 0.0 and not _is_dashing:
			_restore_hurtbox_layers()
	_knockback_timer = maxf(0.0, _knockback_timer - delta)


func _handle_actions(input_vec: Vector2) -> void:
	if _dash_buffer_timer > 0.0 and _dash_cooldown <= 0.0:
		var has_oc: bool = GameState.player_state.has_dash_overclock
		if has_oc or GameState.player_state.consume_ki(DASH_KI_COST):
			_dash_buffer_timer = 0.0
			_melee_timer = 0.0
			_set_melee_active(false)
			_start_dash(input_vec)
			return
		_dash_buffer_timer = 0.0
	if GameState.is_build_mode:
		return
	if _melee_buffer_timer > 0.0 and _melee_cooldown <= 0.0:
		_melee_buffer_timer = 0.0
		_start_melee()
	elif _ki_buffer_timer > 0.0:
		_ki_buffer_timer = 0.0
		_fire_ki_bolt()


func _get_move_input() -> Vector2:
	var vec: Vector2 = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	return vec.normalized() if vec.length_squared() > 1.0 else vec


func _start_dash(input_vec: Vector2) -> void:
	var has_oc: bool = GameState.player_state.has_dash_overclock
	_is_dashing = true
	_dash_start_pos = global_position
	_dash_timer = DASH_DURATION
	_dash_cooldown = DASH_COOLDOWN * (0.75 if has_oc else 1.0)
	_last_safe_position = global_position
	_dash_direction = (input_vec if input_vec != Vector2.ZERO else _facing).normalized()
	_facing = _dash_direction
	_hurtbox_grace_timer = 0.0
	set_collision_mask_value(3, false)
	set_collision_mask_value(5, false)
	_hurtbox.set_deferred("collision_layer", 0)
	_hurtbox.set_deferred("collision_mask", 0)
	AudioManager.play_sfx(&"sfx_dash_exec")
	FxHelper.spawn_burst(get_parent(), global_position, Color(0.96, 0.72, 0.18, 1.0) if has_oc else Color(0.0, 0.898, 1.0, 1.0), 14 if has_oc else 8)
	EventBus.player_dashed.emit()
	EventBus.dash_cooldown_started.emit(self, _dash_cooldown, has_oc)


func _end_dash(input_vec: Vector2 = Vector2.ZERO) -> void:
	_is_dashing = false
	velocity = input_vec * MOVE_SPEED if input_vec != Vector2.ZERO else Vector2.ZERO
	set_collision_mask_value(3, true)
	set_collision_mask_value(5, true)
	_hurtbox_grace_timer = 0.06
	_set_hurtbox_enabled(true)
	if _is_over_gap(global_position):
		var safe_tween: Tween = create_tween()
		safe_tween.tween_property(self, "global_position", _last_safe_position, 0.10)


func _restore_hurtbox_layers() -> void:
	_hurtbox.set_deferred("collision_layer", 256)
	_hurtbox.set_deferred("collision_mask", 128)


func _is_over_gap(world_pos: Vector2) -> bool:
	for node: Node in get_tree().get_nodes_in_group("gap_layer"):
		var gap_layer: TileMapLayer = node as TileMapLayer
		if gap_layer == null:
			continue
		var cell: Vector2i = gap_layer.local_to_map(gap_layer.to_local(world_pos))
		if gap_layer.get_cell_source_id(cell) != -1:
			return true
	return false


func _start_melee() -> void:
	_melee_timer = MELEE_DURATION
	_melee_cooldown = MELEE_COOLDOWN
	_melee_hit_ids.clear()
	_melee_hitbox.position = _facing * MELEE_REACH
	_melee_hitbox.rotation = _facing.angle()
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
	bolt.global_position = global_position + _facing * 10.0
	if bolt.has_method("setup"):
		bolt.call("setup", _facing)
	AudioManager.play_sfx(&"sfx_ki_shot")


func _on_melee_area_entered(area: Area2D) -> void:
	var target: Node = area.get_parent()
	if target == null or not target.has_method("take_damage"):
		return
	var id: int = target.get_instance_id()
	if _melee_hit_ids.has(id):
		return
	_melee_hit_ids[id] = true
	target.call("take_damage", MELEE_DAMAGE, _facing)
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
	var attacker: Node = area.get_parent()
	var dmg: int = int(attacker.call("get_contact_damage")) if (attacker != null and attacker.has_method("get_contact_damage")) else 15
	var profile: Dictionary = GameState.get_difficulty_profile()
	var scaled_dmg: int = maxi(1, int(round(float(dmg) * float(profile.get("damage_taken_mult", 1.0)))))
	var invuln_dur: float = HURT_INVULN_DURATION * float(profile.get("iframes_mult", 1.0))
	GameState.player_state.apply_damage(scaled_dmg)
	EventBus.drone_expression_changed.emit("glitch", 0.55)
	AudioManager.play_sfx(&"sfx_player_hurt")
	EventBus.camera_shake_requested.emit(4.0, 0.18)
	GameState.trigger_hitstop(0.045, 0.08)

	if GameState.player_state.hp <= 0:
		GameState.player_state.reset_vitals()
		global_position = _spawn_position
		velocity = Vector2.ZERO
		_invuln_timer = invuln_dur
		return

	var knock_dir: Vector2 = (global_position - area.global_position).normalized()
	_knockback_velocity = (knock_dir if knock_dir != Vector2.ZERO else -_facing) * HURT_KNOCKBACK_SPEED
	_knockback_timer = HURT_KNOCKBACK_DURATION
	_invuln_timer = invuln_dur


func _on_interaction_entered(area: Area2D) -> void:
	if area.has_method("interact") and not _interactables.has(area):
		_interactables.append(area)


func _on_interaction_exited(area: Area2D) -> void:
	_interactables.erase(area)


func _get_closest_interactable() -> Area2D:
	var closest: Area2D = null
	var best_dist_sq: float = INF
	for i: int in range(_interactables.size() - 1, -1, -1):
		var candidate: Area2D = _interactables[i]
		if not is_instance_valid(candidate):
			_interactables.remove_at(i)
			continue
		var dist_sq: float = global_position.distance_squared_to(candidate.global_position)
		if dist_sq < best_dist_sq:
			best_dist_sq = dist_sq
			closest = candidate
	return closest


func _set_hurtbox_enabled(enabled: bool) -> void:
	_hurtbox.set_deferred("monitoring", enabled)
	_hurtbox.set_deferred("monitorable", enabled)
	_hurtbox_shape.set_deferred("disabled", not enabled)


func _update_visual_feedback() -> void:
	if _is_dashing:
		_sprite.modulate = Color(1.0, 0.72, 0.85, 0.75)
	elif _invuln_timer > 0.0:
		_sprite.modulate = Color(1.0, 1.0, 1.0, 0.35 if int(_invuln_timer * 18.0) % 2 == 0 else 1.0)
	else:
		_sprite.modulate = Color.WHITE


func _update_animation(input_vec: Vector2) -> void:
	var prefix: StringName = &"walk_" if (input_vec != Vector2.ZERO or _is_dashing) else &"idle_"
	var dir_suffix: StringName = &"down"
	if absf(_facing.x) > absf(_facing.y):
		dir_suffix = &"right"
		_sprite.flip_h = _facing.x < 0.0
	else:
		dir_suffix = &"up" if _facing.y < 0.0 else &"down"
		_sprite.flip_h = false
	var anim_name: StringName = StringName(String(prefix) + String(dir_suffix))
	if _sprite.animation != anim_name:
		_sprite.play(anim_name)


func _build_sprite_frames() -> SpriteFrames:
	var frames: SpriteFrames = SpriteFrames.new()
	if frames.has_animation(&"default"):
		frames.remove_animation(&"default")
	_add_sheet_row(frames, &"idle_down", IDLE_SHEET, 0, 2, 4.0)
	_add_sheet_row(frames, &"idle_right", IDLE_SHEET, 1, 2, 4.0)
	_add_sheet_row(frames, &"idle_up", IDLE_SHEET, 2, 2, 4.0)
	_add_sheet_row(frames, &"walk_down", WALK_SHEET, 0, 4, 8.0)
	_add_sheet_row(frames, &"walk_right", WALK_SHEET, 1, 4, 8.0)
	_add_sheet_row(frames, &"walk_up", WALK_SHEET, 2, 4, 8.0)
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
