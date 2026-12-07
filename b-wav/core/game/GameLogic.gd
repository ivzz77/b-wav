extends Node2D

# the game!! connecting lives in Network.gd and controls come from the Input Map
# (left / right / up / down to move, the ones in ACTIONS for the rest, "p2_" ones
# magical

signal failed(reason: String)
enum Mode { LOCAL, LAN_HOST, LAN_JOIN, QUICK_PLAY, CREATE, JOIN }
const ACTIONS = {
	"focus": Character.Action.FOCUSING, "attack": Character.Action.ATTACK, "special": Character.Action.SPECIAL,
	"mobility_atk": Character.Action.BRUSH, "first_atk": Character.Action.CLAW, "second_atk": Character.Action.BEAM,
}

@export var lobby_url = "ws://localhost:8765"
@export var input_delay = 2

@export var stun_url = "stun:stun.l.google.com:19302"
@export var turn_url = ""
@export var turn_username = ""
@export var turn_password = ""

@export var lan_address = "127.0.0.1"
@export var lan_port = 7000

@export_group("Sprites")
@export var claw_sprites: Array[Sprite2D] = []
@export var circle_sprite: Sprite2D
@export var heart_sprite: Sprite2D
@export var small_sprite: Sprite2D
@export var wide_sprite: Sprite2D
@export var player_sprites: Array[Sprite2D] = []

var mode = Mode.LOCAL
var running = false
var _shake = 0.0

func _ready() -> void:
	Character.sprites = player_sprites
	Spawner.init_pools(self)
	var pools = { Spawner.Kind.CIRCLE: circle_sprite, Spawner.Kind.HEART: heart_sprite, Spawner.Kind.SMALL: small_sprite, Spawner.Kind.WIDE: wide_sprite }
	for i in claw_sprites.size(): pools[Spawner.Kind.CLAW_1 + i] = claw_sprites[i]
	for kind in pools: Spawner.add_bullet_pool(kind, pools[kind])
	World.player_hit.listen(_on_hit)

	Network.lobby_url = lobby_url
	Network.ice_servers = [ { "urls": [ stun_url ] } ]
	if turn_url != "": Network.ice_servers.append({ "urls": [ turn_url ], "username": turn_username, "credential": turn_password })
	Network.failed.listen(_on_failed)
	
	# IM testing
	start(Mode.LOCAL)

func _exit_tree() -> void:
	stop()
	Network.failed.clear()
	World.player_hit.clear()
	NetworkWorld.disconnect_all()

func _process(delta: float) -> void:
	# everything draws itself
	for entity in World.entities: entity.draw(self, World.game_tick)

	# ok ill just
	_shake *= exp(-8 * delta)
	$Camera2D.global_position = _shake * Vector2(randf() - 0.5, randf() - 0.5) * 20

## Called at World.TPS hz, so 60 times per second
func _physics_process(_delta: float) -> void:
	if not running: return
	if mode == Mode.LOCAL:
		World.set_input(0, _read_input(""))
		World.set_input(1, CPU.think(1))
		World.simulate()
	else:
		Network.poll()
		NetworkWorld.set_local_input(_read_input(""))
		NetworkWorld.update()

	# (someone's gone once the game's over)
	if has_node("Border") and World.player(0) != null and World.player(1) != null:
		$Border.material.set_shader_parameter("position_a", World.player(0).get_position())
		$Border.material.set_shader_parameter("position_b", World.player(1).get_position())

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and (event as InputEventKey).physical_keycode == KEY_ESCAPE: start(Mode.LOCAL)

## [param lobby] and [param password] are only for CREATE / JOIN
func start(how: Mode, lobby: String = "", password: String = "") -> void:
	stop()
	mode = how
	running = true
	World.spawn(Kat.new(0, Vector2(-862.0, 0)))
	World.spawn(Kat.new(1, Vector2(862.0, 0)))
	World.spawn(Round.new())
	NetworkWorld.input_delay = input_delay
	match mode:
		Mode.LAN_HOST, Mode.LAN_JOIN: Network.lan(0 if mode == Mode.LAN_HOST else 1, lan_address, lan_port)
		Mode.QUICK_PLAY: Network.quick_play()
		Mode.CREATE: Network.create(lobby, password)
		Mode.JOIN: Network.join(lobby, password)
		Mode.LOCAL: CPU.reset()

func stop() -> void:
	running = false
	Network.stop()
	NetworkWorld.reset()
	World.reset()

## bro hurry
func is_connecting() -> bool:
	return running and mode != Mode.LOCAL and not NetworkWorld.started

func _on_hit(_who: int) -> void:
	_shake = 8.0

func _on_failed(reason: String) -> void:
	stop.call_deferred()
	failed.emit(reason)

# a player's (x, y, actions). [param prefix] is "" or "p2_"
func _read_input(prefix: String) -> Vector3i:
	var direction = Vector2.ZERO
	if InputMap.has_action(prefix + "left"): direction = Input.get_vector(prefix + "left", prefix + "right", prefix + "up", prefix + "down")
	var actions = 0
	for action in ACTIONS:
		if InputMap.has_action(prefix + action) and Input.is_action_pressed(prefix + action): actions |= ACTIONS[action]
	return Vector3i(roundi(direction.x * World.QUANT), roundi(direction.y * World.QUANT), actions)
