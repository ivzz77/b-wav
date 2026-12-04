class_name SignalsM #Note for self, for some reason does not accept 'Signals' as a name here and only here
extends Node

#Menu Signals
signal menu_transition(next_menu:Menu)

signal match_start
signal match_end
signal quick_play_search
signal local_play_requested(p1_type: AttackDatabase.PlayerType, p2_type: AttackDatabase.PlayerType)
