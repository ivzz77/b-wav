@abstract class_name CharacterSkillState
extends Resource

@export_storage var last_attack := -1000

## Return an independent copy of specific character skill state
@abstract func snapshot() -> CharacterSkillState
@abstract func hash_fields() -> Array

func process_input(actions: int, _t: int, _position: Vector2, _target: Vector2) -> int:
	return actions

func movement_multiplier(_t: int, _actions: int) -> float:
	return 1.0

func is_invulnerable(_t: int) -> bool:
	return false

func advance(_t: int, _position: Vector2, _displacement: Vector2, _base_speed: float) -> void:
	pass

func try_hit_target(_target_id: int, _position: Vector2, _radius: float, _t: int) -> int:
	return -1

func try_hit_owner(_owner_id: int, _position: Vector2, _radius: float, _t: int) -> int:
	return -1
