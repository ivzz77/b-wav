class_name KatSkillView
extends Node2D

const EYE := preload("res://assets/icon.svg")
const INK := Color(0.48, 0.94, 1.0)
var world: World

func _ready() -> void:
	z_index = 2

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	var t := world.get_game_tick()
	for id in [0, 1]:
		var kat := world.get_skill_state(id) as KatCombatState
		if kat == null:
			continue
		if kat.brushing(t) and kat.path.size() >= 2:
			draw_polyline(kat.path, INK, 4.0, true)
		if t < kat.eye_until:
			var size := EYE.get_size() * 0.5
			draw_texture_rect(EYE, Rect2(kat.eye_position - size * 0.5, size), false, INK)
		if kat.beam_started < 0:
			continue
		var alpha := clampf(float(t - kat.beam_started) / (KatLaser.FADE_IN * World.TPS), 0.0, 1.0)
		if not kat.firing():
			alpha *= clampf(1.0 - (t - kat.beam_stopped) / (KatLaser.FADE_OUT * World.TPS), 0.0, 1.0)
		if alpha > 0.0:
			var tip := kat.beam_origin + Vector2.from_angle(kat.angle) * KatCombatState.BEAM_LENGTH
			draw_line(kat.beam_origin, tip, Color(INK, alpha * 0.55), KatCombatState.BEAM_WIDTH, true)
			draw_line(kat.beam_origin, tip, Color(Color.WHITE, alpha), KatCombatState.BEAM_WIDTH * 0.4, true)
