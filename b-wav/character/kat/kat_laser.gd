class_name KatLaser
extends RefCounted

const DURATION := 1.2
const HALF_ARC := PI / 3.0
const FADE_IN := 0.3
const FADE_OUT := 0.1
const LIFETIME := FADE_IN + DURATION + FADE_OUT

class BeamRenderPool extends RenderObjectPool:
	func draw_bullet(bullet: BulletCommandPool.BulletResult, timer: float) -> void:
		if _cursor + 1 == _capacity:
			try_allocate(_capacity)
		super.draw_bullet(bullet, timer)
		var beam := _pool[_cursor - 1]
		beam.scale = _original_scale
		var fade_start := bullet.end - FADE_OUT
		var brightness := smoothstep(0.0, FADE_IN, minf(timer, fade_start) - bullet.start)
		beam.modulate.a = brightness * (1.0 - smoothstep(fade_start, bullet.end, timer))

var _renderer: BulletRenderer
var _pattern := BulletCommandPool.new()
var _cast: BulletCommandPool
var _aim_angle: float
var _fading: Array[BulletCommandPool] = []
var _size: Vector2


func _init(renderer: BulletRenderer, template: Sprite2D) -> void:
	_renderer = renderer
	_size = template.texture.get_size() * template.scale
	renderer.object_pools[BulletKind.BulletKind.LASER] = BeamRenderPool.new(template, renderer.parent)
	var beam := Piecewise.new(func(_t: float) -> Vector4: return Piecewise.transform(Vector2.ZERO, Vector2.RIGHT))
	_pattern.summon(BulletKind.BulletKind.LASER, LIFETIME, beam).commit()


func start(origin: Vector2, target: Vector2, time: float) -> void:
	cancel(time)
	_aim_angle = origin.angle_to_point(target)
	_cast = _renderer.add_command_pool(_pattern, time, origin, _aim_angle - HALF_ARC)
	_cast.end = time + LIFETIME


func advance(origin: Vector2, time: float) -> void:
	if _cast != null:
		_cast.position = origin
		var progress := clampf((time - _cast.start - FADE_IN) / DURATION, 0.0, 1.0)
		_cast.theta = _aim_angle + lerpf(-HALF_ARC, HALF_ARC, progress)
		if time >= _cast.end - FADE_OUT:
			cancel(time)
	for i in range(_fading.size() - 1, -1, -1):
		if time >= _fading[i].end:
			_fading.remove_at(i)
		else:
			_fading[i].position = origin


func cancel(time: float) -> void:
	if _cast != null:
		_cast.end = minf(_cast.end, time + FADE_OUT)
		_fading.append(_cast)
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
