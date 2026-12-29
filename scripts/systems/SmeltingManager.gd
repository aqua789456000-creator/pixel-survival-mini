extends Node
## WAVE 2 INTERFACE STUB — @craft-save implements full logic in Wave 2.
## Exact public method signatures locked by docs/CONTRACTS.md Section 7.4.

const MAX_FURNACES: int = 3


func reset_smelting() -> void:
	pass


func get_unlocked_furnace_count() -> int:
	return 3 if QuestManager.get_quest_state("quest_pretzel") == "completed" else 1


func is_furnace_unlocked(slot_index: int) -> bool:
	return slot_index >= 0 and slot_index < get_unlocked_furnace_count()


func is_any_furnace_active() -> bool:
	return false


func get_furnace_state(_slot_index: int) -> Dictionary:
	return {"state": "idle", "smelt_id": "", "result_id": "", "result_count": 0, "remaining_sec": 0.0, "total_sec": 0.0}


func can_start_smelt(_smelt_id: String) -> bool:
	return false


func start_smelt(_slot_index: int, _smelt_id: String) -> bool:
	return false


func advance_time(_delta_sec: float) -> void:
	pass


func collect_smelt(_slot_index: int) -> bool:
	return false


func serialize() -> Dictionary:
	return {}


func deserialize(_data: Dictionary) -> void:
	pass
