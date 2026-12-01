class_name KatPrimary
extends SimpleAbility

const DEFAULT_POWER := 2
const BULLET_LIFETIME : float = 4.0
const CLAW_FORWARD_SPEEDS : Array[float] = [480.0, 545.0, 650.0]
const CLAW_KINDS : Array[BulletKind.BulletKind] = [
	BulletKind.BulletKind.CLAW_1,
	BulletKind.BulletKind.CLAW_2,
	BulletKind.BulletKind.CLAW_3,
	BulletKind.BulletKind.CLAW_4,
	BulletKind.BulletKind.CLAW_5,
]


func act(_delta_us: int, power: int = GameLogic.UNRATED_POWER) -> void:
	var level := resolve_power(power)
	var sprite: int = C.Kat.claw.btypes[level].sprite
	var target := _game.player_2 if parent == _game.player_1 else _game.player_1
	var origin := Vector2(parent.pos) / Entity.UNITS_PER_PIXEL
	var angle := Vector2(target.pos - parent.pos).angle()
	var cast := build_pattern(level).duplicate(0.0, origin, angle)
	for shot in cast.query_bullets(0.0):
		var trajectory := shot.position
		var position := Vector2i((Vector2(trajectory.x, trajectory.y) * Entity.UNITS_PER_PIXEL).round())
		var velocity := Vector2(trajectory.z, trajectory.w)
		var speed := roundi(velocity.length() * Entity.UNITS_PER_PIXEL / _game.tick_rate_hz)
		var lifetime := roundi((shot.end - shot.start) * _game.tick_rate_hz)
		var bullet := BulletType.new(speed, 0, sprite, lifetime)
		bullet.power_level = level
		_physics.spawn_bullet(bullet, Vector3i(position.x, position.y, roundi(rad_to_deg(velocity.angle()))))


static func resolve_power(power: int) -> int:
	return DEFAULT_POWER if power == GameLogic.UNRATED_POWER else clampi(power, 1, CLAW_KINDS.size())


static func build_pattern(power: int = DEFAULT_POWER) -> BulletCommandPool:
	var kind := CLAW_KINDS[resolve_power(power) - 1]
	var pattern := BulletCommandPool.new()
	for depth in range(CLAW_FORWARD_SPEEDS.size()):
		for lane_index in range(3):
			var lane := float(lane_index - 1)
			var origin := Vector2(float(depth) * 24.0, lane * 28.0)
			var velocity := Vector2(
				CLAW_FORWARD_SPEEDS[depth],
				lane * (10.0 + float(depth) * 12.0)
			)
			pattern.summon(kind, BULLET_LIFETIME, Piecewise.pv(origin, velocity))

	return pattern.commit()
