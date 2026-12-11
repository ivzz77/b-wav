class_name TutorialLogic
extends GameLogic

func _create_player_one(position: Vector2) -> Character:
	return Kat.new(0, position)

func is_action_down(what: Character.Action) -> bool:
	return Round.is_fighting() and (World.player(0).actions & what) != 0

var tutorial = [
	[ func() -> bool: return (tick() - _current_timer) > 4.0, "you are kat!! say hi!!" ],
	[ func() -> bool: return is_action_down(Character.Action.ATTACK), "press J to basic attack" ],
	[ func() -> bool: return is_action_down(Character.Action.SPECIAL), "press K to special attack" ],
	[ func() -> bool: return is_action_down(Character.Action.CLAW), "press L to primary attack" ],
	[ func() -> bool: return is_action_down(Character.Action.FOCUSING), "press Space to focus" ],
	[ func() -> bool: return is_action_down(Character.Action.BRUSH), "press Left-Shift to use mobility" ],
	[ func() -> bool: return (World.player(0) as Kat).current_eye() != null, "use the brush and go in a circle to make an eye" ],
	[ func() -> bool: return is_action_down(Character.Action.BEAM), "press Semicolon to use the laser" ],
	[ func() -> bool:
		CPU.init(CPU.Difficulty.EASY)
		$AudioStreamPlayer.play(76.0)
		return true, "..." ],
	[ func() -> bool: return (tick() - _current_timer) > 5.0, "okie you know the controls.... baii :3" ],
	[ func() -> bool: return (tick() - _current_timer) > 10.0, "also, hello ecs179!!" ],
	[ func() -> bool: return (tick() - _current_timer) > 10.0, "wonder if this person survives..." ],
	[ func() -> bool: return false, "you can leave with escape now!!" ]
]

var _current_cursor = 0
var _current_timer = 0.0

static func tick() -> float: return Time.get_ticks_msec() / 1000.0

static func play(how: Mode, lobby: String = "", password: String = "") -> TutorialLogic:
	var tree = Engine.get_main_loop() as SceneTree
	_next = [how, lobby, password]
	last_error = ""

	var scene = preload("res://scenes/tutorial.tscn").instantiate() as TutorialLogic
	tree.current_scene.queue_free()
	tree.root.add_child(scene)
	tree.current_scene = scene
	return scene

func _ready() -> void:
	_current_timer = tick()
	Character.sprites = player_sprites
	Spawner.init_pools(self)
	
	var pools = { Spawner.Kind.CIRCLE: circle_sprite, Spawner.Kind.HEART: heart_sprite, Spawner.Kind.SMALL: small_sprite, Spawner.Kind.WIDE: wide_sprite }
	for i in claw_sprites.size(): pools[Spawner.Kind.CLAW_1 + i] = claw_sprites[i]
	for kind in pools: Spawner.add_bullet_pool(kind, pools[kind])
	
	_active = self
	_unlisten.append(World.player_hit.listen(_on_hit))
	_unlisten.append(Network.failed.listen(_on_failed))
	
	start(Mode.LOCAL)
	_next = [ Mode.LOCAL, "", "" ]

## Called at World.TPS hz, so 60 times per second
func _physics_process(dt: float) -> void:
	if not running: return
	World.set_input(0, _read_input(""))
	World.set_input(1, CPU.think(1) if _current_cursor >= 9 else Vector3i.ZERO)
	World.simulate()
	
	var tutorial = tutorial[_current_cursor]
	$dbg.text = tutorial[1]
	$dbg.visible_characters = min(floor((tick() - _current_timer) * 50), len(tutorial[1]))
	$selection.size.x = lerp($selection.size.x, $dbg.get_content_width() + 45.0, 1.0 - exp(-6.0 * dt))
	
	if tutorial[0].call():
		$selection.size.x = 25
		_current_timer = tick()
		_current_cursor += 1

	# it's on once we're through to them (straight away for local)
	if not _match_started and NetworkWorld.started: _match_started = true
	var current = Round.current()
	if not _match_ended and current != null and current.is_over():
		_match_ended = true
		get_tree().create_timer(GAME_OVER_SECONDS).timeout.connect(leave)

	# (someone's gone once the game's over)
	if has_node("Border") and World.player(0) != null and World.player(1) != null:
		$Border.material.set_shader_parameter("position_a", World.player(0).get_position())
		$Border.material.set_shader_parameter("position_b", World.player(1).get_position())
