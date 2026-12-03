class_name KatCombatState
extends CharacterSkillState

## Stored properties copy into rollback
@export_storage var buttons := 0
@export_storage var brush_until := -1
@export_storage var path := PackedVector2Array()
@export_storage var bounds := Rect2()
@export_storage var loop_closed := false
@export_storage var eye_position := Vector2.ZERO
@export_storage var eye_until := -1
@export_storage var shots_left := 0
@export_storage var beam_origin := Vector2.ZERO
@export_storage var beam_started := -1
@export_storage var beam_stopped := -1
@export_storage var last_beam_impact := -1
@export_storage var impact_origin := Vector2.ZERO
@export_storage var impact_angle := 0.0
@export_storage var angle := 0.0
@export_storage var angular_velocity := 0.0
@export_storage var victims := 0

const EYE_LIFETIME_TICKS := 15 * World.TPS
const EYE_SHOTS := 2
const BEAM_LENGTH := 4800.0
const BEAM_WIDTH := 8.0
const PlayerButton = AttackDatabase.PlayerButton

## snapshot creates for kat state in each tick
func snapshot() -> KatCombatState:
	var copy: KatCombatState = duplicate()
	copy.path = path.duplicate()
	return copy

func brushing(t: int) -> bool:
	return t < brush_until

func firing() -> bool:
	return beam_started >= 0 and beam_stopped < beam_started

func process_input(actions: int, t: int, position: Vector2, target: Vector2) -> int:
	var claw_was_held := (buttons & PlayerButton.CLAW) != 0
	if apply_buttons(actions, t, position, target):
		return actions | PlayerButton.CLAW
	if claw_was_held:
		return actions & ~PlayerButton.CLAW
	return actions

func movement_multiplier(t: int, actions: int) -> float:
	if brushing(t) and (actions & Character.Action.FOCUSING) == 0:
		return KatBrushStroke.SPEED_MULTIPLIER
	return 1.0

func is_invulnerable(t: int) -> bool:
	return brushing(t)

func try_hit_target(target_id: int, position: Vector2, radius: float, t: int) -> int:
	return BulletData.Kind.BEAM if hit_by_beam(target_id, position, radius, t) else -1

func try_hit_owner(owner_id: int, position: Vector2, radius: float, t: int) -> int:
	return try_hit_target(owner_id, position, radius, t)

## handles button presses when no laser is active
func apply_buttons(actions: int, t: int, position: Vector2, target: Vector2) -> bool:
	var pressed := actions & ~buttons
	buttons = actions
	if pressed & PlayerButton.BRUSH and not brushing(t):
		brush_until = t + roundi(KatBrushStroke.DURATION * World.TPS)
		path = PackedVector2Array([position])
		bounds = Rect2(position, Vector2.ZERO)
		loop_closed = false

	if firing() and (actions & PlayerButton.BEAM) == 0:
		stop_beam(t)
	if pressed & PlayerButton.BEAM:
		if t >= eye_until:
			return true
		shots_left -= 1
		beam_started = t
		beam_stopped = -1
		beam_origin = eye_position
		angle = beam_origin.angle_to_point(target)
		angular_velocity = 0.0
		victims = 0
	return false

func stop_beam(t: int) -> void:
	if firing():
		beam_stopped = t
		if victims != 0:
			# Keep the hit visible
			last_beam_impact = t
			impact_origin = beam_origin
			impact_angle = angle
		if shots_left == 0:
			eye_until = t

func advance(t: int, position: Vector2, displacement: Vector2, base_speed: float) -> void:
	if victims != 0 or t >= eye_until:
		stop_beam(t)
	if firing():
		var motion := Vector2.ZERO
		if brushing(t - 1):
			motion = (displacement / (base_speed * KatBrushStroke.SPEED_MULTIPLIER)).limit_length()
		var previous := angular_velocity
		angular_velocity = KatLaser.next_turn_speed(previous, angle, motion)
		angle += (previous + angular_velocity) * 0.5 / World.TPS

	if path.is_empty() or t > brush_until:
		return
	if position.distance_to(path[-1]) >= KatBrushStroke.SAMPLE_DISTANCE:
		path.append(position)
		bounds = bounds.expand(position)
		if not loop_closed and KatBrushStroke.closes_loop(path, bounds):
			loop_closed = true
			stop_beam(t)
			eye_position = bounds.get_center()
			eye_until = t + EYE_LIFETIME_TICKS
			shots_left = EYE_SHOTS
	if t == brush_until:
		path.clear()

func hit_by_beam(target_id: int, position: Vector2, radius: float, t: int) -> bool:
	if not firing() or t - beam_started < roundi(KatLaser.FADE_IN * World.TPS):
		return false
	var target_bit := 1 << target_id
	if (victims & target_bit) != 0:
		return false
	var tip := beam_origin + Vector2.from_angle(angle) * BEAM_LENGTH
	var nearest := Geometry2D.get_closest_point_to_segment(position, beam_origin, tip)
	if position.distance_squared_to(nearest) > (radius + BEAM_WIDTH * 0.5) ** 2:
		return false
	victims |= target_bit
	return true

func hash_fields() -> Array:
	return [buttons, brush_until, path, bounds, loop_closed, eye_position, eye_until, shots_left,
		beam_origin, beam_started, beam_stopped, angle, angular_velocity, victims, last_attack,
		last_beam_impact, impact_origin, impact_angle]
