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

enum Kind { CIRCLE, HEART, SMALL, WIDE, CLAW_1, CLAW_2 }

## Collision radius per kind, in pixels
const RADIUS = { Kind.CIRCLE: 12, Kind.HEART: 15, Kind.SMALL: 10, Kind.WIDE: 10 }

## Grace period before they can actually hit you
const SPAWN_GRACE = 12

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
	var edge_x = (World.ARENA.x + World.BULLET_MARGIN) * World.FP
	var edge_y = (World.ARENA.y + World.BULLET_MARGIN) * World.FP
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
	return Vector2i(roundi(pixels.x * World.FP), roundi(pixels.y * World.FP))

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
func get_position(n: int) -> Vector2: return Vector2(bullets[n * STRIDE], bullets[n * STRIDE + 1]) / World.FP

## Get teh velocity of bullet n
func get_velocity(n: int) -> Vector2: return Vector2(bullets[n * STRIDE + 2], bullets[n * STRIDE + 3]) / World.FP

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
		var r = radius + RADIUS.get(bullets[i + 4], 8) * World.FP
		var dx = bullets[i] - x
		var dy = bullets[i + 1] - y
		if dx * dx + dy * dy <= r * r: return i / STRIDE
	return -1
