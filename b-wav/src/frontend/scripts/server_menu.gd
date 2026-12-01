extends Menu

@onready var previous_menu: Menu = $"../PlayMenu"

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass


#Probably going to include an image or label above or below the line edit to say if code was incorrect or something like that


func mock_search_text_changed_edition(code:String) -> void:
	pass
	#Connected on any text change in LineEdit, use whichever mock search matches more


func mock_search_enter_edition(code:String) -> void:
	pass
	#Connected on pressing enter in LineEdit, use whichever mock search matches more
	
	#Although my guess is want to use it for press enter, check for a bit if anyone else gave the same code and after set time say it wasn't found


func _on_back_button_pressed() -> void:
	Signals.menu_transition.emit(previous_menu)
