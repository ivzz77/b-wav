extends Menu

@onready var searching_label: Label = $PanelContainer/VBoxContainer/SearchingLabel

var match_found:bool = false

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	Signals.quick_play_search.connect(mock_search_for_match)


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass


func mock_search_for_match() -> void:
	while match_found == false:
		searching_label.text = "Searching for players"
		await get_tree().create_timer(1.0).timeout
		searching_label.text = "Searching for players."
		await get_tree().create_timer(1.0).timeout
		searching_label.text = "Searching for players.."
		await get_tree().create_timer(1.0).timeout
		searching_label.text = "Searching for players..."
		await get_tree().create_timer(1.0).timeout
		#Might switch over to creating a timer that just quick play uses so
		#that a new temporary timer isn't created every second
		mock_find_player()
		#if a match is found: match_found = true
	
	#Only can happen after a match is found
	searching_label.text = "Match found!"
	mock_assign_players()


func mock_find_player() -> void:
	pass
	#If a match is found: match_found is true
	#Up to your preference in which function match_found is set to true


func mock_assign_players() -> void:
	pass
	Signals.match_start.emit()
