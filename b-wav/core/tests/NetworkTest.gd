extends Node2D

# mid online 2p test for network world. i also made some ui in the same script
# so we don't have a random scene file for it. using this for debugging webrtc networking
# shift to focus, space to attack
# magical

const TestWorld = preload("res://core/tests/BackendTest.gd")
const Kind = BulletData.Kind
const Pattern = BulletData.Pattern
const TPS = TestWorld.TPS
const SHOT = 100
const PLAYER_RADIUS = 6.0
const UDP_PORTS = [7000, 7001]

const SMOOTH_HALF_LIFE = 0.08
const SNAP_DISTANCE = 200.0

enum Mode { WEBRTC, UDP_HOST, UDP_CLIENT }

@export var mode: Mode = Mode.WEBRTC
@export var remote_address = "127.0.0.1"
@export var udp_base_port = 7000
@export var input_delay = 2
@export var debug_latency_ms = 0
@export var debug_loss = 0.0

@export var circle_sprite: Sprite2D
@export var heart_sprite: Sprite2D
@export var small_sprite: Sprite2D
@export var wide_sprite: Sprite2D
@export var player_sprites: Array[Node2D] = []

var world: NetworkWorld
var renderer: BulletRenderer
var hits = 0
var input_source: Callable

var _udp: PacketPeerUDP
var _offsets = [ Vector2.ZERO, Vector2.ZERO ]
var _schedule: Dictionary[int, Array] = {}
var _was_hit = false

var _ui: VBoxContainer
var _status: Label
var _my_code: TextEdit
var _their_code: TextEdit
var _hud: Label

func _register_patterns() -> void:
	# ok maybe i shouldve done this a little cleaner /shrug
	var builder = TestWorld.new()
	AttackData.register_attack(Pattern.SPIRAL, builder.prepare_spiral(128))
	AttackData.register_attack(Pattern.HEARTS, builder.prepare_hearts(5, 8, 0.4))
	AttackData.register_attack(Pattern.PYRAMID, builder.prepare_pyramid(10, Vector2.ZERO, 64, 5, 500))
	AttackData.register_attack(Pattern.CIRCLE_CIRCLE, builder.prepare_circle_circle(16, 10, 62, 400, 1, 0.1))
	AttackData.register_attack(Pattern.ZIGZAG, builder.prepare_zigzag(8, 10, 400, 50))
	builder.free()

	var shot = AttackData.AttackInstance.new()
	for i in range(12):
		var direction = Vector2.from_angle(i * TAU / 12.0)
		var velocity = direction * 600 / TPS
		var heading = rad_to_deg(direction.angle())
		shot.summon(Kind.SMALL, TestWorld.ticks(5.0), func(t: int) -> Vector3:
			var p = direction * 30 + velocity * t
			return Vector3(p.x, p.y, heading))
	AttackData.register_attack(SHOT, shot.commit())

func _on_player_hit(who: int, kind: int) -> void:
	if who == world.local_id: hits += 1

func _on_corrected(id: int, delta: Vector2i) -> void:
	_offsets[id] += Vector2(delta)
	if _offsets[id].length() > SNAP_DISTANCE: _offsets[id] = Vector2.ZERO
	
func _ready() -> void:
	_register_patterns()

	world = NetworkWorld.new()
	world.input_delay = input_delay
	world.debug_latency_frames = int(round(debug_latency_ms / (1000.0 / TPS)))
	world.debug_jitter_frames = world.debug_latency_frames / 4
	world.debug_loss = debug_loss
	world.post_tick.connect(_on_post_tick)
	world.player_actions.connect(_on_player_actions)
	world.signal_ready.connect(_on_signal_ready)
	world.connected.connect(_on_connected)
	world.session_started.connect(_on_session_started)
	world.character_collided_bullet.connect(_on_player_hit)
	world.corrected.connect(_on_corrected)

	renderer = BulletRenderer.new(self, world)
	renderer.add_object_pool(Kind.CIRCLE, circle_sprite)
	renderer.add_object_pool(Kind.HEART, heart_sprite)
	renderer.add_object_pool(Kind.SMALL, small_sprite)
	renderer.add_object_pool(Kind.WIDE, wide_sprite)

	# same character + order
	for id in [0, 1]:
		var start = Vector2i(global_position) + Vector2i(0, 300 if id == 0 else -300)
		if id < player_sprites.size() and player_sprites[id] != null:
			start = Vector2i(player_sprites[id].global_position)
		world.spawn_character(0, id, start)

	var pose = Vector3i(int(global_position.x), int(global_position.y), 0)
	for entry in [[Pattern.SPIRAL, 1.0], [Pattern.HEARTS, 5.0], [Pattern.PYRAMID, 6.0],
			[Pattern.CIRCLE_CIRCLE, 7.0], [Pattern.ZIGZAG, 8.0]]:
		_schedule[TestWorld.ticks(entry[1])] = [entry[0], pose]

	if not input_source.is_valid():
		input_source = _keyboard_input

	_build_ui()
	match mode:
		Mode.UDP_HOST: _start_udp(0)
		Mode.UDP_CLIENT: _start_udp(1)

func _start_udp(id: int) -> void:
	world.local_id = id
	world.remote_id = 1 - id
	_udp = PacketPeerUDP.new()
	var err = _udp.bind(udp_base_port + id)
	if err != OK:
		push_error("NetworkTest: could not bind port %d (%s)" % [udp_base_port + id, error_string(err)])
	_udp.set_dest_address(remote_address, udp_base_port + 1 - id)
	world.use_transport(_udp)

func _exit_tree() -> void:
	AttackData._attack_registry.clear()
	if _udp != null: _udp.close()

# some debugging ui lol we wont use this
func _build_ui() -> void:
	_hud = Label.new()
	_hud.top_level = true
	_hud.position = Vector2(-1920, -1080)/2
	add_child(_hud)

	_ui = VBoxContainer.new()
	_ui.top_level = true
	_ui.position = Vector2(-1920, -1080 + 128)/2
	_ui.custom_minimum_size = Vector2(520, 0)
	add_child(_ui)

	var buttons = HBoxContainer.new()
	_ui.add_child(buttons)
	_add_button(buttons, "Host", _on_host_pressed)
	_add_button(buttons, "Join", _on_join_pressed)

	_status = Label.new()
	_status.text = "Host a game, or join with the host's code."
	_ui.add_child(_status)

	_my_code = TextEdit.new()
	_my_code.editable = false
	_my_code.placeholder_text = "Your code shows up here"
	_my_code.custom_minimum_size = Vector2(520, 70)
	_my_code.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_ui.add_child(_my_code)
	_add_button(_ui, "Copy my codes...", func(): DisplayServer.clipboard_set(_my_code.text))

	_their_code = TextEdit.new()
	_their_code.placeholder_text = "Paste the other player's code here"
	_their_code.custom_minimum_size = Vector2(520, 70)
	_their_code.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_ui.add_child(_their_code)
	_add_button(_ui, "Connect", _on_connect_pressed)

	if mode != Mode.WEBRTC:
		_ui.visible = false

func _add_button(parent: Node, text: String, callback: Callable) -> void:
	var b = Button.new()
	b.text = text
	b.pressed.connect(callback)
	parent.add_child(b)

func _on_host_pressed() -> void:
	if world.host() == OK:
		_status.text = "Gathering your code..."

func _on_join_pressed() -> void:
	_status.text = "Paste the host's code below, then press Connect."

func _on_connect_pressed() -> void:
	var code = _their_code.text
	if code.strip_edges().is_empty(): return
	var err: Error
	if world.is_connected_to_peer():
		return
	if world.local_id == 0 and _my_code.text != "":
		err = world.accept(code)
		_status.text = "Connecting..."
	else:
		err = world.join(code)
		_status.text = "Gathering your code..."
	if err != OK:
		_status.text = "That code didn't work (%s)" % error_string(err)

func _on_signal_ready(code: String) -> void:
	_my_code.text = code
	if world.local_id == 0:
		_status.text = "Send this code to the other player, then paste theirs and press Connect."
	else:
		_status.text = "Send this code back to the host. The game starts once they connect."

func _on_connected() -> void:
	_status.text = "Connected, waiting for the other player..."

func _on_session_started() -> void:
	_ui.visible = false

func _on_post_tick() -> void:
	var t = world.get_tick()
	if _schedule.has(t):
		world.spawn_attack(_schedule[t][0], -1, _schedule[t][1])

func _on_player_actions(player: int, actions: int, previous: int) -> void:
	var attack = Character.Action.ATTACKING
	if (actions & attack) != 0 and (previous & attack) == 0:
		var p = world.get_character_position(player)
		world.spawn_attack(SHOT, player, Vector3i(p.x, p.y, 0))

func _keyboard_input() -> Array:
	var direction = Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_D): direction.x += 1
	if Input.is_physical_key_pressed(KEY_A): direction.x -= 1
	if Input.is_physical_key_pressed(KEY_S): direction.y += 1
	if Input.is_physical_key_pressed(KEY_W): direction.y -= 1
	var actions = 0
	if Input.is_physical_key_pressed(KEY_SHIFT): actions |= Character.Action.FOCUSING
	if Input.is_physical_key_pressed(KEY_SPACE): actions |= Character.Action.ATTACKING
	return [direction.normalized(), actions]

func _physics_process(_delta: float) -> void:
	var local: Array = input_source.call()
	world.set_local_input(local[0], local[1])
	world.update()

func _process(delta: float) -> void:
	renderer.draw()
	
	# for thy player interpolator
	var decay = pow(0.5, delta / SMOOTH_HALF_LIFE)
	for id in range(mini(player_sprites.size(), 2)):
		if player_sprites[id] == null: continue
		_offsets[id] *= decay

		var sprite = player_sprites[id] as Sprite2D
		var current_pos = world.get_character_position(id)
		var their_pos = world.get_character_position(1 - id)
		sprite.global_position = Vector2(current_pos) + _offsets[id]
		sprite.flip_h = current_pos.x > their_pos.x

		var tint = Color.RED if id == world.local_id and _was_hit else Color.WHITE
		if id != world.local_id: tint = Color(0.6, 0.8, 1.0)

		sprite.modulate = tint
	
	$Border.material.set_shader_parameter("position_a", world.get_character_position(0));
	$Border.material.set_shader_parameter("position_b", world.get_character_position(1));

	if not world.started:
		_hud.text = "not connected" if not world.is_connected_to_peer() else "connected, waiting for the other player"
		return

	_hud.text = "tick %d   you are player %d   hits %d\nrollbacks %d (%d ticks)   stalls %d   predicting %d   hash checks %d   desyncs %d" % [
		world.get_tick(), world.local_id, hits, world.rollbacks, world.resimulated_ticks,
		world.stalls, world.get_tick() - world.remote_confirmed, world.hash_checks, world.desyncs]
