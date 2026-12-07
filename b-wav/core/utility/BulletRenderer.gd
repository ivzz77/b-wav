class_name BulletRenderer

## Does the bullets
## magical :3

## How many ticks the hit vfx takes to fade once hitstop ends
const GLOW = -1

static var parent: Node2D
static var pools: Dictionary[int, RenderObjectPool] = {}
static var camera: Camera2D

static var camera_shake = 0.0

static func _on_hit(who: int) -> void:
	# ok ill just
	camera_shake = 8.0

static func init(_parent: Node2D, _camera: Camera2D) -> void:
	camera = _camera
	parent = _parent
	World.player_hit.listen(_on_hit)
	
	# glow time kek
	var glow = Sprite2D.new()
	glow.texture = preload("res://assets/sprites/glow.png")
	glow.modulate = Color(220.0 / 255.0, 110.0 / 255.0, 165.0 / 255.0, 1.0)
	add_bullet_pool(GLOW, glow)

## Draws bullets of [param kind], some [enum Spawner.Kind] with [param sprite]
static func add_bullet_pool(kind: int, sprite: Sprite2D, reserve: int = 256) -> void:
	pools[kind] = RenderObjectPool.new(sprite, parent)
	pools[kind].reserve(reserve)

## Call every frame
static func draw(delta: float) -> void:
	var t = World.game_tick
	var glow_pool: RenderObjectPool = pools.get(GLOW, null)
	for entity in World.entities:
		# anything that draws itself
		entity.render(parent, t)

		if not entity is Spawner or not entity.is_alive(): continue

		var bullets: PackedInt32Array = entity.bullets
		for i in range(0, bullets.size(), Spawner.STRIDE):
			var pool: RenderObjectPool = pools.get(bullets[i + 4], null)
			if pool == null: continue
			
			var x = bullets[i] >> World.FP_SHIFT
			var y = bullets[i + 1] >> World.FP_SHIFT
			var rotation = rad_to_deg(atan2(bullets[i + 3], bullets[i + 2]))
			var age = t - bullets[i + 5]
			glow_pool.draw_bullet(x, y, rotation, age)
			pool.draw_bullet(x, y, rotation, age)

	# finalize the object pools
	for pool in pools.values():
		pool.commit()
	
	camera_shake *= exp(-8 * delta)
	camera.global_position = camera_shake * Vector2(randf() - 0.5, randf() - 0.5) * 20
