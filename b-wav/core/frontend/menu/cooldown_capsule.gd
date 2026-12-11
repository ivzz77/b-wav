extends ColorRect

## Featuring Nathalia + Jimmy :3

const MAX_TILT = 0.4

@export var timer_id: int
@export var slosh_strength = 20.0
@export var stiffness = 60.0
@export var damping = 4.0

var _mat: ShaderMaterial
var _value = 0.0
var _tilt = 0.0
var _tilt_velocity = 0.0
var _prev_value = 0.0

func _ready() -> void:
	_mat = material.duplicate()
	material = _mat

func _process(delta: float) -> void:
	var player = World.player(World.local_id)
	if not player: return
	
	var player_color = Character.HOST_TINT if World.local_id == 0 else Character.REMOTE_TINT
	_mat.set_shader_parameter("outline_color", player_color)
	_mat.set_shader_parameter("fill_color", player_color)
	
	# basic ahh spring using F=-kx
	var value = clampf(player.get_cooldown_scalar(timer_id), 0.0, 1.0)
	_value = lerp(_value, value, 1.0 - exp(-delta * 16.0))
	_tilt_velocity += (value - _prev_value) * slosh_strength
	_tilt_velocity -= (stiffness * _tilt + damping * _tilt_velocity) * delta
	_tilt = clampf(_tilt + _tilt_velocity * delta, -MAX_TILT, MAX_TILT)

	_prev_value = value
	_mat.set_shader_parameter("fill_level", _value)
	_mat.set_shader_parameter("tilt", _tilt)
