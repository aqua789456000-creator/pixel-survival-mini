extends Node
## WAVE 0 INTERFACE STUB — @craft-save implements full logic in Wave 1.
## Exact public method signatures locked by docs/CONTRACTS.md Section 5.6.

var quest_states: Dictionary = {}


func _ready() -> void:
	reset_quests()


func reset_quests() -> void:
	quest_states.clear()
	for qid in DataRegistry.get_all_quests().keys():
		quest_states[qid] = "not_started"


func get_quest_state(quest_id: String) -> String:
	return String(quest_states.get(quest_id, "not_started"))


func accept_quest(quest_id: String) -> bool:
	if not DataRegistry.get_all_quests().has(quest_id):
		return false
	quest_states[quest_id] = "active"
	return true


func can_complete_quest(_quest_id: String) -> bool:
	return false


func try_complete_quest(_quest_id: String) -> Dictionary:
	return {"success": false, "message": "stub"}


func get_quest_for_npc(npc_id: String) -> Dictionary:
	for q in DataRegistry.get_all_quests().values():
		if String(q.get("npc_id", "")) == npc_id:
			return q
	return {}


func serialize() -> Dictionary:
	return quest_states.duplicate(true)


func deserialize(_data: Dictionary) -> void:
	pass
