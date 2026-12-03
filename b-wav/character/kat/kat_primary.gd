class_name KatPrimary

const UNRATED_POWER := -1
const DEFAULT_POWER := 2
const POWER_LEVELS := 5
const COOLDOWN_TICKS := 5 * World.TPS
const LIFETIME_TICKS := 4 * World.TPS
const FORWARD_SPEEDS := [480.0, 545.0, 650.0]

static func resolve_power(power: int) -> int:
	return DEFAULT_POWER if power == UNRATED_POWER else clampi(power, 1, POWER_LEVELS)

static func build_pattern(power: int) -> PatternData.PatternInstance:
	var pattern := PatternData.PatternInstance.new()
	var kind := BulletData.Kind.CLAW_1 + resolve_power(power) - 1
	for depth in range(FORWARD_SPEEDS.size()):
		for lane in range(-1, 2):
			var origin := Vector2(depth * 24.0, lane * 28.0)
			var velocity := Vector2(FORWARD_SPEEDS[depth], lane * (10.0 + depth * 12.0)) / World.TPS
			var angle := rad_to_deg(velocity.angle())
			pattern.summon(kind, LIFETIME_TICKS, func(age: int) -> Vector3:
				var position := origin + velocity * age
				return Vector3(position.x, position.y, angle))
	return pattern.commit()
