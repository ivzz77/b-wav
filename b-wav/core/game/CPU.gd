class_name CPU

# currently does not work lmoa
# need to rename things correctly
# this is hardcoded to be for kat


## Utility AI to showoff the PVP system :3
## magical

const SPACING = 300.0
const NEARBY = 1000.0
const DANGER_RADIUS = 45.0
const LOOKAHEAD = 40.0
const BEAM_MARGIN = 180.0
const CIRCLE_TICKS = 45
const BEAM_TICKS = 150
const STEER_GAIN = 2.0
const STEER_WEIGHT = 1.5
const BEAM_RISK = 5.0
const STRAFE_TICKS = 45
const MOVE_HOLD = 20
const STILL_BONUS = 0.2

static var _combo = ""
static var _combo_start = 0
static var _circle_heading = 0.0
static var _strafe = Vector2.ZERO
static var _strafe_until = 0
static var _held = Vector2.ZERO
static var _held_until = 0
static var _rng = RandomNumberGenerator.new()
static var _difficulty = Difficulty.HARD

enum Difficulty { EASY, MEDIUM, HARD }

static var hold_timings: PackedInt64Array = [ 60, 30, 15 ]
static var should_steer: PackedByteArray = [ 0, 0, 1 ]

static func init(difficulty: Difficulty) -> void:
	_combo = ""
	_difficulty = difficulty
	_strafe_until = 0
	_held_until = 0

## input for player [param id] this tick
static func think(id: int) -> Vector3i:
	var me: Kat = World.player(id)
	var them = World.player(1 - id)
	if me == null or them == null: return World.NONE

	var t = World.tick
	var to_them = them.get_position() - me.get_position()

	# mid combo? it's scripted until it's done
	if _combo != "": return _combo_step(me, to_them, t)

	# score everything and choose the best one
	var distance = to_them.length()
	var danger = _dodge(me).length() * 0.25 # 0 when it's calm
	var scores = {
		# (attack slows you down, so not while dodging)
		Character.Action.ATTACK: 1.2 if me.is_ready(Kat.BASIC_ATTACK_ID) and danger == 0.0 else 0.0,
		Character.Action.SPECIAL: 1.3 if me.is_ready(Kat.SPECIAL_ATTACK_ID) else 0.0,
		Character.Action.CLAW: _rng.randf() * 0.7 if me.is_ready(Kat.CLAW_ATTACK_ID) else 0.0,
		"circle": 0.65 - danger if me.current_eye() == null and not me.brushing(World.game_tick) else 0.0,
		"beam": 0.9 if me.current_eye() != null and me.firing_beam() == null else 0.0,
	}
	
	var best = scores.keys().reduce(func(a, b): return a if scores[a] >= scores[b] else b)
	if not Round.is_fighting() or scores[best] <= 0.0: best = 0

	if best is String:
		_combo = best
		_combo_start = t

		# circle around a point towards the middle of the arena instead, so we dont
		# get rekt by the wall
		_circle_heading = (-me.get_position()).angle() + PI / 2
		return _combo_step(me, to_them, t)

	return _pack(_move(me, to_them), best)

static func _combo_step(me: Kat, to_them: Vector2, t: int) -> Vector3i:
	var age = t - _combo_start
	if _combo == "circle":
		if age >= CIRCLE_TICKS: _combo = ""

		# tap the brush, then go all the way arounda
		var actions = Character.Action.BRUSH if age == 0 else 0
		actions |= Character.Action.ATTACK
		actions |= Character.Action.SPECIAL
		return _pack(Vector2.from_angle(_circle_heading - age * TAU / CIRCLE_TICKS), actions)

	# hold the beam (let go for a tick to start, so it counts as a press), still dodging
	if age >= BEAM_TICKS or me.current_eye() == null: _combo = ""
	if age == 0: return _pack(_move(me, to_them), 0)

	var actions = Character.Action.BEAM
	var beam = me.firing_beam()
	if beam == null: return _pack(_move(me, to_them), actions)
	if not me.brushing(World.game_tick):
		actions |= Character.Action.BRUSH
	else:
		actions |= Character.Action.ATTACK
		actions |= Character.Action.SPECIAL
	
	if _risk(me, Vector2.ZERO) > 0.5 or should_steer[_difficulty] == 0: return _pack(_move(me, to_them), actions)
	return _pack(_move(me, to_them, _steer(beam, me, me.opponent()), true), actions)

# which way to brush so [param beam] swings onto [param target]
static func _steer(beam: Kat.Beam, me: Kat, target: Character) -> Vector2:
	if target == null: return Vector2.ZERO
	var off = wrapf(beam.origin.angle_to_point(target.get_position()) - beam.heading, -PI, PI)

	# #spaget
	var want_speed = clampf(off * STEER_GAIN, -Kat.Beam.MAX_TURN_SPEED, Kat.Beam.MAX_TURN_SPEED)

	# never turn towards ourselves faster than we could stop before reaching us
	var to_me = me.get_position() - beam.origin
	var me_off = wrapf(to_me.angle() - beam.heading, -PI, PI)
	var room = absf(me_off) - atan2(Kat.Beam.WIDTH * 0.5 + BEAM_MARGIN, to_me.length())
	if signf(want_speed) == signf(me_off):
		want_speed = signf(want_speed) * minf(absf(want_speed), sqrt(2.0 * Kat.Beam.TURN_ACCELERATION * maxf(room, 0.0)))

	var change = want_speed - beam.turn_speed
	if absf(change) < deg_to_rad(2.0): return Vector2.ZERO
	
	# brushing turns it by how sideways to it we go
	var facing = Vector2.from_angle(beam.heading)
	if absf(facing.x) >= absf(facing.y): return Vector2(0, signf(change) * signf(facing.x))
	return Vector2(-signf(change) * signf(facing.y), 0)

# ok which of the 9 options r cleanest 
static func _move(me: Kat, to_them: Vector2, steer := Vector2.ZERO, steering := false) -> Vector2:
	var want = steer if steering else _dodge(me)
	if not steering and want.length() < 0.02: want = _maybe_strafe(to_them)
	var best = Vector2.ZERO
	var best_cost = INF
	for i in 9:
		var direction = Vector2.ZERO if i == 8 else Vector2.from_angle(i * TAU / 8)
		var cost = _risk(me, direction) - direction.dot(want.normalized()) * (STEER_WEIGHT if steering else 0.3)
		if direction == Vector2.ZERO: cost -= STILL_BONUS
		if direction.is_equal_approx(_held): cost -= STILL_BONUS
		if cost < best_cost:
			best = direction
			best_cost = cost
	return best

# how bad going [param direction] would be
static func _risk(me: Kat, direction: Vector2) -> float:
	var position = me.get_position()
	var velocity = direction * me.speed
	var risk = 0.0
	var ahead = position + velocity * LOOKAHEAD * 0.5
	if absf(ahead.x) > World.ARENA.x - 40 or absf(ahead.y) > World.ARENA.y - 40: risk += 1.0

	for spawner in World.query(Spawner):
		if spawner is Kat.Beam:
			if not spawner.firing(): continue
			
			# just make sure we dont get hit by the beam lmao
			var soon = position + velocity * 15.0
			var tip = spawner.origin + Vector2.from_angle(_turned(spawner, direction if spawner.kat == me and me.brushing(World.game_tick) else Vector2.ZERO, 30)) * Kat.Beam.LENGTH
			var off_line = minf(
				soon.distance_to(Geometry2D.get_closest_point_to_segment(soon, spawner.origin, spawner.tip())),
				soon.distance_to(Geometry2D.get_closest_point_to_segment(soon, spawner.origin, tip)))
			risk += BEAM_RISK * maxf(0.0, 1.0 - off_line / (Kat.Beam.WIDTH * 0.5 + BEAM_MARGIN))
			continue
		if spawner.player == me.player: continue

		for n in spawner.count():
			# closest the two of us get, both moving in straight lines
			var offset = position - spawner.get_position(n)
			var closing = velocity - spawner.get_velocity(n)
			var when = 0.0 if closing.is_zero_approx() else clampf(-offset.dot(closing) / closing.length_squared(), 0.0, LOOKAHEAD)
			var miss = (offset + closing * when).length()
			if miss < DANGER_RADIUS: risk += (1.0 - miss / DANGER_RADIUS) * (1.0 - 0.5 * when / LOOKAHEAD)
	return risk

# where [param beam] will be pointing in [param ticks] if we brush along [param motion]
static func _turned(beam: Kat.Beam, motion: Vector2, ticks: int) -> float:
	var heading = beam.heading
	var speed = beam.turn_speed
	for i in ticks:
		var next = Kat.Beam.next_turn_speed(speed, heading, motion)
		heading += (speed + next) * 0.5 / World.TPS
		speed = next
	return heading

# every STRAFE_TICKS we either pick left or right, and whether to also push in, relative to the opp
static func _maybe_strafe(to_them: Vector2) -> Vector2:
	if World.tick >= _strafe_until:
		_strafe_until = World.tick + STRAFE_TICKS
		_strafe = Vector2(-1 if _rng.randf() < 0.5 else 1, 1 if _rng.randf() < 0.5 else 0)

	# ... but also back off if they're too close, and push in if they're way too far
	var forward = to_them.normalized()
	var push = _strafe.y if to_them.length() > SPACING * 0.6 else -1.0
	if to_them.length() > SPACING * 1.6: push = 1.0
	return (forward.orthogonal() * _strafe.x + forward * push).limit_length()

# sidesteps for everything about to hit us, perp to bullet
static func _dodge(me: Kat) -> Vector2:
	var push = Vector2.ZERO
	var position = me.get_position()
	for spawner in World.query(Spawner):
		if spawner is Kat.Beam or spawner.player == me.player: continue
		for n in spawner.count():
			var velocity = spawner.get_velocity(n)
			var offset = position - spawner.get_position(n)
			if velocity.is_zero_approx(): continue

			# when it passes closest, and how close (only stuff coming at us, soon)
			var when = offset.dot(velocity) / velocity.length_squared()
			if when < 0.0 or when > LOOKAHEAD: continue
			var miss = offset - velocity * when
			if miss.length() > DANGER_RADIUS: continue

			# step off its path, to whichever side we're already on
			var side = velocity.orthogonal().normalized()
			var urgency = (1.0 - miss.length() / DANGER_RADIUS) * (1.0 - when / LOOKAHEAD)
			push += side * signf(side.dot(miss) + 0.01) * urgency
	return push

## we also quantize teh movement to the 8 directions or stay still
static func _pack(direction: Vector2, actions: int) -> Vector3i:
	if direction.length() < 0.25: direction = Vector2.ZERO
	else: direction = Vector2.from_angle(snappedf(direction.angle(), TAU / 8))

	# also we still have some delay before switching movement
	# its so it feels like a player :3
	if not direction.is_equal_approx(_held):
		if World.tick < _held_until: direction = _held
		else:
			_held = direction
			_held_until = World.tick + MOVE_HOLD
	return Vector3i(roundi(direction.x * I.INPUT_SUBDIV), roundi(direction.y * I.INPUT_SUBDIV), actions)
