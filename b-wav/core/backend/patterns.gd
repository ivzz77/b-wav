class_name Patterns

const TPS = 60

static func ticks(seconds: float) -> int:
	return maxi(int(round(seconds * TPS)), 1)

static func prepare_zigzag(n: int, count: int, speed: float, spacing: float) -> PatternData.PatternInstance:
	var pool = PatternData.PatternInstance.new()
	for j in range(count):
		for i in range(n):
			var direction = Vector2.from_angle((i * TAU) / float(n))
			var right = Vector2(-direction.y, direction.x)
			var velocity = direction * speed / TPS
			var heading = rad_to_deg(direction.angle())
			pool.summon(BulletData.Kind.WIDE, ticks(3.0), func(t: int) -> Vector3:
				var phase = t * 5.0 / TPS
				var p = velocity * t + right * acos(cos(phase)) * spacing
				return Vector3(p.x, p.y, heading))
		pool.wait(ticks(0.02))
	return pool.commit()

static func prepare_circle_circle(n: int, count: int, radius: float, speed: float, w: float, delay: float) -> PatternData.PatternInstance:
	var pool = PatternData.PatternInstance.new()
	for i in range(n):
		var direction = Vector2.from_angle((i * TAU) / float(n))
		var heading = rad_to_deg(direction.angle())
		for j in range(count):
			var theta = (j * TAU) / 4.5
			var velocity = direction * speed / TPS
			pool.summon(BulletData.Kind.SMALL, ticks(3.0), func(t: int) -> Vector3:
				var seconds = t / TPS
				var offset = Vector2.from_angle(seconds * w + theta)
				var phase_radius = sin(seconds * w) * 100 + radius
				var p = velocity * t + offset * phase_radius
				return Vector3(p.x, p.y, heading))
		pool.wait(ticks(delay))
	return pool.commit()

static func prepare_pyramid(n: int, offset: Vector2, space: int, count: int, speed: float) -> PatternData.PatternInstance:
	var pool = PatternData.PatternInstance.new()
	var half = count >> 1
	for j in range(n):
		var direction = Vector2.from_angle((j * TAU) / float(n))
		var right = Vector2(-direction.y, direction.x)
		var heading = rad_to_deg(direction.angle())
		for i in range(count):
			var distance: int = absi(i - half)
			var velocity = direction * (speed - distance * 30) / TPS
			var origin = right * (i - half) * space + offset
			pool.summon(BulletData.Kind.WIDE, ticks(3.0), func(t: int) -> Vector3:
				var p = origin + velocity * t
				return Vector3(p.x, p.y, heading))
	return pool.commit()

static func prepare_spiral(count: int) -> PatternData.PatternInstance:
	var pool = PatternData.PatternInstance.new()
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

static func prepare_hearts(n: int, m: int, delay: float) -> PatternData.PatternInstance:
	var pool = PatternData.PatternInstance.new()
	for i in range(n):
		var phase = i / 4.2
		for j in range(m):
			var direction = Vector2.from_angle((j * TAU) / m + phase)
			var velocity = direction * 800 / TPS
			var heading = rad_to_deg(direction.angle())
			pool.summon(BulletData.Kind.HEART, ticks(2.0), func(t: int) -> Vector3:
				var p = velocity * t
				return Vector3(p.x, p.y, heading))
		pool.wait(ticks(delay))
	return pool.commit()

static func prepare_claw() -> PatternData.PatternInstance:
	var instance = PatternData.PatternInstance.new()
	for i in range(12):
		var direction = Vector2.from_angle(i * TAU / 12.0)
		var velocity = direction * 600 / TPS
		var heading = rad_to_deg(direction.angle())
		instance.summon(BulletData.Kind.SMALL, ticks(5.0), func(t: int) -> Vector3:
			var p = direction * 30 + velocity * t
			return Vector3(p.x, p.y, heading))
	return instance.commit()
