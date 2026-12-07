class_name Character
extends Rollbackable

## A player. Moves from its input, counts its timers down, takes hits, and calls
## [method act] while a button is held, which is where each character's own
## logic goes (see characters/Kat.gd).
##
## Health, i-frames and 6 timers are packed one per byte in [member bytes].
## Timers count down every 4th tick.
## implementation by magical :3

enum Action { FOCUSING = 1, ATTACK = 2, SPECIAL = 4, BRUSH = 8, BEAM = 16, CLAW = 32 }

const MAX_STOCKS = 3
const MAX_HEALTH = 3
const IFRAMES = 30
const HP_BYTE = 0
const IFRAME_BYTE = 1

const HIT_RADIUS = 6
const BODY_RADIUS = 10

# yo who are we
var speed = 700.0 / World.TPS
var focus_multiplier = 0.333
var attack_multiplier = 0.5
var player = 0
var stocks = 3

# everything below rolls back
var x = 0
var y = 0
var vx = 0
var vy = 0
var bytes = MAX_HEALTH
var actions = 0
var previous_actions = 0
var last_attack = -World.NEVER

func _init() -> void:
	rollback_fields = [ "x", "y", "vx", "vy", "bytes", "actions", "previous_actions", "last_attack", "stocks" ]

static func get_byte(state: int, n: int) -> int:
	return (state >> (n * 8)) & 0xFF

static func set_byte(state: int, n: int, value: int) -> int:
	var shift = n * 8
	return (state & ~(0xFF << shift)) | (clampi(value, 0, 0xFF) << shift)

## You will override this basically on every step a button is held. So you can do stuff
## like spawners and such
func act(_t: int) -> void:
	pass

## Called by World with this step's (x, y, actions)
func apply_input(input: Vector3i) -> void:
	previous_actions = actions
	actions = input.z

	var multiplier = 1.0
	if (actions & Action.ATTACK) != 0: multiplier = attack_multiplier
	if (actions & Action.FOCUSING) != 0: multiplier = focus_multiplier
	var v = Vector2(input.x, input.y) / World.QUANT * speed * multiplier * World.FP
	vx = roundi(v.x)
	vy = roundi(v.y)

func tick(t: int) -> void:
	# every fourth tick we decrement iframes
	if t % 4 == 0:
		for i in range(1, 8): bytes = set_byte(bytes, i, get_byte(bytes, i) - 1)

	var edge = (World.ARENA - Vector2i.ONE * BODY_RADIUS) * World.FP
	x = clampi(x + vx, -edge.x, edge.x)
	y = clampi(y + vy, -edge.y, edge.y)

	if ((actions & ~Action.FOCUSING) != 0 && Round.is_fighting()): act(t)

## Called by World after everything moved. Takes one hit from someone else's
## bullets (which gets freed) and returns true if we got hit.
func check_hits(t: int) -> bool:
	if get_iframes() != 0: return false
	if not Round.is_fighting(): return false

	for entity in World.entities:
		if not entity is Spawner or not entity.is_alive() or entity.player == player: continue
		var n = entity.hit_test(x, y, HIT_RADIUS * World.FP, t)
		if n < 0: continue

		# ok we got hit nooo (or yay)
		entity.free_bullet(n)
		bytes = set_byte(bytes, HP_BYTE, get_health() - 1)
		bytes = set_byte(bytes, IFRAME_BYTE, IFRAMES)
		return true
	return false

## Go back to full health but you lose a stock
func respawn() -> void:
	stocks -= 1
	bytes = MAX_HEALTH
	bytes = set_byte(bytes, IFRAME_BYTE, IFRAMES * 2)

## Gets the player's current health
func get_health() -> int: return get_byte(bytes, HP_BYTE)

## Get the player's current iframes
func get_iframes() -> int: return get_byte(bytes, IFRAME_BYTE)

## Did we finish counting down from [param timer]?
func is_ready(timer: int) -> bool: return get_byte(bytes, timer + 2) == 0

## Locks timer [param timer] (0..5) for about [param ticks] ticks (rounded up to 4, max is like 1020)
func set_cooldown(timer: int, ticks: int) -> void: bytes = set_byte(bytes, timer + 2, ceili(ticks / 4.0))

## Gets the cooldown for [param timer] in ticks (make sure to use World.TPS to convert to a ratio)
func get_cooldown(timer: int) -> void: return get_byte(bytes, timer + 2)

## Where we are in px
func get_position() -> Vector2: return Vector2(x, y) / World.FP

## Ight this our opp
func opponent() -> Character: return World.characters[1 - player]

## Helper to help aim towards our opponent
func aim() -> float: return rad_to_deg((opponent().get_position() - get_position()).angle())
