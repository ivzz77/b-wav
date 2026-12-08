extends Menu

@onready var previous_menu: Menu = $"../Main"
@onready var window_mode_select: OptionButton = $"VBoxContainer/PanelContainer/MarginContainer/TabContainer/Game Settings/VBoxContainer/WindowSelect/OptionButton"
@onready var resolution_select: OptionButton = $"VBoxContainer/PanelContainer/MarginContainer/TabContainer/Game Settings/VBoxContainer/ResolutionSelect/OptionButton"
@onready var master_vol_slider: HSlider = $"VBoxContainer/PanelContainer/MarginContainer/TabContainer/Game Settings/VBoxContainer/MasterVolume/HSlider"
@onready var music_vol_slider: HSlider = $"VBoxContainer/PanelContainer/MarginContainer/TabContainer/Game Settings/VBoxContainer/MusicVolume/HSlider"
@onready var sfx_vol_slider: HSlider = $"VBoxContainer/PanelContainer/MarginContainer/TabContainer/Game Settings/VBoxContainer/SFXVolume/HSlider"
@onready var back_button: Button = $VBoxContainer/PanelContainer2/MarginContainer/BackButton
@onready var username_edit: LineEdit = $VBoxContainer/PanelContainer/MarginContainer/TabContainer/Online/VBoxContainer/Username/LineEdit
@onready var server_url_edit: LineEdit = $VBoxContainer/PanelContainer/MarginContainer/TabContainer/Online/VBoxContainer/ServerUrl/LineEdit


func _ready() -> void:
	load_data()

# Game Settings Controllers
func _on_master_volume_value_changed(value: float) -> void:
	SettingsSignalBus.emit_on_master_sound_set(value)
	AudioServer.set_bus_volume_db(0, linear_to_db(value/100))
	
	
func _on_music_volume_value_changed(value: float) -> void:
	SettingsSignalBus.emit_on_music_sound_set(value)
	AudioServer.set_bus_volume_db(1, linear_to_db(value/100))


func _on_effects_volume_value_changed(value: float) -> void:
	SettingsSignalBus.emit_on_sfx_sound_set(value)
	AudioServer.set_bus_volume_db(2, linear_to_db(value/100))


func _on_resolution_select(index) -> void:
	SettingsSignalBus.emit_on_resolution_selected(index)
	
	if Engine.is_embedded_in_editor():
		return
		
	match index:
		0:
			DisplayServer.window_set_size(Vector2i(1280, 720))
		1:
			DisplayServer.window_set_size(Vector2i(1600, 900))
		2:
			DisplayServer.window_set_size(Vector2i(1920, 1080))


func _on_window_button_item_selected(index: int) -> void:
	SettingsSignalBus.emit_on_window_mode_selected(index)
	
	if Engine.is_embedded_in_editor():
		return
		
	match index:
		0:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		1:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		2:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)

# Add func vsync later

# Online Settings Controllers
func _on_username_text_changed(text: String) -> void:
	SettingsSignalBus.emit_on_username_set(text.strip_edges())


func _on_server_url_text_changed(text: String) -> void:
	SettingsSignalBus.emit_on_server_url_set(text.strip_edges())

# Keybindings Controller
func load_data() -> void:
	_on_resolution_select(SettingsDataContainer.get_resolution_index())
	resolution_select.select(SettingsDataContainer.get_resolution_index())
	
	_on_window_button_item_selected(SettingsDataContainer.get_window_mode_index())
	window_mode_select.select(SettingsDataContainer.get_window_mode_index())
	
	_on_master_volume_value_changed(SettingsDataContainer.get_master_volume())
	master_vol_slider.set_value_no_signal(SettingsDataContainer.get_master_volume())
	
	_on_music_volume_value_changed(SettingsDataContainer.get_music_volume())
	music_vol_slider.set_value_no_signal(SettingsDataContainer.get_music_volume())
	
	_on_effects_volume_value_changed(SettingsDataContainer.get_sfx_volume())
	sfx_vol_slider.set_value_no_signal(SettingsDataContainer.get_sfx_volume())

	username_edit.set_text(SettingsDataContainer.get_username())
	server_url_edit.set_text(SettingsDataContainer.get_server_url())

func _on_back_button_pressed() -> void:
	SettingsSignalBus.emit_set_settings_dictionary(SettingsDataContainer.create_storage_dictionary())
	Signals.menu_transition.emit(previous_menu)
