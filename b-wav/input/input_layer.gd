@abstract class_name InputLayer

# takes defined input events in inputmap & makes a hotswappable 
# readable thing out of it
# that uses ints

# keyed by stringname of built in InputMap's events
# value is 1/0 int or intprop
var inputs : Dictionary[StringName, Variant] 


# should be called before inputs are needed
@abstract func refresh()


func _init():
	
	inputs["left"] = intprop.new(0)
	inputs["right"] = intprop.new(0)
	inputs["up"] = intprop.new(0)
	inputs["down"] = intprop.new(0)
	
	inputs["x"] = intprop.new(0)
	inputs["y"] = intprop.new(0)
	#	wtf up is positive
	
	inputs["focus"] = 0
	
	inputs["first_atk"] = 0
	inputs["second_atk"] = 0
	inputs["mobility_atk"] = 0
	
	inputs["kinetic_atk"] = 0



func int_velocity(speed : int) -> Vector2i:
	var v = Vector2i()
	
	# at most will be 1/4 unit/tick slower than actual speed
	# which is like... 2% ish speed at most probably
	v.x = roundi(inputs["x"].mult(speed))
	v.y = roundi(inputs["y"].mult(speed))
		
	return v
