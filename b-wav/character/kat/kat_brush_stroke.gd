class_name KatBrushStroke
extends Line2D

signal loop_closed(center: Vector2)

const DURATION := 1.0
const SPEED_MULTIPLIER := 1.5
const SAMPLE_DISTANCE := 10.0
const MIN_DIAMETER := 72.0
const MIN_ASPECT := 0.55
const CLOSE_FRACTION := 0.25
const MIN_TURN := TAU * 5.0 / 6.0

var _ends_at := -INF
var _bounds: Rect2
var _summoned := false


func is_active(time: float) -> bool:
	return time < _ends_at


func start(world_position: Vector2, time: float) -> void:
	if is_active(time):
		return
	_ends_at = time + DURATION
	_summoned = false
	clear_points()
	var origin := to_local(world_position)
	add_point(origin)
	_bounds = Rect2(origin, Vector2.ZERO)
	show()


func advance(world_position: Vector2, time: float) -> void:
	if not visible:
		return
	var point := to_local(world_position)
	if point.distance_to(get_point_position(get_point_count() - 1)) >= SAMPLE_DISTANCE:
		add_point(point)
		_bounds = _bounds.expand(point)
		if not _summoned and _closes_loop(point):
			_summoned = true
			loop_closed.emit(to_global(_bounds.get_center()))
	if not is_active(time):
		hide()


func _closes_loop(tip: Vector2) -> bool:
	var diameter := minf(_bounds.size.x, _bounds.size.y)
	var longest_side := maxf(_bounds.size.x, _bounds.size.y)
	if diameter < MIN_DIAMETER or diameter < MIN_ASPECT * longest_side:
		return false
	if tip.distance_to(get_point_position(0)) > diameter * CLOSE_FRACTION:
		return false

	var center := _bounds.get_center()
	var winding := 0.0
	var previous := get_point_position(0)
	for i in range(1, get_point_count()):
		var current := get_point_position(i)
		# Reject strokes that cut across the center on their way back.
		var nearest := Geometry2D.get_closest_point_to_segment(center, previous, current)
		if nearest.distance_to(center) < diameter * 0.15:
			return false
		winding += (previous - center).angle_to(current - center)
		previous = current
	return absf(winding) >= MIN_TURN
