extends Control

@export var stuff: Array[Control]
@export var color: Color

var _spectrum: AudioEffectSpectrumAnalyzerInstance
var _transition = false

func _ready() -> void:
	var bus_idx = AudioServer.get_bus_index("Master")
	var analyzer = AudioEffectSpectrumAnalyzer.new()
	AudioServer.add_bus_effect(bus_idx, analyzer, 0)
	_spectrum = AudioServer.get_bus_effect_instance(bus_idx, 0)
	
	$AudioStreamPlayer.play(0.0)
	for i in range(stuff.size() - 1):
		await get_tree().create_timer(1.5).timeout
		if stuff.size() == 0: break
		stuff[i].visible = false
		stuff[i + 1].visible = true
	create_tween().tween_property($background, "color", color, 0.8)

func get_playback_loudness() -> float:
	if _spectrum == null: return 0.0
	var mag: Vector2 = _spectrum.get_magnitude_for_frequency_range(
		20.0, 20000.0, AudioEffectSpectrumAnalyzerInstance.MAGNITUDE_MAX
	)
	
	var linear_amp: float = (mag.x + mag.y) * 0.5
	return clampf(linear_amp * 1000.0, 0.0, 1000.0)
	
func _process(delta: float) -> void:
	if stuff.size() == 0: return
	
	var magnitude = get_playback_loudness()
	var target_scale = Vector2.ONE * (magnitude / 100.0 + 0.8)
	var speed = 80.0 if target_scale.x > $RichTextLabel4/logo.scale.x else 15.0
	$RichTextLabel4/logo.scale = $RichTextLabel4/logo.scale.lerp(target_scale, 1.0 - exp(-speed * delta))

func _input(event: InputEvent) -> void:
	if event is not InputEventKey: return
	if _transition: return
	_transition = true
	
	for thing in stuff: thing.queue_free()
	stuff = []
	
	$background.color = Color(1, 1, 1);
	create_tween().tween_property($background, "color", Color(0, 0, 0), 0.8)
	await get_tree().create_timer(0.5).timeout
	get_tree().change_scene_to_file("res://scenes/main.tscn")
