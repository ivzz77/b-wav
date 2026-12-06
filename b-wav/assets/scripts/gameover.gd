class_name GameoverEffect
extends Node2D

@export var timer: float = 0.0

func _process(_t: float) -> void:
	var t = 10.0 - timer
	modulate.a = min(t / 2.5, 0.5)
