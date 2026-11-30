class_name KatLaser
extends RefCounted

const FADE_IN := 0.7
const FADE_OUT := 0.1
const TURN_ACCELERATION := deg_to_rad(390.0)
const MAX_TURN_SPEED := deg_to_rad(135.0)
const COAST_TIME := 1.25

class BeamRenderPool extends RenderObjectPool:
	func draw_bullet(bullet: BulletCommandPool.BulletResult, timer: float) -> void:
		if _cursor + 1 == _capacity:
			try_allocate(_capacity)
		super.draw_bullet(bullet, timer)
		var beam := _pool[_cursor - 1]
		var fade_start := bullet.end - FADE_OUT
		var brightness := smoothstep(0.0, FADE_IN, minf(timer, fade_start) - bullet.start)
		var remaining := 1.0 - smoothstep(fade_start, bullet.end, timer)
		beam.scale = Vector2(_original_scale.x, _original_scale.y * remaining)
		beam.modulate.a = brightness * remaining

var _renderer: BulletRenderer
var _pattern := BulletCommandPool.new()
var _cast: BulletCommandPool
var _angular_velocity := 0.0
var _size: Vector2


func _init(renderer: BulletRenderer, template: Sprite2D, max_hold_time: float) -> void:
	_renderer = renderer
	_size = template.texture.get_size() * template.scale
	if not renderer.object_pools.has(BulletKind.BulletKind.LASER):
		renderer.object_pools[BulletKind.BulletKind.LASER] = BeamRenderPool.new(template, renderer.parent)
	var beam := Piecewise.new(func(_t: float) -> Vector4: return Piecewise.transform(Vector2.ZERO, Vector2.RIGHT))
	_pattern.summon(BulletKind.BulletKind.LASER, max_hold_time + FADE_OUT, beam).commit()


func start(origin: Vector2, target: Vector2, time: float) -> void:
	cancel(time)
	_angular_velocity = 0.0
	_cast = _renderer.add_command_pool(_pattern, time, origin, origin.angle_to_point(target))


func advance(brush_motion: Vector2, delta: float) -> void:
	if _cast == null:
		return
	var previous_speed := _angular_velocity
	if brush_motion.is_zero_approx():
		_angular_velocity = move_toward(_angular_velocity, 0.0, MAX_TURN_SPEED * delta / COAST_TIME)
	else:
		var sideways := Vector2.from_angle(_cast.theta).cross(brush_motion)
		_angular_velocity = clampf(_angular_velocity + sideways * TURN_ACCELERATION * delta, -MAX_TURN_SPEED, MAX_TURN_SPEED)
	_cast.theta += (previous_speed + _angular_velocity) * 0.5 * delta


func cancel(time: float) -> void:
	if _cast != null:
		_cast.end = minf(_cast.end, time + FADE_OUT)
		_cast = null


func intersects_circle(center: Vector2, radius: float, time: float) -> bool:
	if _cast == null or time < _cast.start + FADE_IN or time >= _cast.end - FADE_OUT:
		return false
	var bullets := _cast.query_bullets(time)
	if bullets.is_empty():
		return false
	var pose := bullets[0].position
	var start_point := Vector2(pose.x, pose.y)
	var tip := start_point + Vector2(pose.z, pose.w) * _size.x
	var nearest := Geometry2D.get_closest_point_to_segment(center, start_point, tip)
	return center.distance_squared_to(nearest) <= pow(radius + _size.y * 0.5, 2)
