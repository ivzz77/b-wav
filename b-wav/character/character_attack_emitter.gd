class_name CharacterAttackEmitter
extends Node2D

signal hit(character: Object, damage: int)

class ClawRenderPool extends RenderObjectPool:
	func draw_bullet(bullet: BulletCommandPool.BulletResult, timer: float) -> void:
		if _cursor + 1 == _capacity:
			try_allocate(_capacity)
		super.draw_bullet(bullet, timer)
		if timer > bullet.end - FADE_TIME:
			_pool[_cursor - 1].modulate.a = 1.0

@onready var _renderer := BulletRenderer.new($Projectiles)
@onready var _templates: Array[Sprite2D] = [$Claw1, $Claw2, $Claw3]
@onready var catseye := KatCatseye.new($Catseye, KatLaser.new(_renderer, $Beam, KatCatseye.LIFETIME))
@onready var _brush: KatBrushStroke = $BrushStroke

var _pattern := KatPrimary.build_pattern()
var _tick := 0


func _ready() -> void:
	_brush.loop_closed.connect(_on_loop_closed)
	catseye.hit.connect(hit.emit)
	for row in _templates.size():
		_renderer.object_pools[KatPrimary.CLAW_KINDS[row]] = ClawRenderPool.new(_templates[row], $Projectiles)


func _on_loop_closed(center: Vector2) -> void:
	catseye.place(center, time_sec())


func start_brush_stroke() -> void:
	_brush.start(global_position, time_sec())


func is_invulnerable() -> bool:
	return _brush.is_active(time_sec())


## multiplier applied on top of the movement usual Focus speed.
func brush_speed_scale(focused: bool) -> float:
	return KatBrushStroke.SPEED_MULTIPLIER if is_invulnerable() and not focused else 1.0


func check_hit(character: Object, center: Vector2, radius: float, invulnerable := false) -> bool:
	return not invulnerable and catseye.check_hit(character, center, radius, time_sec())


func cast(angle: float) -> void:
	_renderer.add_command_pool(_pattern, time_sec(), global_position, angle)


func time_sec() -> float:
	return float(_tick) / Engine.physics_ticks_per_second


func start_secondary(target: Vector2) -> void:
	if not catseye.start_firing(target, time_sec()):
		cast(global_position.angle_to_point(target))
	_renderer.draw(time_sec())


func stop_secondary() -> void:
	catseye.stop_firing(time_sec())
	_renderer.draw(time_sec())


func advance_after_movement(displacement: Vector2, base_speed: float) -> void:
	var brush_motion := Vector2.ZERO
	if _brush.is_active(time_sec()) and base_speed > 0.0:
		var full_step := base_speed * KatBrushStroke.SPEED_MULTIPLIER / Engine.physics_ticks_per_second
		brush_motion = (displacement / full_step).limit_length()
	advance(brush_motion)


func advance(brush_motion: Vector2 = Vector2.ZERO) -> void:
	_tick += 1
	catseye.advance(time_sec(), brush_motion, 1.0 / Engine.physics_ticks_per_second)
	_renderer.draw(time_sec())
	_brush.advance(global_position, time_sec())
