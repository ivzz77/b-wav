class_name ConnectingMenu
extends Menu

## Shown while an online match connects (Quick Play and Server both land here).
## Shows Network's progress, and lets the player cancel or read why it failed.

@onready var searching_label: Label = $PanelContainer/VBoxContainer/SearchingLabel
@onready var error_label: Label = $PanelContainer/VBoxContainer/ErrorLabel
@onready var cancel_button: Button = $PanelContainer/VBoxContainer/CancelButton

var _failed: bool = false


func _process(_delta: float) -> void:
	if visible and not _failed:
		searching_label.text = Network.status if Network.status != "" else "Connecting..."


func show_connecting() -> void:
	_failed = false
	error_label.text = ""
	error_label.visible = false
	cancel_button.text = "CANCEL"


func show_error(reason: String) -> void:
	_failed = true
	searching_label.text = "Couldn't start the match"
	error_label.text = reason
	error_label.visible = true
	cancel_button.text = "BACK"


func _on_cancel_button_pressed() -> void:
	Signals.match_cancel_requested.emit()

