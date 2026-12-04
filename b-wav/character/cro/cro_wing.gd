class_name CroWing

enum WingSide { LEFT = -1, RIGHT = 1 }

const TIMER_MASK := 0b01
const COOLDOWN_TICKS := World.TPS
const LIFETIME_TICKS := 4 * World.TPS
const SPEED_PER_TICK := 600.0 / World.TPS
const RANK_SPACING := 26.0
const LANE_SPACING := 32.0
const WING_OFFSET := 56.0
const BEND_REACH := 360.0
const BEND_WEIGHT := 1.35
const BEND_SAMPLES := 96
const LANE_BENDS := [60.0, 156.0, 252.0]

static func fire(world: World, player: int, pattern: int) -> void:
	var origin := world.get_character_position(player)
	var offset := world.get_character_position(1 - player) - origin
	var angle := 0
	if offset == Vector2i.ZERO:
		angle = 0 if player == 0 else 180
	elif absi(offset.x) >= absi(offset.y):
		angle = 0 if offset.x > 0 else 180
	else:
		angle = 90 if offset.y > 0 else -90
	world.spawn_attack(pattern, player, Vector3i(origin.x, origin.y, angle))

static func build_pattern(side: WingSide) -> PatternData.PatternInstance:
	var pattern := PatternData.PatternInstance.new()
	var lanes: Array[PackedVector3Array] = []
	for bend: float in LANE_BENDS:
		lanes.append(_build_lane(bend))
	for rank in range(3):
		for lane in range(-1, 2):
			var origin := Vector2((rank - 1) * RANK_SPACING, side * (WING_OFFSET + lane * LANE_SPACING))
			pattern.summon(BulletData.Kind.SMALL, LIFETIME_TICKS, _pose_at.bind(origin, side, lanes[lane + 1]))
	return pattern.commit()

static func _bend_point(t: float, bend: float) -> Vector2:
	var s := 1.0 - t
	var control := 2.0 * BEND_WEIGHT * s * t
	return Vector2(BEND_REACH * t * t, bend * (control + t * t)) / (s * s + control + t * t)

static func _build_lane(bend: float) -> PackedVector3Array:
	var distances := PackedFloat64Array([0.0])
	var previous := Vector2.ZERO
	for i in range(1, BEND_SAMPLES + 1):
		var point := _bend_point(float(i) / BEND_SAMPLES, bend)
		distances.append(distances[-1] + previous.distance_to(point))
		previous = point

	var poses := PackedVector3Array()
	poses.resize(LIFETIME_TICKS)
	for age in range(LIFETIME_TICKS):
		var distance := age * SPEED_PER_TICK
		if distance >= distances[-1]:
			poses[age] = Vector3(BEND_REACH + (distance - distances[-1]), bend, 0.0)
			continue
		var end := maxi(1, distances.bsearch(distance))
		var fraction := inverse_lerp(distances[end - 1], distances[end], distance)
		var t := (end - 1 + fraction) / BEND_SAMPLES
		var s := 1.0 - t
		var point := _bend_point(t, bend)
		var tangent := Vector2(BEND_REACH * t * (s + BEND_WEIGHT * t), bend * s * (BEND_WEIGHT * s + t))
		poses[age] = Vector3(point.x, point.y, rad_to_deg(tangent.angle()))
	return poses

static func _pose_at(age: int, origin: Vector2, side: WingSide, lane: PackedVector3Array) -> Vector3:
	var pose := lane[age]
	return Vector3(origin.x + pose.x, origin.y + side * pose.y, side * pose.z)
