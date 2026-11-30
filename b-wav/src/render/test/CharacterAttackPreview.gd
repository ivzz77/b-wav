extends Node2D

const TARGET_RADIUS := 24.0
const MOVE_ACTIONS := {
	&"left": Movement.MovementEnum.LEFT,
	&"right": Movement.MovementEnum.RIGHT,
	&"up": Movement.MovementEnum.UP,
	&"down": Movement.MovementEnum.DOWN,
	&"focus": Movement.MovementEnum.FOCUSING,
}

@onready var emitter: CharacterAttackEmitter = $Emitter
@onready var caster: Sprite2D = $Emitter/Caster
@onready var target: Sprite2D = $Target
@onready var movement := Movement.new(emitter.global_position)


func _physics_process(delta: float) -> void:
	var movement_flags := 0
	for action: StringName in MOVE_ACTIONS:
		if Input.is_action_pressed(action):
			movement_flags |= MOVE_ACTIONS[action]
	var time := emitter.time_sec()
	var focused := (movement_flags & Movement.MovementEnum.FOCUSING) != 0
	movement.update(movement_flags as Movement.MovementEnum, time, emitter.brush_speed_scale(focused))
	var next_position := movement.query_position(time + delta)
	var displacement := next_position - emitter.global_position
	if not is_zero_approx(displacement.x):
		caster.flip_h = displacement.x < 0.0
	emitter.global_position = next_position
	emitter.advance_after_movement(displacement, movement.base_speed)
	var invulnerable := emitter.is_invulnerable()
	var caster_hit := emitter.check_hit(caster, caster.global_position, TARGET_RADIUS, invulnerable)
	var target_hit := emitter.check_hit(target, target.global_position, TARGET_RADIUS)
	caster.modulate = Color.LIGHT_CORAL if caster_hit else Color.WHITE
	if invulnerable:
		caster.modulate = Color.PALE_TURQUOISE
	target.modulate = Color.LIGHT_CORAL if target_hit else Color.WHITE


func _input(event: InputEvent) -> void:
	if event.is_action_released("second_atk"):
		emitter.stop_secondary()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("first_atk"):
		emitter.cast(emitter.global_position.angle_to_point(target.global_position))
	elif event.is_action_pressed("second_atk"):
		emitter.start_secondary(target.global_position)
	elif event.is_action_pressed("mobility_atk"):
		emitter.start_brush_stroke()
	else:
		return
	get_viewport().set_input_as_handled()
