class_name World
extends PhysicsEngine

const FLAG_DYNAMIC_BULLET = 1 << 62
const MAX_ROLLBACK = 64
const NEVER = 0x7fffffff
const LOCAL_BITS = 20
const TPS = 60

## How long the world freezes when someone gets hit
const HITSTOP_TICKS = 30
const HISTORY = MAX_ROLLBACK + 1

## Implementation of the physics engine, processing motion and collisions.
## The physics engine is responsible for all entity motion and collision
## interactions. It also owns all data representing location and motion within
## the world. To create entities, a [GameLogic] script should call the methods
## available on this interface (with some exceptions). That script does not need
## to store any position data, be tasked with moving each entity every tick, or
## implement any collision code.
##
## There's two clocks in here. [method get_tick] is the network clock and always
## moves forward, [member ingame_tick] is game time and stops during hitstop.
## Characters, attacks, bullets, timers are on game time so yeah
## implementation by magical
## backend design created by beam, also added some of my own stuff to :3

# Used to identify our main objects easily
var _bullet_array: IntervalArray = IntervalArray.new()
var _attack_array: IntervalArray = IntervalArray.new()
var _characters: Dictionary[int, Character] = {}

## Game time, only moves when we aren't in hitstop
var ingame_tick: int = 0

var _tick: int = 0
var _in_step: bool = false

# Hitstop state, rolled back alongside everything else
var _freeze_until: int = -NEVER
var _frozen_mask: int = 0
var _frozen_step: bool = false

# What game time + hitstop looked like at every recent tick, so rollback
# knows where to put them back to
var _hist_ingame = PackedInt64Array()
var _hist_freeze = PackedInt64Array()
var _hist_mask = PackedInt64Array()

# Spawn counters for the current stamp only (k in the token layouts)
var _count_stamp: int = -1
var _counts: Dictionary[int, int] = {}
var _counts_dirty: bool = false

# Timers from create_timer(), sorted by when they fire
var _timers: Array = []

## A callback that fires on some game tick, made through [method World.create_timer]
class WorldTimer:
	var fire_at: int
	var created: int
	var order: int
	var callback: Callable

	func _init(_fire_at: int, _created: int, _order: int, _callback: Callable) -> void:
		fire_at = _fire_at
		created = _created
		order = _order
		callback = _callback

## Local ID is the local player
var local_id: int = 0

## Remote ID is the player who is hosting the server
var remote_id: int = 1

# Returns the "effective tick" (in game time) that we'll write into
func _stamp() -> int:
	return ingame_tick + 1 if _in_step and not _frozen_step else ingame_tick

# Returns how many things [param key] already spawned
func _next_k(stamp: int, key: int) -> int:
	# It's the current tick, so just bump the current tick lol
	if stamp == _count_stamp: return _bump(key)

	_count_stamp = stamp
	_counts.clear()

	# Since we don't need to retrack anything, this is fine
	if not _counts_dirty: return _bump(key)

	# Since the counts (from some previous reconcilation) changed
	# we have to reevaluate
	_counts_dirty = false
	for attack in _attack_array.ending_after(stamp - 1):
		if attack.start == stamp: _bump((attack.owner + 1) & 0xFF)

	for bullet in _bullet_array.ending_after(stamp - 1):
		if bullet.start == stamp: _bump(0x100 | ((bullet.owner + 1) & 0xFF))

	for timer in _timers:
		if timer.created == stamp: _bump(0x200)

	return _bump(key)

# Increment the current counts of tick [param key] by one
func _bump(key: int) -> int:
	var k: int = _counts.get(key, 0)
	_counts[key] = k + 1

	return k

# Find annotation [param field] in the corresponding tick
func _find(array: IntervalArray, field: String, value: int, t: int) -> Variant:
	for obj in array.query(t):
		if obj.get(field) == value: return obj
	return null

# Remember game time + hitstop for the tick we just reached
func _record_history() -> void:
	if _hist_ingame.is_empty():
		_hist_ingame.resize(HISTORY)
		_hist_freeze.resize(HISTORY)
		_hist_mask.resize(HISTORY)

	var i = _tick % HISTORY
	_hist_ingame[i] = ingame_tick
	_hist_freeze[i] = _freeze_until
	_hist_mask[i] = _frozen_mask

# sort timers by when they fire, then when they were made from the order
static func _timer_less(a: WorldTimer, b: WorldTimer) -> bool:
	if a.fire_at != b.fire_at: return a.fire_at < b.fire_at
	if a.created != b.created: return a.created < b.created
	return a.order < b.order

## Calls [param callback] [param duration] game ticks from now. The callback MUST
## take the world as its only parameter, so capture anything else in the lambda.
## Timers get rolled back like everything else and wait out hitstop.
func create_timer(duration: int, callback: Callable) -> void:
	var stamp = _stamp()

	# never earlier than the next step, otherwise it'd never fire
	var fire_at = maxi(stamp + duration, ingame_tick + 1)
	var timer = WorldTimer.new(fire_at, stamp, _next_k(stamp, 0x200), callback)
	_timers.insert(_timers.bsearch_custom(timer, _timer_less, false), timer)

# Fires every timer due on game tick [param at], including ones those timers make
func _fire_timers(at: int) -> void:
	var probe = WorldTimer.new(at, -NEVER, 0, Callable())
	var i = _timers.bsearch_custom(probe, _timer_less, true)
	while i < _timers.size() and _timers[i].fire_at == at:
		_timers[i].callback.call(self)
		i += 1

## Returns the current tick (the tick most recently simulated).
func get_tick() -> int:
	return _tick

## Returns the current game time, which doesn't move during hitstop
func get_game_tick() -> int:
	return ingame_tick

## Is the step we're about to simulate frozen?
func is_frozen() -> bool:
	return _tick < _freeze_until

## Ticks of hitstop left, 0 if the world is running
func get_hitstop_left() -> int:
	return maxi(_freeze_until - _tick, 0)

## Who got hit in the latest hitstop, bit [code]1 << id[/code] per character
func get_hitstop_mask() -> int:
	return _frozen_mask

## Ticks since the latest hitstop ended (negative while it's still going)
func get_ticks_since_hitstop() -> int:
	return _tick - _freeze_until

## Spawns a new character. Returns a Token representing that character.
## Characters have no rotation
func spawn_character(type: int, id: int, position: Vector2i) -> int:
	# Stamp when this character respawned
	var stamp = _stamp()
	var character = Character.new(type, position, stamp)

	character.id = id
	character.spawned_at = stamp
	character.despawned_at = NEVER

	_characters[id] = character
	character_respawned.emit(id)

	return id

## Despawn a character. This entity will no longer simulate and may be destroyed
## in the near future.
func despawn_character(id: int) -> void:
	assert(_characters.has(id), "despawn_character(): character does not exist!")
	if _characters[id].despawned_at != NEVER: return

	# Stamp when this character despawned
	_characters[id].despawned_at = _stamp()
	character_despawned.emit(id)

## Spawns a new attack. Returns a Token representing that attack. The starting
## position and rotation of the new attack is [param pose], where [Vector3i.x]
## and [Vector3i.y] are x- and y-position, and [Vector3i.z] is rotation in
## degrees.
func spawn_attack(kind: int, owner: int, pose: Vector3i) -> int:
	var stamp = _stamp()
	var owner_bits = (owner + 1) & 0xFF
	var instance = PatternData.create_pattern(kind, owner, pose)

	# We use a unique attack id w/ (stamp, owner, k) so it doesnt collide with previous rollback
	# and is deterministic
	instance.id = (stamp << 16) | (owner_bits << 8) | _next_k(stamp, owner_bits)
	instance.start = stamp
	_attack_array.insert(instance, stamp, stamp + instance.length)

	return instance.id

## Spawns a new bullet. Returns a Token representing that bullet. The path that
## this bullet follows is [param path], which MUST depend on the physics state.
## Moreover, dynamic bullets must control their own destruction.
func spawn_bullet(owner: int, instance: BulletInstance) -> int:
	var stamp = _stamp()
	var owner_bits = (owner + 1) & 0xFF
	var k = _next_k(stamp, 0x100 | owner_bits)

	instance.token = FLAG_DYNAMIC_BULLET | (stamp << 24) | (owner_bits << 16) | k
	instance.owner = owner
	instance.start = stamp
	instance.end = NEVER

	_bullet_array.insert(instance, stamp, NEVER)
	return instance.token

## Despawn a bullet. This entity will no longer simulate and may be destroyed
## in the near future.
func despawn_bullet(bullet_token: int) -> void:
	var stamp = _stamp()
	if (bullet_token & FLAG_DYNAMIC_BULLET) != 0:
		# Dynamic bullet path, mark what we're deleting and proceed!
		var bullet = _find(_bullet_array, "token", bullet_token, stamp)
		if bullet == null: return
		_set_stray_end(bullet, stamp)
	else:
		# Mark deletion within the data structure
		var attack = _find(_attack_array, "id", bullet_token >> LOCAL_BITS, stamp)
		if attack == null: return
		attack.set_bullet_despawn(bullet_token & ((1 << LOCAL_BITS) - 1), stamp)
	bullet_despawned.emit(bullet_token)

func _set_stray_end(bullet: BulletInstance, end: int) -> void:
	# Removes the dynamic bullet from the array (for now)
	_bullet_array.remove(bullet)
	_bullet_array.insert(bullet, bullet.start, end)

	bullet.end = end

## Simulate the next tick. Positions of all entities are updated first, then
## signals are emitted. Signal [signal post_tick] is always emitted following
## this method and any other signals.
func simulate() -> void:
	if _hist_ingame.is_empty(): _record_history()

	_frozen_step = is_frozen()
	_in_step = true
	if not _frozen_step:
		for character in _characters.values():
			character.remember_skills(ingame_tick)
	before_character_tick.emit()

	# Hitstop! Nothing moves, only the network clock keeps going
	if not _frozen_step:
		var hit_mask = 0
		for id in _characters:
			var character = _characters[id]
			if character.despawned_at != NEVER: continue

			# Since this character didn't despawn yet, we'll tick you.
			# tick() tells us if you got hit, which freezes everyone
			if character.tick(ingame_tick, self): hit_mask |= 1 << id
			character.prune_before(ingame_tick - MAX_ROLLBACK)

		for character: Character in _characters.values():
			if character.despawned_at == NEVER and character.skill_state != null:
				var start := character.get_position(ingame_tick)
				var end := character.get_position(ingame_tick + 1)
				character.skill_state.advance(ingame_tick + 1, end, end - start, character.base_speed)

		for stray in _bullet_array.query(ingame_tick):
			stray.advance(ingame_tick, self)

		# timers fire on the game tick we're stepping into
		_fire_timers(ingame_tick + 1)
		ingame_tick += 1

		# Freeze the next HITSTOP_TICKS steps
		if hit_mask != 0:
			_freeze_until = _tick + 1 + HITSTOP_TICKS
			_frozen_mask = hit_mask

	_tick += 1
	_in_step = false
	_attack_array.prune_before(ingame_tick - MAX_ROLLBACK)
	_bullet_array.prune_before(ingame_tick - MAX_ROLLBACK)

	# timers that fired before anything we could roll back to are done for good
	var done = 0
	while done < _timers.size() and _timers[done].fire_at < ingame_tick - MAX_ROLLBACK: done += 1
	if done > 0: _timers = _timers.slice(done)

	_record_history()

	post_tick.emit()
	if not _frozen_step: post_game_tick.emit()

## Attempt to rollback to a previous tick. The next call to [method simulate]
## will simulate step [code]past_tick+1[/code]. Returns false if that tick cannot
## be recovered.
func rollback(past_tick: int) -> bool:
	if past_tick < 0 or past_tick > _tick or past_tick < _tick - MAX_ROLLBACK: return false

	# Everything below is in game time, so find what game time was back then
	var past_game = ingame_tick
	if past_tick < _tick:
		var i = past_tick % HISTORY
		past_game = _hist_ingame[i]
		_freeze_until = _hist_freeze[i]
		_frozen_mask = _hist_mask[i]

	# We pretend that anything that started after past_game never happened.
	# Also make sure that we respawn stuff from the previous tick so we can
	# work with them

	# See if we can respawn or despawn the attacks
	for attack in _attack_array.ending_after(past_game):
		if attack.start > past_game:
			_attack_array.remove(attack)
			continue
		for local in attack.undo_despawns_after(past_game):
			bullet_respawned.emit((attack.id << LOCAL_BITS) | local)

	# See if we can respawn or despawn the bullets
	for bullet in _bullet_array.ending_after(past_game):
		if bullet.start > past_game:
			_bullet_array.remove(bullet)
		elif bullet.end != NEVER:
			_set_stray_end(bullet, NEVER)
			bullet.rewind(past_game)
			bullet_respawned.emit(bullet.token)

	# try doing the same for characters too
	for id in _characters.keys():
		var character = _characters[id]
		if character.spawned_at > past_game:
			_characters.erase(id)
			continue
		elif character.despawned_at != NEVER and character.despawned_at > past_game:
			# Alright, respawn the player then.
			character.despawned_at = NEVER
			character_respawned.emit(id)
		if past_game < ingame_tick:
			character.restore_skills(past_game)
		character.rollback(past_game)

	# ok also just filter timers to make sure they still exist
	_timers = _timers.filter(func(timer): return timer.created <= past_game)

	_count_stamp = -1
	_counts_dirty = true
	ingame_tick = past_game
	_tick = past_tick
	return true

## Check if a character [param id]'s timer in [param kind] from [0..5] is available.
func get_character_available(id: int, kind: int) -> bool:
	var character: Character = _characters.get(id)
	if character == null: return false
	return character.is_available(kind)

## Gets what kind of character [param id] is (the type it was spawned with)
func get_character_kind(id: int) -> int:
	var character: Character = _characters.get(id)
	if character == null: return -1
	return character.kind

func get_skill_state(id: int) -> CharacterSkillState:
	var character: Character = _characters.get(id)
	return character.skill_state if character != null and character.despawned_at == NEVER else null

## Turns an input (x, y, actions) into character [param id]'s velocity
func get_character_velocity_of(id: int, input: Vector3i) -> Vector2i:
	var character: Character = _characters.get(id)
	if character == null: return Vector2i.ZERO
	var velocity := character.velocity_of(input)
	if character.skill_state != null:
		var multiplier := character.skill_state.movement_multiplier(ingame_tick, input.z)
		return Vector2i((Vector2(velocity) * multiplier).round())
	return velocity

## Returns character [param id]'s invincibility timer
func get_character_invincibility(id: int) -> int:
	var character: Character = _characters.get(id)
	if character == null: return 0
	return character.get_invincibility()

## Gets the character's entire state enum. Mostly will be used for internal book-keeping
func get_character_state(id: int) -> int:
	var character: Character = _characters.get(id)
	if character == null: return 0
	return character._current()

## Sets a character's cooldown on timer [param kind] for [param duration] * 4 ticks.
## I do the x4 so we can still encapsulate long delays
func set_character_timer(id: int, kind: int, duration: int) -> void:
	var character: Character = _characters.get(id)
	if character == null: return
	character.set_timer(kind, duration)

## Get a character's current location this tick.
func get_character_position(id: int) -> Vector2i:
	var character: Character = _characters.get(id)
	if character == null: return Vector2i.ZERO
	return character.get_position(mini(ingame_tick, character.despawned_at))

## Gets the character's health
func get_character_health(id: int) -> int:
	var character: Character = _characters.get(id)
	if character == null: return 0
	return character.get_health()

## Change a character's current velocity. Must be set to create character motion
## as characters do not move on their own. Set velocity following signal
## [signal before_character_tick] to minimize input latency.
func set_character_velocity(id: int, velocity: Vector2i) -> void:
	_characters[id].set_velocity(_stamp(), velocity)

## Outputs all bullet positions in [param out_pos], rotations in [param out_rot],
## types in [param out_type], and ages in [param out_age] for this current tick.
## [param mask] can either be 0x0 (client), 0x1 (peer), 0x2 (both).
## Note: [param out_pos] stores XY per bullet
## Returns true if this operation was successful, returns false otherwise.
func query_bullets(out_pos: PackedInt32Array, out_rot: PackedFloat32Array, out_type: PackedInt32Array, out_age: PackedInt32Array, mask: int = 0x2) -> bool:
	out_pos.clear()
	out_rot.clear()
	out_type.clear()
	out_age.clear()

	var fallback = mask == 0x2
	for obj in _attack_array.query(ingame_tick):
		var attack = obj as PatternData.PatternInstance
		if (fallback or attack.owner == mask): attack.rollback(ingame_tick, out_pos, out_rot, out_type, out_age)

	for obj in _bullet_array.query(ingame_tick):
		var attack = obj as BulletInstance
		if (fallback or attack.owner == mask): attack.rollback(ingame_tick, out_pos, out_rot, out_type, out_age)

	return true
