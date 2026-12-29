extends Node
## Quest state machine, turn-in validation, reward distribution, and serialization.
## Implements docs/CONTRACTS.md Section 5.6.

var quest_states: Dictionary = {}


func _ready() -> void:
	reset_quests()


func reset_quests() -> void:
	quest_states.clear()
	for qid in DataRegistry.get_all_quests().keys():
		quest_states[String(qid)] = "not_started"


func get_quest_state(quest_id: String) -> String:
	return String(quest_states.get(quest_id, "not_started"))


func accept_quest(quest_id: String) -> bool:
	if not DataRegistry.get_all_quests().has(quest_id):
		return false
	var current_state: String = get_quest_state(quest_id)
	if current_state == "completed":
		return false
	if current_state != "active":
		quest_states[quest_id] = "active"
		EventBus.quest_updated.emit(quest_id, "active")
	return true


func can_complete_quest(quest_id: String) -> bool:
	var q: Dictionary = DataRegistry.get_quest(quest_id)
	if q.is_empty():
		return false
	if get_quest_state(quest_id) == "completed":
		return false
	var req_item: String = String(q.get("require_item", ""))
	var req_count: int = int(q.get("require_count", 1))
	if req_item.is_empty() or req_count <= 0:
		return false
	return InventoryManager.has_item(req_item, req_count)


func try_complete_quest(quest_id: String) -> Dictionary:
	var q: Dictionary = DataRegistry.get_quest(quest_id)
	if q.is_empty():
		return {"success": false, "message": "未知任务"}
	if get_quest_state(quest_id) == "completed":
		return {"success": false, "message": String(q.get("completed_text", "任务已完成"))}

	var req_item: String = String(q.get("require_item", ""))
	var req_count: int = int(q.get("require_count", 1))
	if req_item.is_empty() or req_count <= 0 or not InventoryManager.has_item(req_item, req_count):
		return {"success": false, "message": String(q.get("active_text", "所需物品不足"))}

	if not InventoryManager.remove_item(req_item, req_count):
		return {"success": false, "message": String(q.get("active_text", "所需物品不足"))}

	var reward_coins: int = int(q.get("reward_coins", 0))
	if reward_coins > 0:
		InventoryManager.add_coins(reward_coins)

	var reward_items: Variant = q.get("reward_items", [])
	if reward_items is Array:
		for entry in reward_items:
			if entry is Dictionary:
				var raw_id: Variant = entry.get("item_id", "")
				var r_id: String = raw_id if raw_id is String else ""
				var r_count: int = int(entry.get("count", 1))
				if not r_id.is_empty() and r_count > 0:
					InventoryManager.add_item(r_id, r_count)

	quest_states[quest_id] = "completed"
	AudioManager.play_sfx("sfx_quest_done")
	EventBus.quest_updated.emit(quest_id, "completed")
	return {
		"success": true,
		"message": String(q.get("completed_text", "任务完成！"))
	}


func get_quest_for_npc(npc_id: String) -> Dictionary:
	for q in DataRegistry.get_all_quests().values():
		if q is Dictionary and String(q.get("npc_id", "")) == npc_id:
			return q
	return {}


func serialize() -> Dictionary:
	var out: Dictionary = {}
	for qid_var in quest_states.keys():
		var qid: String = String(qid_var)
		out[qid] = String(quest_states[qid_var])
	return out


func deserialize(data: Dictionary) -> void:
	reset_quests()
	for qid_var in data.keys():
		var qid: String = String(qid_var)
		if not quest_states.has(qid) and not DataRegistry.get_all_quests().has(qid):
			continue
		var raw_state: Variant = data.get(qid_var, "not_started")
		var st: String = raw_state if raw_state is String else "not_started"
		if st != "not_started" and st != "active" and st != "completed":
			st = "not_started"
		quest_states[qid] = st
