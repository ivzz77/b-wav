extends Node2D

const TARGET_RADIUS := 24.0
const MOVE_ACTIONS := {
	&"ui_left": Movement.MovementEnum.LEFT,
	&"ui_right": Movement.MovementEnum.RIGHT,
	&"ui_up": Movement.MovementEnum.UP,
	&"ui_down": Movement.MovementEnum.DOWN,
}

@onready var emitter: CharacterAttackEmitter = $Emitter
@onready var target: Sprite2D = $Target
@onready var movement := Movement.new(emitter.global_position)


func _physics_process(delta: float) -> void:
	var directions := 0
	for action: StringName in MOVE_ACTIONS:
		if Input.is_action_pressed(action):
			directions |= MOVE_ACTIONS[action]
	var time := emitter.time_sec()
	movement.update(directions as Movement.MovementEnum, time)
	emitter.global_position = movement.query_position(time + delta)
	emitter.advance()
	var hit := emitter.laser.intersects_circle(target.global_position, TARGET_RADIUS, emitter.time_sec())
	target.modulate = Color.LIGHT_CORAL if hit else Color.WHITE


func _input(event: InputEvent) -> void:
	if event.is_action_released("second_atk"):
		emitter.stop_laser()
		target.modulate = Color.WHITE


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("first_atk"):
		emitter.cast(emitter.global_position.angle_to_point(target.global_position))
	elif event.is_action_pressed("second_atk"):
		emitter.start_laser(target.global_position)
	else:
		return
	get_viewport().set_input_as_handled()
