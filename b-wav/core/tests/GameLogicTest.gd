extends Node2D

# basically the port of what i had originally for
# multiplayer test but just less silly lol
# magical

## Mirrors GameLogic's Mode enum
enum Mode { LOCAL, UDP_HOST, UDP_CLIENT, WEBRTC }

enum Screen { MENU, HOSTING, JOINING, PLAYING }

@export var game_scene: PackedScene

var game: Node2D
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

func _process(_delta: float) -> void:
	_cursor = 0
	match _screen:
		Screen.MENU: _menu()
		Screen.HOSTING: _hosting()
		Screen.JOINING: _joining()
		Screen.PLAYING: _playing()

	# anything we didn't draw this frame goes away
	for i in range(_cursor, _widgets.size()): _widgets[i].visible = false

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
		_stop()

func _menu() -> void:
	_label("P1 / LAN / WebRTC   WASD move   Space focus   Shift brush   Q / LMB claw   E / RMB beam   R ring   T hearts")
	_label("Local P2   U focus   Y brush   N claw   H beam   O ring   P hearts")
	_label("GameLogic test")
	if _button("Local (WASD vs IJKL)"): _start(Mode.LOCAL)

	_label("LAN:")
	_address = _field(_address, "127.0.0.1", false)
	if _button("Host LAN (UDP)"): _start(Mode.UDP_HOST)
	if _button("Join LAN (UDP)"): _start(Mode.UDP_CLIENT)

	_label("Online:")
	if _button("Host online (WebRTC)"):
		_start(Mode.WEBRTC)
		if game.net.host() == OK:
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
			_status = "connecting..." if game.net.accept(_their_code) == OK else "that code didn't work"
	if _button("Back"): _stop()
	if game != null and game.net.started: _screen = Screen.PLAYING

func _joining() -> void:
	_label(_status)
	if _my_code == "":
		_their_code = _field(_their_code, "the host's code", true)
		if _button("Paste"): _their_code = DisplayServer.clipboard_get()
		if _button("Join") and _their_code.strip_edges() != "":
			_status = "gathering your code..." if game.net.join(_their_code) == OK else "that code didn't work"
	else:
		_code_box(_my_code)
	if _button("Back"): _stop()
	if game != null and game.net.started: _screen = Screen.PLAYING

func _playing() -> void: pass

func _code_box(code: String) -> void:
	_field(code, "", true, false)
	if _button("Copy my code"): DisplayServer.clipboard_set(code)

func _start(mode: Mode) -> void:
	if game != null: return
	game = game_scene.instantiate()
	game.mode = mode
	game.remote_address = _address
	add_child(game)

	_my_code = ""
	_their_code = ""
	_status = ""
	if game.net != null: game.net.signal_ready.connect(_on_signal_ready)
	if mode != Mode.WEBRTC: _screen = Screen.PLAYING

func _stop() -> void:
	if game != null: game.queue_free()
	game = null
	_my_code = ""
	_their_code = ""
	_screen = Screen.MENU

func _on_signal_ready(code: String) -> void:
	_my_code = code
	if _screen == Screen.HOSTING: _status = "Send this code to the other player."
	else: _status = "Send this code back to the host. The game starts once they connect."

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
