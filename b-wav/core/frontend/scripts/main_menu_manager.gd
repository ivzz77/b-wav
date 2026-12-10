extends Control

@onready var main_menu:Menu = $Main
@onready var settings_menu:Menu = $Settings
@onready var credits_menu:Menu = $CreditsMenu
@onready var play_menu: Menu = $PlayMenu
@onready var character_select_menu: Menu = $CharacterSelectMenu
@onready var quick_play_menu: Menu = $QuickPlayMenu
@onready var server_menu: Menu = $ServerMenu
@onready var battle_menu: Control = $"BattleMenu"
@onready var stats_menu: Menu = $StatsMenu

#Shown while an online match is connecting (Quick Play and Server both use it)
@onready var connecting_menu: ConnectingMenu = quick_play_menu


var currentMenu:Menu

#The running match, if any (GameLogic.play() puts it in the scene, it frees itself when it's over)
var _game: GameLogic
#Where to go back to if a match never starts (cancelled or failed)
var _return_menu: Menu
var _match_started: bool = false

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	main_menu.visible = true

	currentMenu = main_menu

	settings_menu.visible = false
	credits_menu.visible = false
	play_menu.visible = false
	character_select_menu.visible = false
	quick_play_menu.visible = false
	server_menu.visible = false
	battle_menu.visible = false
	stats_menu.visible = false

	#Attach signals
	Signals.menu_transition.connect(_next_menu_pressed)
	Signals.match_start.connect(_prepare_match)
	Signals.match_end.connect(_end_of_match)
	Signals.match_requested.connect(_start_match)
	Signals.match_cancel_requested.connect(_cancel_match)

	#Makes the player's identity on first launch (takes a moment), so pressing Play doesn't
	SettingsDataContainer.get_identity_key()


func _next_menu_pressed(next_menu:Menu) -> void:
	currentMenu._switched_from()
	next_menu._switched_to()
	currentMenu = next_menu


#Any menu can ask for a match with Signals.match_requested
func _start_match(mode: GameLogic.Mode, lobby: String, password: String) -> void:
	if is_instance_valid(_game):
		return
	_return_menu = currentMenu
	_match_started = false
	_configure_network()

	#Root of main.tscn, so the game draws behind the menu's viewport
	#_game = GameLogic.play(get_tree().current_scene, mode, lobby, password)
	_game = GameLogic.play(mode, lobby, password)
	_game.left.connect(_on_game_left)

	if mode != GameLogic.Mode.LOCAL:
		_next_menu_pressed(connecting_menu)
		connecting_menu.show_connecting()


#Online settings -> Network, right before a match uses them
func _configure_network() -> void:
	var url := SettingsDataContainer.get_server_url()
	Network.lobby_url = url if url != "" else DefaultSettingsResource.DEFAULT_SERVER_URL
	Network.set_identity(SettingsDataContainer.get_identity_key(), SettingsDataContainer.get_username())


#Cancel while connecting, or Back after a failure
func _cancel_match() -> void:
	if is_instance_valid(_game):
		_game.leave() #ends up in _on_game_left
	elif _return_menu != null:
		_next_menu_pressed(_return_menu)


func _on_game_left() -> void:
	_game = null
	if _match_started:
		_match_started = false
		return #a real match ended: _end_of_match already took us to the next menu

	#Never got going. Show why, or just go back if the player cancelled
	if GameLogic.last_error != "":
		connecting_menu.show_error(GameLogic.last_error)
	else:
		_next_menu_pressed(_return_menu)


func _prepare_match() -> void:
	_match_started = true
	currentMenu._switched_from()
	$AudioStreamPlayer.stop()
	battle_menu.visible = true
	

	#To prepare for next menu being the stats menu (or pause menu?)
	currentMenu = play_menu
	#GameLogic.play(get_tree().current_scene, GameLogic.Mode.LOCAL)
	GameLogic.play(GameLogic.Mode.LOCAL)

	#Give control over to C layer (double check)


func _end_of_match() -> void:
	battle_menu.visible = false
	$AudioStreamPlayer.play()
	currentMenu._switched_to()

#When button of menu pressed, don't want it to directly trigger transition there, instead send signals to menu_manager to handle
#Since MenuManager already knows which menu is the current one, just needs to know which menu to transition to
#Button gives signal, which has to include which Menu to transition to
