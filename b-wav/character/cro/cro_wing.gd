class_name CroWing

enum WingSide { LEFT = -1, RIGHT = 1 }

const TIMER_MASK := 0b01
const COOLDOWN_TICKS := World.TPS
const LIFETIME_TICKS := 4 * World.TPS
const SPEED_PER_TICK := 600.0 / World.TPS
const RANK_SPACING := 28.0
const LANE_SPACING := 36.0
const HALF_BEND_DISTANCE := 120.0
const LANE_BENDS := [60.0, 180.0, 300.0]

static func build_pattern(side: WingSide) -> PatternData.PatternInstance:
	var pattern := PatternData.PatternInstance.new()
	var lanes: Array[PackedVector3Array] = []
	for bend: float in LANE_BENDS:
		lanes.append(_build_lane(bend))
	for rank in range(3):
		for lane in range(-1, 2):
			var origin := Vector2(rank * RANK_SPACING, side * lane * LANE_SPACING)
			pattern.summon(BulletData.Kind.SMALL, LIFETIME_TICKS, _pose_at.bind(origin, side, lanes[lane + 1]))
	return pattern.commit()

## translated hyperbola y = bend * x / (x + HALF_BEND_DISTANCE).
static func _build_lane(bend: float) -> PackedVector3Array:
	var poses := PackedVector3Array()
	poses.resize(LIFETIME_TICKS)
	var x := 0.0
	for age in range(LIFETIME_TICKS):
		var y := bend * x / (x + HALF_BEND_DISTANCE)
		var slope := _slope_at(x, bend)
		poses[age] = Vector3(x, y, rad_to_deg(atan(slope)))
		var mid_x := x + 0.5 * SPEED_PER_TICK / sqrt(1.0 + slope * slope)
		var mid_slope := _slope_at(mid_x, bend)
		x += SPEED_PER_TICK / sqrt(1.0 + mid_slope * mid_slope)
	return poses

static func _slope_at(x: float, bend: float) -> float:
	return bend * HALF_BEND_DISTANCE / ((x + HALF_BEND_DISTANCE) ** 2)

static func _pose_at(age: int, origin: Vector2, side: WingSide, lane: PackedVector3Array) -> Vector3:
	var pose := lane[age]
	return Vector3(origin.x + pose.x, origin.y + side * pose.y, side * pose.z)
