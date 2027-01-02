extends Node
## Atomic JSON save/load persistence manager.
## Implements docs/CONTRACTS.md Section 5.7.

const DEFAULT_SAVE_PATH: String = "user://savegame.json"
const SAVE_VERSION: int = 3

var player_hp: int = 5
var current_map: String = "pixel_town"


func _ready() -> void:
	if not EventBus.game_save_requested.is_connected(_on_game_save_requested):
		EventBus.game_save_requested.connect(_on_game_save_requested)
	if not EventBus.player_hp_changed.is_connected(_on_player_hp_changed):
		EventBus.player_hp_changed.connect(_on_player_hp_changed)
	if not EventBus.scene_change_requested.is_connected(_on_scene_change_requested):
		EventBus.scene_change_requested.connect(_on_scene_change_requested)


func has_save(path: String = DEFAULT_SAVE_PATH) -> bool:
	return FileAccess.file_exists(path)


func save_game(path: String = DEFAULT_SAVE_PATH) -> bool:
	_sync_from_live_player()

	var abs_path: String = ProjectSettings.globalize_path(path)
	var parent_dir: String = abs_path.get_base_dir()
	if not parent_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(parent_dir)

	var payload: Dictionary = {
		"version": SAVE_VERSION,
		"inventory": InventoryManager.serialize(),
		"quests": QuestManager.serialize(),
		"smelting": SmeltingManager.serialize(),
		"pets": PetManager.serialize(),
		"heroes": HeroManager.serialize(),
		"player_hp": int(player_hp),
		"current_map": String(current_map)
	}
	var json_text: String = JSON.stringify(payload, "\t")

	var tmp_path: String = path + ".tmp"
	var abs_tmp: String = ProjectSettings.globalize_path(tmp_path)
	var f: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		push_error("SaveManager: failed to open temp file %s (err=%d)" % [tmp_path, FileAccess.get_open_error()])
		return false
	f.store_string(json_text)
	f.flush()
	f.close()

	var rename_err: Error = DirAccess.rename_absolute(abs_tmp, abs_path)
	if rename_err != OK:
		if FileAccess.file_exists(abs_path):
			DirAccess.remove_absolute(abs_path)
		rename_err = DirAccess.rename_absolute(abs_tmp, abs_path)
		if rename_err != OK:
			push_error("SaveManager: failed to atomically replace %s from %s (err=%d)" % [abs_path, abs_tmp, rename_err])
			return false
	return true


func load_game(path: String = DEFAULT_SAVE_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false

	var text: String = FileAccess.get_file_as_string(path)
	if text.is_empty():
		return false

	var json := JSON.new()
	var err: Error = json.parse(text)
	if err != OK:
		push_error("SaveManager: JSON parse error in %s line %d: %s" % [path, json.get_error_line(), json.get_error_message()])
		return false

	var parsed: Variant = json.data
	if not (parsed is Dictionary):
		push_error("SaveManager: root JSON value must be a Dictionary in %s" % path)
		return false

	var data: Dictionary = parsed
	var inv_data: Variant = data.get("inventory", {})
	if inv_data is Dictionary:
		InventoryManager.deserialize(inv_data)

	var quest_data: Variant = data.get("quests", {})
	if quest_data is Dictionary:
		QuestManager.deserialize(quest_data)

	var smelting_data: Variant = data.get("smelting", null)
	if smelting_data is Dictionary:
		SmeltingManager.deserialize(smelting_data)
	else:
		SmeltingManager.reset_smelting()

	var pets_data: Variant = data.get("pets", null)
	if pets_data is Dictionary:
		PetManager.deserialize(pets_data)
	else:
		PetManager.reset_pets()

	var heroes_data: Variant = data.get("heroes", null)
	if heroes_data is Dictionary:
		HeroManager.deserialize(heroes_data)
	else:
		HeroManager.reset_heroes()

	var default_hp: int = HeroManager.get_active_base_hp() + InventoryManager.get_max_hp_bonus()
	player_hp = maxi(0, int(data.get("player_hp", default_hp)))
	var raw_map: Variant = data.get("current_map", "pixel_town")
	var loaded_map: String = raw_map if raw_map is String else "pixel_town"
	current_map = loaded_map if not loaded_map.is_empty() else "pixel_town"

	_sync_to_live_player()
	EventBus.game_loaded.emit()
	return true


func delete_save(path: String = DEFAULT_SAVE_PATH) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var tmp_path: String = path + ".tmp"
	if FileAccess.file_exists(tmp_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_path))


func _on_game_save_requested() -> void:
	save_game(DEFAULT_SAVE_PATH)


func _on_player_hp_changed(current_hp: int, _max_hp: int) -> void:
	player_hp = maxi(0, current_hp)


func _on_scene_change_requested(map_id: String) -> void:
	if not map_id.is_empty():
		current_map = map_id


func _sync_from_live_player() -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var players: Array[Node] = tree.get_nodes_in_group("player")
	if players.is_empty():
		return
	var p: Node = players[0]
	var hp_val: Variant = p.get("current_hp")
	if hp_val != null:
		player_hp = maxi(0, int(hp_val))


func _sync_to_live_player() -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var players: Array[Node] = tree.get_nodes_in_group("player")
	if players.is_empty():
		return
	var p: Node = players[0]
	if p.get("current_hp") != null:
		var max_hp_val: Variant = p.get("max_hp")
		var max_hp: int = int(max_hp_val) if max_hp_val != null else HeroManager.get_active_base_hp()
		var clamped_hp: int = clampi(player_hp, 0, max_hp)
		p.set("current_hp", clamped_hp)
		EventBus.player_hp_changed.emit(clamped_hp, max_hp)
