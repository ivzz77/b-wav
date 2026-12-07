class_name Kat
extends Character

## Kat!! original implementation by Kaze
## https://github.com/ivzz77/b-wav/tree/character-skills/b-wav/character
## ported to new system :3

const CLAW_COOLDOWN_TICKS = 5 * World.TPS
const CLAW_LIFETIME_TICKS = 4 * World.TPS
const CLAW_SPEEDS = [ 480.0, 545.0, 650.0 ]
const DEFAULT_POWER = 2
const POWER_LEVELS = 5

const BASIC_ATTACK_ID = 0
const SPECIAL_ATTACK_ID = 1
const CLAW_ATTACK_ID = 2

const BRUSH_TICKS = 1 * World.TPS
const BRUSH_SPEED_MULTIPLIER = 1.5
const SAMPLE_DISTANCE = 10.0
const MIN_DIAMETER = 72.0
const MIN_ASPECT = 0.55
const CLOSE_FRACTION = 0.25
const MIN_TURN = TAU * 5.0 / 6.0

const EYE_LIFETIME_TICKS = 15 * World.TPS
const EYE_SHOTS = 2

const INK = Color(0.48, 0.94, 1.0)
const STROKE_WIDTH = 4.0
const Z_INDEX = 8

var power = DEFAULT_POWER

# everything below rolls back
var brush_until = -1
var path = PackedVector2Array()
var bounds = Rect2()
var loop_closed = false

var _stroke: Line2D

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

## 3x3 claws :3
class Primary extends Spawner:
	var kind = Kind.CLAW_1

	func _init(by: Character, facing: float, power: int) -> void:
		super(by, facing)
		kind = Kind.CLAW_1 + clampi(power, 1, POWER_LEVELS) - 1
		length = CLAW_LIFETIME_TICKS

	func pattern(age: int) -> void:
		if age == CLAW_LIFETIME_TICKS: bullets.clear()
		if age != 0: return
		for depth in range(CLAW_SPEEDS.size()):
			for lane in range(-1, 2):
				var velocity = Vector2(CLAW_SPEEDS[depth], lane * (10.0 + depth * 12.0)) / World.TPS
				spawn(Vector2(depth * 24.0, lane * 28.0), velocity, kind)

class Beam extends Spawner:
	static func ease_out_expo(t: float) -> float:
		return 1 if t >= 1 else 1 - pow(2.0, -10 * t)

	const LENGTH = 4800.0
	const WIDTH = 32.0
	const FADE_IN = 0.7
	const FADE_OUT = 0.1
	const IMPACT_FADE_OUT = 0.3
	const TURN_ACCELERATION = deg_to_rad(390.0)
	const MAX_TURN_SPEED = deg_to_rad(135.0)
	const COAST_TIME = 1.25

	var kat: Kat
	var _glow: Line2D
	var _core: Line2D

	# rolls back
	var heading = 0.0
	var turn_speed = 0.0
	var stopped = -1
	var hit = false

	func _init(by: Kat, from: Vector2, target: Vector2) -> void:
		super(by)
		rollback_fields.append_array([ "heading", "turn_speed", "stopped", "hit" ])
		player = -1
		kat = by
		origin = from
		heading = from.angle_to_point(target)

	func firing() -> bool:
		return stopped < 0

	func stop(t: int) -> void:
		if firing(): stopped = t

	func tick(t: int) -> void:
		if not firing():
			var fade = IMPACT_FADE_OUT if hit else FADE_OUT
			if t - stopped >= roundi(fade * World.TPS): World.despawn(self)
			return

		# steering, only while kat is brushing
		var motion = Vector2.ZERO
		if kat.brushing(t):
			var full_step = kat.speed * BRUSH_SPEED_MULTIPLIER * World.FP
			motion = (Vector2(kat.vx, kat.vy) / full_step).limit_length()
		var previous = turn_speed
		turn_speed = next_turn_speed(previous, heading, motion)
		heading += (previous + turn_speed) * 0.5 / World.TPS

	func state() -> Array:
		return [ heading, turn_speed, stopped, hit ]

	func alpha(t: int) -> float:
		if not is_alive(): return 0.0
		if hit:
			return clampf(1.0 - (t - stopped) / (IMPACT_FADE_OUT * World.TPS), 0.0, 1.0)
		var charge = clampf(float(t - spawned_at) / (FADE_IN * World.TPS), 0.0, 1.0)
		if firing(): return charge
		return charge * clampf(1.0 - (t - stopped) / (FADE_OUT * World.TPS), 0.0, 1.0)

	func render(parent: Node2D, t: int) -> void:
		if _glow == null:
			_glow = Kat._line(parent, WIDTH)
			_core = Kat._line(parent, WIDTH * 0.4)
		var points = PackedVector2Array([ origin, tip() ])
		_glow.points = points
		_core.points = points
		
		var a = alpha(t)
		_glow.width = lerp(WIDTH * 4, WIDTH * 0.4, ease_out_expo((t - spawned_at) / (FADE_IN * World.TPS)))
		_core.width = lerp(WIDTH * 8, WIDTH * 0.5, ease_out_expo((t - spawned_at) / (FADE_IN * World.TPS)))
		
		_glow.default_color = Color(INK, a * 0.55)
		_core.default_color = Color(Color.WHITE, a)

	func destroyed() -> void:
		if _glow != null: _glow.queue_free()
		if _core != null: _core.queue_free()
		_glow = null
		_core = null

	func tip() -> Vector2:
		return origin + Vector2.from_angle(heading) * LENGTH

	func hit_test(x: int, y: int, radius: int, t: int) -> int:
		if not firing() or t - spawned_at < roundi(FADE_IN * World.TPS): return -1
		var center = Vector2(x, y) / World.FP
		var nearest = Geometry2D.get_closest_point_to_segment(center, origin, tip())
		var reach = float(radius) / World.FP + WIDTH * 0.5
		return 0 if center.distance_squared_to(nearest) <= reach * reach else -1

	# we "lose the bullet" when it hits someone, so it stops right there
	func free_bullet(_n: int) -> void:
		hit = true
		stop(World.game_tick + 1)

	static func next_turn_speed(speed: float, angle: float, motion: Vector2) -> float:
		var dt = 1.0 / World.TPS
		if motion.is_zero_approx():
			return move_toward(speed, 0.0, MAX_TURN_SPEED * dt / COAST_TIME)
		var sideways = Vector2.from_angle(angle).cross(motion)
		return clampf(speed + sideways * TURN_ACCELERATION * dt, -MAX_TURN_SPEED, MAX_TURN_SPEED)

class Eye extends Rollbackable:
	const TEXTURE = preload("res://assets/sprites/eye.png")
	const SCALE = 1.0
	const SHRINK_TICKS = 6

	var kat: Kat
	var position = Vector2.ZERO
	var until = 0
	var _sprite: Sprite2D

	# rolls back
	var shots_left = EYE_SHOTS

	func _init(by: Kat, at: Vector2, t: int) -> void:
		rollback_fields = [ "shots_left" ]
		kat = by
		position = at
		until = t + EYE_LIFETIME_TICKS

	func tick(t: int) -> void:
		if t >= until or (shots_left <= 0 and kat.firing_beam() == null): World.despawn(self)

	func render(parent: Node2D, t: int) -> void:
		if _sprite == null:
			_sprite = Sprite2D.new()
			_sprite.texture = TEXTURE
			_sprite.modulate = INK
			_sprite.top_level = true
			_sprite.z_index = Z_INDEX
			parent.add_child(_sprite)

		# Leave fade out at the old position, new eye will spawn immediately.
		var shrink = 1.0 if is_alive() else 1.0 - float(t - despawned_at) / SHRINK_TICKS
		_sprite.visible = shrink > 0.0
		_sprite.global_position = position
		_sprite.scale = Vector2.ONE * SCALE * clampf(shrink, 0.0, 1.0)

	func destroyed() -> void:
		if _sprite != null: _sprite.queue_free()
		_sprite = null

func _init() -> void:
	super()
	rollback_fields.append_array([ "brush_until", "path", "bounds", "loop_closed" ])

func brushing(t: int) -> bool:
	return t < brush_until

## our eye, or null
func current_eye() -> Eye:
	for entity in World.entities:
		if entity is Eye and entity.kat == self and entity.is_alive(): return entity
	return null

func firing_beam() -> Beam:
	for entity in World.entities:
		if entity is Beam and entity.kat == self and entity.is_alive() and entity.firing(): return entity
	return null

func apply_input(input: Vector3i) -> void:
	super(input)
	if brushing(World.game_tick) and (actions & Action.FOCUSING) == 0:
		vx = roundi(vx * BRUSH_SPEED_MULTIPLIER)
		vy = roundi(vy * BRUSH_SPEED_MULTIPLIER)

# woah
func act(t: int) -> void:
	if (actions & Action.ATTACK) != 0 and is_ready(BASIC_ATTACK_ID):
		set_cooldown(BASIC_ATTACK_ID, 24)
		World.spawn(Claw.new(self, aim()))
		CharacterRenderer.play(player, "attack")
		last_attack = t

	if (actions & Action.SPECIAL) != 0 and is_ready(SPECIAL_ATTACK_ID):
		set_cooldown(SPECIAL_ATTACK_ID, 240)
		World.spawn(Hearts.new(self, aim()))
		CharacterRenderer.play(player, "attack")
		last_attack = t

	if (actions & Action.CLAW) != 0: _claw(t)

func tick(t: int) -> void:
	super(t)
	var pressed = actions & ~previous_actions
	var beam = firing_beam()
	var eye = current_eye()

	if Round.is_fighting():
		if (pressed & Action.BRUSH) != 0 and not brushing(t):
			brush_until = t + BRUSH_TICKS
			path = PackedVector2Array([ get_position() ])
			bounds = Rect2(get_position(), Vector2.ZERO)
			loop_closed = false

		if (pressed & Action.BEAM) != 0 and beam == null:
			if eye == null: _claw(t)
			else:
				eye.shots_left -= 1
				beam = Beam.new(self, eye.position, opponent().get_position())
				World.spawn(beam)

	if beam != null and ((actions & Action.BEAM) == 0 or eye == null): beam.stop(t)

	_brush(t, beam, eye)

func _claw(t: int) -> void:
	if not is_ready(CLAW_ATTACK_ID): return
	set_cooldown(CLAW_ATTACK_ID, CLAW_COOLDOWN_TICKS)
	World.spawn(Primary.new(self, aim(), power))
	CharacterRenderer.play(player, "attack")
	last_attack = t

func _brush(t: int, beam: Beam, eye: Eye) -> void:
	if path.is_empty() or t > brush_until: return
	var position = get_position()
	if position.distance_to(path[-1]) >= SAMPLE_DISTANCE:
		path.append(position)
		bounds = bounds.expand(position)
		if not loop_closed and closes_loop(path, bounds):
			loop_closed = true
			if beam != null: beam.stop(t)
			if eye != null: World.despawn(eye)
			World.spawn(Eye.new(self, bounds.get_center(), t))
	if t == brush_until: path.clear()

## Can't get hit while brushing
func check_hits(t: int) -> bool:
	if brushing(t): return false
	return super(t)

func respawn() -> void:
	super()
	brush_until = -1
	path = PackedVector2Array()
	bounds = Rect2()
	loop_closed = false
	var eye = current_eye()
	if eye != null: World.despawn(eye)
	var beam = firing_beam()
	if beam != null: World.despawn(beam)

func render(parent: Node2D, t: int) -> void:
	if _stroke == null:
		_stroke = _line(parent, STROKE_WIDTH)
		_stroke.default_color = INK
	_stroke.visible = is_alive() and brushing(t) and path.size() >= 2
	if _stroke.visible: _stroke.points = path

func destroyed() -> void:
	if _stroke != null: _stroke.queue_free()
	_stroke = null

static func _line(parent: Node2D, width: float) -> Line2D:
	var line = Line2D.new()
	line.width = width
	line.antialiased = true
	line.top_level = true
	line.z_index = Z_INDEX
	parent.add_child(line)
	return line

static func closes_loop(stroke: PackedVector2Array, box: Rect2) -> bool:
	var tip = stroke[-1]
	var diameter = minf(box.size.x, box.size.y)
	var longest_side = maxf(box.size.x, box.size.y)
	if diameter < MIN_DIAMETER or diameter < MIN_ASPECT * longest_side:
		return false
	if tip.distance_to(stroke[0]) > diameter * CLOSE_FRACTION:
		return false

	var center = box.get_center()
	var winding = 0.0
	var previous = stroke[0]
	for i in range(1, stroke.size()):
		var current = stroke[i]
		
		# Reject strokes that cut across the center on their way back.
		var nearest = Geometry2D.get_closest_point_to_segment(center, previous, current)
		if nearest.distance_to(center) < diameter * 0.15:
			return false
		winding += (previous - center).angle_to(current - center)
		previous = current
	return absf(winding) >= MIN_TURN
