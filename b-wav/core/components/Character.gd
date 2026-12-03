class_name Character

const CAPACITY = 128
const MASK = CAPACITY - 1
const PRUNE_MIN_AMOUNT = 5

const PLAYER_RADIUS = 10.0
const MAX_HEALTH = 3
const IFRAMES = 30

const HP_BYTE = 0
const IFRAME_BYTE = 1

## Character, basic linear velocity character solver.
## As such, it makes it stupidly easy to just create
## a piecewise function determining the path of the player.
## implementation by magical :3

enum Action { FOCUSING = 1, ATTACKING = 2 }

var base_speed = 800.0 / 60.0
var attack_multiplier = 0.5
var focus_multiplier = 0.333

var despawned_at = 0x7fffffff
var spawned_at = 0
var kind = 0
var id = -1

var border_size = (Vector2(1840, 1000) / 2.0) - (Vector2.ONE * PLAYER_RADIUS)

# ring buffer of velocity changes, oldest at _head
var _ticks = PackedInt64Array()
var _state = PackedInt64Array()
var _velocities: Array[Vector2i] = []
var _writes: Array[Array] = []
var skill_state: CharacterSkillState
var _skill_history: Array[CharacterSkillState] = []

var _head = 0
var _count = 0

var _pending_velocity = Vector2i.ZERO
var _has_pending_velocity = false
var _last_state = 0
var _last_position: Vector2i
var _last_timestep: int
var _last_velocity = Vector2i.ZERO

## Bitwise variant of x[num] = value
static func set_byte(x: int, num: int, value: int) -> int:
	var shift: int = num * 8
	var mask: int = 0xFF << shift
	return (x & ~mask) | ((value & 0xFF) << shift)

## Bitwise variant of x[num]
static func get_byte(x: int, num: int) -> int:
	return (x >> (num * 8)) & 0xFF

func _slot(i: int) -> int: return (_head + i) & MASK

func _init(what: int, pos: Vector2i, t: int):
	_ticks.resize(CAPACITY)
	_state.resize(CAPACITY)
	_velocities.resize(CAPACITY)
	_last_position = pos
	_last_timestep = t
	_last_state = MAX_HEALTH
	kind = what
	skill_state = AttackDatabase.create_skill_state(kind)
	if skill_state != null:
		_skill_history.resize(World.MAX_ROLLBACK + 1)

func remember_skills(t: int) -> void:
	if skill_state != null:
		_skill_history[t % _skill_history.size()] = skill_state.snapshot()

func restore_skills(t: int) -> void:
	if skill_state != null:
		skill_state = _skill_history[t % _skill_history.size()].snapshot()

static var _pos = PackedInt32Array()
static var _rot = PackedFloat32Array()
static var _type = PackedInt32Array()
static var _age = PackedInt32Array()

## Turns an input into a character velocity
func velocity_of(i: Vector3i) -> Vector2i:
	var multiplier = 1.0
	if (i.z & Action.ATTACKING) != 0: multiplier = attack_multiplier
	if (i.z & Action.FOCUSING) != 0: multiplier = focus_multiplier
	return Vector2i((Vector2(i.x, i.y) / 127 * base_speed * multiplier).round())

## Ran on simulation, per tick lol. Returns true if we got hit this tick
## (World uses this to start hitstop).
func tick(t: int, world: World) -> bool:
	# update state of the player
	var state = _current()
	if (t % 4) == 0:
		# every fourth tick, we will decrement by one
		for i in range(1, 8): state = set_byte(state, i, maxi(get_byte(state, i) - 1, 0))

	for w in _writes: state = set_byte(state, w[0], w[1])
	_writes.clear()

	var hit_kind := -1
	if get_byte(state, IFRAME_BYTE) == 0 and (skill_state == null or not skill_state.is_invulnerable(t)):
		# we check for collision
		var pos = Vector2(world.get_character_position(id))
		world.query_bullets(_pos, _rot, _type, _age, 1 - id)
		for i in range(_type.size()):
			var R: float = PLAYER_RADIUS + BulletData.BULLET_RADIUS.get(_type[i], 8.0)
			if pos.distance_squared_to(Vector2(_pos[i * 2], _pos[i * 2 + 1])) <= R * R:
				hit_kind = _type[i]
				break

		if hit_kind < 0:
			var opponent := world.get_skill_state(1 - id)
			if opponent != null:
				hit_kind = opponent.try_hit_target(id, pos, PLAYER_RADIUS, t)
		if hit_kind < 0 and skill_state != null:
			hit_kind = skill_state.try_hit_owner(id, pos, PLAYER_RADIUS, t)

	if hit_kind >= 0:
		# ok we got hit nooo (or yay)
		state = set_byte(state, HP_BYTE, maxi(get_byte(state, HP_BYTE) - 1, 0))
		state = set_byte(state, IFRAME_BYTE, IFRAMES)

	# remove the oldest change in to make room
	if _count == CAPACITY: _remove_oldest()

	# ok cool we can update the state
	var s = _slot(_count)
	_velocities[s] = _pending_velocity if _has_pending_velocity else _current_velocity()
	_has_pending_velocity = false
	
	_state[s] = state
	_ticks[s] = t
	_count += 1

	if hit_kind >= 0: world.character_collided_bullet.emit(id, hit_kind)
	return hit_kind >= 0

## Gets the current velocity
func _current_velocity() -> Vector2i: return _velocities[_slot(_count - 1)] if _count > 0 else _last_velocity

## Sets the velocity of the player on tick [param t], with
## velocity [param v].
func set_velocity(t: int, v: Vector2i) -> void:
	_has_pending_velocity = true
	_pending_velocity = v

# Utility to move wrt the border
func _move_constrain(pos: Vector2, delta: Vector2) -> Vector2i:
	var next_pos = pos + delta
	return Vector2i(next_pos.clamp(-border_size, border_size))

# Gets rid of the oldest element in the ring buffer and that'll be our
# initial position + velocity to step from 
func _remove_oldest() -> void:
	var s = _head
	_last_position = _move_constrain(_last_position, _last_velocity * (_ticks[s] - _last_timestep))
	_last_timestep = _ticks[s]
	_last_velocity = _velocities[s]
	_last_state = _state[s]
	_head = (_head + 1) & MASK
	_count -= 1

## Called on reconciliation, only set the active
## buffer during tick [param t].
func rollback(t: int) -> void:
	while _count > 0 and _ticks[_slot(_count - 1)] >= t:
		_count -= 1

	# anything queued for a step we're throwing away goes too
	_writes.clear()
	_has_pending_velocity = false

## Remove frames before tick [param t]
func prune_before(t: int) -> void:
	var n = 0
	while n < _count and _ticks[_slot(n)] < t:
		n += 1

	if n < PRUNE_MIN_AMOUNT: return
	for i in n:
		_remove_oldest()

## Gets the current state of the player
func _current() -> int: return _state[_slot(_count - 1)] if _count > 0 else _last_state

## Gets the current invincibility timer
func get_invincibility() -> int: return get_byte(_current(), IFRAME_BYTE)

## Checks if our timer for this [param id] is 0
func is_available(id: int) -> bool: return get_byte(_current(), id + 2) == 0

## Gets our current health for this tick
func get_health() -> int: return get_byte(_current(), HP_BYTE)

## Sets a unique timer within the state for this tick.
## This will decrement per tick.
func set_timer(id: int, duration: int) -> void: _writes.append([id + 2, duration])

## Gets the position of the player at tick [param t]
func get_position(t: int) -> Vector2i:
	var pos = _last_position
	var last = _last_timestep
	var vel = _last_velocity

	for i in _count:
		var s = _slot(i)
		if _ticks[s] > t: break
		
		# integrate
		pos = _move_constrain(pos, vel * (_ticks[s] - last))
		last = _ticks[s]
		vel = _velocities[s]
	
	return _move_constrain(pos, vel * (t - last))
