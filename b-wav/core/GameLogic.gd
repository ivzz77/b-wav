extends Node2D

# gamelogic, hella wip!!! D:

const Kind = BulletData.Kind
const Pattern = BulletData.Pattern
const PlayerButton = AttackDatabase.PlayerButton
const PlayerType = AttackDatabase.PlayerType
const TPS = World.TPS
const NONE = Vector3i.ZERO

enum Mode { LOCAL, UDP_HOST, UDP_CLIENT, WEBRTC }

# [ up, left, down, right, focus, ring, hearts, brush, secondary, primary ]
const KEYS_P1 = [ KEY_W, KEY_A, KEY_S, KEY_D, KEY_SPACE, KEY_R, KEY_T, KEY_SHIFT, KEY_E, KEY_Q ]
const KEYS_P2 = [ KEY_I, KEY_J, KEY_K, KEY_L, KEY_U, KEY_O, KEY_P, KEY_Y, KEY_H, KEY_N ]

@export var mode: Mode = Mode.LOCAL
@export var p1_type: AttackDatabase.PlayerType = AttackDatabase.PlayerType.KAT
@export var p2_type: AttackDatabase.PlayerType = AttackDatabase.PlayerType.KAT

@export_group("Network")
@export var remote_address = "127.0.0.1"
@export var udp_base_port = 7000
@export var input_delay = 2
@export var debug_latency_ms = 0
@export var debug_loss = 0.0

@export_group("Sprites")
@export var circle_sprite: Sprite2D
@export var heart_sprite: Sprite2D
@export var small_sprite: Sprite2D
@export var wide_sprite: Sprite2D
@export var claw_sprites: Array[Sprite2D] = []
@export var player_sprites: Array[Node2D] = []

var world: World
var net: NetworkWorld
var bullets: BulletRenderer
var characters: CharacterRenderer

static var _shake: float = 0.0
var _udp: PacketPeerUDP
var _hud: Label

var _inputs = [ NONE, NONE ]
var _previous = [ 0, 0 ]

static func _on_character_collide(_v: int, _b: int) -> void:
	# ok ill just
	_shake = 8.0

## Some utilities
static func _read_keys(keys: Array, use_mouse: bool = false) -> Vector3i:
	var direction = Vector2.ZERO
	if Input.is_physical_key_pressed(keys[0]): direction.y -= 1
	if Input.is_physical_key_pressed(keys[1]): direction.x -= 1
	if Input.is_physical_key_pressed(keys[2]): direction.y += 1
	if Input.is_physical_key_pressed(keys[3]): direction.x += 1
	direction = direction.normalized()

	var actions = 0
	if Input.is_physical_key_pressed(keys[4]): actions |= Character.Action.FOCUSING
	if Input.is_physical_key_pressed(keys[5]): actions |= PlayerButton.ATTACK
	if Input.is_physical_key_pressed(keys[6]): actions |= PlayerButton.SPECIAL

	if Input.is_physical_key_pressed(keys[7]): actions |= PlayerButton.BRUSH
	if Input.is_physical_key_pressed(keys[8]): actions |= PlayerButton.SECONDARY
	if Input.is_physical_key_pressed(keys[9]): actions |= PlayerButton.PRIMARY
	if use_mouse:
		if Input.is_action_pressed("first_atk"): actions |= PlayerButton.PRIMARY
		if Input.is_action_pressed("second_atk"): actions |= PlayerButton.SECONDARY
		if Input.is_action_pressed("mobility_atk"): actions |= PlayerButton.BRUSH

	var q = NetworkWorld.QUANT
	return Vector3i(roundi(direction.x * q), roundi(direction.y * q), actions)

func _ready() -> void:
	_register_patterns()
	_register_attacks()

	world = _make_world()
	_spawn_players()

	bullets = BulletRenderer.new(self, world)
	bullets.add_object_pool(Kind.CIRCLE, circle_sprite)
	bullets.add_object_pool(Kind.HEART, heart_sprite)
	bullets.add_object_pool(Kind.SMALL, small_sprite)
	bullets.add_object_pool(Kind.WIDE, wide_sprite)
	for index in range(claw_sprites.size()):
		bullets.add_object_pool(Kind.CLAW_1 + index, claw_sprites[index])
	characters = CharacterRenderer.new(world, player_sprites)
	var skill_view := KatSkillView.new()
	skill_view.world = world
	add_child(skill_view)
	world.character_collided_bullet.connect(_on_character_collide)

	_hud = Label.new()
	_hud.top_level = true
	_hud.position = Vector2(-1920 - 50, -1080 - 50) / 2
	add_child(_hud)

func _exit_tree() -> void:
	PatternData._pattern_registry.clear()
	AttackDatabase.clear()
	if _udp != null: _udp.close()

func _make_world() -> World:
	if mode == Mode.LOCAL:
		# no netcode pal
		var local = World.new()
		local.before_character_tick.connect(_apply_local_inputs)
		return local

	# ok crap looks like we do
	net = NetworkWorld.new()
	net.input_delay = input_delay
	net.debug_latency_frames = int(round(debug_latency_ms / (1000.0 / TPS)))
	net.debug_jitter_frames = net.debug_latency_frames / 4
	net.debug_loss = debug_loss
	net.player_actions.connect(_on_player_actions)
	
	# ok we wont do udp stuff here LOL LOL !! LOL
	if mode == Mode.WEBRTC: return net
	
	var id = 0 if mode == Mode.UDP_HOST else 1
	net.local_id = id
	net.remote_id = 1 - id

	_udp = PacketPeerUDP.new()
	var err = _udp.bind(udp_base_port + id)
	if err != OK: push_error("could not bind port %d (%s)" % [udp_base_port + id, error_string(err)])
	_udp.set_dest_address(remote_address, udp_base_port + 1 - id)
	net.use_transport(_udp)
	return net

# ok same spawn order on both peers
func _spawn_players() -> void:
	var types = [ p1_type, p2_type ]
	for id in [0, 1]:
		var start = Vector2i(0, 300 if id == 0 else -300)
		if id < player_sprites.size() and player_sprites[id] != null:
			start = Vector2i(player_sprites[id].position)
		world.spawn_character(types[id], id, start)

func _register_patterns() -> void:
	PatternData.register_pattern(Pattern.HEARTS, Patterns.prepare_hearts(3, 10, 0.25))
	PatternData.register_pattern(Pattern.PYRAMID, Patterns.prepare_pyramid(3, Vector2.ZERO, 48, 5, 500))
	PatternData.register_pattern(Pattern.CIRCLE_CIRCLE, Patterns.prepare_circle_circle(8, 4, 62, 350, 1, 0.1))
	PatternData.register_pattern(Pattern.ZIGZAG, Patterns.prepare_zigzag(6, 3, 400, 40))
	PatternData.register_pattern(Pattern.CLAW, Patterns.prepare_claw())
	for level in range(1, KatPrimary.POWER_LEVELS + 1):
		PatternData.register_pattern(Pattern.KAT_CLAW_1 + level - 1, KatPrimary.build_pattern(level))
	PatternData.register_pattern(Pattern.CRO_LEFT_WING, CroWing.build_pattern(CroWing.WingSide.LEFT))
	PatternData.register_pattern(Pattern.CRO_RIGHT_WING, CroWing.build_pattern(CroWing.WingSide.RIGHT))

func _register_attacks() -> void:
	AttackDatabase.register_attack(PlayerType.KAT, 0b01, 24, Attacks.aimed(Pattern.CLAW))
	AttackDatabase.register_attack(PlayerType.KAT, 0b100, KatPrimary.COOLDOWN_TICKS, Attacks.kat_claw, PlayerButton.CLAW)
	AttackDatabase.register_attack(PlayerType.KAT, 0b10, 240, Attacks.with_follow_up(Pattern.HEARTS, Pattern.HEARTS, 30), PlayerButton.SPECIAL)
	AttackDatabase.register_attack(PlayerType.CRO, CroWing.TIMER_MASK, CroWing.COOLDOWN_TICKS, CroWing.fire.bind(Pattern.CRO_LEFT_WING), PlayerButton.PRIMARY)
	AttackDatabase.register_attack(PlayerType.CRO, CroWing.TIMER_MASK, CroWing.COOLDOWN_TICKS, CroWing.fire.bind(Pattern.CRO_RIGHT_WING), PlayerButton.SECONDARY)

func _apply_local_inputs() -> void:
	if world.is_frozen(): return
	for id in [0, 1]:
		var input = _inputs[id]
		_on_player_actions(id, input.z, _previous[id])
		world.set_character_velocity(id, world.get_character_velocity_of(id, input))
		_previous[id] = input.z

# runs inside the step for both players, so attacks roll back with everything else
func _on_player_actions(player: int, actions: int, _previous_actions: int) -> void:
	var skills := world.get_skill_state(player)
	var t := world.get_game_tick()
	if skills != null:
		actions = skills.process_input(actions, t, world.get_character_position(player), world.get_character_position(1 - player))

	var used = 0
	for button in [ PlayerButton.ATTACK, PlayerButton.SPECIAL, PlayerButton.PRIMARY, PlayerButton.SECONDARY ]:
		# sonion i tracked this bug
		if (actions & button) == 0: continue

		var fired = AttackDatabase.try_attack(world, player, button, used)
		if fired == 0: continue
		used |= fired
		
		# ok lets play the attack anim!!
		if skills != null:
			skills.last_attack = t
		else:
			characters.play(player, "attack")

func _physics_process(_delta: float) -> void:
	var p1 := _read_keys(KEYS_P1, true)
	if net == null:
		_inputs[0] = p1
		_inputs[1] = _read_keys(KEYS_P2)
		world.simulate()
	else:
		net.set_local_input(Vector2(p1.x, p1.y) / NetworkWorld.QUANT, p1.z)
		net.update()

func _draw_shake(delta: float) -> void:
	_shake *= exp(-8 * delta)
	$Camera2D.global_position = _shake * Vector2(randf() - 0.5, randf() - 0.5) * 20

func _process(delta: float) -> void:
	bullets.draw()
	characters.draw(delta)
	_draw_shake(delta)

	if has_node("Border"):
		$Border.material.set_shader_parameter("position_a", world.get_character_position(0))
		$Border.material.set_shader_parameter("position_b", world.get_character_position(1))

	var text = "tick %d (game %d)   health %d / %d" % [
		world.get_tick(), world.get_game_tick(), world.get_character_health(0), world.get_character_health(1)]
	if net != null:
		if not net.started: text = "waiting for the other player (port %d -> %s:%d)" % [udp_base_port + net.local_id, remote_address, udp_base_port + net.remote_id]
		else: text += "   you are player %d\nrollbacks %d (%d ticks)   stalls %d   predicting %d   desyncs %d" % [
			net.local_id, net.rollbacks, net.resimulated_ticks, net.stalls, net.get_tick() - net.remote_confirmed, net.desyncs]
	_hud.text = text
