extends Node
## Multi-slot smelting furnace progression, countdown, and persistence manager.
## Implements docs/CONTRACTS.md Section 7.4.

const MAX_FURNACES: int = 3
const UNLOCK_QUEST_ID: String = "quest_pretzel"

var furnaces: Array[Dictionary] = []


func _ready() -> void:
	reset_smelting()
	if not EventBus.quest_updated.is_connected(_on_quest_updated):
		EventBus.quest_updated.connect(_on_quest_updated)


func _process(delta: float) -> void:
	advance_time(delta)


func reset_smelting() -> void:
	furnaces.clear()
	for i in range(MAX_FURNACES):
		furnaces.append(_make_idle_slot())
	EventBus.smelting_changed.emit()


func get_unlocked_furnace_count() -> int:
	return MAX_FURNACES if QuestManager.get_quest_state(UNLOCK_QUEST_ID) == "completed" else 1


func is_furnace_unlocked(slot_index: int) -> bool:
	return slot_index >= 0 and slot_index < get_unlocked_furnace_count()


func is_any_furnace_active() -> bool:
	for slot in furnaces:
		var st: String = String(slot.get("state", "idle"))
		if st == "smelting" or st == "ready":
			return true
	return false


func get_furnace_state(slot_index: int) -> Dictionary:
	if slot_index >= 0 and slot_index < furnaces.size():
		return furnaces[slot_index].duplicate(true)
	return _make_idle_slot()


func can_start_smelt(smelt_id: String) -> bool:
	var rec: Dictionary = DataRegistry.get_smelting_recipe(smelt_id)
	if rec.is_empty():
		return false
	var reqs: Dictionary = _build_ingredient_requirements(rec)
	if reqs.is_empty():
		return false
	for req_key in reqs.keys():
		var req_id: String = String(req_key)
		var req_qty: int = int(reqs[req_key])
		if not InventoryManager.has_item(req_id, req_qty):
			return false
	return true


func start_smelt(slot_index: int, smelt_id: String) -> bool:
	if not is_furnace_unlocked(slot_index) or slot_index >= furnaces.size():
		return false
	if String(furnaces[slot_index].get("state", "idle")) != "idle":
		return false
	if not can_start_smelt(smelt_id):
		return false

	var rec: Dictionary = DataRegistry.get_smelting_recipe(smelt_id)
	var reqs: Dictionary = _build_ingredient_requirements(rec)
	for req_key in reqs.keys():
		var req_id: String = String(req_key)
		var req_qty: int = int(reqs[req_key])
		if not InventoryManager.remove_item(req_id, req_qty):
			return false

	var duration: float = maxf(0.1, float(rec.get("duration_sec", 6.0)))
	furnaces[slot_index] = {
		"state": "smelting",
		"smelt_id": String(rec.get("id", smelt_id)),
		"result_id": String(rec.get("result_id", "")),
		"result_count": maxi(1, int(rec.get("result_count", 1))),
		"remaining_sec": duration,
		"total_sec": duration
	}
	EventBus.smelting_changed.emit()
	return true


func advance_time(delta_sec: float) -> void:
	if delta_sec <= 0.0:
		return
	var any_finished: bool = false
	for i in range(furnaces.size()):
		var slot: Dictionary = furnaces[i]
		if String(slot.get("state", "idle")) == "smelting":
			var rem: float = maxf(0.0, float(slot.get("remaining_sec", 0.0)) - delta_sec)
			slot["remaining_sec"] = rem
			if rem <= 0.0:
				slot["state"] = "ready"
				slot["remaining_sec"] = 0.0
				any_finished = true
			furnaces[i] = slot

	if any_finished:
		AudioManager.play_sfx("sfx_smelt_done")
		EventBus.smelting_changed.emit()
		EventBus.toast_requested.emit("熔炉冶炼完成！可领取产物")


func collect_smelt(slot_index: int) -> bool:
	if slot_index < 0 or slot_index >= furnaces.size():
		return false
	var slot: Dictionary = furnaces[slot_index]
	if String(slot.get("state", "idle")) != "ready":
		return false

	var result_id: String = String(slot.get("result_id", ""))
	var result_count: int = maxi(1, int(slot.get("result_count", 1)))
	if result_id.is_empty():
		furnaces[slot_index] = _make_idle_slot()
		EventBus.smelting_changed.emit()
		return false

	var leftover: int = InventoryManager.add_item(result_id, result_count)
	if leftover > 0:
		var added: int = result_count - leftover
		if added > 0:
			InventoryManager.remove_item(result_id, added)
		EventBus.toast_requested.emit("背包已满，无法领取冶炼产物！")
		return false

	furnaces[slot_index] = _make_idle_slot()
	AudioManager.play_sfx("sfx_pickup")
	EventBus.smelting_changed.emit()
	return true


func serialize() -> Dictionary:
	var out_furnaces: Array = []
	for i in range(MAX_FURNACES):
		if i < furnaces.size():
			var slot: Dictionary = furnaces[i]
			out_furnaces.append({
				"state": String(slot.get("state", "idle")),
				"smelt_id": String(slot.get("smelt_id", "")),
				"result_id": String(slot.get("result_id", "")),
				"result_count": int(slot.get("result_count", 0)),
				"remaining_sec": float(slot.get("remaining_sec", 0.0)),
				"total_sec": float(slot.get("total_sec", 0.0))
			})
		else:
			out_furnaces.append(_make_idle_slot())
	return {"furnaces": out_furnaces}


func deserialize(data: Dictionary) -> void:
	furnaces.clear()
	var raw_furnaces: Variant = data.get("furnaces", [])
	for i in range(MAX_FURNACES):
		if raw_furnaces is Array and i < raw_furnaces.size() and raw_furnaces[i] is Dictionary:
			var entry: Dictionary = raw_furnaces[i]
			var raw_state: Variant = entry.get("state", "idle")
			var st: String = raw_state if raw_state is String else "idle"
			if st != "idle" and st != "smelting" and st != "ready":
				st = "idle"
			var raw_smelt: Variant = entry.get("smelt_id", "")
			var smelt_id: String = raw_smelt if raw_smelt is String else ""
			var raw_res: Variant = entry.get("result_id", "")
			var result_id: String = raw_res if raw_res is String else ""
			var result_count: int = int(entry.get("result_count", 0))
			var remaining_sec: float = maxf(0.0, float(entry.get("remaining_sec", 0.0)))
			var total_sec: float = maxf(0.0, float(entry.get("total_sec", 0.0)))
			if st == "idle" or result_id.is_empty() or result_count <= 0 or DataRegistry.get_item(result_id).is_empty():
				furnaces.append(_make_idle_slot())
			else:
				if st == "smelting" and remaining_sec <= 0.0:
					st = "ready"
				furnaces.append({
					"state": st,
					"smelt_id": smelt_id,
					"result_id": result_id,
					"result_count": result_count,
					"remaining_sec": 0.0 if st == "ready" else remaining_sec,
					"total_sec": maxf(total_sec, remaining_sec)
				})
		else:
			furnaces.append(_make_idle_slot())
	EventBus.smelting_changed.emit()


func _on_quest_updated(quest_id: String, new_state: String) -> void:
	if quest_id == UNLOCK_QUEST_ID and new_state == "completed":
		EventBus.smelting_changed.emit()


func _make_idle_slot() -> Dictionary:
	return {
		"state": "idle",
		"smelt_id": "",
		"result_id": "",
		"result_count": 0,
		"remaining_sec": 0.0,
		"total_sec": 0.0
	}


func _build_ingredient_requirements(rec: Dictionary) -> Dictionary:
	var reqs: Dictionary = {}
	var main_item: String = String(rec.get("main_item", ""))
	var main_count: int = int(rec.get("main_count", 0))
	if not main_item.is_empty() and main_count > 0:
		reqs[main_item] = int(reqs.get(main_item, 0)) + main_count

	var fuel_item: String = String(rec.get("fuel_item", ""))
	var fuel_count: int = int(rec.get("fuel_count", 0))
	if not fuel_item.is_empty() and fuel_count > 0:
		reqs[fuel_item] = int(reqs.get(fuel_item, 0)) + fuel_count

	var extra_item: String = String(rec.get("extra_item", ""))
	var extra_count: int = int(rec.get("extra_count", 0))
	if not extra_item.is_empty() and extra_count > 0:
		reqs[extra_item] = int(reqs.get(extra_item, 0)) + extra_count

	return reqs
