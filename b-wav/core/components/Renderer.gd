class_name Renderer

## Does the bullets andd the characters
## magical :3

const SMOOTH_HALF_LIFE = 0.08
const SNAP_DISTANCE = 200.0

## How many ticks the hit vfx takes to fade once hitstop ends
const VFX_FADE_TICKS = 20.0

var parent: Node2D
var pools: Dictionary[int, RenderObjectPool] = {}

## One sprite per player index
var sprites: Array[Node2D] = []

## How a character that isn't you gets tinted
var remote_tint = Color(0.6, 0.8, 1.0)
var total_blinks = 7.5

var _offsets: Array[Vector2] = []

func _init(_parent: Node2D) -> void:
	parent = _parent

## Draws bullets of [param kind] (a [enum Spawner.Kind]) with [param sprite]
func add_bullet_pool(kind: int, sprite: Sprite2D, reserve: int = 256) -> void:
	pools[kind] = RenderObjectPool.new(sprite, parent)
	pools[kind].reserve(reserve)

## Draws player [param player] with [param sprite]
func set_character_sprite(player: int, sprite: Node2D) -> void:
	while sprites.size() <= player:
		sprites.append(null)
		_offsets.append(Vector2.ZERO)
	sprites[player] = sprite

## Connect [signal NetworkWorld.corrected] to this for smoothing
func on_corrected(player: int, delta: Vector2) -> void:
	if player >= _offsets.size(): return
	_offsets[player] += delta
	if _offsets[player].length() > SNAP_DISTANCE: _offsets[player] = Vector2.ZERO

func invuln_transparency(ticks: int) -> float:
	var t = clampf(float(ticks) / float(Character.IFRAMES), 0.0, 1.0)
	var phase = total_blinks * pow(t, 1.5)
	return 0.1 if fmod(phase, 1.0) < 0.5 else 1.0

## Call every frame
func draw(delta: float) -> void:
	_draw_bullets()
	_draw_characters(delta)

func _draw_bullets() -> void:
	var t = World.tick
	for entity in World.entities:
		if not entity is Spawner or not entity.is_alive(): continue

		var bullets: PackedInt32Array = entity.bullets
		for i in range(0, bullets.size(), Spawner.STRIDE):
			var pool: RenderObjectPool = pools.get(bullets[i + 4], null)
			if pool == null: continue
			var rotation = rad_to_deg(atan2(bullets[i + 3], bullets[i + 2]))
			pool.draw_bullet(bullets[i] >> World.FP_SHIFT, bullets[i + 1] >> World.FP_SHIFT, rotation, t - bullets[i + 5])

	# Finalize the object pools
	for pool in pools.values():
		pool.commit()

func _draw_characters(delta: float) -> void:
	var decay = pow(0.5, delta / SMOOTH_HALF_LIFE)

	# hitstop info, since also gets the in-between-ticks fraction so the fade is smooth
	var hit_mask = World.hit_mask
	var hitstop = World.get_hitstop_left()
	var since = float(World.ticks_since_hitstop()) + Engine.get_physics_interpolation_fraction()

	for player in range(sprites.size()):
		var sprite = sprites[player]
		if sprite == null: continue

		if player >= World.characters.size():
			sprite.visible = false
			continue
		sprite.visible = true

		# for thy player interpolator
		var character = World.characters[player]
		_offsets[player] *= decay

		var position = character.get_position()
		sprite.global_position = position + _offsets[player]
		if sprite is Sprite2D and World.characters.size() > 1:
			sprite.flip_h = position.x > character.opponent().get_position().x

		var was_hit = ((hit_mask >> player) & 1) == 1
		var vfx = 0.0

		if was_hit and hitstop > 0: vfx = 1.0
		elif was_hit and since < VFX_FADE_TICKS: vfx = 1.0 - since / VFX_FADE_TICKS
		if sprite.has_node("HitVfx"): sprite.get_node("HitVfx").self_modulate.a = vfx

		var tint = Color.WHITE
		if player != World.local_id: tint = remote_tint

		var iframes = character.get_iframes()
		if hitstop == 0 and iframes != 0: tint /= invuln_transparency(Character.IFRAMES - iframes)
		sprite.self_modulate = tint
