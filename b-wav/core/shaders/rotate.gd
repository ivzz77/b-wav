extends TextureRect

@export var speed: float = 20.0

func _process(delta: float) -> void:
	rotation += delta * deg_to_rad(speed)
