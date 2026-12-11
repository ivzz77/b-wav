class_name Character
extends Rollbackable

## A player. Also handles movement and rendering
## simultaneously because we can do that now.
## implementation by magical :3

enum Action { FOCUSING = 1, ATTACK = 2, SPECIAL = 4, BRUSH = 8, BEAM = 16, CLAW = 32 }

const MAX_STOCKS = 3
const MAX_HEALTH = 3
const IFRAMES = 30
const HP_BYTE = 0
const IFRAME_BYTE = 1

const HIT_RADIUS = 6
const BODY_RADIUS = 10

const ASSET_DIR = "res://assets/sprites/"
const FPS = 30
const SMOOTH_HALF_LIFE = 0.08
const SNAP_DISTANCE = 200.0

## How many ticks the hit vfx takes to fade once hitstop ends
const VFX_FADE_TICKS = 20.0

## How a character that isn't you gets tinted
const REMOTE_TINT = Color(0.6, 0.8, 1.0)
const HOST_TINT = Color(0.863, 0.431, 0.647, 1.0)
const TOTAL_BLINKS = 7.5

class AnimationData:
	## Admittedly, this is so stupidly easy after doing GPU animations.
	## Kind of nice really, lol.

	var textures: Array[Texture2D] = []
	var offsets = PackedInt32Array()
	var length = 0
	var loop = false

	func _init(files: Array, frame_offsets: Array, frames: int, looped: bool = false) -> void:
		assert(files.size() == frame_offsets.size(), "need one offset per texture")
		assert(not files.is_empty() and frame_offsets[0] == 0, "first offset must be 0")
		assert(frame_offsets.back() < frames, "offsets must fit inside the length")

		# load everything up front
		for file in files: textures.append(load(ASSET_DIR + file))
		offsets = PackedInt32Array(frame_offsets)
		length = frames
		loop = looped

	## Texture at [param frame] frames since the animation started
	func texture_at(frame: int) -> Texture2D:
		frame = posmod(frame, length) if loop else clampi(frame, 0, length - 1)
		var i = offsets.bsearch(frame, false) - 1
		return textures[maxi(i, 0)]

	## One-shots end after [member length] frames
	func is_finished(frame: int) -> bool:
		return not loop and frame >= length

## One Sprite2D per player, the scene hands these over
static var sprites: Array[Sprite2D] = []

# yo who are we
var speed = 600.0 / World.TPS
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
var max_cooldowns = 0
var last_attack = -World.NEVER

## Needs "idle" (looped) and "hurt", plus anything you [method play]
var animations: Dictionary[String, AnimationData] = {}

# drawing stuff, not simulation
var _parent: Node
var _offset = Vector2.ZERO
var _playing = []

## [param _player] is who's controlling us, starting at [param position] (px)
func _init(_player: int = 0, position: Vector2 = Vector2.ZERO) -> void:
	rollback_fields = [ "x", "y", "vx", "vy", "bytes", "actions", "previous_actions", "last_attack", "stocks", "max_cooldowns" ]
	player = _player
	x = roundi(position.x * World.FP)
	y = roundi(position.y * World.FP)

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

	for entity in World.query(Spawner):
		if entity.player == player: continue
		var n = entity.hit_test(x, y, HIT_RADIUS * World.FP, t)
		if n < 0: continue

		# ok we got hit nooo (or yay)
		entity.free_bullet(n)
		bytes = set_byte(bytes, HP_BYTE, get_health() - 1)
		bytes = set_byte(bytes, IFRAME_BYTE, IFRAMES)
		Signals.health_changed.emit()
		return true
	return false

## Go back to full health but you lose a stock
func respawn() -> void:
	stocks -= 1
	bytes = MAX_HEALTH
	bytes = set_byte(bytes, IFRAME_BYTE, IFRAMES * 2)
	Signals.stocks_changed.emit()
	Signals.health_changed.emit()

## Gets the player's current health
func get_health() -> int: return get_byte(bytes, HP_BYTE)

## Get the player's current iframes
func get_iframes() -> int: return get_byte(bytes, IFRAME_BYTE)

## Did we finish counting down from [param timer]?
func is_ready(timer: int) -> bool: return get_byte(bytes, timer + 2) == 0

## Locks timer [param timer] (0..5) for about [param ticks] ticks (rounded up to 4, max is like 1020)
func set_cooldown(timer: int, ticks: int) -> void:
	max_cooldowns = set_byte(max_cooldowns, timer, ceili(ticks / 4.0))
	bytes = set_byte(bytes, timer + 2, ceili(ticks / 4.0))

## Gets the cooldown for [param timer] in ticks (make sure to use World.TPS to convert to a ratio)
func get_cooldown(timer: int) -> int: return get_byte(bytes, timer + 2)

## Gets the cooldown alpha from [0..1] as a scalar. Used for UI
func get_cooldown_scalar(timer: int) -> float:
	var byte = get_byte(max_cooldowns, timer)
	var beta = float(get_byte(bytes, timer + 2)) / float(maxi(byte, 1))
	return 1.0 - beta

## Where we are in px
func get_position() -> Vector2: return Vector2(x, y) / World.FP

## Ight this our opp (null once they're out)
func opponent() -> Character: return World.player(1 - player)

## Helper to help aim towards our opponent
func aim() -> float: return rad_to_deg((opponent().get_position() - get_position()).angle())

## Plays one-shot [param name] from this game tick. Doesn't do any other external stuff
func play(name: String) -> void:
	assert(animations.has(name), "Character.play(): no animation called %s" % [name])
	_playing = [ name, World.game_tick ]

## A rollback moved us by -[param delta], so the sprite eases into where we really are
func smooth(delta: Vector2) -> void:
	_offset += delta
	if _offset.length() > SNAP_DISTANCE: _offset = Vector2.ZERO

func create(parent: Node) -> void:
	_parent = parent

func destroyed() -> void:
	super()
	if player < sprites.size() and sprites[player] != null: sprites[player].visible = false

func render(t: int) -> void:
	if player >= sprites.size() or sprites[player] == null: return
	var sprite = sprites[player]
	sprite.visible = is_alive()
	if not is_alive(): return

	# for thy player interpolator
	_offset *= pow(0.5, _parent.get_process_delta_time() / SMOOTH_HALF_LIFE)
	var position = get_position()
	sprite.global_position = position + _offset
	if opponent() != null: sprite.flip_h = position.x > opponent().get_position().x

	# hurt plays from when hitstop started yay
	var hitstop = World.get_hitstop_left()
	var since = float(World.ticks_since_hitstop()) + Engine.get_physics_interpolation_fraction()
	var was_hit = ((World.hit_mask >> player) & 1) == 1
	var hurt_frame = _frames(World.ticks_since_hitstop() + World.HITSTOP_TICKS)
	var hurt = was_hit and not animations["hurt"].is_finished(hurt_frame)
	sprite.z_index = 99
	sprite.texture = animations["hurt"].texture_at(hurt_frame) if hurt else _pick_texture(t)

	# vfx low taper faaade
	var vfx = 0.0
	if was_hit and hitstop > 0: vfx = 1.0
	elif was_hit and since < VFX_FADE_TICKS: vfx = 1.0 - since / VFX_FADE_TICKS
	if sprite.has_node("HitVfx"): sprite.get_node("HitVfx").self_modulate.a = vfx

	# i-frames blink once we're moving again
	var tint = Color.WHITE if player == 0 else REMOTE_TINT
	if hitstop == 0 and get_iframes() != 0: tint /= _invuln_transparency(IFRAMES - get_iframes())
	sprite.self_modulate = tint

func _pick_texture(t: int) -> Texture2D:
	if not _playing.is_empty():
		var anim: AnimationData = animations[_playing[0]]
		var frame = _frames(t - _playing[1])

		# rolled back to before it started? then it never happened
		if frame >= 0 and not anim.is_finished(frame): return anim.texture_at(frame)
		_playing = []
	return animations["idle"].texture_at(_frames(t))

# Game ticks to 30 fps frames (sorry lol)
static func _frames(ticks: int) -> int:
	return floori(ticks * FPS / float(World.TPS))

## Transparency system we use
static func _invuln_transparency(ticks: int) -> float:
	var t = clampf(float(ticks) / float(IFRAMES), 0.0, 1.0)
	var phase = TOTAL_BLINKS * pow(t, 1.5)
	return 0.1 if fmod(phase, 1.0) < 0.5 else 1.0
