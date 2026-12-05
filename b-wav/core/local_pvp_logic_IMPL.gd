class_name LocalPVPLogic
extends GameLogic


# dictionary bc there should really only be 2 plaryers
# ui needs to handle differently
static var c_controllers : Dictionary[StringName, CharacterController]


# make sure this actually gets called
func init() -> void:
	c_controllers["p1"] = PlayerController.new(Singleton.P1)
	c_controllers["p2"] = PlayerController.new(Singleton.P1)
	
	#	TODO add keybinds for p2 lol


func comms_init():
	c_controllers["p1"].c = C.characters[0]
	c_controllers["p2"].c = C.characters[1]
	




# called in comms layer every tick
func process():
	for key in c_controllers:
		c_controllers[key].process()
