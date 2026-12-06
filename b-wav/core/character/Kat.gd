class_name Kat
extends Character

## Kat has her claw ring on ATTACK, and the heart waves on her special !!
## magical

## claw!!
class Claw extends Spawner:
	func pattern(age: int) -> void:
		if age != 0: return
		for i in range(12): spawn_polar(i * 30.0, 10.0, Kind.SMALL, 30.0)

## aimed attack technology ...
class Hearts extends Spawner:
	func _init(by: Character, facing: float) -> void:
		super(by, facing)
		length = 31

	func pattern(age: int) -> void:
		if age == 30:
			var target = World.characters[1 - player].get_position()
			angle = rad_to_deg((target - origin).angle())
		elif age != 0:
			return
		for i in range(10): spawn_polar(i * 36.0, 13.0, Kind.HEART, 20.0)

# woah
func act(t: int) -> void:
	if (actions & Action.ATTACK) != 0 and is_ready(0):
		set_cooldown(0, 24)
		World.spawn(Claw.new(self, aim()))
		CharacterRenderer.play(player, "attack")
		last_attack = t

	if (actions & Action.SPECIAL) != 0 and is_ready(1):
		set_cooldown(1, 240)
		World.spawn(Hearts.new(self, aim()))
		CharacterRenderer.play(player, "attack")
		last_attack = t
