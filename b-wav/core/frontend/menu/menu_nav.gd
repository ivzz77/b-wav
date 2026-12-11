extends Control

@export var selection: ColorRect = null
@export var buttons: Array[RichTextLabel] = []
@export var stiffness: float = 12.0
@export var switch_lag: float = 64
@export var select_time = 0.1
@export var music: AudioStreamPlayer
@export var huh: Sprite2D

const CODE_LETTERS = "ABCDEFGHIJKLMNPQRSTUVWXYZ123456789"
const CODE_LENGTH = 4

var _current_page: Variant
var _last_select: float = 0.0
var _visible: int = 0
var _cursor: int = 0
var _lag: float = 0.0

var _code_box: LineEdit
@onready var _click_sound: AudioStream = load("res://assets/sounds/Simple Click 4.wav")
@onready var _hover_sound: AudioStream = load("res://assets/sounds/menu-play-hover.wav")

static var _key_presses = [ load("res://assets/sounds/key-press-1.mp3"), load("res://assets/sounds/key-press-2.mp3"),
	load("res://assets/sounds/key-press-3.mp3"), load("res://assets/sounds/key-press-4.mp3") ]

static func tick() -> float: return Time.get_ticks_msec() / 1000.0

# [ "name", func() -> void: ... ]
# [ "name", [ ] ]
var pages = [
	[ "play", [
		[ "quickplay", func() -> void: _start_match(GameLogic.Mode.QUICK_PLAY) ],
		[ "server", [
			[ "host", func() -> void: _start_match(GameLogic.Mode.CREATE, _new_code()) ],
			[ "join", func() -> void: _ask_code("code") ],
			[ "back", func() -> void: set_page(pages[0][1]) ],
		] ],
		[ "cpu", [
			[ "easy", func() -> void: _select_cpu_character(CPU.Difficulty.EASY) ],
			[ "medium", func() -> void: _select_cpu_character(CPU.Difficulty.MEDIUM) ],
			[ "hard", func() -> void: _select_cpu_character(CPU.Difficulty.HARD) ],
			[ "back", func() -> void: set_page(pages[0][1]) ]
		] ],
		[ "back", func() -> void: set_page(pages) ],
	] ],

	[ "tutorial", func() -> void: TutorialLogic.play(TutorialLogic.Mode.LOCAL) ],
	[ "options", func() -> void: pass ],
	[ "quit", func() -> void: get_tree().create_timer(_click_sound.get_length()).timeout.connect(get_tree().quit) ]
]

func _select_cpu_character(difficulty: CPU.Difficulty) -> void:
	set_page([
		[ "kat", GameLogic.play_cpu.bind(difficulty, Kat) ],
		[ "cro", GameLogic.play_cpu.bind(difficulty, Cro) ],
		[ "suzu", GameLogic.play_cpu.bind(difficulty, Suzu) ],
		[ "back", set_page.bind(_current_page) ],
	])

func set_page(what: Variant, clicked = false) -> void:
	GameLogic.play_sfx(_click_sound, 0.8, 0.6)
	if what is Callable: return what.call()

	_lag = switch_lag
	_cursor = 0
	_current_page = what
	_visible = what.size()

	for i in range(buttons.size()):
		buttons[i].visible = i < _visible
		if buttons[i].visible: buttons[i].text = what[i][0]

func _ready() -> void:
	music.volume_linear = 0.0
	music.autoplay = true
	music.playing = true
	
	create_tween().tween_property(huh, "modulate", Color.TRANSPARENT, 0.4).set_trans(Tween.TRANS_LINEAR)
	create_tween().tween_property(huh, "rotation", PI * 3, 0.4).set_trans(Tween.TRANS_LINEAR)
	create_tween().tween_property(music, "volume_linear", 1.0, 0.5).set_delay(0.4)
	set_page(pages)
	SettingsDataContainer.get_identity_key()
	$dbg.text = GameLogic.last_error
	
func pan(direction: int) -> void:
	_last_select = tick()
	_cursor = posmod(_cursor + direction, _visible)

# did [param event] go?
func _input(event: InputEvent) -> void:
	if not visible: return

	if is_instance_valid(_code_box):
		if event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE: _close_code()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var under = _button_at(event.position)
		if under >= 0: set_page(_current_page[under][1], true)
		return
	if event is InputEventMouseMotion:
		var under = _button_at(event.position)
		if under >= 0 and under != _cursor:
			_cursor = under
			_last_select = tick()
		return

	if event is not InputEventKey: return
	if not event.is_pressed(): return
	
	if event.physical_keycode == KEY_ESCAPE: set_page(_current_page[_visible - 1][1], true)
	if event.is_action("up") or event.is_action("down"): pan(-1 if event.is_action("up") else 1)
	if event.is_action("focus") or (event as InputEventKey).keycode == KEY_ENTER: set_page(_current_page[_cursor][1], true)

# which visible button is at [param point] or just none of em at all
func _button_at(point: Vector2) -> int:
	for i in _visible:
		if buttons[i].get_global_rect().has_point(point): return i
	return -1

# k just process now
var _prev_lag = 0.0
var _prev_cursor = 0

func _process(delta: float) -> void:
	var alpha = 1.0 - exp(delta * -stiffness)
	var current = buttons[_cursor]
	
	if _cursor != _prev_cursor:
		GameLogic.play_sfx(_key_presses[randi_range(0, _key_presses.size() - 1)], 0.2, 0.8)
		_prev_cursor = _cursor
	
	selection.scale.y = smoothstep(0.0, 1.0, min((tick() - _last_select) / select_time, 1.0))
	selection.position.y = current.position.y + 48

	for i in range(buttons.size()):
		var button = buttons[i]
		var target = sign(abs(i - _cursor)) * 100.0
		button.offset_transform_position.x = lerp(float(button.offset_transform_position.x) - _prev_lag, target, alpha) + _lag
	
	_lag *= exp(-delta * stiffness * 1.5)
	_prev_lag = _lag
	
## from what beam made
func _start_match(mode: GameLogic.Mode, lobby: String = "", password: String = "") -> void:
	_configure_network()
	GameLogic.play(mode, lobby, password)

func _configure_network() -> void:
	var url = SettingsDataContainer.get_server_url()
	Network.lobby_url = url if url != "" else DefaultSettingsResource.DEFAULT_SERVER_URL
	Network.set_identity(SettingsDataContainer.get_identity_key(), SettingsDataContainer.get_username())

func _ask_code(why: String) -> void:
	# lol im making line edit every time we ask dw lol
	_code_box = LineEdit.new()
	_code_box.placeholder_text = why
	_code_box.max_length = CODE_LENGTH
	_code_box.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_code_box.theme = theme
	_code_box.add_theme_font_size_override("font_size", 48)
	_code_box.text_changed.connect(_clean_code)
	_code_box.text_submitted.connect(_submit_code)
	_code_box.size = Vector2(600, 100)
	_code_box.scale = Vector2(1.0, 1.15)
	add_child(_code_box)

	var join = buttons[_cursor]
	_code_box.global_position = join.global_position + Vector2(150, 0)
	_code_box.text = ""
	_code_box.visible = true
	_code_box.grab_focus()

func _close_code() -> void:
	GameLogic.play_sfx(_click_sound, 0.8, 0.8)
	if _code_box: _code_box.queue_free()
	_code_box = null

func _clean_code(text: String) -> void:
	var clean = ""
	for letter in text.to_upper(): if letter in CODE_LETTERS: clean += letter
	if clean == text: return
	_code_box.text = clean
	_code_box.caret_column = clean.length()

func _submit_code(code: String) -> void:
	if code.length() != CODE_LENGTH: return
	_close_code()
	_start_match(GameLogic.Mode.JOIN, code)

static func _new_code() -> String:
	var code = ""
	for i in CODE_LENGTH: code += CODE_LETTERS[randi() % CODE_LETTERS.length()]
	return code
