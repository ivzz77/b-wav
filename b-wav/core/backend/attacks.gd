class_name Attacks

## This file just describes attacks and stuff lol

## Spawns [param pattern] on the attacker but its rotated to the other bloke
static func spawn_aimed(world: World, player: int, pattern: int) -> void:
	var p = world.get_character_position(player)
	var q = world.get_character_position(1 - player)
	var angle = roundi(rad_to_deg(Vector2(q - p).angle()))
	world.spawn_attack(pattern, player, Vector3i(p.x, p.y, angle))

static func kat_claw(world: World, player: int, power: int = KatPrimary.UNRATED_POWER) -> void:
	var level := KatPrimary.resolve_power(power)
	spawn_aimed(world, player, BulletData.Pattern.KAT_CLAW_1 + level - 1)

static func aimed(pattern: int) -> Callable:
	return func(world: World, player: int) -> void: spawn_aimed(world, player, pattern)

## Fires [param first] now and [param second] [param delay] ticks later
static func with_follow_up(first: int, second: int, delay: int) -> Callable:
	return func(world: World, player: int) -> void:
		spawn_aimed(world, player, first)
		world.create_timer(delay, func(w: World) -> void: spawn_aimed(w, player, second))
