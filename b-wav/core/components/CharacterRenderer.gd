class_name CharacterRenderer

## Draws the characters the World says that exists
## Handles position smoothing after rollback corrections, facing the other
## player, i-frame blinking, the hit vfx, and picking which animation to show
## magical

const ASSET_DIR = "res://assets/"

const FPS = 30

const SMOOTH_HALF_LIFE = 0.08
const SNAP_DISTANCE = 200.0

## How many ticks the hit vfx takes to fade once hitstop ends
const VFX_FADE_TICKS = 20.0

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

var world: World
var sprites: Array[Sprite2D] = []
var animations: Dictionary[String, AnimationData] = {}

## How a character that isn't you gets tinted
var remote_tint = Color(0.6, 0.8, 1.0)
var total_blinks = 7.5

var _offsets: Array[Vector2] = []
var _playing: Dictionary[int, Array] = {}

## [param _sprites] is one Sprite2D per character id
func _init(_world: World, _sprites: Array) -> void:
	world = _world
	for sprite in _sprites:
		sprites.append(sprite as Sprite2D)
		_offsets.append(Vector2.ZERO)

	animations["attack"] = AnimationData.new([ "kat_claw_1.png", "kat_claw_2.png", "kat_claw_3.png", "kat.png" ], [ 0, 3, 7, 13 ], 15)
	animations["idle"] = AnimationData.new([ "kat.png" ], [ 0 ], 8, true)
	animations["hurt"] = AnimationData.new([ "kat_damaged.png" ], [ 0 ], Character.IFRAMES / 2)
	if world.has_signal("corrected"): world.connect("corrected", _on_corrected)

## Plays one-shot [param name] on character [param id] from this game tick.
## Doesn't do any other external stuff 
func play(id: int, name: String) -> void:
	assert(animations.has(name), "CharacterRenderer.play(): no animation called %s" % [name])
	_playing[id] = [ name, world.get_game_tick() ]

func _on_corrected(id: int, delta: Vector2i) -> void:
	if id >= _offsets.size(): return
	_offsets[id] += Vector2(delta)
	if _offsets[id].length() > SNAP_DISTANCE: _offsets[id] = Vector2.ZERO

# Game ticks to 30 fps frames (sorry lol)
static func _frames(ticks: int) -> int:
	return floori(ticks * FPS / float(World.TPS))

## Transparency system we use
func invuln_transparency(ticks: int) -> float:
	var t = clampf(float(ticks) / float(Character.IFRAMES), 0.0, 1.0)
	var phase = total_blinks * pow(t, 1.5)
	return 0.1 if fmod(phase, 1.0) < 0.5 else 1.0

## Call every frame
func draw(delta: float) -> void:
	var decay = pow(0.5, delta / SMOOTH_HALF_LIFE)
	var game_tick = world.get_game_tick()

	# hitstop info, we also do in between frac so movement is clean :3
	var hit_mask = world.get_hitstop_mask()
	var hitstop = world.get_hitstop_left()
	var since_ticks = world.get_ticks_since_hitstop()
	var since = float(since_ticks) + Engine.get_physics_interpolation_fraction()

	for id in range(sprites.size()):
		var sprite = sprites[id]
		if sprite == null: continue

		# for thy player interpolator
		_offsets[id] *= decay
		var current_pos = world.get_character_position(id)
		var their_pos = world.get_character_position(1 - id)
		sprite.position = Vector2(current_pos) + _offsets[id]
		sprite.flip_h = current_pos.x > their_pos.x

		# hurt plays from when hitstop started yay
		var was_hit = ((hit_mask >> id) & 1) == 1
		var hurt_frame = _frames(since_ticks + World.HITSTOP_TICKS)
		var hurt = was_hit and not animations["hurt"].is_finished(hurt_frame)
		sprite.z_index = 10 if hurt else 0

		if hurt: sprite.texture = animations["hurt"].texture_at(hurt_frame)
		else: sprite.texture = _pick_texture(id, game_tick)

		# vfx low taper faaade
		var vfx = 0.0
		if was_hit and hitstop > 0: vfx = 1.0
		elif was_hit and since < VFX_FADE_TICKS: vfx = 1.0 - since / VFX_FADE_TICKS
		if sprite.has_node("HitVfx"): sprite.get_node("HitVfx").self_modulate.a = vfx

		var tint = Color.WHITE
		if id != world.local_id: tint = remote_tint
		if world.get_character_kind(id) == AttackDatabase.PlayerType.CRO:
			tint *= Color(1.0, 0.52, 0.88)

		# i-frames blink once we're moving again
		var iframes = world.get_character_invincibility(id)
		if hitstop == 0 and iframes != 0: tint /= invuln_transparency(Character.IFRAMES - iframes)
		sprite.self_modulate = tint

func _pick_texture(id: int, game_tick: int) -> Texture2D:
	var skills := world.get_skill_state(id)
	if skills != null:
		var frame := _frames(game_tick - skills.last_attack)
		if frame >= 0 and not animations["attack"].is_finished(frame):
			return animations["attack"].texture_at(frame)
	if _playing.has(id):
		var entry = _playing[id]
		var anim: AnimationData = animations[entry[0]]
		var frame = _frames(game_tick - entry[1])

		# rolled back to before it started? then it never happened
		if frame >= 0 and not anim.is_finished(frame): return anim.texture_at(frame)
		_playing.erase(id)

	return animations["idle"].texture_at(_frames(game_tick))
