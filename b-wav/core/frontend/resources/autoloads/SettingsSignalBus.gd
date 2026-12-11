extends Node

signal on_window_mode_selected(index: int)
signal on_resolution_selected(index: int)
signal on_master_sound_set(value: float)
signal on_music_sound_set(value: float)
signal on_sfx_sound_set(value: float)
signal on_username_set(value: String)
signal on_server_url_set(value: String)
signal set_settings_dictionary(settings_dict: Dictionary)
signal load_settings_dictionary(settings_dict: Dictionary)

func emit_load_settings_dictionary(settings_dict: Dictionary) -> void:
	load_settings_dictionary.emit(settings_dict)

func emit_set_settings_dictionary(settings_dict: Dictionary) -> void:
	set_settings_dictionary.emit(settings_dict)

func emit_on_window_mode_selected(index: int) -> void:
	on_window_mode_selected.emit(index)
	
func emit_on_resolution_selected(index: int) -> void:
	on_resolution_selected.emit(index)
	
func emit_on_master_sound_set(value: float) -> void:
	on_master_sound_set.emit(value)
	
func emit_on_music_sound_set(value: float) -> void:
	on_music_sound_set.emit(value)

func emit_on_sfx_sound_set(value: float) -> void:
	on_sfx_sound_set.emit(value)

func emit_on_username_set(value: String) -> void:
	on_username_set.emit(value)

func emit_on_server_url_set(value: String) -> void:
	on_server_url_set.emit(value)
