extends CharacterBody2D

const KENNEY_TEX: Texture2D = preload("res://assets/tilesets/kenney_1bit_colored_packed.png")
const ORB_SCENE: PackedScene = preload("res://entities/projectiles/EnemyOrb.tscn")

enum State { IDLE, TELEGRAPH, DEAD }

const GRAVITY: float = 680.0
const DETECT_RANGE: float = 240.0
const TELEGRAPH_TIME: float = 0.50
const FIRE_COOLDOWN: float = 2.15

@export var max_hp: int = 70
@export var contact_damage: int = 16
@export var fragment_reward: int = 10
@export var is_elite: bool = false

@onready var _sprite: Sprite2D = $Sprite2D
@onready var _body_shape: CollisionShape2D = $CollisionShape2D
@onready var _hurtbox: Area2D = $Hurtbox
@onready var _hurtbox_shape: CollisionShape2D = $Hurtbox/CollisionShape2D
@onready var _hitbox: Area2D = $Hitbox
@onready var _hitbox_shape: CollisionShape2D = $Hitbox/CollisionShape2D

var _hp: int = 70
var _base_max_hp: int = 70
var _telegraph_mult: float = 1.0
var _cooldown_mult: float = 1.0
var _state: State = State.IDLE
var _timer: float = 0.0
var _cooldown: float = 1.0
var _flash_timer: float = 0.0
var _base_tint: Color = Color(0.901961, 0.223529, 0.337255, 1.0)


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED
	var atlas: AtlasTexture = AtlasTexture.new()
	atlas.atlas = KENNEY_TEX
	atlas.region = Rect2(13 * 16, 12 * 16, 16, 16)
	_sprite.texture = atlas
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
	contact_damage = 20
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
	velocity.x = 0.0
	velocity.y += GRAVITY * delta
	move_and_slide()

	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		if _flash_timer <= 0.0 and _state == State.IDLE:
			_sprite.modulate = _base_tint

	_cooldown = maxf(0.0, _cooldown - delta)
	var p: Node2D = _find_player()

	match _state:
		State.IDLE:
			if p != null and _cooldown <= 0.0 and global_position.distance_to(p.global_position) <= DETECT_RANGE:
				_state = State.TELEGRAPH
				_timer = TELEGRAPH_TIME * _telegraph_mult
		State.TELEGRAPH:
			_timer -= delta
			_sprite.modulate = Color(2.5, 0.55, 0.85, 1.0) if int(_timer * 18.0) % 2 == 0 else _base_tint
			if _timer <= 0.0:
				_fire_pattern(p)
				_sprite.modulate = _base_tint
				_cooldown = FIRE_COOLDOWN * _cooldown_mult
				_state = State.IDLE


func _fire_pattern(player: Node2D) -> void:
	var dir_x: float = -1.0
	if player != null and player.global_position.x > global_position.x:
		dir_x = 1.0
	var base_dir: Vector2 = Vector2(dir_x, 0.0)
	var angles: Array[float] = []
	if GameState.difficulty_id == "cuphead":
		angles.assign([-0.18, 0.0, 0.18])
	elif GameState.difficulty_id == "normal":
		angles.assign([-0.14, 0.14])
	else:
		angles.assign([0.0])
	for ang: float in angles:
		var orb: Area2D = ORB_SCENE.instantiate() as Area2D
		if orb == null:
			continue
		get_parent().add_child(orb)
		var shot_dir: Vector2 = base_dir.rotated(ang)
		orb.global_position = global_position + shot_dir * 10.0
		if orb.has_method("setup"):
			orb.call("setup", shot_dir, 165.0, 16, Color(1.0, 0.164706, 0.521569, 1.0))
	AudioManager.play_sfx(&"sfx_ki_shot")


func take_damage(amount: int, _hit_dir: Vector2) -> void:
	if _state == State.DEAD:
		return
	_hp = maxi(0, _hp - amount)
	_flash_timer = 0.10
	FxHelper.trigger_hit_flash(_sprite)
	AudioManager.play_sfx(&"sfx_hit_enemy")
	FxHelper.spawn_burst(get_parent(), global_position, Color(0.902, 0.224, 0.337, 1.0), 8)
	EventBus.camera_shake_requested.emit(2.0, 0.10)
	if _hp <= 0:
		_die()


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
	EventBus.camera_shake_requested.emit(3.5, 0.16)
	FxHelper.spawn_burst(get_parent(), global_position, Color(1.0, 0.165, 0.522, 1.0), 14)
	EventBus.enemy_defeated.emit(global_position)
	queue_free()


func _find_player() -> Node2D:
	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	return (players[0] as Node2D) if not players.is_empty() else null
