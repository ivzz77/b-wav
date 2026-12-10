extends Control
#Actually don't think the HUD should be a Menu type?, doesn't seem to need the functions related to it

var in_match:bool = false
var players #Meant to be an array, double check type later
var player_1
var player_2
var max_health = Character.MAX_HEALTH
var max_stocks = Character.MAX_STOCKS
var player_1_stocks:Array[PanelContainer] #Change type if decide to use something that isn't panels for the stocks
var player_2_stocks:Array[PanelContainer]
var player_1_cooldowns:Array[int] = [100, 100, 100]
var player_2_cooldowns:Array[int] = [100, 100, 100]

@onready var p_1_curr_health: Label = $Health_And_Stocks_Area/P1_Area/VBoxContainer/P1_Health_Area/P1_Curr_Health
@onready var p_2_curr_health: Label = $Health_And_Stocks_Area/P2_Area/VBoxContainer/HBoxContainer/P2_Curr_Health

#Player 1 Stocks
@onready var p_1_stock_1: PanelContainer = $Health_And_Stocks_Area/P1_Area/VBoxContainer/P1_Stocks_Area/P1_Stock1
@onready var p_1_stock_2: PanelContainer = $Health_And_Stocks_Area/P1_Area/VBoxContainer/P1_Stocks_Area/P1_Stock2
@onready var p_1_stock_3: PanelContainer = $Health_And_Stocks_Area/P1_Area/VBoxContainer/P1_Stocks_Area/P1_Stock3

#Player 2 Stocks
@onready var p_2_stock_1: PanelContainer = $Health_And_Stocks_Area/P2_Area/VBoxContainer/P2_Stocks_Area/P2_Stock1
@onready var p_2_stock_2: PanelContainer = $Health_And_Stocks_Area/P2_Area/VBoxContainer/P2_Stocks_Area/P2_Stock2
@onready var p_2_stock_3: PanelContainer = $Health_And_Stocks_Area/P2_Area/VBoxContainer/P2_Stocks_Area/P2_Stock3

#Player 1 Cooldown Bars
@onready var p_1_hold_ability_cooldoown_progress: TextureProgressBar = $Ability_Cooldown_Area/P1_AbilityCooldownProgresses/P1_HoldAbilityCooldoownProgress
@onready var p_1_mobility_ability_cooldoown_progress: TextureProgressBar = $Ability_Cooldown_Area/P1_AbilityCooldownProgresses/P1_MobilityAbilityCooldoownProgress
@onready var p_1_ability_3_cooldoown_progress: TextureProgressBar = $Ability_Cooldown_Area/P1_AbilityCooldownProgresses/P1_Ability3CooldoownProgress

#Player 2 Cooldown Bars
@onready var p_2_ability_3_cooldoown_progress: TextureProgressBar = $Ability_Cooldown_Area/P2_AbilityCooldownProgresses/P2_Ability3CooldoownProgress
@onready var p_2_mobility_ability_cooldoown_progress: TextureProgressBar = $Ability_Cooldown_Area/P2_AbilityCooldownProgresses/P2_MobilityAbilityCooldoownProgress
@onready var p_2_hold_ability_cooldoown_progress: TextureProgressBar = $Ability_Cooldown_Area/P2_AbilityCooldownProgresses/P2_HoldAbilityCooldoownProgress


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	#Maybe set up max_health if it is declared elsewhere
	#Set up stocks arrays
	player_1_stocks = [p_1_stock_1, p_1_stock_2, p_1_stock_3]
	player_2_stocks = [p_2_stock_1, p_2_stock_2, p_2_stock_3]
	
	#Connect signals to functions
	Signals.health_changed.connect(update_health_marker)
	Signals.stocks_changed.connect(update_stocks_marker)
	Signals.match_requested.connect(reset)
	#Don't believe it needs anything connected for when the match ends, since menu manager is supposed to handle toggling it off


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	#if in_match:
	#players = World.query(Character)
	#player_1 = players[0]
	#player_2 = players[1]
	
	player_1 = World.player(0)
	player_2 = World.player(1)
	
	update_autoaim_marker()
	update_ability_cooldowns()


## Resets the health and stock markers back to their default values, meant to be called everytime a match starts. Also sets in_match to true
func reset() -> void:
	in_match = true
	
	#Set health
	p_1_curr_health.text = max_health
	p_2_curr_health.text = max_health
	
	#Set stocks
	for i in max_stocks:
		player_1_stocks[i].visible = true
		player_2_stocks[i].visible = true
		


## Points both autoaim markers towards the opponent every frame. Currently not implemented
func update_autoaim_marker() -> void:
	#Update Player 1 autoaim
	
	#Update Player 2 autoaim
	pass


## Updates the values of the UI for the cooldowns, called each frame
func update_ability_cooldowns() -> void:
	#Get array of both player's cooldowns
	if not player_1:
		return
	player_1_cooldowns[0] = player_1.get_cooldown(player_1.BASIC_ATTACK_ID) / float(World.TPS)
	player_1_cooldowns[1] = player_1.get_cooldown(player_1.SPECIAL_ATTACK_ID) / float(World.TPS)
	player_1_cooldowns[2] = player_1.get_cooldown(player_1.CLAW_ATTACK_ID) / float(World.TPS)
	
	if not player_2:
		return
	player_2_cooldowns[0] = player_2.get_cooldown(player_2.BASIC_ATTACK_ID) / float(World.TPS)
	player_2_cooldowns[1] = player_2.get_cooldown(player_2.SPECIAL_ATTACK_ID) / float(World.TPS)
	player_2_cooldowns[2] = player_2.get_cooldown(player_2.CLAW_ATTACK_ID) / float(World.TPS)
	#NTS: get_cooldown returns how much ticks UNTIL it's full, not how much it has progressed
	
	
	#Update Player 1's cooldown
	p_1_hold_ability_cooldoown_progress.value = player_1_cooldowns[0]
	p_1_mobility_ability_cooldoown_progress.value = player_1_cooldowns[1]
	p_1_ability_3_cooldoown_progress.value = player_1_cooldowns[2]
	
	#Update Player 2's cooldown
	p_2_hold_ability_cooldoown_progress.value = player_2_cooldowns[0]
	p_2_mobility_ability_cooldoown_progress.value = player_2_cooldowns[1]
	p_2_ability_3_cooldoown_progress.value = player_2_cooldowns[2]
	

## Checks and updates the health label for players upon receiving the health_changed signal. It is called with the assumption that the value was changed before being signaled
func update_health_marker() -> void:
	#Check Player 1 Health
	var p1_health = player_1.get_health()
	p_1_curr_health.text = str(p1_health)
	
	#Check Player 2 Health
	var p2_health = player_2.get_health()
	p_2_curr_health.text = str(p2_health)


## Checks and updates the visible stocks for players upon receiving the stocks_changed signal. It is called with the assumption that the value was changed before being signaled
func update_stocks_marker() -> void:
	#Check Player 1 Stocks
	var p1_stocks = player_1.stocks
	for i in p1_stocks:
		player_1_stocks[i].visible = true
	for j in range(p1_stocks, max_stocks, 1):
		player_1_stocks[j].visible = false
	
	#Check Player 2 Stocks
	var p2_stocks = player_2.stocks
	for i in p2_stocks:
		player_2_stocks[i].visible = true
	for j in range(p2_stocks, max_stocks, 1):
		player_2_stocks[j].visible = false
