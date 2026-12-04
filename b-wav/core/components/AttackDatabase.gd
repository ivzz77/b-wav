class_name AttackDatabase

## Stores every character's attacks, and which of their timers each one uses.
## Characters have 6 timers. Each attack has a bitmask of the timers it needs.
## Also, attacks sharing a timer share a cooldown, so keep an eye on how many slots
## each character uses.
## magical

enum PlayerType { KAT, CRO }
enum PlayerButton {
	ATTACK = 2, SPECIAL = 4, BRUSH = 8, SECONDARY = 16, PRIMARY = 32,
	BEAM = SECONDARY, CLAW = PRIMARY,
}

const TIMER_COUNT = 6
const TICKS_PER_UNIT = 4
const MAX_UNITS = 255

class Attack:
	var timers: int
	var cooldown: int
	var button: int
	var callback: Callable

	func _init(_timers: int, _cooldown: int, _button: int, _callback: Callable) -> void:
		timers = _timers
		cooldown = _cooldown
		button = _button
		callback = _callback

static var _attacks: Dictionary[int, Array] = {}

static func create_skill_state(type: int) -> CharacterSkillState:
	if type == PlayerType.KAT:
		return KatCombatState.new()
	if type == PlayerType.CRO:
		return CroCombatState.new()
	return null

## Registers an attack for [param type].
## [param timers] is the bitmask of timers it needs free and then locks,
## [param cooldown] is in ticks (rounded up to a multiple of 4, at most 1020), and
## [param callback] is [code]func(world: World, player: int)[/code], which does the actual attack callback :3
static func register_attack(type: PlayerType, timers: int, cooldown: int, callback: Callable, button: PlayerButton = PlayerButton.ATTACK) -> void:
	assert(timers > 0 and timers < (1 << TIMER_COUNT), "register_attack(): timers must be a mask of the 6 timers")
	if not _attacks.has(type): _attacks[type] = []
	_attacks[type].append(Attack.new(timers, cooldown, button, callback))

## Every attack [param type] has on [param button]
static func get_attacks(type: int, button: int) -> Array:
	return _attacks.get(type, []).filter(func(attack): return attack.button == button)

static func clear() -> void:
	_attacks.clear()

## Fires the first ready attack [param player] has on [param button]
static func try_attack(world: World, player: int, button: int, blocked: int = 0) -> int:
	for attack in get_attacks(world.get_character_kind(player), button):
		# kek so we got blocked
		if (attack.timers & blocked) != 0: continue
		if not _timers_free(world, player, attack.timers): continue

		# we'll set your timers
		var units = clampi(ceili(attack.cooldown / float(TICKS_PER_UNIT)), 1, MAX_UNITS)
		for i in range(TIMER_COUNT):
			if ((attack.timers >> i) & 1) == 1: world.set_character_timer(player, i, units)

		# and do callback
		attack.callback.call(world, player)
		return attack.timers

	return 0

# Are all the timers in [param timers] at 0?
static func _timers_free(world: World, player: int, timers: int) -> bool:
	for i in range(TIMER_COUNT):
		if ((timers >> i) & 1) == 1 and not world.get_character_available(player, i): return false
	return true
