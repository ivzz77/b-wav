extends Node

# treat this as the entry point
# modify it as needed to test stuff
# don't change the starting scene in the project.godot without notice
# -ivzz77



# global variables that inner stuff needs to act on


# TODO
# update viewport sizes based on resolution?...



# init
func _ready() -> void:
	Engine.physics_jitter_fix = 0
	
	#	no idea if this is how its supposed to be used
	#	 TODO test
	InputMap.action_add_event("kinetic_atk", Const.MOUSE_MOTION)
	# ensure physics ticks sync with real time
	
	#Want to pass over control to the Main Menu Manager (thinking similar to binding and unbinding controls)
	#Later on will be passed back control by Menu Manager when match starts
	
	
	#Signals.match_start.emit()
