class_name RebindableButton
extends Control

@onready var label: Label = $HBoxContainer/Label
@onready var button: Button = $HBoxContainer/Button

@export var action_name: String = ""

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	set_process_unhandled_key_input(false)
	set_label_name()
	set_button_for_key()

func set_label_name() -> void:
	label.text = action_name
	match action_name:
		"left":
			label.text = "Move Left"
		"right":
			label.text = "Move Right"

func set_button_for_key() -> void:
	var action_events = InputMap.action_get_events(action_name)
	var action_event = action_events[0]
	var action_keycode = OS.get_keycode_string(action_event.physical_keycode)
	button.text = action_keycode


func _on_button_toggled(toggled_on: bool) -> void:
	if toggled_on:
		button.text = "..."
		set_process_unhandled_input(true)
		for i in get_tree().get_nodes_in_group("RebindableButtons"):
			if i.action_name != self.action_name:
				i.button.toggle_mode = false
				i.set_process_unhandled_input(false)
	else:
		for i in get_tree().get_nodes_in_group("RebindableButtons"):
			if i.action_name != self.action_name:
				i.button.toggle_mode = true
				i.set_process_unhandled_input(false)
		set_button_for_key()

# Untoggles button on keypress
func _unhandled_key_input(event: InputEvent):
	rebind_action_key(event)
	button.button_pressed = false

func rebind_action_key(event: InputEvent) -> void:
	InputMap.action_erase_events(action_name)
	InputMap.action_add_event(action_name, event)

	set_process_unhandled_key_input(false)
	set_label_name()
	set_button_for_key()
