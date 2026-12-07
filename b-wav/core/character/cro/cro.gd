class_name Cro
extends Character
#Change GameLogic.gd to test Cro
#World.spawn(Cro.new(0, Vector2(-862.0, 0)))

enum WingSide { LEFT = -1, RIGHT = 1 }

const WING_COOLDOWN_SLOT := 0
const WING_COOLDOWN_TICKS := World.TPS
const RETREAT_SLOT := 1
const RETREAT_COOLDOWN := 120
const RETREAT_TICKS := 8
const RETREAT_DISTANCE := 320.0

var retreat_until := -1
var retreat_step := Vector2i.ZERO
var _wingbeat: Node2D

# Keep sampled local input across rollback
var _aim_inputs: Dictionary[int, Vector2] = {}

func _init(player_id: int = 0, position: Vector2 = Vector2.ZERO) -> void:
	super(player_id, position)
	rollback_fields.append_array(["retreat_until", "retreat_step"])
	# Temp use Kat's frames 
	animations["idle"] = AnimationData.new(["kat.png"], [0], 8, true)
	animations["hurt"] = AnimationData.new(["kat_damaged.png"], [0], IFRAMES)
	animations["attack"] = AnimationData.new(["kat_claw_1.png", "kat_claw_2.png", "kat_claw_3.png", "kat.png"], [0, 3, 7, 13], 15)

func record_aim(t: int, world_position: Vector2) -> void:
	var edge := Vector2(World.ARENA)
	_aim_inputs[t] = world_position.snappedf(1.0 / World.FP).clamp(-edge, edge)
	_aim_inputs.erase(t - World.HISTORY)

func tick(t: int) -> void:
	var pressed: int = actions & ~previous_actions
	if pressed & Action.BRUSH and Round.is_fighting():
		_retreat(t)
	if t < retreat_until:
		vx = retreat_step.x
		vy = retreat_step.y
	super(t)

func _retreat(t: int) -> void:
	if not is_ready(RETREAT_SLOT): return
	var target := opponent()
	if target == null: return
	var forward := get_position().direction_to(target.get_position())
	if forward == Vector2.ZERO:
		forward = Vector2.RIGHT if player == 0 else Vector2.LEFT
	set_cooldown(RETREAT_SLOT, RETREAT_COOLDOWN)
	retreat_step = Vector2i((-forward * RETREAT_DISTANCE * World.FP / RETREAT_TICKS).round())
	retreat_until = t + RETREAT_TICKS
	World.spawn(WindCurrent.new(self, forward))

func check_hits(t: int) -> bool:
	for wind: WindCurrent in World.query(WindCurrent):
		if wind.player == player:
			wind.clear_bullets(t)
	return super(t)

func respawn() -> void:
	super()
	retreat_until = -1
	retreat_step = Vector2i.ZERO

func create(parent: Node2D) -> void:
	super(parent)
	_wingbeat = own(parent, Node2D.new())
	_wingbeat.z_index = 100
	for side in [-1.0, 1.0]:
		var wing := Polygon2D.new()
		wing.polygon = PackedVector2Array([
			Vector2.ZERO, Vector2(5, 14), Vector2(8, 47), Vector2(-1, 35),
			Vector2(-2, 39), Vector2(-9, 23), Vector2(-7, 7)
		])
		wing.color = Color(0.68, 0.88, 1.0, 0.85)
		wing.position.y = side * 6
		wing.scale.y = side
		_wingbeat.add_child(wing)

func render(t: int) -> void:
	super(t)
	_wingbeat.visible = is_alive() and t <= retreat_until
	if _wingbeat.visible:
		_wingbeat.position = get_position()
		_wingbeat.rotation = (-Vector2(retreat_step)).angle()
		var phase := 1.0 - float(retreat_until - t) / RETREAT_TICKS
		var sweep := lerpf(-0.35, 1.0, sin(phase * PI))
		for wing: Polygon2D in _wingbeat.get_children():
			wing.rotation = signf(wing.position.y) * sweep

func act(t: int) -> void:
	var pressed: int = actions & ~previous_actions
	if (pressed & (Action.CLAW | Action.BEAM)) == 0 or not is_ready(WING_COOLDOWN_SLOT):
		return

	var target := opponent()
	if target == null:
		return
	var endpoint: Vector2 = _aim_inputs.get(t, target.get_position())
	var aim_offset := endpoint - get_position()
	if aim_offset == Vector2.ZERO:
		return
	var side := WingSide.LEFT if (pressed & Action.CLAW) != 0 else WingSide.RIGHT
	set_cooldown(WING_COOLDOWN_SLOT, WING_COOLDOWN_TICKS)
	World.spawn(Wing.new(self, aim_offset, side))
	play("attack")
	last_attack = t

class WindCurrent extends Rollbackable:
	const SPEED_PER_TICK := 2.5
	const RADIUS := 104.0

	var player: int
	var origin: Vector2
	var forward: Vector2
	var _streaks: Node2D

	func _init(by: Cro, direction: Vector2) -> void:
		player = by.player
		origin = by.get_position()
		forward = direction

	func center(t: int) -> Vector2:
		return origin + forward * (maxi(0, t - spawned_at) * SPEED_PER_TICK)

	func tick(t: int) -> void:
		# Use the same world-space bounds as Kat's bullets, allowing for the whole gust.
		var edge := Vector2(World.ARENA) + Vector2.ONE * World.BULLET_MARGIN
		var position := center(t + 1)
		if position.distance_squared_to(position.clamp(-edge, edge)) > RADIUS * RADIUS:
			World.despawn(self)

	func clear_bullets(t: int) -> void:
		var current := center(t)
		var previous := center(t - 1)
		for source: Spawner in World.query(Spawner):
			if source.player != 1 - player: continue
			for n in range(source.count() - 1, -1, -1):
				var pos := source.get_position(n)
				var start := pos - previous
				if source.spawned_at < t:
					start -= source.get_velocity(n)
				var end := pos - current
				var nearest := end
				if start != end:
					nearest = Geometry2D.get_closest_point_to_segment(Vector2.ZERO, start, end)
				var kind: int = source.bullets[n * Spawner.STRIDE + 4]
				var reach: float = RADIUS + Spawner.RADIUS.get(kind, 8)
				if nearest.length_squared() <= reach * reach:
					source.free_bullet(n)

	func state() -> Array:
		return [player, origin, forward, spawned_at]

	func create(parent: Node2D) -> void:
		_streaks = own(parent, Node2D.new())
		_streaks.rotation = forward.angle()
		_streaks.z_index = 4
		for i in range(-1, 2):
			var line := Line2D.new()
			line.width = 6.0
			line.antialiased = true
			line.default_color = Color(0.58, 0.89, 1.0, 0.9)
			for j in range(17):
				var u := j / 16.0
				line.add_point(Vector2((u - 0.5) * RADIUS * 1.6, i * 44.0 + 14.0 * sin(TAU * u)))
			_streaks.add_child(line)

	func render(t: int) -> void:
		_streaks.position = center(t)

	func destroyed() -> void:
		# Wide viewports can still see a gust after World drops it from rollback history.
		if is_instance_valid(_streaks) and despawned_at < World.game_tick - World.MAX_ROLLBACK:
			var gust := self # Keep the entity alive while its drawing finishes.
			var bounds := Rect2(-RADIUS, -RADIUS, 2 * RADIUS, 2 * RADIUS)
			while is_instance_valid(_streaks) and _streaks.is_inside_tree() and World.game_tick >= despawned_at:
				gust.render(World.game_tick)
				var on_canvas := _streaks.get_global_transform_with_canvas() * bounds
				if not _streaks.get_viewport_rect().intersects(on_canvas, true): break
				await _streaks.get_tree().process_frame
		super()

class Wing extends Spawner:
	#claw_2.png.
	const BULLET_KIND := Kind.CLAW_3
	const SPEED_PER_TICK := 840.0 / World.TPS
	const RANK_SPACING := 26.0
	const LANE_SPACING := 32.0
	const GUIDE_FORWARD_RATIO := 0.16
	const GUIDE_HEIGHT_RATIO := 0.75
	const STRAIGHT_START_RATIO := 0.35

	var wing_side: WingSide
	var locked_aim_offset: Vector2
	var bend := Curve2D.new()
	var straight_start: Vector2
	var straight_direction: Vector2

	func _init(by: Character, aim_offset: Vector2, side: WingSide) -> void:
		super(by, rad_to_deg(aim_offset.angle()))
		wing_side = side
		locked_aim_offset = aim_offset
		var span := aim_offset.length()
		var target := Vector2(span, 0)
		var guide := Vector2(span * GUIDE_FORWARD_RATIO, side * absf(aim_offset.y) * GUIDE_HEIGHT_RATIO)
		# Keep the bend inside when the cursor is in a corner.
		var heading := aim_offset.angle()
		var edge := Vector2(World.ARENA)
		var world_guide: Vector2 = origin + guide.rotated(heading)
		guide = (world_guide.clamp(-edge, edge) - origin).rotated(-heading)

		# End the bend on the line 
		straight_start = guide.lerp(target, STRAIGHT_START_RATIO)
		straight_direction = (target - guide).normalized()
		bend.add_point(Vector2.ZERO, Vector2.ZERO, guide)
		bend.add_point(straight_start, guide - straight_start)

		# Keep all three lanes on Cro's end
		var spacing_scale := minf(1.0, span / (4.0 * LANE_SPACING))
		for rank in range(-1, 2):
			for lane in range(-1, 2):
				var offset := Vector2(lane * LANE_SPACING, side * rank * RANK_SPACING) * spacing_scale
				spawn_path(_wing_position.bind(offset), BULLET_KIND)

	func _wing_position(age: int, offset: Vector2) -> Vector2:
		var distance := age * SPEED_PER_TICK
		var bend_length := bend.get_baked_length()
		if distance < bend_length:
			return offset + bend.sample_baked(distance)
		return offset + straight_start + straight_direction * (distance - bend_length)

	func state() -> Array:
		return [player, spawned_at, origin, locked_aim_offset, wing_side, bullets]
