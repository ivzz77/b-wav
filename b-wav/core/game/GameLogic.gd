class_name GameLogic
extends Control

# the game!! connecting lives in Network.gd and controls come from the Input Map
# (left / right / up / down to move, the ones in ACTIONS for the rest, "p2_" ones
# magical

signal failed(reason: String)
signal left
enum Mode { LOCAL, LAN_HOST, LAN_JOIN, QUICK_PLAY, CREATE, JOIN }

const GAME_OVER_SECONDS = 5.0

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
@export var max_audio_drift = 0.1
@export var hard_resync = 0.25

var mode = Mode.LOCAL
var _player_one_type: GDScript = Kat
var running = false
var _shake = 0.0
var _last_sounded_hit_tick := -1
@onready var _hit_sound: AudioStream = load("res://assets/sounds/hit-snd.wav")
var _match_started = false
var _match_ended = false
var _left = false
var _unlisten: Array[Callable] = []

static var _active: GameLogic
static var _next = [ Mode.LOCAL, "", "" ]
static var last_error = ""

static func play(how: Mode, lobby: String = "", password: String = "") -> GameLogic:
	return _play_match(how, lobby, password, Kat)

static func play_cpu(difficulty: CPU.Difficulty, player_one_type: GDScript) -> GameLogic:
	CPU.init(difficulty)
	return _play_match(Mode.LOCAL, "", "", player_one_type)

static func _play_match(how: Mode, lobby: String, password: String, player_one_type: GDScript) -> GameLogic:
	var tree = Engine.get_main_loop() as SceneTree
	_next = [how, lobby, password]
	last_error = ""

	var scene = preload("res://scenes/ingame.tscn").instantiate() as GameLogic
	scene._player_one_type = player_one_type
	tree.current_scene.queue_free()
	tree.root.add_child(scene)
	tree.current_scene = scene
	scene.get_node("Code").text = lobby
	return scene

func _ready() -> void:
	Character.sprites = player_sprites
	Spawner.init_pools(self)
	
	var pools = { Spawner.Kind.CIRCLE: circle_sprite, Spawner.Kind.HEART: heart_sprite, Spawner.Kind.SMALL: small_sprite, Spawner.Kind.WIDE: wide_sprite }
	for i in claw_sprites.size(): pools[Spawner.Kind.CLAW_1 + i] = claw_sprites[i]
	for kind in pools: Spawner.add_bullet_pool(kind, pools[kind])
	_active = self
	_unlisten.append(World.player_hit.listen(_on_hit))

	if Network.lobby_url == "": Network.lobby_url = lobby_url
	Network.ice_servers = [ { "urls": [ stun_url ] } ]
	if turn_url != "": Network.ice_servers.append({ "urls": [ turn_url ], "username": turn_username, "credential": turn_password })
	_unlisten.append(Network.failed.listen(_on_failed))
	
	# whatever the menu asked for (hidden till it actually starts, the menu shows the searching)
	start(_next[0], _next[1], _next[2])
	_next = [ Mode.LOCAL, "", "" ]

func _exit_tree() -> void:
	for unlisten in _unlisten: unlisten.call()
	_unlisten.clear()

	if _active != self: return
	_active = null
	stop()
	NetworkWorld.disconnect_all()

static func play_sfx(stream: AudioStream, volume: float = 1.0, pitch: float = 1.0, start: float = 0.0) -> AudioStreamPlayer:
	var player = AudioStreamPlayer.new()
	player.volume_linear = volume
	player.pitch_scale = pitch
	player.stream = stream
	player.bus = &"SFX"
	(Engine.get_main_loop() as SceneTree).root.add_child(player)
	player.finished.connect(player.queue_free)
	player.play(start)
	return player

func _process(delta: float) -> void:
	var hit_tick: int = World.tick - World.ticks_since_hitstop() - World.HITSTOP_TICKS
	if hit_tick > _last_sounded_hit_tick and (mode == Mode.LOCAL or hit_tick <= NetworkWorld.confirmed_tick()):
		play_sfx(_hit_sound, 0.5, 0.8, 0.5)
		_last_sounded_hit_tick = hit_tick

	# everything draws itself
	for entity in World.entities: entity.draw(self, World.game_tick)

	# ok ill just
	_shake *= exp(-8 * delta)
	$Camera2D.global_position = _shake * Vector2(randf() - 0.5, randf() - 0.5) * 20


func _sync_audio() -> void:
	var player = $AudioStreamPlayer as AudioStreamPlayer
	var t = World.tick * 0.01
	if t < 0.0 or t >= player.stream.get_length(): return
	if not player.playing:
		player.play(t)
		return
		
	# resync for rollback (also im not seeking unless absolutely necessary cuz web builds just lag to hell)
	var drift = player.get_playback_position() + AudioServer.get_time_since_last_mix() - t
	if absf(drift) > hard_resync:
		player.seek(t)
		player.pitch_scale = 1.0
	elif absf(drift) > max_audio_drift * 0.25:
		player.pitch_scale = clampf(1.0 - drift * 0.5, 0.98, 1.02)
	else:
		player.pitch_scale = 1.0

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

	# it's on once we're through to them (straight away for local)
	if not _match_started and (mode == Mode.LOCAL or NetworkWorld.started): _match_started = true
	if _match_started:  _sync_audio()

	# game over? show it for a bit, then back to the menu
	var current = Round.current()
	if not _match_ended and current != null and current.is_over():
		_match_ended = true
		get_tree().create_timer(GAME_OVER_SECONDS).timeout.connect(leave)

	# (someone's gone once the game's over)
	if has_node("Border") and World.player(0) != null and World.player(1) != null:
		$Border.material.set_shader_parameter("position_a", World.player(0).get_position())
		$Border.material.set_shader_parameter("position_b", World.player(1).get_position())

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and (event as InputEventKey).physical_keycode == KEY_ESCAPE: leave()

func _create_player_one(position: Vector2) -> Character:
	return _player_one_type.new(0, position)

## [param lobby] and [param password] are only for CREATE / JOIN
func start(how: Mode, lobby: String = "", password: String = "") -> void:
	stop()
	mode = how
	running = true
	_last_sounded_hit_tick = -1
	_match_started = false
	_match_ended = false
	World.spawn(_create_player_one(Vector2(-862.0, 0)))
	World.spawn(Kat.new(1, Vector2(862.0, 0)))
	World.spawn(Round.new())
	NetworkWorld.input_delay = input_delay
	match mode:
		Mode.LAN_HOST, Mode.LAN_JOIN: Network.lan(0 if mode == Mode.LAN_HOST else 1, lan_address, lan_port)
		Mode.QUICK_PLAY: Network.quick_play()
		Mode.CREATE: Network.create(lobby, password)
		Mode.JOIN: Network.join(lobby, password)

func stop() -> void:
	running = false
	Network.stop()
	NetworkWorld.reset()
	World.reset()

## bye
func leave() -> void:
	if _left: return
	_left = true
	stop()
	
	var tree = Engine.get_main_loop() as SceneTree
	Signals.match_end.emit()
	tree.change_scene_to_file("res://scenes/main.tscn")
	left.emit()
	queue_free()

## bro hurry
func is_connecting() -> bool:
	return running and mode != Mode.LOCAL and not NetworkWorld.started

func _on_hit(_who: int) -> void:
	_shake = 8.0

func _on_failed(reason: String) -> void:
	last_error = reason
	failed.emit(reason)
	leave.call_deferred()

# a player's (x, y, actions). [param prefix] is "" or "p2_"
func _read_input(prefix: String) -> Vector3i:
	var direction = Vector2.ZERO
	if InputMap.has_action(prefix + "left"): direction = Input.get_vector(prefix + "left", prefix + "right", prefix + "up", prefix + "down")
	var actions = 0
	for action in ACTIONS:
		if InputMap.has_action(prefix + action) and Input.is_action_pressed(prefix + action): actions |= ACTIONS[action]
	return Vector3i(roundi(direction.x * World.QUANT), roundi(direction.y * World.QUANT), actions)
