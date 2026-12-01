class_name CharacterAttackEmitter
extends Node2D

signal hit(character: Object, damage: int)

class PreviewPrimary extends KatPrimary:
	signal fired(angle: float, power: int)
	var aim_angle: float

	func act(_delta_us: int, power: int = GameLogic.UNRATED_POWER) -> void:
		fired.emit(aim_angle, power)

class ClawRenderPool extends RenderObjectPool:
	func draw_bullet(bullet: BulletCommandPool.BulletResult, timer: float) -> void:
		if _cursor + 1 == _capacity:
			try_allocate(_capacity)
		super.draw_bullet(bullet, timer)
		_pool[_cursor - 1].show()
		if timer > bullet.end - FADE_TIME:
			_pool[_cursor - 1].modulate.a = 1.0

@onready var _renderer := BulletRenderer.new($Projectiles)
@onready var _templates: Array[Sprite2D] = $Kat.claw_spr
@onready var catseye := KatCatseye.new($Catseye, KatLaser.new(_renderer, $Beam, KatCatseye.LIFETIME))
@onready var _brush: KatBrushStroke = $BrushStroke

var _tick := 0
var _primary: PreviewPrimary


func _ready() -> void:
	var game := GameLogic.new()
	game.tick_rate_hz = Engine.physics_ticks_per_second
	game._dataStore = DataStore.new()
	_primary = PreviewPrimary.new(game, $Kat.def.abilities[0], null)
	game.data.declare_end()
	_primary.fired.connect(_draw_claws)
	_brush.loop_closed.connect(_on_loop_closed)
	catseye.hit.connect(hit.emit)
	for level in range(1, _templates.size()):
		var kind := KatPrimary.CLAW_KINDS[level - 1]
		_renderer.object_pools[kind] = ClawRenderPool.new(_templates[level], $Projectiles)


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


func cast(angle: float, power: int = KatPrimary.DEFAULT_POWER) -> void:
	_primary.aim_angle = angle
	_primary.pressed(0, power)


func _draw_claws(angle: float, power: int) -> void:
	_renderer.add_command_pool(KatPrimary.build_pattern(power), time_sec(), global_position, angle)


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
	_primary.post_tick()
	catseye.advance(time_sec(), brush_motion, 1.0 / Engine.physics_ticks_per_second)
	_renderer.draw(time_sec())
	_brush.advance(global_position, time_sec())
