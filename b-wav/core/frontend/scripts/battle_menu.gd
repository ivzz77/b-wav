extends Control
#Actually don't think the HUD should be a Menu type?, doesn't seem to need the functions related to it

var in_match:bool = false
var player_1
var player_2
var player_1_cooldowns:Array[int] = [0, 0, 0]
var player_2_cooldowns:Array[int] = [0, 0, 0]

var p_1_health_panel
var p_2_health_panel

var p_1_stocks_panel
var p_2_stocks_panel

@onready var p_1_hold_ability_cooldoown_progress: TextureProgressBar = $MarginContainer2/P1_AbilityCooldownProgresses/P1_HoldAbilityCooldoownProgress
@onready var p_1_mobility_ability_cooldoown_progress: TextureProgressBar = $MarginContainer2/P1_AbilityCooldownProgresses/P1_MobilityAbilityCooldoownProgress
@onready var p_1_ability_3_cooldoown_progress: TextureProgressBar = $MarginContainer2/P1_AbilityCooldownProgresses/P1_Ability3CooldoownProgress

@onready var p_2_ability_3_cooldoown_progress: TextureProgressBar = $MarginContainer2/P2_AbilityCooldownProgresses/P2_Ability3CooldoownProgress
@onready var p_2_mobility_ability_cooldoown_progress: TextureProgressBar = $MarginContainer2/P2_AbilityCooldownProgresses/P2_MobilityAbilityCooldoownProgress
@onready var p_2_hold_ability_cooldoown_progress: TextureProgressBar = $MarginContainer2/P2_AbilityCooldownProgresses/P2_HoldAbilityCooldoownProgress


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	if in_match:
		#player_1 = World.characters[World.local_id]
		#player_2 = World.characters[World.peer_id]
		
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
	

func updateLifeMaker(player:int) -> void:
	pass
	#if player == 0: #Player 1
		#p_1_health_panel.(text) = World.characters[player].get_health()
	#else if player = 1: #Player 2
		#p_2_health_panel.(text) = World.characters[player].get_health()
