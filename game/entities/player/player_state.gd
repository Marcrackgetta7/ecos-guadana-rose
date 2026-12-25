class_name PlayerState
extends Resource

@export var max_hp: int = 100
@export var hp: int = 100
@export var max_ki: float = 100.0
@export var ki: float = 100.0
@export var fragments: int = 0
@export var has_dash_exec: bool = true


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
		"has_dash_exec": has_dash_exec
	}


func from_dict(data: Dictionary) -> void:
	max_hp = int(data.get("max_hp", max_hp))
	hp = clampi(int(data.get("hp", data.get("current_hp", hp))), 0, max_hp)
	max_ki = float(data.get("max_ki", max_ki))
	ki = clampf(float(data.get("ki", data.get("current_ki", ki))), 0.0, max_ki)
	fragments = int(data.get("fragments", fragments))
	has_dash_exec = bool(data.get("has_dash_exec", has_dash_exec))
	EventBus.player_hp_changed.emit(hp, max_hp)
	EventBus.player_ki_changed.emit(ki, max_ki)
	EventBus.player_fragments_changed.emit(fragments)
