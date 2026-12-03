class_name KatLaser

const FADE_IN := 0.7
const FADE_OUT := 0.1
const IMPACT_FADE_OUT := 0.3
const TURN_ACCELERATION := deg_to_rad(390.0)
const MAX_TURN_SPEED := deg_to_rad(135.0)
const COAST_TIME := 1.25

static func next_turn_speed(speed: float, angle: float, motion: Vector2) -> float:
	var dt := 1.0 / World.TPS
	if motion.is_zero_approx():
		return move_toward(speed, 0.0, MAX_TURN_SPEED * dt / COAST_TIME)
	var sideways := Vector2.from_angle(angle).cross(motion)
	return clampf(speed + sideways * TURN_ACCELERATION * dt, -MAX_TURN_SPEED, MAX_TURN_SPEED)
