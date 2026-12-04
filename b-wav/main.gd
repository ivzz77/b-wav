extends Node

const BattleLogic = preload("res://core/GameLogic.gd")
const BATTLE_SCENE := preload("res://scenes/multiplayer.tscn")

@onready var menu: CanvasLayer = $Menu
var game: BattleLogic

func _ready() -> void:
	Signals.local_play_requested.connect(_start_local_match)

func _start_local_match(p1_type: AttackDatabase.PlayerType, p2_type: AttackDatabase.PlayerType) -> void:
	if game != null:
		return
	menu.hide()
	menu.process_mode = Node.PROCESS_MODE_DISABLED
	game = BATTLE_SCENE.instantiate()
	game.mode = BattleLogic.Mode.LOCAL
	game.p1_type = p1_type
	game.p2_type = p2_type
	add_child(game)

func _unhandled_key_input(event: InputEvent) -> void:
	if game == null or not event is InputEventKey:
		return
	if event.keycode == KEY_ESCAPE and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		remove_child(game)
		game.queue_free()
		game = null
		menu.process_mode = Node.PROCESS_MODE_INHERIT
		menu.show()
