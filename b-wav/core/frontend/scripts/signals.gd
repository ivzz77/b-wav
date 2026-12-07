class_name SignalsM #Note for self, for some reason does not accept 'Signals' as a name here and only here
extends Node

#Menu Signals
signal menu_transition(next_menu:Menu)

#Match Signals
#Menus ask for a match / to back out of one; MainMenuManager does the actual GameLogic.play()
signal match_requested(mode: GameLogic.Mode, lobby: String, password: String)
signal match_cancel_requested

#Emitted by GameLogic once a match is actually running / over
signal match_start
signal match_end
