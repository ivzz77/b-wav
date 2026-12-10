class_name Spawner
extends Rollbackable

## Spawns bullets and acts on them.
##
## Override [method pattern], it gets called every step with how many ticks old
## the spawner is. Bullets basically either have a spawn/spawn_polar (so these initialize w/ velocity
## and such), or you can make it use spawn_path for fixed bullet paths
## Also bullets who leave the arena are destroyed
##
## The spawner despawns once it's [member length] ticks old and all of its
## bullets are gone. Bullets are packed ints in [member bullets], in 1/256 pixels.
## magical

enum Kind { CIRCLE, HEART, SMALL, WIDE, CLAW_1, CLAW_2, CLAW_3, CLAW_4, CLAW_5 }

## Collision radius per kind, in pixels
const RADIUS = { Kind.CIRCLE: 12, Kind.HEART: 25, Kind.SMALL: 10, Kind.WIDE: 10,
	Kind.CLAW_1: 10, Kind.CLAW_2: 10, Kind.CLAW_3: 10, Kind.CLAW_4: 10, Kind.CLAW_5: 10 }

## Grace period before they can actually hit you
const SPAWN_GRACE = 6
const GLOW = -1

## Their bullets draw on top of ours (this much higher z), so you can always see what's coming at you
const THEIRS_Z = 1

static var pools: Dictionary[int, ObjectPool] = {}
static var their_pools: Dictionary[int, ObjectPool] = {}
static var _pool_parent: Node2D

## Since bullets are 7-tuples (x, y, vx, vy, kind, born, path)
const STRIDE = 7

# Parameters from spawning
var player = -1
var origin = Vector2.ZERO
var angle = 0.0
var length = 1

# rollback babyy
var bullets = PackedInt32Array()
var paths = []

func _init(by: Character = null, facing: float = 0.0) -> void:
	rollback_fields = [ "bullets", "paths" ]
	angle = facing
	if by != null:
		player = by.player
		origin = by.get_position()

## Spawn and steer bullets. [param age] is ticks since we spawned.
func pattern(_age: int) -> void:
	pass

func tick(t: int) -> void:
	var age = t - spawned_at
	pattern(age)
	_move(t + 1)
	if age >= length and bullets.is_empty(): World.despawn(self)

## Basically just hash all of the bullet stuff we have so far and hope they are teh same
func state() -> Array:
	return [ bullets ]

# Move everything to be on game tick [param t]. Stuff beyond the arena is gone
func _move(t: int) -> void:
	var edge_x = (World.ARENA.x + World.BULLET_MARGIN) * World.POS_SUBDIV
	var edge_y = (World.ARENA.y + World.BULLET_MARGIN) * World.POS_SUBDIV
	var i = 0
	while i < bullets.size():
		var nx = bullets[i] + bullets[i + 2]
		var ny = bullets[i + 1] + bullets[i + 3]
		if bullets[i + 6] >= 0:
			# oh dang we actually have a path to follow
			var p = _fixed(paths[bullets[i + 6]].call(t - bullets[i + 5]))
			nx = p.x
			ny = p.y
			bullets[i + 2] = nx - bullets[i]
			bullets[i + 3] = ny - bullets[i + 1]

		if absi(nx) > edge_x or absi(ny) > edge_y:
			_free_at(i)
			continue

		bullets[i] = nx
		bullets[i + 1] = ny
		i += STRIDE

# Delete by swapping last member and ith member
func _free_at(i: int) -> void:
	var last = bullets.size() - STRIDE
	for k in range(STRIDE): bullets[i + k] = bullets[last + k]
	bullets.resize(last)

# Helper utility for fixed pt to pixels onscreen
static func _fixed(pixels: Vector2) -> Vector2i:
	return Vector2i(roundi(pixels.x * World.POS_SUBDIV), roundi(pixels.y * World.POS_SUBDIV))

## Spawns a bullet [param offset] away from [member origin] moving at
## [param velocity] (pixels/tick), rotated by [member angle]
func spawn(offset: Vector2, velocity: Vector2, kind: int) -> void:
	var r = deg_to_rad(angle)
	var p = _fixed(origin + offset.rotated(r))
	var v = _fixed(velocity.rotated(r))
	bullets.append_array(PackedInt32Array([ p.x, p.y, v.x, v.y, kind, World.game_tick, -1 ]))

## Spawns a bullet going [param direction] degrees (on top of [member angle]) at
## [param speed] pixels per tick, starting [param distance] pixels out
func spawn_polar(direction: float, speed: float, kind: int, distance: float = 0.0) -> void:
	var d = Vector2.from_angle(deg_to_rad(direction))
	spawn(d * distance, d * speed, kind)

## Spawns a bullet on a fixed path. [param path] is
## [code]func(t: int) -> Vector2[/code], where it is [code]t[/code] ticks after
## spawning, in pixels around [member origin] and rotated by [member angle]
## (basically that angle is fixed, so shenanigans like homing dont work)
func spawn_path(path: Callable, kind: int) -> void:
	var r = deg_to_rad(angle)
	var o = origin
	var placed = func(t: int) -> Vector2: return o + path.call(t).rotated(r)
	paths.append(placed)

	var p = _fixed(placed.call(0))
	var next = _fixed(placed.call(1))
	bullets.append_array(PackedInt32Array([ p.x, p.y, next.x - p.x, next.y - p.y, kind, World.game_tick, paths.size() - 1 ]))

## How many bullets we have
func count() -> int: return bullets.size() / STRIDE

## Get the position of bullet n
func get_position(n: int) -> Vector2: return Vector2(bullets[n * STRIDE], bullets[n * STRIDE + 1]) / World.POS_SUBDIV

## Get teh velocity of bullet n
func get_velocity(n: int) -> Vector2: return Vector2(bullets[n * STRIDE + 2], bullets[n * STRIDE + 3]) / World.POS_SUBDIV

## Sets bullet [param n]'s velocity in pixels per tick (not rotated).
## Does nothing to bullets on a fixed path.
func set_velocity(n: int, velocity: Vector2) -> void:
	var v = _fixed(velocity)
	bullets[n * STRIDE + 2] = v.x
	bullets[n * STRIDE + 3] = v.y

## Frees bullet [param n] (the last bullet takes its number)
func free_bullet(n: int) -> void:
	_free_at(n * STRIDE)

## First bullet touching a circle at ([param x], [param y]) of [param radius]
## (all 1/256 pixels) on game tick [param t], or -1
func hit_test(x: int, y: int, radius: int, t: int) -> int:
	for i in range(0, bullets.size(), STRIDE):
		if t - bullets[i + 5] < SPAWN_GRACE: continue
		var r = radius + RADIUS.get(bullets[i + 4], 8) * World.POS_SUBDIV
		var dx = bullets[i] - x
		var dy = bullets[i + 1] - y
		if dx * dx + dy * dy <= r * r: return i / STRIDE
	return -1

## Starts fresh pools under [param parent], call this before adding any (also makes the glow)
static func init_pools(parent: Node2D) -> void:
	_pool_parent = parent
	pools.clear()
	their_pools.clear()

	# glow time kek
	var glow = Sprite2D.new()
	glow.texture = preload("res://assets/sprites/glow.png")
	glow.modulate = Color(220.0 / 255.0, 110.0 / 255.0, 165.0 / 255.0, 1.0)
	add_bullet_pool(GLOW, glow)

## Draws bullets of [param kind] (a [enum Kind]) with [param sprite]
static func add_bullet_pool(kind: int, sprite: Sprite2D, reserve: int = 256) -> void:
	pools[kind] = ObjectPool.new(sprite, _pool_parent)
	pools[kind].reserve(reserve)

	# same thing again for theirs, just a layer up
	var above = sprite.duplicate()
	above.z_index += THEIRS_Z
	their_pools[kind] = ObjectPool.new(above, _pool_parent)
	their_pools[kind].reserve(reserve)
	above.free()

func render(t: int) -> void:
	if not is_alive(): return
	var ours = player == World.local_id
	var layer = pools if ours else their_pools
	var glow_pool: ObjectPool = layer.get(GLOW, null)

	# theirs get tinted like their character, so it's easy to tell whose is whose
	var tint = Color.WHITE if ours else Character.REMOTE_TINT
	for i in range(0, bullets.size(), STRIDE):
		var pool: ObjectPool = layer.get(bullets[i + 4], null)
		if pool == null: continue

		var x = bullets[i] >> World.FP_SHIFT
		var y = bullets[i + 1] >> World.FP_SHIFT
		var rotation = rad_to_deg(atan2(bullets[i + 3], bullets[i + 2]))
		var age = t - bullets[i + 5]
		glow_pool.draw_bullet(x, y, rotation, age, tint)
		pool.draw_bullet(x, y, rotation, age, tint)
