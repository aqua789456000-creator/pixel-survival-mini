extends Node
## WAVE 0 INTERFACE STUB — @craft-save implements full logic in Wave 1.
## Exact public method signatures locked by docs/CONTRACTS.md Section 5.7.

const DEFAULT_SAVE_PATH: String = "user://savegame.json"

var player_hp: int = 100
var current_map: String = "pixel_town"


func has_save(path: String = DEFAULT_SAVE_PATH) -> bool:
	return FileAccess.file_exists(path)


func save_game(_path: String = DEFAULT_SAVE_PATH) -> bool:
	return false


func load_game(_path: String = DEFAULT_SAVE_PATH) -> bool:
	return false


func delete_save(path: String = DEFAULT_SAVE_PATH) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
