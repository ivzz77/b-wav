class_name RoundCountdownLabel
extends RichTextLabel

@export var timer: float = 0.0

func _process(delta: float) -> void:
	if timer > 0.0:
		scale = Vector2(1, 2) * max(1.1 - (3.0 - timer) * 0.3, 1.0)
		var opacity = 0.0 if fmod(timer, 1.0) < 0.3 else (fmod(timer, 1.0) - 0.3) / 0.6
		text = "%d" % (floor(timer) + 1)
		modulate.a = minf((3.0 - timer) / 0.3, 1.0)
		self_modulate = Color(1,1,1, opacity)
	else:
		var color = 0.0 if fmod(abs(timer) * 4.0, 1.0) > 0.5 else 1.0
		text = "GO"
		self_modulate = Color(color, color, color, 1.0)
		modulate.a = 1.0 + timer * 2.3
		scale += Vector2.ONE * delta * 1.0
		if modulate.a < 0.0: queue_free()
