class_name KatCatseye
extends RefCounted

signal hit(character: Object, damage: int)

const DAMAGE := 1
const LIFETIME := 15.0
const MAX_SHOTS := 2

var _eye: Sprite2D
var _laser: KatLaser
var _expires_at: float
var _shots_left: int
var _firing := false
var _victims: Array[int] = []


func _init(eye: Sprite2D, laser: KatLaser) -> void:
	_eye = eye
	_laser = laser


func place(center: Vector2, time: float) -> void:
	if _eye.visible:
		_despawn(time)
	_expires_at = time + LIFETIME
	_shots_left = MAX_SHOTS
	_eye.global_position = center
	_eye.show()


func start_firing(target: Vector2, time: float) -> bool:
	if not _eye.visible:
		return false
	if not _firing:
		_firing = true
		_shots_left -= 1
		_victims.clear()
		_laser.start(_eye.global_position, target, time)
	return true


func stop_firing(time: float) -> void:
	if _firing:
		if _shots_left == 0:
			_despawn(time)
		else:
			_laser.cancel(time)
			_firing = false


func _despawn(time: float) -> void:
	_laser.cancel(time)
	_firing = false
	# Leave fade out at the old position,new eye will spawn immediately.
	var remnant := _eye.duplicate() as Sprite2D
	_eye.add_sibling(remnant)
	remnant.global_transform = _eye.global_transform
	_eye.hide()
	var shrink := remnant.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	shrink.tween_property(remnant, "scale", Vector2.ZERO, KatLaser.FADE_OUT)
	shrink.tween_callback(remnant.queue_free)


func advance(time: float, brush_motion: Vector2, delta: float) -> void:
	if _eye.visible and time >= _expires_at:
		_despawn(time)
	else:
		_laser.advance(brush_motion, delta)


func check_hit(character: Object, center: Vector2, radius: float, time: float) -> bool:
	if not _laser.intersects_circle(center, radius, time):
		return false
	var id := character.get_instance_id()
	if not _victims.has(id):
		_victims.append(id)
		hit.emit(character, DAMAGE)
	return true
