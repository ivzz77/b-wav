extends Menu

## Create or join a named lobby (optionally with a password).
## Connecting and errors are shown by the connecting screen, see ConnectingMenu.

@onready var previous_menu: Menu = $"../PlayMenu"
@onready var lobby_name_edit: LineEdit = $PanelContainer/VBoxContainer/LineEdit
@onready var password_edit: LineEdit = $PanelContainer/VBoxContainer/PasswordEdit
@onready var create_button: Button = $PanelContainer/VBoxContainer/Buttons/CreateButton
@onready var join_button: Button = $PanelContainer/VBoxContainer/Buttons/JoinButton


func _ready() -> void:
	_update_buttons()


#Overridden switch_to function to deal with a few additional things
func _switched_to() -> void:
	visible = true
	lobby_name_edit.clear()
	_update_buttons()
	lobby_name_edit.grab_focus()


func _lobby_name() -> String:
	return lobby_name_edit.text.strip_edges()


#Both need a lobby name (an empty JOIN would be quick play)
func _update_buttons() -> void:
	create_button.disabled = _lobby_name() == ""
	join_button.disabled = _lobby_name() == ""


func _request(mode: GameLogic.Mode) -> void:
	if _lobby_name() == "":
		return
	Signals.match_requested.emit(mode, _lobby_name(), password_edit.text)


func _on_lobby_name_text_changed(_text: String) -> void:
	_update_buttons()


#Enter in either field joins, the more common case
func _on_text_submitted(_text: String) -> void:
	_request(GameLogic.Mode.JOIN)


func _on_create_button_pressed() -> void:
	_request(GameLogic.Mode.CREATE)


func _on_join_button_pressed() -> void:
	_request(GameLogic.Mode.JOIN)


func _on_back_button_pressed() -> void:
	Signals.menu_transition.emit(previous_menu)

