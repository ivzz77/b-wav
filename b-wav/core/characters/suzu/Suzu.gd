class_name Suzu
extends Character

# Positive tile IDs are face-up, negative IDs are concealed.
# Tile faces from https://github.com/FluffyStuff/riichi-mahjong-tiles (CC0).
const TILE_TEXTURES = [
	preload("res://assets/sprites/mahjong/Back.svg"), preload("res://assets/sprites/mahjong/Sou1.png"),
	preload("res://assets/sprites/mahjong/Haku.png"), preload("res://assets/sprites/mahjong/Chun.png"),
	preload("res://assets/sprites/mahjong/Hatsu.png"),
]
const BACK_KIND = 32
const ENHANCED_SCALE = 1.2
const TILE_HEIGHT = 42.0
const TILE_ASPECT = 0.75 
const TILE_SPEED = 11.0 
const HAND_SPREAD = 24.0
const RIICHI_SPREAD = 50.0
const RIICHI_MIN_SPEED = 10.0
const RIICHI_MAX_SPEED = 12.0
const CHARGE_MOVE_MULTIPLIER = 0.65
const GROUP_DELAY = 20
const REDEAL_DELAY = 100
const CHARGE_STAGE = 40
const WALL_COOLDOWN = 600

const BASIC_ATTACK_ID = 0
const SPECIAL_ATTACK_ID = 1
const CLAW_ATTACK_ID = 2

var hand := PackedInt32Array()
var groups := PackedInt32Array()
var group_ready_at := 0
var hand_ready_at := 0
var wall_ready_at := 0
var charge_started := -1
var _rng := RandomNumberGenerator.new()
var draw_state: int:
	get: return _rng.state
	set(value): _rng.state = value

var _charge_ring: Line2D

func _init(id: int = 0, position: Vector2 = Vector2.ZERO, hand_seed: int = 1) -> void:
	super(id, position)
	rollback_fields.append_array(["hand", "groups", "group_ready_at", "hand_ready_at",
		"wall_ready_at", "charge_started", "draw_state"])
	_rng.seed = hand_seed
	_deal()
	animations["idle"] = AnimationData.new(["kat.png"], [0], 8, true)
	animations["hurt"] = AnimationData.new(["kat_damaged.png"], [0], Character.IFRAMES)

func _deal() -> void:
	hand.clear()
	groups = PackedInt32Array([3, 3, 3, 3, 3])
	groups[_rng.randi_range(0, 4)] = 2
	for i in groups.size():
		if groups[i] == 3 and _rng.randi_range(0, 7) == 0: groups[i] = 4
		var face := _rng.randi_range(1, TILE_TEXTURES.size() - 1)
		for j in groups[i]:
			var revealed := (groups[i] == 4 and j in [1, 2]) or _rng.randi_range(0, 7) == 0
			hand.append(face if revealed else -face)

func apply_input(input: Vector3i) -> void:
	super(input)
	if (actions & Action.BEAM) == 0: return
	var starting: bool = (previous_actions & Action.BEAM) == 0 and Round.is_fighting() and World.game_tick >= hand_ready_at
	if charge_started >= 0 or starting:
		vx = roundi(vx * CHARGE_MOVE_MULTIPLIER)
		vy = roundi(vy * CHARGE_MOVE_MULTIPLIER)

func tick(t: int) -> void:
	super(t)
	if not Round.is_fighting() or opponent() == null:
		charge_started = -1
		return
	if hand.is_empty() and t >= hand_ready_at: _deal()
	if charge_started >= 0:
		if (actions & Action.BEAM) == 0:
			_fire_hand(t, true)
			charge_started = -1
		return
	var pressed: int = actions & ~previous_actions
	if pressed & Action.BEAM and not hand.is_empty():
		charge_started = t
		return
	if pressed & Action.BRUSH and t >= wall_ready_at:
		World.spawn(Wall.new(self, aim(), _rng.randi_range(1, TILE_TEXTURES.size() - 1)))
		wall_ready_at = t + WALL_COOLDOWN
	if pressed & Action.CLAW and not hand.is_empty() and t >= group_ready_at:
		_fire_hand(t, false)

func _fire_hand(t: int, riichi: bool) -> void:
	var count := hand.size() if riichi else groups[0]
	var tiles := hand.slice(0, count)
	if groups.size() == 1 and not Array(tiles).any(func(tile: int) -> bool: return tile > 0):
		_reveal(tiles, 1)
	if riichi: _reveal(tiles, mini(2, (t - charge_started) / CHARGE_STAGE))
	var facing := aim()
	var spread := RIICHI_SPREAD if riichi else HAND_SPREAD
	var angle_step := spread / (count - 1)
	var first_angle := -spread * 0.5
	# An even volley includes the aim axis by leaving one outer lane empty.
	if riichi and count % 2 == 0:
		angle_step = spread / count
		if _rng.randi_range(0, 1) == 1: first_angle += angle_step
	var volleys: Array[TileVolley] = [null, null]
	var bonus := rhythm_power_bonus(t)
	for i in count:
		var face := maxi(0, tiles[i])
		var grade := int(face > 0)
		if volleys[grade] == null:
			volleys[grade] = TileVolley.new(self, get_position(), facing, grade == 1, bonus)
		var offset := first_angle + i * angle_step
		var speed_px := _rng.randf_range(RIICHI_MIN_SPEED, RIICHI_MAX_SPEED) if riichi else TILE_SPEED
		volleys[grade].add_tile(face, offset, speed_px)
	for volley in volleys:
		if volley != null: World.spawn(volley)
	hand = hand.slice(count)
	groups = groups.slice(groups.size() if riichi else 1)
	group_ready_at = t + GROUP_DELAY
	if hand.is_empty(): hand_ready_at = t + REDEAL_DELAY
	last_attack = t

func _reveal(tiles: PackedInt32Array, amount: int) -> void:
	for _flip in amount:
		var concealed := PackedInt32Array()
		for i in tiles.size():
			if tiles[i] < 0: concealed.append(i)
		if concealed.is_empty(): return
		var index := concealed[_rng.randi_range(0, concealed.size() - 1)]
		tiles[index] = -tiles[index]

func rhythm_power_bonus(_t: int) -> int: return 0

func get_cooldown(slot: int) -> int:
	var ready_at: int
	match slot:
		BASIC_ATTACK_ID: ready_at = hand_ready_at
		SPECIAL_ATTACK_ID: ready_at = wall_ready_at
		CLAW_ATTACK_ID: ready_at = maxi(group_ready_at, hand_ready_at)
		_: return super(slot)
	return ceili(maxi(0, ready_at - World.game_tick) / 4.0)

func is_ready(slot: int) -> bool: return get_cooldown(slot) == 0

func check_hits(t: int) -> bool:
	for wall in World.query(Wall):
		if wall.player == player: wall.intercept(t)
	var hit := super(t)
	if hit: charge_started = -1
	return hit

func respawn() -> void:
	super()
	charge_started = -1
	group_ready_at = 0
	hand_ready_at = 0
	wall_ready_at = 0
	_deal()

func create(parent: Node) -> void:
	super(parent)
	for face in TILE_TEXTURES.size():
		if Spawner.pools.has(BACK_KIND + face): continue
		var sprite := Sprite2D.new()
		sprite.texture = TILE_TEXTURES[face]
		sprite.scale *= TILE_HEIGHT / sprite.texture.get_height()
		if face != 0: sprite.scale *= ENHANCED_SCALE
		Spawner.add_bullet_pool(BACK_KIND + face, sprite)
		sprite.free()
	_charge_ring = own(parent, Line2D.new())
	_charge_ring.z_index = 100
	_charge_ring.closed = true
	_charge_ring.antialiased = true
	for i in 48: _charge_ring.add_point(Vector2.from_angle(TAU * i / 48.0) * 64.0)

func render(t: int) -> void:
	super(t)
	_charge_ring.visible = is_alive() and charge_started >= 0
	if not _charge_ring.visible: return
	_charge_ring.position = get_position() + _offset
	var age := maxi(0, t - charge_started)
	var stage := mini(2, age / CHARGE_STAGE)
	var since_stage := age - stage * CHARGE_STAGE
	var pulse := 1.0 - clampf(since_stage / 9.0, 0.0, 1.0)
	_charge_ring.default_color = [Color.AQUAMARINE, Color.GOLD, Color.WHITE][stage]
	_charge_ring.width = 2.5 + stage + pulse * 5.0
	_charge_ring.scale = Vector2.ONE * (1.0 + stage * 0.12 + pulse * 0.15)

class TileVolley extends Spawner:
	var enhanced: bool
	var shot_power: int

	func _init(by: Character, start: Vector2, facing: float, face_up: bool, bonus: int) -> void:
		super(by, facing)
		origin = start
		enhanced = face_up
		shot_power = 1 + int(face_up) + bonus

	func add_tile(face: int, offset: float, speed_px: float) -> void:
		spawn_polar(offset, speed_px * (ENHANCED_SCALE if enhanced else 1.0), BACK_KIND + face)

	func half_size() -> Vector2:
		return Vector2(TILE_ASPECT, 1.0) * TILE_HEIGHT * 0.5 * (ENHANCED_SCALE if enhanced else 1.0)

	func hit_test(px: int, py: int, radius: int, t: int) -> int:
		var target := Vector2(px, py) / World.FP
		var target_radius := float(radius) / World.FP
		var half_extents := half_size()
		for n in count():
			if t - bullets[n * STRIDE + 5] < SPAWN_GRACE: continue
			var local := (target - get_position(n)).rotated(-get_velocity(n).angle())
			var nearest := local.clamp(-half_extents, half_extents)
			if nearest.distance_squared_to(local) <= target_radius * target_radius: return n
		return -1

	func state() -> Array: return [player, bullets, enhanced, shot_power]

class Wall extends Rollbackable:
	const COUNT = 7
	const THICKNESS = 56.0
	const WIDTH = COUNT * THICKNESS * TILE_ASPECT
	const FIRST_SHOT = 30
	const INTERVAL = 24

	var player: int
	var center: Vector2
	var side: Vector2
	var dora: int
	var remaining := COUNT
	var _outline := PackedVector2Array()
	var _tiles: Array[Sprite2D] = []

	func _init(by: Character, facing: float, face: int) -> void:
		rollback_fields = ["remaining"]
		var forward := Vector2.from_angle(deg_to_rad(facing))
		center = by.get_position() + forward * 80.0
		side = forward.orthogonal()
		var end := side * WIDTH * 0.5
		var edge := forward * THICKNESS * 0.5
		_outline = PackedVector2Array([center - end - edge, center + end - edge,
			center + end + edge, center - end + edge])
		player = by.player
		dora = face

	func _tile_position(index: int) -> Vector2:
		return center + side * ((index + 0.5) * WIDTH / COUNT - WIDTH * 0.5)

	func tick(t: int) -> void:
		var owner := World.player(player) as Suzu
		var target := World.player(1 - player)
		if owner == null or target == null or not Round.is_fighting():
			World.despawn(self)
			return
		var index := COUNT - remaining
		if t + 1 - spawned_at != FIRST_SHOT + index * INTERVAL: return
		var start := _tile_position(index)
		var facing := rad_to_deg((target.get_position() - start).angle())
		var last := remaining == 1
		var volley := TileVolley.new(owner, start, facing, last, owner.rhythm_power_bonus(t))
		volley.add_tile(dora if last else 0, 0, TILE_SPEED)
		World.spawn(volley)
		remaining -= 1
		if remaining == 0: World.despawn(self)

	func clip_distance(start: Vector2, direction: Vector2, half_width: float, distance: float) -> float:
		if distance <= 0.0: return 0.0
		var edge := direction.orthogonal() * half_width
		var end := start + direction * distance
		var strip := PackedVector2Array([start - edge, end - edge, end + edge, start + edge])
		var overlap := Geometry2D.intersect_polygons(_outline, strip)
		if overlap.is_empty(): return distance
		var nearest := distance
		for point in overlap[0]: nearest = minf(nearest, (point - start).dot(direction))
		return maxf(0.0, nearest)

	func _blocks_round(prev: Vector2, pos: Vector2, radius: float) -> bool:
		if Geometry2D.is_point_in_polygon(pos, _outline): return true
		for i in _outline.size():
			var a := _outline[i]
			var b := _outline[(i + 1) % _outline.size()]
			if pos == prev:
				if pos.distance_squared_to(Geometry2D.get_closest_point_to_segment(pos, a, b)) <= radius * radius: return true
			else:
				var pair := Geometry2D.get_closest_points_between_segments(prev, pos, a, b)
				if pair[0].distance_squared_to(pair[1]) <= radius * radius: return true
		return false

	func intercept(t: int) -> void:
		for source: Spawner in World.query(Spawner):
			if source.player != 1 - player: continue
			for n in range(source.count() - 1, -1, -1):
				var pos := source.get_position(n)
				var prev := pos
				if source.spawned_at < t: prev -= source.get_velocity(n)
				if source is TileVolley:
					var half_extents: Vector2 = source.half_size()
					var direction := Vector2.from_angle(source.get_velocity(n).angle())
					var distance := prev.distance_to(pos) + 2.0 * half_extents.x
					var start := prev - direction * half_extents.x
					if clip_distance(start, direction, half_extents.y, distance) >= distance: continue
				else:
					var kind: int = source.bullets[n * Spawner.STRIDE + 4]
					if not _blocks_round(prev, pos, float(Spawner.RADIUS.get(kind, 8))): continue
				source.free_bullet(n)

	func state() -> Array: return [player, spawned_at, center, side, dora, remaining]

	func create(parent: Node) -> void:
		for i in COUNT:
			var tile := Sprite2D.new()
			tile.texture = TILE_TEXTURES[dora if i == COUNT - 1 else 0]
			tile.scale *= THICKNESS / tile.texture.get_height()
			tile.position = _tile_position(i)
			tile.rotation = side.angle()
			tile.z_index = 6
			own(parent, tile)
			_tiles.append(tile)

	func render(_t: int) -> void:
		for i in COUNT: _tiles[i].visible = is_alive() and i >= COUNT - remaining
