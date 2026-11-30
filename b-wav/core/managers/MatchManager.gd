extends Node2D

## Main usage of the gameplay state that will be used
## across clients.

const UDP_PORTS = [7000, 7001]

enum Mode { WEBRTC, UDP_HOST, UDP_CLIENT }

@export var mode: Mode = Mode.WEBRTC
@export var remote_address = "127.0.0.1"
@export var udp_base_port = 7000
@export var input_delay = 2
@export var debug_latency_ms = 0
@export var debug_loss = 0.0
@export var player_sprites: Array[Sprite2D] = []

var renderer: BulletRenderer
var world: NetworkWorld

var _udp: PacketPeerUDP

static func btest(a: int, b: int) -> bool: return (a & b) != 0

func _on_post_tick() -> void: pass

func _on_player_actions(player: int, actions: int, previous: int) -> void:
	var attack = Character.Action.ATTACKING
	var xor = (previous ^ actions) & actions
	var their_position = world.get_character_position(1 - player)
	
	if btest(xor, Character.Action.ATTACKING):
		var my_position = world.get_character_position(player)
		var delta = their_position - my_position
		
		var theta = rad_to_deg(atan2(delta.y, delta.x))
		world.spawn_attack(BulletData.Pattern.CIRCLE_CIRCLE, player, Vector3i(my_position.x, my_position.y, theta))

## Run this once we connect up to a match.
func match_begin():
	world = NetworkWorld.new()
	world.post_tick.connect(_on_post_tick)
	world.player_actions.connect(_on_player_actions)
	
	renderer = BulletRenderer.new(self, world)
	for id in [0, 1]:
		var start = Vector2i(global_position) + Vector2i(0, 300 if id == 0 else -300)
		if id < player_sprites.size() and player_sprites[id] != null:
			start = Vector2i(player_sprites[id].global_position)
		world.spawn_character(0, id, start)

## Host with this given player [param id]. id = 0 is the host, id = 1 is the peer
func start_udp(id: int) -> void:
	world.local_id = id
	world.remote_id = 1 - id
	_udp = PacketPeerUDP.new()

	var err = _udp.bind(udp_base_port + id)
	if err != OK:
		push_error("game_manager: could not bind port %d (%s)" % [udp_base_port + id, error_string(err)])

	_udp.set_dest_address(remote_address, udp_base_port + 1 - id)
	world.use_transport(_udp)

## Try joining a match with the provided code.
func join(code: String) -> void:
	var err: Error
	if world.is_connected_to_peer(): return
	elif world.local_id == 0 and code != "":
		err = world.accept(code)
	else:
		err = world.join(code)

	if err != OK: push_error("accept(): code didn't work cuz of %s" % error_string(err))

# When the user exits the scene
func _exit_tree() -> void:
	if _udp != null: _udp.close()
	
# Physics process
func _physics_process(delta: float) -> void:
	var local: Array = InputManager.get_keyboard_input()
	world.set_local_input(local[0], local[1])
	world.update()

# Draw the sprites per frame
func _process(_delta: float) -> void:
	renderer.draw()
	for id in range(mini(player_sprites.size(), 2)):
		if player_sprites[id] == null: continue

		var sprite = player_sprites[id] as Sprite2D
		var current_pos = world.get_character_position(id)
		var their_pos = world.get_character_position(1 - id)
		sprite.global_position = Vector2(current_pos)
		sprite.flip_h = current_pos.x > their_pos.x
