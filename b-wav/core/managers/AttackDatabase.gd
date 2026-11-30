class_name AttackDatabase

const TPS = 60.0

## Utility to convert seconds to ticks
static func ticks(seconds: float) -> int:
	return maxi(int(round(seconds * TPS)), 1)

## Circular attack, direction is towards the player.
static func prepare_circle_circle(count: int, radius: float, speed: float, w: float, delay: float) -> AttackData.AttackInstance:
	var pool = AttackData.AttackInstance.new()
	for j in range(count):
		var theta = (j * TAU) / 4.5
		var velocity = Vector2.RIGHT * speed / TPS
		pool.summon(BulletData.Kind.SMALL, ticks(3.0), func(t: int) -> Vector3:
			var seconds = t / TPS
			var offset = Vector2.from_angle(seconds * w + theta)
			var phase_radius = sin(seconds * w) * 100 + radius
			var p = velocity * t + offset * phase_radius
			return Vector3(p.x, p.y, 0.0))
	pool.wait(ticks(delay))
	return pool.commit()
	
## Spiral attack which will be sent to our Opps
static func prepare_spiral(count: int) -> AttackData.AttackInstance:
	var pool = AttackData.AttackInstance.new()
	for i in range(count):
		# Make a spiral pattern I guess :D
		var direction = Vector2.from_angle((i * TAU) / 32.0)
		var velocity = direction * 300 / TPS
		var heading = rad_to_deg(direction.angle())
		pool.summon(BulletData.Kind.CIRCLE, ticks(6.0), func(t: int) -> Vector3:
			var p = velocity * t
			return Vector3(p.x, p.y, heading))
		pool.wait(ticks(maxf(0.1 - i / 32.0, 0.025)))
	return pool.commit()

## Attacks using the hearts summon YAY
static func prepare_hearts(m: int, delay: float) -> AttackData.AttackInstance:
	var pool = AttackData.AttackInstance.new()
	for j in range(m):
		var direction = Vector2.from_angle((j * TAU) / m)
		var velocity = direction * 800 / TPS
		var heading = rad_to_deg(direction.angle())
		pool.summon(BulletData.Kind.HEART, ticks(2.0), func(t: int) -> Vector3:
			var p = velocity * t
			return Vector3(p.x, p.y, heading))
	return pool.commit()

static func prepare_sprite(image: Resource, scale: Vector2 = Vector2.ONE) -> Sprite2D:
	var sprite = Sprite2D.new()
	sprite.texture = image
	return sprite

static func _static_init() -> void:
	# bullet data
	BulletData.register_sprite(BulletData.Kind.SMALL, prepare_sprite(preload("res://assets/bullet.png"), Vector2.ONE * 0.5))
	BulletData.register_sprite(BulletData.Kind.CIRCLE, prepare_sprite(preload("res://assets/bullet.png")))
	BulletData.register_sprite(BulletData.Kind.HEART, prepare_sprite(preload("res://assets/heart.png")))
	BulletData.register_sprite(BulletData.Kind.WIDE, prepare_sprite(preload("res://assets/wide_bullet.png")))
	
	# attacks
	AttackData.register_attack(BulletData.Pattern.CIRCLE_CIRCLE, prepare_circle_circle(10, 62, 400, 1, 0.1))
	AttackData.register_attack(BulletData.Pattern.HEARTS, prepare_hearts(8, 0.4))
	AttackData.register_attack(BulletData.Pattern.SPIRAL, prepare_spiral(10))
