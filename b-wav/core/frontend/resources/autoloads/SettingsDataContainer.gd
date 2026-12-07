extends Node

@onready var DEFAULT_SETTINGS: DefaultSettingsResource = preload("res://core/frontend/resources/settings/DefaultSettings.tres")
@onready var keybind_resources: PlayerKeybindResource = preload("res://core/frontend/resources/settings/PlayerKeybindDefault.tres")

var window_mode_index: int = 0
var resolution_index: int = 0
var master_volume: float = 0.0
var music_volume: float = 0.0
var sfx_volume: float = 0.0

# Online (start at their defaults so first-launch edits aren't lost before a save exists)
var username: String = DefaultSettingsResource.DEFAULT_USERNAME
var server_url: String = DefaultSettingsResource.DEFAULT_SERVER_URL
var identity_key_pem: String = "" # private RSA key in PEM form, see get_identity_key()

var loaded_data: Dictionary = {}


func _ready():
	handle_signals()
	create_storage_dictionary()


func create_storage_dictionary() -> Dictionary:
	var settings_container_dict: Dictionary = {
		"window_mode_index" : window_mode_index,
		"resolution_index" : resolution_index,
		"master_volume" : master_volume,
		"music_volume" : music_volume,
		"sfx_volume" : sfx_volume,
		"username" : username,
		"server_url" : server_url,
		"identity_key" : identity_key_pem,
		#"keybinds" : create_keybinds_dictionary()
	}
	
	print(settings_container_dict)
	return settings_container_dict


#func create_keybinds_dictionary() -> Dictionary:
	#var keybinds_container_dict = {
		#keybind_resources.MOVE_LEFT: keybind_resources.move_left_key,
		#keybind_resources.MOVE_RIGHT: keybind_resources.move_right_key,
		#keybind_resources.MOVE_UP: keybind_resources.move_up_key,
		#keybind_resources.MOVE_DOWN: keybind_resources.move_down_key
	#}
	#
	#return keybinds_container_dict


#func set_keybind(action: String, event) -> void:
	#match action:
		#keybind_resources.MOVE_RIGHT:
			#keybind_resources.move_right_key = event
		#keybind_resources.MOVE_LEFT:
			#keybind_resources.move_left_key = event
		#keybind_resources.MOVE_UP:
			#keybind_resources.move_up_key = event
		#keybind_resources.MOVE_DOWN:
			#keybind_resources.move_down_key = event


#func on_keybinds_loaded(data: Dictionary) -> void:
	#var loaded_move_right = InputEventKey.new()
	#var loaded_move_left = InputEventKey.new()
	#var loaded_move_up = InputEventKey.new()
	#var loaded_move_down = InputEventKey.new()
	#
	#loaded_move_right.set_physical_keycode(int(data.right))
	#loaded_move_left.set_physical_keycode(int(data.left))
	#loaded_move_up.set_physical_keycode(int(data.up))
	#loaded_move_down.set_physical_keycode(int(data.down))
	#
	#keybind_resources.move_right_key = loaded_move_right
	#keybind_resources.move_left_key = loaded_move_left
	#keybind_resources.move_up_key = loaded_move_up
	#keybind_resources.move_down_key = loaded_move_down
#
#
#func on_settings_data_loaded(data: Dictionary) -> void:
	#on_keybinds_loaded(loaded_data.keybinds)

# Getter functions for settings menu
# Controlled by us

func get_window_mode_index() -> int:
	if loaded_data == {}:
		return DEFAULT_SETTINGS.DEFAULT_WINDOW_MODE_INDEX
	return window_mode_index

func get_resolution_index() -> int:
	if loaded_data == {}:
		return DEFAULT_SETTINGS.DEFAULT_RESOLUTION_INDEX
	return resolution_index

func get_master_volume() -> float:
	if loaded_data == {}:
		return DEFAULT_SETTINGS.DEFAULT_MASTER_VOLUME
	return master_volume

func get_music_volume() -> float:
	if loaded_data == {}:
		return DEFAULT_SETTINGS.DEFAULT_MUSIC_VOLUME
	return music_volume

func get_sfx_volume() -> float:
	if loaded_data == {}:
		return DEFAULT_SETTINGS.DEFAULT_SFX_VOLUME
	return sfx_volume

func get_username() -> String:
	return username

func get_server_url() -> String:
	return server_url

## The player's identity for the lobby service. Made and saved the first time it's asked for.
func get_identity_key() -> CryptoKey:
	var key := CryptoKey.new()
	if identity_key_pem != "" and key.load_from_string(identity_key_pem, false) == OK:
		return key
	key = Crypto.new().generate_rsa(2048)
	identity_key_pem = key.save_to_string(false)
	SettingsSignalBus.emit_set_settings_dictionary(create_storage_dictionary())
	return key


# Setter functions for settings menu
# Controlled by signals

func set_window_mode_selected(index: int) -> void:
	window_mode_index = index

func set_resolution_selected(index: int) -> void:
	resolution_index = index
	
func set_master_sound_set(value: float) -> void:
	master_volume = value
	
func set_music_sound_set(value: float) -> void:
	music_volume = value
	
func set_sfx_sound_set(value: float) -> void:
	sfx_volume = value

func set_username(value: String) -> void:
	username = value

func set_server_url(value: String) -> void:
	server_url = value

# Takes in loaded settings data and sets local game variables
func set_settings_data(data: Dictionary) -> void:
	loaded_data = data
	set_window_mode_selected(loaded_data.window_mode_index)
	set_resolution_selected(loaded_data.resolution_index)
	set_master_sound_set(loaded_data.master_volume)
	set_music_sound_set(loaded_data.music_volume)
	set_sfx_sound_set(loaded_data.sfx_volume)
	# .get() so saves from before these settings existed still load
	set_username(loaded_data.get("username", DefaultSettingsResource.DEFAULT_USERNAME))
	set_server_url(loaded_data.get("server_url", DefaultSettingsResource.DEFAULT_SERVER_URL))
	identity_key_pem = loaded_data.get("identity_key", "")


func handle_signals() -> void:
	SettingsSignalBus.on_window_mode_selected.connect(set_window_mode_selected)
	SettingsSignalBus.on_resolution_selected.connect(set_resolution_selected)
	SettingsSignalBus.on_master_sound_set.connect(set_master_sound_set)
	SettingsSignalBus.on_music_sound_set.connect(set_music_sound_set)
	SettingsSignalBus.on_sfx_sound_set.connect(set_sfx_sound_set)
	SettingsSignalBus.on_username_set.connect(set_username)
	SettingsSignalBus.on_server_url_set.connect(set_server_url)
	SettingsSignalBus.load_settings_dictionary.connect(set_settings_data)
