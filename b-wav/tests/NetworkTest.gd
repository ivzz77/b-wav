extends Node2D

# basically the port of what i had originally for
# multiplayer test but just less silly lol
#
# magical

## How we're playing
enum Mode { LOCAL, UDP_HOST, UDP_CLIENT, WEBRTC }

enum Screen { MENU, HOSTING, JOINING, PLAYING }

# [ up, left, down, right, focus, attack, special, brush, beam, claw ]
const KEYS_P1 = [ KEY_W, KEY_A, KEY_S, KEY_D, KEY_SHIFT, KEY_SPACE, KEY_E, KEY_Q, KEY_R, KEY_F ]
const KEYS_P2 = [ KEY_I, KEY_J, KEY_K, KEY_L, KEY_U, KEY_O, KEY_P, KEY_Y, KEY_H, KEY_SEMICOLON ]

@export var udp_base_port = 7000
@export var input_delay = 2

@export_group("Sprites")
@export var claw_sprites: Array[Sprite2D] = []
@export var circle_sprite: Sprite2D
@export var heart_sprite: Sprite2D
@export var small_sprite: Sprite2D
@export var wide_sprite: Sprite2D
@export var player_sprites: Array[Sprite2D] = []

var input_source: Callable

var _mode = Mode.LOCAL
var _running = false
var _udp: PacketPeerUDP
var _screen = Screen.MENU
var _address = "127.0.0.1"
var _my_code = ""
var _their_code = ""
var _status = ""

# immediate mode stuff
var _panel: VBoxContainer
var _widgets: Array[Control] = []
var _cursor = 0
var _clicked: Dictionary[Control, bool] = {}

func _ready() -> void:
	var layer = CanvasLayer.new()
	add_child(layer)

	_panel = VBoxContainer.new()
	_panel.position = Vector2(32, 32)
	_panel.custom_minimum_size = Vector2(560, 0)
	layer.add_child(_panel)

	CharacterRenderer.init(player_sprites)
	BulletRenderer.init(self, $Camera2D)
	BulletRenderer.add_bullet_pool(Spawner.Kind.CIRCLE, circle_sprite)
	BulletRenderer.add_bullet_pool(Spawner.Kind.HEART, heart_sprite)
	BulletRenderer.add_bullet_pool(Spawner.Kind.SMALL, small_sprite)
	BulletRenderer.add_bullet_pool(Spawner.Kind.WIDE, wide_sprite)
	for i in claw_sprites.size():
		BulletRenderer.add_bullet_pool(Spawner.Kind.CLAW_1 + i, claw_sprites[i])

	if not input_source.is_valid(): input_source = _read_keys

func _exit_tree() -> void:
	_stop()

func _process(delta: float) -> void:
	_cursor = 0
	match _screen:
		Screen.MENU: _menu()
		Screen.HOSTING: _hosting()
		Screen.JOINING: _joining()
		Screen.PLAYING: _playing()

	# anything we didn't draw this frame goes away
	for i in range(_cursor, _widgets.size()): _widgets[i].visible = false

	BulletRenderer.draw(delta)
	CharacterRenderer.draw(delta)

## Called at World.TPS hz, so 60 times per second 
func _physics_process(_delta: float) -> void:
	if not _running: return
	
	if _mode == Mode.LOCAL:
		var p1: Array = input_source.call(KEYS_P1)
		var p2: Array = input_source.call(KEYS_P2)
		World.set_input(0, _quantize(p1[0], p1[1]))
		World.set_input(1, _quantize(p2[0], p2[1]))
		World.simulate()
	else:
		var local: Array = input_source.call(KEYS_P1)
		NetworkWorld.set_local_input(local[0], local[1])
		NetworkWorld.update()
	
	if has_node("Border"):
		$Border.material.set_shader_parameter("position_a", World.characters[0].get_position())
		$Border.material.set_shader_parameter("position_b", World.characters[1].get_position())


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
		_stop()

func _menu() -> void:
	_label("GameLogic test")
	if _button("Local (WASD vs IJKL)"): _start(Mode.LOCAL)

	_label("LAN:")
	_address = _field(_address, "127.0.0.1", false)
	if _button("Host LAN (UDP)"): _start(Mode.UDP_HOST)
	if _button("Join LAN (UDP)"): _start(Mode.UDP_CLIENT)

	_label("Online:")
	if _button("Host online (WebRTC)"):
		_start(Mode.WEBRTC)
		if NetworkWorld.host() == OK:
			_screen = Screen.HOSTING
			_status = "Gathering your code..."
		else:
			_stop()
			_status = "WebRTC isn't available here"
	if _button("Join online (WebRTC)"):
		_start(Mode.WEBRTC)
		_screen = Screen.JOINING
		_status = "Paste the host's code, then press Join."

	if _status != "": _label(_status)

func _hosting() -> void:
	_label(_status)
	if _my_code != "":
		_code_box(_my_code)
		_label("Paste their code here:")
		_their_code = _field(_their_code, "their code", true)
		if _button("Paste"): _their_code = DisplayServer.clipboard_get()
		if _button("Connect") and _their_code.strip_edges() != "":
			_status = "connecting..." if NetworkWorld.accept(_their_code) == OK else "that code didn't work"
	if _button("Back"): _stop()
	if _running and NetworkWorld.started: _screen = Screen.PLAYING

func _joining() -> void:
	_label(_status)
	if _my_code == "":
		_their_code = _field(_their_code, "the host's code", true)
		if _button("Paste"): _their_code = DisplayServer.clipboard_get()
		if _button("Join") and _their_code.strip_edges() != "":
			_status = "gathering your code..." if NetworkWorld.join(_their_code) == OK else "that code didn't work"
	else:
		_code_box(_my_code)
	if _button("Back"): _stop()
	if _running and NetworkWorld.started: _screen = Screen.PLAYING

func _playing() -> void:
	var p1 = World.characters[0]
	var p2 = World.characters[1]
	_label("tick %d (game %d)   Esc: back to the menu" % [ World.tick, World.game_tick ])
	_label("P1  health %d  stocks %d      P2  health %d  stocks %d" % [ p1.get_health(), p1.stocks, p2.get_health(), p2.stocks ])

	var round = Round.current()
	if round.is_over(): _label("PLAYER %d WINS" % [ round.winner + 1 ])
	elif round.countdown_left() > 0: _label("ROUND %d   %d" % [ round.number, ceili(round.countdown_left() / float(World.TPS)) ])
	else: _label("ROUND %d   FIGHT" % [ round.number ])

	if _mode == Mode.LOCAL: return
	if not NetworkWorld.started:
		_label("waiting for the other player (port %d -> %s:%d)" % [ udp_base_port + NetworkWorld.local_id, _address, udp_base_port + NetworkWorld.remote_id ])
		return
	_label("you are player %d   rollbacks %d (%d ticks)   stalls %d   predicting %d   hash checks %d   desyncs %d" % [
		NetworkWorld.local_id, NetworkWorld.rollbacks, NetworkWorld.resimulated_ticks, NetworkWorld.stalls, World.tick - NetworkWorld.remote_confirmed, NetworkWorld.hash_checks, NetworkWorld.desyncs ])

func _code_box(code: String) -> void:
	_field(code, "", true, false)
	if _button("Copy my code"): DisplayServer.clipboard_set(code)

# Fresh world, same characters in the same order on both peers
func _start(mode: Mode) -> void:
	if _running: return
	_mode = mode
	World.reset()
	World.add_character(Kat.new(), 0, Vector2(-862.0, 0))
	World.add_character(Cro.new(), 1, Vector2(862.0, 0))
	World.spawn(Round.new())

	_my_code = ""
	_their_code = ""
	_status = ""
	_running = true

	if mode != Mode.LOCAL:
		NetworkWorld.setup()
		NetworkWorld.input_delay = input_delay
		NetworkWorld.signal_ready.listen(_on_signal_ready)

	if mode == Mode.UDP_HOST or mode == Mode.UDP_CLIENT:
		var id = 0 if mode == Mode.UDP_HOST else 1
		NetworkWorld.set_player(id)
		_udp = PacketPeerUDP.new()
		var err = _udp.bind(udp_base_port + id)
		if err != OK: push_error("NetworkTest: could not bind port %d (%s)" % [ udp_base_port + id, error_string(err) ])
		_udp.set_dest_address(_address, udp_base_port + 1 - id)
		NetworkWorld.use_transport(_udp)

	if mode != Mode.WEBRTC: _screen = Screen.PLAYING

func _stop() -> void:
	_running = false
	if _udp != null: _udp.close()
	_udp = null
	NetworkWorld.reset()
	World.reset()
	_my_code = ""
	_their_code = ""
	_screen = Screen.MENU

func _on_signal_ready(code: String) -> void:
	_my_code = code
	if _screen == Screen.HOSTING: _status = "Send this code to the other player."
	else: _status = "Send this code back to the host. The game starts once they connect."

# Returns [direction, actions] for one keymap
func _read_keys(keys: Array) -> Array:
	var direction = Vector2.ZERO
	if Input.is_physical_key_pressed(keys[0]): direction.y -= 1
	if Input.is_physical_key_pressed(keys[1]): direction.x -= 1
	if Input.is_physical_key_pressed(keys[2]): direction.y += 1
	if Input.is_physical_key_pressed(keys[3]): direction.x += 1
	
	var actions = 0
	if Input.is_physical_key_pressed(keys[4]): actions |= Character.Action.FOCUSING
	if Input.is_physical_key_pressed(keys[5]): actions |= Character.Action.ATTACK
	if Input.is_physical_key_pressed(keys[6]): actions |= Character.Action.SPECIAL
	if Input.is_physical_key_pressed(keys[7]): actions |= Character.Action.BRUSH
	if Input.is_physical_key_pressed(keys[8]): actions |= Character.Action.BEAM
	if Input.is_physical_key_pressed(keys[9]): actions |= Character.Action.CLAW
	return [ direction.normalized(), actions ]

# (x, y, actions) the same way NetworkWorld packs it
static func _quantize(direction: Vector2, actions: int) -> Vector3i:
	var d = direction.limit_length(1.0)
	return Vector3i(roundi(d.x * World.QUANT), roundi(d.y * World.QUANT), actions)

# ok tbh this part kinda sux but its testing code so who cares
# also its a cool immediate mode ui someone gave me a while back so yeay

func _next(type: Variant) -> Control:
	if _cursor < _widgets.size() and is_instance_of(_widgets[_cursor], type):
		var reused = _widgets[_cursor]
		reused.visible = true
		_cursor += 1
		return reused

	var widget: Control = type.new()
	if _cursor < _widgets.size():
		_widgets[_cursor].queue_free()
		_widgets[_cursor] = widget
	else:
		_widgets.append(widget)
	_panel.add_child(widget)
	_panel.move_child(widget, _cursor)
	if widget is Button: widget.pressed.connect(func(): _clicked[widget] = true)
	_cursor += 1
	return widget

func _label(text: String) -> void:
	var label = _next(Label) as Label
	label.text = text

func _button(text: String) -> bool:
	var button = _next(Button) as Button
	button.text = text
	return _clicked.erase(button)

func _field(value: String, placeholder: String, multiline: bool, editable: bool = true) -> String:
	var box = _next(TextEdit if multiline else LineEdit)
	box.placeholder_text = placeholder
	box.editable = editable
	if multiline:
		box.custom_minimum_size = Vector2(560, 70)
		box.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY

	if box.text != value and (not editable or not box.has_focus()): box.text = value
	return box.text
