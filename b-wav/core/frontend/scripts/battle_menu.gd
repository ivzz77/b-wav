extends Control
#Actually don't think the HUD should be a Menu type?, doesn't seem to need the functions related to it

var in_match:bool = false
var players #Meant to be an array, double check type later
var player_1
var player_2
var player_1_cooldowns:Array[int] = [0, 0, 0]
var player_2_cooldowns:Array[int] = [0, 0, 0]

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


#var p_1_health_panel
#var p_2_health_panel
#
#var p_1_stocks_panel
#var p_2_stocks_panel

@onready var p_1_hold_ability_cooldoown_progress: TextureProgressBar = $Ability_Cooldown_Area/P1_AbilityCooldownProgresses/P1_HoldAbilityCooldoownProgress
@onready var p_1_mobility_ability_cooldoown_progress: TextureProgressBar = $Ability_Cooldown_Area/P1_AbilityCooldownProgresses/P1_MobilityAbilityCooldoownProgress
@onready var p_1_ability_3_cooldoown_progress: TextureProgressBar = $Ability_Cooldown_Area/P1_AbilityCooldownProgresses/P1_Ability3CooldoownProgress

@onready var p_2_ability_3_cooldoown_progress: TextureProgressBar = $Ability_Cooldown_Area/P2_AbilityCooldownProgresses/P2_Ability3CooldoownProgress
@onready var p_2_mobility_ability_cooldoown_progress: TextureProgressBar = $Ability_Cooldown_Area/P2_AbilityCooldownProgresses/P2_MobilityAbilityCooldoownProgress
@onready var p_2_hold_ability_cooldoown_progress: TextureProgressBar = $Ability_Cooldown_Area/P2_AbilityCooldownProgresses/P2_HoldAbilityCooldoownProgress


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	if in_match:
		players = World.query(Character)
		player_1 = players[0]
		player_2 = players[1]
		
		updateHealthMaker()
		updateStockMaker()
		updateAutoAimMarker()
		updateAbilityCooldowns()


func updateAutoAimMarker() -> void:
	#Update Player 1 autoaim
	
	#Update Player 2 autoaim
	pass


func updateAbilityCooldowns() -> void:
	#Get array of both player's cooldowns
	player_1_cooldowns[0] = player_1.get_cooldown(player_1.BASIC_ATTACK_ID) / float(World.TPS)
	player_1_cooldowns[1] = player_1.get_cooldown(player_1.SPECIAL_ATTACK_ID) / float(World.TPS)
	player_1_cooldowns[2] = player_1.get_cooldown(player_1.CLAW_ATTACK_ID) / float(World.TPS)
	
	player_2_cooldowns[0] = player_2.get_cooldown(player_2.BASIC_ATTACK_ID) / float(World.TPS)
	player_2_cooldowns[1] = player_2.get_cooldown(player_2.SPECIAL_ATTACK_ID) / float(World.TPS)
	player_2_cooldowns[2] = player_2.get_cooldown(player_2.CLAW_ATTACK_ID) / float(World.TPS)
	
	#Update Player 1's cooldown
	p_1_hold_ability_cooldoown_progress.value = player_1_cooldowns[0]
	p_1_mobility_ability_cooldoown_progress.value = player_1_cooldowns[1]
	p_1_ability_3_cooldoown_progress.value = player_1_cooldowns[2]
	
	#Update Player 2's cooldown
	p_2_hold_ability_cooldoown_progress.value = player_2_cooldowns[0]
	p_2_mobility_ability_cooldoown_progress.value = player_2_cooldowns[1]
	p_2_ability_3_cooldoown_progress.value = player_2_cooldowns[2]
	


func updateHealthMaker() -> void:
	#Check Player 1 Health
	var p1_health = player_1.get_health()
	p_1_curr_health.text = str(p1_health)
	
	#Check Player 2 Health
	var p2_health = player_2.get_health()
	p_2_curr_health.text = str(p2_health)

func updateStockMaker() -> void:
	#Check Player 1 Stocks
	var p1_stocks = player_1.stocks
	if p1_stocks == 3:
		p_1_stock_1.visible = true
		p_1_stock_2.visible = true
		p_1_stock_3.visible = true
	elif p1_stocks == 2:
		p_1_stock_1.visible = true
		p_1_stock_2.visible = true
		p_1_stock_3.visible = false
	elif p1_stocks == 1:
		p_1_stock_1.visible = true
		p_1_stock_2.visible = false
		p_1_stock_3.visible = false
	elif p1_stocks == 0:
		p_1_stock_1.visible = false
		p_1_stock_2.visible = false
		p_1_stock_3.visible = false
	
	#Check Player 2 Stocks
	var p2_stocks = player_2.stocks
	if p2_stocks == 3:
		p_2_stock_1.visible = true
		p_2_stock_2.visible = true
		p_2_stock_3.visible = true
	elif p2_stocks == 2:
		p_2_stock_1.visible = true
		p_2_stock_2.visible = true
		p_2_stock_3.visible = false
	elif p2_stocks == 1:
		p_2_stock_1.visible = true
		p_2_stock_2.visible = false
		p_2_stock_3.visible = false
	elif p2_stocks == 0:
		p_2_stock_1.visible = false
		p_2_stock_2.visible = false
		p_2_stock_3.visible = false


#func updateHealthMaker(player:int) -> void:
	#pass
	#if player == 0: #Player 1
		#p_1_health_panel.(text) = World.characters[player].get_health()
	#else if player = 1: #Player 2
		#p_2_health_panel.(text) = World.characters[player].get_health()
