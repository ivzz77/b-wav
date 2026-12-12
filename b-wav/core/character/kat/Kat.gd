class_name Kat
extends Character

## Kat!! original implementation by Kaze
## https://github.com/ivzz77/b-wav/tree/character-skills/b-wav/character
## ported to new system :3

static var attack_sfx = [ preload("res://assets/sounds/sound_generic_attack_0.wav"), preload("res://assets/sounds/sound_generic_attack_1.wav") ]
static var beam_sfx = preload("res://assets/sounds/master-spark.mp3")

const CLAW_COOLDOWN_TICKS = 5 * World.TPS
const CLAW_LIFETIME_TICKS = 4 * World.TPS
const CLAW_SPEEDS = [ 480.0, 545.0, 650.0 ]
const DEFAULT_POWER = 2
const POWER_LEVELS = 5

const DRY_COOLDOWN = 45

const BASIC_ATTACK_ID = 0
const SPECIAL_ATTACK_ID = 1
const CLAW_ATTACK_ID = 2
const MAGIC_ATTACK_ID = 3

const BRUSH_TICKS = 1 * World.TPS
const BRUSH_SPEED_MULTIPLIER = 1.5
const SAMPLE_DISTANCE = 10.0
const MIN_DIAMETER = 40.0
const MIN_ASPECT = 0.5
const CLOSE_DISTANCE = 40.0
const CLOSE_FRACTION = 0.4
const LATE_CLOSE_FRACTION = 0.7
const MIN_TURN = TAU * 0.7
const MIN_LOOP_POINTS = 5

const EYE_LIFETIME_TICKS = 15 * World.TPS
const EYE_SHOTS = 2

const INK = Color(0.863, 0.431, 0.647, 1.0)
const STROKE_WIDTH = 32.0
const Z_INDEX = 8

var power = DEFAULT_POWER
var sfx: AudioStreamPlayer

# everything below rolls back
var brush_until = -1
var path = PackedVector2Array()
var bounds = Rect2()
var loop_closed = false

var _stroke: Line2D

static func ease_out_expo(t: float) -> float:
	return 1 if t >= 1 else 1 - pow(2.0, -10 * t)

## claw!!
class Claw extends Spawner:
	const COUNT = 4
	func _init(by: Character, facing: float) -> void:
		super(by, facing)
		var step = 45.0 / COUNT
		var stagger = step * 0.5 if (World.game_tick / 24) % 2 else 0.0
		var phase = COUNT * 0.5
		for i in range(COUNT):
			spawn_polar((i - phase) * step + stagger, 10.0, Kind.SMALL, 30.0)
			spawn_polar((i - phase) * step + stagger + step * 0.5, 6.5, Kind.SMALL, 30.0)

## aimed attack technology ...
class Hearts extends Spawner:
	const TURN_SPEED = 0.005
	
	func _init(by: Character, facing: float) -> void:
		super(by, facing)
		length = 31
		wave(0)

	# second wave re-aims at wherever they went
	func pattern(age: int) -> void:
		## slow down until it's their turn
		var target = World.player(1 - player)
		if target == null: return
		
		var tp = target.get_position()
		for n in range(count()):
			var vel = get_velocity(n)
			var current_angle = vel.angle()
			var target_angle = (tp - get_position(n)).angle()
			var new_angle = rotate_toward(current_angle, target_angle, TURN_SPEED)
			set_velocity(n, Vector2.from_angle(new_angle) * vel.length())

		if age != 25: return
		angle = rad_to_deg((target.get_position() - origin).angle())
		wave(age)

	func wave(offset: int) -> void:
		for i in range(8): spawn_polar(i * 45.0 + offset, 13.0, Kind.HEART, 20.0)

#
#class Hearts extends Spawner:
	#const PER_WAVE = 4
	#const WAVES = [ 0, 15, 30 ]
	#const BRAKE = 0.95
	#const DIVES = [ 50, 62, 74 ]
	#const DIVE_SPEED = 11.0
#
	#func _init(by: Character, facing: float) -> void:
		#super(by, facing)
		#length = DIVES[-1] + 1
		#wave(0)
#
	#func pattern(age: int) -> void:
		#if age > 0 and age in WAVES:
			#angle = _aim()
			#wave(age)
		#var diving = DIVES.find(age)
		#if diving >= 0: _dive(diving)
#
		## slow down until it's their turn
		#for n in range(count()):
			#if n / PER_WAVE >= DIVES.filter(func(d): return age >= d).size():
				#set_velocity(n, get_velocity(n) * BRAKE)
#
	#func wave(offset: int) -> void:
		#for i in range(PER_WAVE): spawn_polar(i * 55.0 + offset, 13.0, Kind.HEART, 20.0)
#
	#func _dive(which: int) -> void:
		#var target = World.player(1 - player)
		#if target == null: return
		#for n in range(which * PER_WAVE, mini((which + 1) * PER_WAVE, count())):
			#set_velocity(n, (target.get_position() - get_position(n)).normalized() * DIVE_SPEED)
#
	#func _aim() -> float:
		#var target = World.player(1 - player)
		#return angle if target == null else rad_to_deg((target.get_position() - origin).angle())

## 3x3 claws :3 (power picks the sprite)
## then a second volley that pinches in on where you were standing
class Primary extends Spawner:
	const PINCH_AT = 20
	const PINCH_WIDTH = 110.0
	var kind = Kind.CLAW_1

	func _init(by: Kat, facing: float) -> void:
		super(by, facing)
		kind = Kind.CLAW_1 + clampi(by.power, 1, POWER_LEVELS) - 1
		length = CLAW_LIFETIME_TICKS
		for depth in range(CLAW_SPEEDS.size()):
			for lane in range(-1, 2):
				var velocity = Vector2(CLAW_SPEEDS[depth], lane * (10.0 + depth * 12.0)) / World.TPS
				spawn(Vector2(depth * 24.0, lane * 28.0), velocity, kind)

	func pattern(age: int) -> void:
		if age == PINCH_AT: _pinch()
		if age == CLAW_LIFETIME_TICKS: bullets.clear()

	# lanes start wide and cross right where they are
	func _pinch() -> void:
		var target = World.player(1 - player)
		if target == null: return
		var to_them = target.get_position() - origin
		angle = rad_to_deg(to_them.angle())
		for depth in range(CLAW_SPEEDS.size()):
			var speed = CLAW_SPEEDS[depth] / World.TPS
			var ticks = maxf(to_them.length() / speed, 1.0)
			for lane in [ -2, -1, 1, 2 ]:
				var side = lane * PINCH_WIDTH
				spawn(Vector2(depth * 24.0, side), Vector2(speed, -side / ticks), kind)

class Beam extends Spawner:
	const START_FADE = 200.0
	const END_FADE = 200.0

	const LENGTH = 4800.0
	const WIDTH = 240.0
	const FADE_IN = 1.4
	const FADE_OUT = 0.1
	const IMPACT_FADE_OUT = 0.3
	const TURN_ACCELERATION = deg_to_rad(50.0)
	const MAX_TURN_SPEED = deg_to_rad(30.0)
	const COAST_TIME = 1.25

	const FLARE = 4.0
	const FLARE_TICKS = 16.0
	const WOBBLE = 0.2
	const WOBBLE_HZ = 9.0

	const CHARGE_ALPHA = 0.5

	const BEAM_TEXTURE = preload("res://assets/sprites/laser_beam.png")

	var _core: Line2D
	var kat: Kat

	# rolls back
	var heading = 0.0
	var turn_speed = 0.0
	var stopped = -1
	var stopped_length := LENGTH
	var hit = false

	func _init(by: Kat, from: Vector2, target: Vector2) -> void:
		super(by)
		rollback_fields.append_array([ "heading", "turn_speed", "stopped", "stopped_length", "hit" ])
		player = -1
		kat = by
		origin = from
		heading = from.angle_to_point(target)

	func firing() -> bool:
		return stopped < 0

	func stop(t: int) -> void:
		if firing():
			stopped_length = _reach(Vector2.from_angle(heading))
			stopped = t

	func tick(t: int) -> void:
		if not firing():
			if t - stopped >= _fade_ticks(): World.despawn(self)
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
		return [ heading, turn_speed, stopped, stopped_length, hit ]

	# how long we take to go away once stopped (a hit lingers)
	func _fade_ticks() -> int:
		return roundi((IMPACT_FADE_OUT if hit else FADE_OUT) * World.TPS)

	# 0 -> 1 as we go away
	func _gone(t: int) -> float:
		if firing(): return 0.0
		return smoothstep(0.0, 1.0, float(t - stopped) / _fade_ticks())

	func alpha(t: int) -> float:
		if not is_alive(): return 0.0
		var age = float(t - spawned_at)
		var charged = smoothstep(0.0, FADE_IN * World.TPS, age)
		var a = smoothstep(0.0, FLARE_TICKS, age) * lerpf(CHARGE_ALPHA, 1.0, charged)
		if hit: a = 1.0
		return a * (1.0 - _gone(t))

	func width(t: int) -> float:
		var age = float(t - spawned_at)
		var size: float
		if age < FLARE_TICKS:
			# blow up
			size = FLARE * Kat.ease_out_expo(age / FLARE_TICKS)
		else:
			# and settle down to the real thing by the time it can hit
			var settle = (age - FLARE_TICKS) / (FADE_IN * World.TPS - FLARE_TICKS)
			size = lerpf(FLARE, 1.0, Kat.ease_out_expo(settle))

		# little wobble once it's settled
		var settled = smoothstep(FLARE_TICKS, FADE_IN * World.TPS, age)
		size *= 1.0 + WOBBLE * settled * sin(age / World.TPS * TAU * WOBBLE_HZ)
		return WIDTH * size * (1.0 - _gone(t))

	func create(parent: Node) -> void:
		# texture repeats along the beam
		_core = own(parent, Kat._line(WIDTH))
		_core.texture = BEAM_TEXTURE
		_core.texture_mode = Line2D.LINE_TEXTURE_TILE
		_core.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		_core.z_index = 5

		var gradient = Gradient.new()
		gradient.offsets = PackedFloat32Array([ 0.0, START_FADE / LENGTH, 1.0 - END_FADE / LENGTH, 1.0 ])
		gradient.colors = PackedColorArray([ Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0) ])
		_core.gradient = gradient

	func render(t: int) -> void:
		var w = width(t)
		var direction = Vector2.from_angle(heading)
		var distance := _reach(direction)
		_core.visible = is_alive() and w > 0.5 and distance > 0.01
		if not _core.visible: return
		var start_fade := minf(START_FADE, distance * 0.45)
		var end_fade := minf(12.0 if distance < LENGTH else END_FADE, distance * 0.45)
		var end: Vector2 = origin + direction * distance
		_core.gradient.offsets = PackedFloat32Array([0.0, start_fade / distance, 1.0 - end_fade / distance, 1.0])
		_core.points = PackedVector2Array([origin, origin + direction * start_fade, end - direction * end_fade, end])
		_core.width = w
		_core.self_modulate = Color(Color.WHITE if kat.player == 0 else Character.REMOTE_TINT, alpha(t))

	func _reach(direction: Vector2) -> float:
		if not firing(): return stopped_length
		var distance := LENGTH
		for wall: Suzu.Wall in World.query(Suzu.Wall):
			if wall.player != kat.player:
				distance = wall.clip_distance(origin, direction, WIDTH * 0.5, distance)
		return distance

	func tip(at_heading: float = heading) -> Vector2:
		var direction := Vector2.from_angle(at_heading)
		return origin + direction * _reach(direction)

	func hit_test(x: int, y: int, radius: int, t: int) -> int:
		if not firing() or t - spawned_at < roundi(FADE_IN * World.TPS): return -1
		var center = Vector2(x, y) / World.FP
		var direction := Vector2.from_angle(heading)
		var distance := _reach(direction)
		#flat end of blocked beam
		if distance <= 0.0 or (distance < LENGTH and (center - origin).dot(direction) > distance): return -1
		var nearest = Geometry2D.get_closest_point_to_segment(center, origin, origin + direction * distance)
		var reach = float(radius) / World.FP + WIDTH * 0.5
		return 0 if center.distance_squared_to(nearest) <= reach * reach else -1

	# we "lose the bullet" when it hits someone, so it stops right there
	func free_bullet(_n: int) -> void:
		hit = true
		stop(World.game_tick + 1)

	static func next_turn_speed(speed: float, angle: float, motion: Vector2) -> float:
		var dt = 1.0 / World.TPS
		if motion.is_zero_approx(): return move_toward(speed, 0.0, MAX_TURN_SPEED * dt / COAST_TIME)

		var sideways = Vector2.from_angle(angle).cross(motion)
		return clampf(speed + sideways * TURN_ACCELERATION * dt, -MAX_TURN_SPEED, MAX_TURN_SPEED)

class Eye extends Rollbackable:
	const TEXTURE = preload("res://assets/sprites/eye.png")
	const SCALE = 2.0
	const SHRINK_TICKS = 32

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

	func create(parent: Node) -> void:
		_sprite = own(parent, Sprite2D.new())
		_sprite.texture = TEXTURE
		_sprite.top_level = true
		_sprite.self_modulate = Color.WHITE if kat.player == 0 else Character.REMOTE_TINT
		_sprite.z_index = Z_INDEX

	func render(t: int) -> void:
		var shrink = min((t - spawned_at) / float(SHRINK_TICKS), 1.0)
		shrink = min(shrink, (despawned_at - t + SHRINK_TICKS) / float(SHRINK_TICKS))
		_sprite.global_position = position
		_sprite.modulate.a = shrink
		_sprite.scale = Vector2.ONE * SCALE * clampf(Kat.ease_out_expo(shrink), 0.0, 1.0)

func _init(_player: int = 0, position: Vector2 = Vector2.ZERO) -> void:
	super(_player, position)
	rollback_fields.append_array([ "brush_until", "path", "bounds", "loop_closed" ])
	animations["attack"] = AnimationData.new([ "kat_claw_1.png", "kat_claw_2.png", "kat_claw_3.png", "kat.png" ], [ 0, 3, 7, 13 ], 15)
	animations["idle"] = AnimationData.new([ "kat.png" ], [ 0 ], 8, true)
	animations["hurt"] = AnimationData.new([ "kat_damaged.png" ], [ 0 ], Character.IFRAMES)

func brushing(t: int) -> bool:
	return t < brush_until

## our eye, or null
func current_eye() -> Eye:
	for eye in World.query(Eye):
		if eye.kat == self: return eye
	return null

## our beam that's still firing, or null
func firing_beam() -> Beam:
	for beam in World.query(Beam):
		if beam.kat == self and beam.firing(): return beam
	return null

func apply_input(input: Vector3i) -> void:
	super(input)
	if brushing(World.game_tick) and (actions & Action.FOCUSING) == 0:
		vx = roundi(vx * BRUSH_SPEED_MULTIPLIER)
		vy = roundi(vy * BRUSH_SPEED_MULTIPLIER)

# woah
func act(t: int) -> void:
	if actions & Action.ATTACK: _attack(t, BASIC_ATTACK_ID, 100, Claw)
	elif actions & Action.SPECIAL: _attack(t, SPECIAL_ATTACK_ID, 320, Hearts)
	elif actions & Action.CLAW: _attack(t, CLAW_ATTACK_ID, CLAW_COOLDOWN_TICKS, Primary)

## Spawns a [param type] aimed at them, if [param timer]'s ready
func _attack(t: int, timer: int, cooldown: int, type: Variant) -> void:
	if not is_ready(timer): return
	for i in range(6):
		if i == timer: continue
		if get_cooldown(i) < DRY_COOLDOWN: set_cooldown(i, DRY_COOLDOWN)

	GameLogic.play_sfx(attack_sfx[randi_range(0, attack_sfx.size() - 1)], 1.3)	
	
	set_cooldown(timer, cooldown)
	World.spawn(type.new(self, aim()))
	play("attack")
	last_attack = t

func tick(t: int) -> void:
	super(t)
	var pressed = actions & ~previous_actions
	var beam = firing_beam()
	var eye = current_eye()

	if Round.is_fighting():
		if pressed & Action.BRUSH and not brushing(t):
			brush_until = t + BRUSH_TICKS
			path = PackedVector2Array([ get_position() ])
			bounds = Rect2(get_position(), Vector2.ZERO)
			loop_closed = false

		# no eye? then it's just a claw
		if pressed & Action.BEAM and beam == null and eye != null:
			if not is_ready(MAGIC_ATTACK_ID): return
			if sfx: sfx.stop()
			
			set_cooldown(MAGIC_ATTACK_ID, 240)
			sfx = GameLogic.play_sfx(beam_sfx, 0.2, 1.0)
			eye.shots_left -= 1
			beam = Beam.new(self, eye.position, opponent().get_position())
			World.spawn(beam)

	var remove_beam = is_ready(MAGIC_ATTACK_ID) or ((actions & Action.BEAM) == 0 and get_cooldown(MAGIC_ATTACK_ID) < 30)
	if beam == null and sfx and sfx.playing: sfx.stop()
	if beam != null and remove_beam: beam.stop(t)

	_brush(t, beam, eye)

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

func respawn() -> void:
	super()
	brush_until = -1
	path = PackedVector2Array()
	bounds = Rect2()
	loop_closed = false
	for thing in [ current_eye(), firing_beam() ]:
		if thing != null: World.despawn(thing)

const PENCIL_TEXTURE = preload("res://assets/sprites/pencil.png")

func create(parent: Node) -> void:
	super(parent)
	_stroke = own(parent, _line(STROKE_WIDTH))
	_stroke.texture = PENCIL_TEXTURE
	_stroke.texture_mode = Line2D.LINE_TEXTURE_TILE
	_stroke.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_stroke.z_index = 5

func render(t: int) -> void:
	super(t)
	_stroke.visible = is_alive() and brushing(t) and path.size() >= 2
	if _stroke.visible: _stroke.points = path

static func _line(width: float) -> Line2D:
	var line = Line2D.new()
	line.width = width
	line.antialiased = true
	line.top_level = true
	line.z_index = Z_INDEX
	return line

static func find_loop(stroke: PackedVector2Array, fraction: float) -> Rect2:
	var last = stroke.size() - 1
	if last < MIN_LOOP_POINTS: return Rect2()
	var tip = stroke[last]
	var box = Rect2(tip, Vector2.ZERO)

	# walk backwards, so the newest (tightest) loop wins
	for start in range(last - 1, -1, -1):
		box = box.expand(stroke[start])
		if last - start < MIN_LOOP_POINTS: continue
		var diameter = minf(box.size.x, box.size.y)
		var reach = maxf(CLOSE_DISTANCE, diameter * fraction)
		var crossed = start + 1 < last - 1 and Geometry2D.segment_intersects_segment(stroke[last - 1], tip, stroke[start], stroke[start + 1]) != null
		if (crossed or tip.distance_to(stroke[start]) <= reach) and closes_loop(stroke.slice(start), box):
			return box
	return Rect2()

static func closes_loop(loop: PackedVector2Array, box: Rect2) -> bool:
	var diameter = minf(box.size.x, box.size.y)
	if diameter < MIN_DIAMETER or diameter < MIN_ASPECT * maxf(box.size.x, box.size.y): return false

	# how far around the middle we went, counting the gap we closed
	var center = box.get_center()
	var winding = 0.0
	for i in range(loop.size()):
		var previous = loop[i]
		var current = loop[(i + 1) % loop.size()]

		# Reject strokes that cut across the center on their way back.
		var nearest = Geometry2D.get_closest_point_to_segment(center, previous, current)
		if nearest.distance_to(center) < diameter * 0.1: return false
		winding += (previous - center).angle_to(current - center)
	return absf(winding) >= MIN_TURN
