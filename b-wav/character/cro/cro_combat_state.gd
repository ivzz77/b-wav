class_name CroCombatState
extends CharacterSkillState

const WING_BUTTONS := AttackDatabase.PlayerButton.PRIMARY | AttackDatabase.PlayerButton.SECONDARY

@export_storage var held_wings := 0

func process_input(actions: int, _t: int, _position: Vector2, _target: Vector2) -> int:
	var wings := actions & WING_BUTTONS
	var pressed := wings & ~held_wings
	held_wings = wings
	return (actions & ~WING_BUTTONS) | pressed

func snapshot() -> CharacterSkillState:
	return duplicate()

func hash_fields() -> Array:
	return [held_wings, last_attack]
