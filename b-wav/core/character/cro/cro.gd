class_name Cro
extends Character

enum WingSide { LEFT = -1, RIGHT = 1 }

const WING_COOLDOWN_SLOT := 0
const WING_COOLDOWN_TICKS := World.TPS

func act(t: int) -> void:
	var pressed: int = actions & ~previous_actions
	if (pressed & (Action.CLAW | Action.BEAM)) == 0 or not is_ready(WING_COOLDOWN_SLOT):
		return

	var diameter := opponent().get_position() - get_position()
	if diameter == Vector2.ZERO:
		return
	var side := WingSide.LEFT if (pressed & Action.CLAW) != 0 else WingSide.RIGHT
	set_cooldown(WING_COOLDOWN_SLOT, WING_COOLDOWN_TICKS)
	World.spawn(Wing.new(self, diameter, side))
	CharacterRenderer.play(player, "attack")
	last_attack = t

class Wing extends Spawner:
	#assets/sprites/claw_2.png.
	const BULLET_KIND := Kind.CLAW_1 + 2
	const SPEED_PER_TICK := 600.0 / World.TPS
	const RANK_SPACING := 26.0
	const LANE_SPACING := 32.0
	const HEIGHT_RATIO := 0.30
	const MAX_ARC_HEIGHT := 240.0

	var wing_side: WingSide
	var span: float
	var arc_height: float
	var bend_length: float
	var travel_length: float
	var flight_ticks: int

	func _init(by: Character, diameter: Vector2, side: WingSide) -> void:
		super(by, rad_to_deg(diameter.angle()))
		wing_side = side
		span = diameter.length()
		arc_height = _fit_height(diameter)
		bend_length = PI * 0.5 * arc_height
		travel_length = 2.0 * bend_length + (span - 2.0 * arc_height)
		flight_ticks = maxi(SPAWN_GRACE, ceili(travel_length / SPEED_PER_TICK))

		var spacing_scale := minf(1.0, span / (4.0 * LANE_SPACING))
		for rank in range(-1, 2):
			for lane in range(-1, 2):
				var offset := Vector2(lane * LANE_SPACING, side * rank * RANK_SPACING) * spacing_scale
				spawn_path(_arc_position.bind(offset), BULLET_KIND)

	func _fit_height(diameter: Vector2) -> float:
		var height := minf(span * 0.5 * HEIGHT_RATIO, MAX_ARC_HEIGHT)
		var forward := diameter.normalized().abs()
		var target: Vector2 = origin + diameter
		for axis in range(2):
			var overhang := 1.0 - forward[axis]
			if overhang > 0.0:
				var margin: float = World.ARENA[axis] - maxf(absf(origin[axis]), absf(target[axis]))
				height = minf(height, maxf(0.0, margin) / overhang)
		return height

	func _bend(distance: float) -> Vector2:
		var phase := distance / arc_height
		return Vector2(arc_height * (1.0 - cos(phase)), wing_side * arc_height * sin(phase))

	func _arc_position(age: int, offset: Vector2) -> Vector2:
		var distance := travel_length * (float(age) / flight_ticks)
		if distance < bend_length:
			return offset + _bend(distance)
		if distance <= travel_length - bend_length:
			return offset + Vector2(arc_height + distance - bend_length, wing_side * arc_height)
		var from_target := _bend(travel_length - distance)
		return offset + Vector2(span - from_target.x, from_target.y)

	func tick(t: int) -> void:
		var age: int = t + 1 - spawned_at
		if age > flight_ticks or bullets.is_empty():
			World.despawn(self)
			return
		for i in range(0, bullets.size(), STRIDE):
			var path: Callable = paths[bullets[i + 6]]
			var next := _fixed(path.call(age))
			bullets[i + 2] = next.x - bullets[i]
			bullets[i + 3] = next.y - bullets[i + 1]
			bullets[i] = next.x
			bullets[i + 1] = next.y

	func state() -> Array:
		return [bullets]
