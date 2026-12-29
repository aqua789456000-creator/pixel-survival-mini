extends Node
## Global decoupled signal bus and guaranteed InputMap bootstrapper.
## Locked in Wave 0 — see docs/CONTRACTS.md Section 5.1.

@warning_ignore("unused_signal")
signal player_hp_changed(current_hp: int, max_hp: int)
@warning_ignore("unused_signal")
signal player_damaged(amount: int, current_hp: int, max_hp: int)
@warning_ignore("unused_signal")
signal player_poison_changed(is_poisoned: bool)
@warning_ignore("unused_signal")
signal player_died()
@warning_ignore("unused_signal")
signal resource_harvested(resource_type: String, world_pos: Vector2)
@warning_ignore("unused_signal")
signal monster_killed(monster_id: String, world_pos: Vector2)
@warning_ignore("unused_signal")
signal boss_hp_changed(boss_name: String, current_hp: int, max_hp: int, visible_bar: bool)
@warning_ignore("unused_signal")
signal item_picked_up(item_id: String, amount: int)
@warning_ignore("unused_signal")
signal inventory_changed()
@warning_ignore("unused_signal")
signal hotbar_selection_changed(slot_index: int)
@warning_ignore("unused_signal")
signal craft_attempted(success: bool, result_item_id: String, final_rate: float)
@warning_ignore("unused_signal")
signal combo_book_opened()
@warning_ignore("unused_signal")
signal npc_interacted(npc_id: String)
@warning_ignore("unused_signal")
signal quest_updated(quest_id: String, new_state: String)
@warning_ignore("unused_signal")
signal toast_requested(message: String)
@warning_ignore("unused_signal")
signal scene_change_requested(map_id: String)
@warning_ignore("unused_signal")
signal game_save_requested()
@warning_ignore("unused_signal")
signal game_loaded()


func _enter_tree() -> void:
	_ensure_input_actions()


func _ensure_input_actions() -> void:
	_bind_keys("move_left", [KEY_A, KEY_LEFT])
	_bind_keys("move_right", [KEY_D, KEY_RIGHT])
	_bind_keys("move_down", [KEY_S, KEY_DOWN])
	_bind_keys("jump", [KEY_W, KEY_UP, KEY_SPACE])
	_bind_keys("attack", [KEY_J])
	_bind_mouse("attack", MOUSE_BUTTON_LEFT)
	_bind_keys("interact", [KEY_E, KEY_F])
	_bind_keys("inventory", [KEY_I, KEY_B, KEY_TAB])
	_bind_keys("return_town", [KEY_H])
	_bind_keys("pause", [KEY_ESCAPE])
	_bind_keys("hotbar_1", [KEY_1])
	_bind_keys("hotbar_2", [KEY_2])
	_bind_keys("hotbar_3", [KEY_3])
	_bind_keys("hotbar_4", [KEY_4])
	_bind_keys("hotbar_5", [KEY_5])


func _bind_keys(action_name: String, keys: Array[Key]) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		ev.keycode = k
		if not InputMap.action_has_event(action_name, ev):
			InputMap.action_add_event(action_name, ev)


func _bind_mouse(action_name: String, button: MouseButton) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	if not InputMap.action_has_event(action_name, ev):
		InputMap.action_add_event(action_name, ev)
