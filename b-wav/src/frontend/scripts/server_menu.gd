extends Menu

@onready var previous_menu: Menu = $"../PlayMenu"
@onready var search_label: Label = $PanelContainer/VBoxContainer/SearchLabel
@onready var line_edit: LineEdit = $PanelContainer/VBoxContainer/LineEdit


var searching:bool = false
var has_attempted_to_search:bool = false 
var match_found:bool = false

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	search_label.set_text("")


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	if searching:
		search_label.set_text("Searching...")
	elif match_found:
		search_label.set_text("Match found!")
	elif has_attempted_to_search:
		search_label.set_text("No match found with that code, please try again.")
	else:
		search_label.set_text("")

#Probably going to include an image or label above or below the line edit to say if code was incorrect or something like that


func mock_search_text_changed_edition(code:String) -> void:
	pass
	#has_attempted_to_search = true
	#Connected on any text change in LineEdit, use whichever mock search matches more


func mock_search_enter_edition(code:String) -> void:
	pass
	has_attempted_to_search = true
	#Connected on pressing enter in LineEdit, use whichever mock search matches more
	
	#Although my guess is want to use it for press enter, check for a bit if anyone else gave the same code and after set time say it wasn't found


#Overridden switch_to function to deal with a few additional things
func _switched_to() -> void:
	visible = true
	search_label.set_text("")
	line_edit.clear()
	has_attempted_to_search = false
	

func _on_back_button_pressed() -> void:
	Signals.menu_transition.emit(previous_menu)
