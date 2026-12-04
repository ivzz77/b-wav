extends Menu

@onready var play_menu: Menu = $"../PlayMenu"
@onready var characters: GridContainer = $VBoxContainer/CharacterArea/Characters
@onready var select_button: Button = $VBoxContainer/NavigationButtonsArea/NavigationButtonsArea/MarginContainer2/SelectButton

var confirmed: Array[AttackDatabase.PlayerType] = []
var candidate: AttackDatabase.PlayerType


func _ready() -> void:
	characters.get_node("Kat").pressed.connect(_choose_character.bind(AttackDatabase.PlayerType.KAT))
	characters.get_node("Cro").pressed.connect(_choose_character.bind(AttackDatabase.PlayerType.CRO))


func _switched_to() -> void:
	super()
	confirmed.clear()
	_update_prompt()


func _update_prompt() -> void:
	var ready_to_start := confirmed.size() == 2
	characters.visible = not ready_to_start
	select_button.disabled = not ready_to_start
	select_button.text = "START" if ready_to_start else "CHOOSE FOR P%d" % (confirmed.size() + 1)


func _choose_character(type: AttackDatabase.PlayerType) -> void:
	candidate = type
	select_button.text = "CONFIRM %s FOR P%d" % [AttackDatabase.PlayerType.find_key(type), confirmed.size() + 1]
	select_button.disabled = false


func _on_back_button_pressed() -> void:
	Signals.menu_transition.emit(play_menu)


func _on_select_button_pressed() -> void:
	if confirmed.size() == 2:
		Signals.menu_transition.emit(play_menu)
		Signals.local_play_requested.emit(confirmed[0], confirmed[1])
	elif not select_button.disabled:
		confirmed.append(candidate)
		_update_prompt()
