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


var currentMenu:Menu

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
		#Double check this one, might just receive control directly after something else gets signaled


func _next_menu_pressed(next_menu:Menu) -> void:
	currentMenu._switched_from()
	next_menu._switched_to()
	currentMenu = next_menu


func _prepare_match() -> void:
	currentMenu._switched_from()
	$AudioStreamPlayer.stop()
	battle_menu.visible = true
	
	#To prepare for next menu being the stats menu (or pause menu?)
	currentMenu = stats_menu
	
	#Give control over to C layer (double check)

	
func _end_of_match() -> void:
	battle_menu.visible = false
	$AudioStreamPlayer.play()
	currentMenu._switched_to()

#When button of menu pressed, don't want it to directly trigger transition there, instead send signals to menu_manager to handle
#Since MenuManager already knows which menu is the current one, just needs to know which menu to transition to
#Button gives signal, which has to include which Menu to transition to
