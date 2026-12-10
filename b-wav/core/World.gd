class_name World

## Handles the entire game's simulation.
## The simulation ONLY has entities (characters, spawners and their bullets, rounds...).
## These are stepepd at a fixed rate and are able to be rwound. Find them with [method query].
##
## It is a static class, there is only one world, so call [method reset] before
## every match.
##
## Everything changing is a [Rollbackable], so rollback is one loop.
## Also, there are two clocks.
## [method get_tick] is the networking clock and goes forward beyond hitstop
## [method get_game_tick] is the current ingame time clock and stops at hitstop
##
## For local play, use [method set_input] on both players, and [method simulate] once per tick.
## Please note that [NetworkWorld] does the same (hopefully atleast, lmao.)
## magical

const MAX_ROLLBACK = 64
const HISTORY = MAX_ROLLBACK + 1
const NEVER = 0x7fffffff

const TPS = 100
# should reflect godot project settings tbh
## Since we're doing fixed point, we'll let positions and velocities be 1/256s of a pixel
const FP_SHIFT = 8
const POS_SUBDIV = 1 << FP_SHIFT



## Half of the arena size in **pixels**!!!
const ARENA = Vector2i(920, 500)
# how far offscreen to despawn bullet
const BULLET_MARGIN = 256



const HITSTOP_TICKS = 50




const NONE = Vector3i.ZERO




## Emitted after every step (also during resim)
static var post_tick: Event = Event.new()
static var player_hit: Event = Event.new()

# suppose this is actually pooled
static var entities: Array[Rollbackable] = []


# Tracking current state...
static var tick = 0
static var game_tick = 0
static var hit_mask = 0

# Also stuff between clients
static var local_id = 0
static var peer_id = 1

static var _in_step = false
static var _freeze_until = -NEVER
static var _inputs = [ NONE, NONE ]

# for rollback history
static var _history = []



## Utility for checking if in hitstop
static func is_frozen() -> bool: return tick < _freeze_until
static func get_hitstop_left() -> int: return maxi(_freeze_until - tick, 0)
static func ticks_since_hitstop() -> int: return tick - _freeze_until

## Freezes the entire game for [param x] ticks.
static func freeze_for(x: int) -> void: _freeze_until = tick + x + 1



## Every living entity that's a [param type] (subclasses count), like [code]World.query(Spawner)[/code]
static func query(type: Variant) -> Array:
	return entities.filter(func(entity): return is_instance_of(entity, type) and entity.is_alive())

## [param id]'s character, or null
static func player(id: int) -> Character:
	for character in query(Character):
		if character.player == id: return character
	return null

## Adds [param entity] real quick into thy world
static func spawn(entity: Rollbackable) -> void:
	entity.spawned_at = game_tick + 1 if _in_step else game_tick
	entities.append(entity)
	entity.remember(entity.spawned_at)

## Takes [param entity] out of the world (for this tick lo)
static func despawn(entity: Rollbackable) -> void:
	if entity.is_alive(): entity.despawned_at = game_tick + 1 if _in_step else game_tick


## Set the input of player [param player] at this step
static func set_input(player: int, input: Vector3i) -> void:
	_inputs[player] = input


# in local play will just be called every tick
## Simulate the next tick (or wait, if we're in hitstop.. LOL)
static func simulate() -> void:
	if _history.is_empty():
		_history.resize(HISTORY)
		record()

	if not is_frozen(): step()
	tick += 1
	record()
	post_tick.fire([])

## Steps the simulation by one tick
static func step() -> void:
	_in_step = true

	# so set the player's inputs
	var characters = query(Character)
	for character in characters: character.apply_input(_inputs[character.player])

	# and then check if entities sapwned (also we use shallow cpy to keep refs)
	# bruhhhh be so fr
	# copying the entire entities list 
	# well at least we know it works & doesn't lag 
	for entity in entities.duplicate():
		if entity.is_alive(): entity.tick(game_tick)


	var hits = 0
	for character in characters:
		if character.check_hits(game_tick + 1): hits |= 1 << character.player


	game_tick += 1
	_in_step = false

	# freeze for the next hitstop if someone got hit
	if hits != 0:
		player_hit.fire([ hits ])
		freeze_for(HITSTOP_TICKS)
		hit_mask = hits

	for entity in entities:
		if entity.is_alive(): entity.remember(game_tick)

	# ight, u cant rollback so cya!! :3
	var limit = game_tick - MAX_ROLLBACK - 1
	for entity in entities:
		if entity.despawned_at <= limit: entity.destroyed()
	entities.assign(entities.filter(func(entity): return entity.despawned_at > limit))





## Records the tick, freeze timer, and hit mask
static func record() -> void:
	_history[tick % HISTORY] = [ game_tick, _freeze_until, hit_mask ]

## Rewinds to tick [param past_tick]. The next [method simulate] simulates
## [code]past_tick + 1[/code]. Returns false if that's too far back.
static func rollback(past_tick: int) -> bool:
	if past_tick > tick or past_tick < tick - MAX_ROLLBACK: return false # kek too far
	if past_tick < tick:
		# kay, use the stuff we had previously for this tick
		var saved = _history[past_tick % HISTORY]
		game_tick = saved[0]
		_freeze_until = saved[1]
		hit_mask = saved[2]
	tick = past_tick

	# do destruction if they didn't exist back then
	for entity in entities:
		if entity.spawned_at > game_tick: entity.destroyed()

	# kay, just now get the entities who spawned in during this time
	entities.assign(entities.filter(func(entity): return entity.spawned_at <= game_tick))
	for entity in entities:
		# and then see if we can get rid of em or restore them
		if entity.despawned_at > game_tick: entity.despawned_at = NEVER
		if entity.is_alive(): entity.restore(game_tick)
	return true

## Hashes the entire world for desync checking
static func state_hash() -> int:
	var all = [ game_tick, _freeze_until, hit_mask ]
	for entity in entities:
		if entity.is_alive(): all.append(entity.state())
	return hash(all)

## Clears out the entire world
static func reset() -> void:
	for entity in entities: entity.destroyed()
	post_tick.clear()
	entities.clear()
	hit_mask = 0
	tick = 0
	game_tick = 0

	_in_step = false
	_freeze_until = -NEVER
	_inputs = [ NONE, NONE ]
	_history.clear()
