class_name I


# x axis, y axis, buttons/keys
# has to be vector3i for convenient networking
static var p1_inputs : Vector3i
static var p2_inputs : Vector3i

# godot int is 32b...
# but lets divide into like. +- 256 maybe

const INPUT_SUBDIV = 256
enum Key {
	focus 			= 1,
	first_atk 		= 1 << 1,
	second_atk 		= 1 << 2,
	mobility_atk 	= 1 << 3,
	kinetic_atk 	= 1 << 4,
	}


static func init():
	p1_inputs = Vector3i(0,0,0)
	p2_inputs = Vector3i(0,0,0)
	


# should be called at the start of every tick
static func update_inputs():
	p1_inputs.x = floor(256*Input.get_axis("left", "right"))
	p1_inputs.y = floor(256*Input.get_axis("up", "down"))
	# up is positive in this context
	p1_inputs.z = _pack_p1_inputs()
	

# 0 left/host 1 right
static func is_pressed(player : int, k : Key) -> bool:
	if player == 0:
		return p1_inputs.z & k
	else:
		return p2_inputs.z & k



static func _pack_p1_inputs() -> int:
	var val = 0
	if Input.is_action_pressed("focus"): val |= Key.focus
	if Input.is_action_pressed("first_atk"): val |= Key.first_atk
	if Input.is_action_pressed("second_atk"): val |= Key.second_atk
	if Input.is_action_pressed("mobility_atk"): val |= Key.mobility_atk
	if Input.is_action_pressed("kinetic_atk"): val |= Key.kinetic_atk
	return val

static func _pack_p2_inputs() -> int:
	# TODO add p2 keybinds
	return 0
	
	var val = 0
	if Input.is_action_pressed("p2_focus"): val |= Key.focus
	if Input.is_action_pressed("p2_first_atk"): val |= Key.first_atk
	if Input.is_action_pressed("p2_second_atk"): val |= Key.second_atk
	if Input.is_action_pressed("p2_mobility_atk"): val |= Key.mobility_atk
	if Input.is_action_pressed("p2_kinetic_atk"): val |= Key.kinetic_atk
	return val
