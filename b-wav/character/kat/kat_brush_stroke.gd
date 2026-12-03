class_name KatBrushStroke

const DURATION := 1.0
const SPEED_MULTIPLIER := 1.5
const SAMPLE_DISTANCE := 10.0
const MIN_DIAMETER := 72.0
const MIN_ASPECT := 0.55
const CLOSE_FRACTION := 0.25
const MIN_TURN := TAU * 5.0 / 6.0

static func closes_loop(path: PackedVector2Array, bounds: Rect2) -> bool:
	var tip := path[-1]
	var diameter := minf(bounds.size.x, bounds.size.y)
	var longest_side := maxf(bounds.size.x, bounds.size.y)
	if diameter < MIN_DIAMETER or diameter < MIN_ASPECT * longest_side:
		return false
	if tip.distance_to(path[0]) > diameter * CLOSE_FRACTION:
		return false

	var center := bounds.get_center()
	var winding := 0.0
	var previous := path[0]
	for i in range(1, path.size()):
		var current := path[i]
		# Reject strokes that cut across the center on their way back.
		var nearest := Geometry2D.get_closest_point_to_segment(center, previous, current)
		if nearest.distance_to(center) < diameter * 0.15:
			return false
		winding += (previous - center).angle_to(current - center)
		previous = current
	return absf(winding) >= MIN_TURN
