class_name PlayerState
extends Resource

@export var max_hp: int = 100
@export var hp: int = 100
@export var max_ki: float = 100.0
@export var ki: float = 100.0
@export var fragments: int = 0
@export var has_dash_exec: bool = true
@export var has_dash_overclock: bool = false
@export var dragon_balls: Array[int] = []


func apply_damage(amount: int) -> void:
	if amount <= 0:
		return
	hp = clampi(hp - amount, 0, max_hp)
	EventBus.player_hp_changed.emit(hp, max_hp)


func heal(amount: int) -> void:
	if amount <= 0:
		return
	hp = clampi(hp + amount, 0, max_hp)
	EventBus.player_hp_changed.emit(hp, max_hp)


func consume_ki(amount: float) -> bool:
	if amount <= 0.0:
		return true
	if ki < amount:
		return false
	ki = clampf(ki - amount, 0.0, max_ki)
	EventBus.player_ki_changed.emit(ki, max_ki)
	return true


func restore_ki(amount: float) -> void:
	if amount <= 0.0 or ki >= max_ki:
		return
	var next_ki: float = clampf(ki + amount, 0.0, max_ki)
	if not is_equal_approx(next_ki, ki):
		ki = next_ki
		EventBus.player_ki_changed.emit(ki, max_ki)


func add_fragments(amount: int) -> void:
	if amount <= 0:
		return
	fragments += amount
	EventBus.player_fragments_changed.emit(fragments)


func unlock_dash_exec() -> void:
	has_dash_exec = true


func unlock_dash_overclock() -> void:
	has_dash_overclock = true


func add_dragon_ball(ball_id: int) -> void:
	if not dragon_balls.has(ball_id):
		dragon_balls.append(ball_id)


func reset_vitals() -> void:
	hp = max_hp
	ki = max_ki
	EventBus.player_hp_changed.emit(hp, max_hp)
	EventBus.player_ki_changed.emit(ki, max_ki)


func to_dict() -> Dictionary:
	return {
		"max_hp": max_hp,
		"hp": hp,
		"max_ki": max_ki,
		"ki": ki,
		"fragments": fragments,
		"has_dash_exec": true,
		"has_dash_overclock": has_dash_overclock,
		"dragon_balls": dragon_balls.duplicate()
	}


func from_dict(data: Dictionary) -> void:
	max_hp = int(data.get("max_hp", max_hp))
	hp = clampi(int(data.get("hp", data.get("current_hp", hp))), 0, max_hp)
	max_ki = float(data.get("max_ki", max_ki))
	ki = clampf(float(data.get("ki", data.get("current_ki", ki))), 0.0, max_ki)
	fragments = int(data.get("fragments", fragments))
	has_dash_exec = true
	var skills_variant: Variant = data.get("unlocked_skills", [])
	if data.has("has_dash_overclock"):
		has_dash_overclock = bool(data.get("has_dash_overclock", false))
	else:
		has_dash_overclock = skills_variant is Array and (skills_variant as Array).has("overclock.sys")
	dragon_balls.clear()
	var balls_variant: Variant = data.get("dragon_balls", [])
	if balls_variant is Array:
		for ball_item: Variant in balls_variant as Array:
			var ball_id: int = int(ball_item)
			if not dragon_balls.has(ball_id):
				dragon_balls.append(ball_id)
	EventBus.player_hp_changed.emit(hp, max_hp)
	EventBus.player_ki_changed.emit(ki, max_ki)
	EventBus.player_fragments_changed.emit(fragments)
