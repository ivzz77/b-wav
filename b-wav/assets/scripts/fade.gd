extends ColorRect

func _ready() -> void:
	modulate = Color.BLACK
	create_tween().tween_property(self, "modulate", Color(0, 0, 0, 0), 0.4)
