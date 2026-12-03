class_name KatSkillView
extends Node2D

const EYE := preload("res://assets/icon.svg")
const INK := Color(0.48, 0.94, 1.0)
var world: World

func _ready() -> void:
	z_index = 2

func _process(_delta: float) -> void:
	queue_redraw()

static func beam_alpha(kat: KatCombatState, t: int) -> float:
	if kat.beam_started < 0 or kat.victims != 0:
		return 0.0
	var alpha := clampf(float(t - kat.beam_started) / (KatLaser.FADE_IN * World.TPS), 0.0, 1.0)
	if kat.firing():
		return alpha
	var fade_age := t - kat.beam_stopped
	return alpha * clampf(1.0 - fade_age / (KatLaser.FADE_OUT * World.TPS), 0.0, 1.0)

static func impact_alpha(kat: KatCombatState, t: int) -> float:
	if kat.last_beam_impact < 0:
		return 0.0
	var age := t - kat.last_beam_impact
	return clampf(1.0 - age / (KatLaser.IMPACT_FADE_OUT * World.TPS), 0.0, 1.0)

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
		_draw_beam(kat.impact_origin, kat.impact_angle, impact_alpha(kat, t))
		_draw_beam(kat.beam_origin, kat.angle, beam_alpha(kat, t))

func _draw_beam(origin: Vector2, angle: float, alpha: float) -> void:
	if alpha <= 0.0:
		return
	var tip := origin + Vector2.from_angle(angle) * KatCombatState.BEAM_LENGTH
	draw_line(origin, tip, Color(INK, alpha * 0.55), KatCombatState.BEAM_WIDTH, true)
	draw_line(origin, tip, Color(Color.WHITE, alpha), KatCombatState.BEAM_WIDTH * 0.4, true)
