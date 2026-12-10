extends Menu

@onready var previous_menu: Menu = $"../Main"
@onready var character_select_menu: Menu = $"../CharacterSelectMenu"
@onready var quick_play_menu: Menu = $"../QuickPlayMenu"
@onready var server_menu: Menu = $"../ServerMenu"
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass


func _on_local_play_pressed() -> void:
	#Signals.menu_transition.emit(character_select_menu)
	#EDIT BACK IN ONCE HAVE TWO OR MORE CHARACTERS
	Signals.match_requested.emit(GameLogic.Mode.LOCAL, "", "")

func _on_quick_play_pressed() -> void:
	#MainMenuManager shows the connecting screen
	Signals.match_requested.emit(GameLogic.Mode.QUICK_PLAY, "", "")

func _on_server_pressed() -> void:
	Signals.menu_transition.emit(server_menu)


func _on_tutorial_pressed() -> void:
	pass # Replace with function body.


func _on_back_button_pressed() -> void:
	Signals.menu_transition.emit(previous_menu)
