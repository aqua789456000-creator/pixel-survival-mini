extends Node
## Monster egg incubator, pet collection, active combat companion state, and serialization.
## Implements docs/CONTRACTS.md Section 7.5.

var owned_pets: Array[String] = []
var active_pet_id: String = ""
var incubator: Dictionary = {}


func _ready() -> void:
	reset_pets()


func _process(delta: float) -> void:
	advance_time(delta)


func reset_pets() -> void:
	owned_pets.clear()
	active_pet_id = ""
	incubator = _make_idle_incubator()
	EventBus.pet_changed.emit(active_pet_id)
	EventBus.smelting_changed.emit()


func get_incubator_state() -> Dictionary:
	if incubator.is_empty():
		incubator = _make_idle_incubator()
	return incubator.duplicate(true)


func start_incubation(egg_item_id: String) -> bool:
	if incubator.is_empty():
		incubator = _make_idle_incubator()
	if String(incubator.get("state", "idle")) != "idle":
		return false

	var pet_def: Dictionary = DataRegistry.get_pet_by_egg(egg_item_id)
	if pet_def.is_empty():
		return false
	if not InventoryManager.has_item(egg_item_id, 1):
		return false
	if not InventoryManager.remove_item(egg_item_id, 1):
		return false

	var duration: float = maxf(0.1, float(pet_def.get("hatch_duration_sec", 8.0)))
	incubator = {
		"state": "incubating",
		"egg_item_id": egg_item_id,
		"pet_id": String(pet_def.get("id", "")),
		"remaining_sec": duration,
		"total_sec": duration
	}
	EventBus.smelting_changed.emit()
	return true


func advance_time(delta_sec: float) -> void:
	if delta_sec <= 0.0:
		return
	if incubator.is_empty() or String(incubator.get("state", "idle")) != "incubating":
		return

	var rem: float = maxf(0.0, float(incubator.get("remaining_sec", 0.0)) - delta_sec)
	incubator["remaining_sec"] = rem
	if rem <= 0.0:
		incubator["state"] = "ready"
		incubator["remaining_sec"] = 0.0
		AudioManager.play_sfx("sfx_egg_hatch")
		EventBus.smelting_changed.emit()
		EventBus.toast_requested.emit("怪物蛋孵化完成！")


func collect_hatched_pet() -> String:
	if incubator.is_empty() or String(incubator.get("state", "idle")) != "ready":
		return ""

	var pet_id: String = String(incubator.get("pet_id", ""))
	if pet_id.is_empty() or DataRegistry.get_pet(pet_id).is_empty():
		incubator = _make_idle_incubator()
		EventBus.smelting_changed.emit()
		return ""

	if not owned_pets.has(pet_id):
		owned_pets.append(pet_id)
	if active_pet_id.is_empty():
		active_pet_id = pet_id

	incubator = _make_idle_incubator()
	AudioManager.play_sfx("sfx_egg_hatch")
	EventBus.egg_hatched.emit(pet_id)
	EventBus.pet_changed.emit(active_pet_id)
	EventBus.smelting_changed.emit()
	return pet_id


func has_pet(pet_id: String) -> bool:
	return owned_pets.has(pet_id)


func get_owned_pets() -> Array[String]:
	return owned_pets


func equip_pet(pet_id: String) -> bool:
	if pet_id.is_empty() or not has_pet(pet_id):
		return false
	active_pet_id = pet_id
	EventBus.pet_changed.emit(active_pet_id)
	return true


func unequip_pet() -> void:
	active_pet_id = ""
	EventBus.pet_changed.emit("")


func get_active_pet_id() -> String:
	return active_pet_id


func get_active_pet_def() -> Dictionary:
	return DataRegistry.get_pet(active_pet_id) if not active_pet_id.is_empty() else {}


func serialize() -> Dictionary:
	var out_owned: Array = []
	for pid in owned_pets:
		out_owned.append(String(pid))
	var inc: Dictionary = get_incubator_state()
	return {
		"owned_pets": out_owned,
		"active_pet_id": String(active_pet_id),
		"incubator": {
			"state": String(inc.get("state", "idle")),
			"egg_item_id": String(inc.get("egg_item_id", "")),
			"pet_id": String(inc.get("pet_id", "")),
			"remaining_sec": float(inc.get("remaining_sec", 0.0)),
			"total_sec": float(inc.get("total_sec", 0.0))
		}
	}


func deserialize(data: Dictionary) -> void:
	owned_pets.clear()
	var raw_owned: Variant = data.get("owned_pets", [])
	if raw_owned is Array:
		for entry in raw_owned:
			if entry is String:
				var pid: String = entry
				if not pid.is_empty() and not DataRegistry.get_pet(pid).is_empty() and not owned_pets.has(pid):
					owned_pets.append(pid)

	var raw_active: Variant = data.get("active_pet_id", "")
	var loaded_active: String = raw_active if raw_active is String else ""
	active_pet_id = loaded_active if owned_pets.has(loaded_active) else ""

	incubator = _make_idle_incubator()
	var raw_inc: Variant = data.get("incubator", {})
	if raw_inc is Dictionary and not raw_inc.is_empty():
		var raw_state: Variant = raw_inc.get("state", "idle")
		var st: String = raw_state if raw_state is String else "idle"
		if st != "idle" and st != "incubating" and st != "ready":
			st = "idle"
		var raw_egg: Variant = raw_inc.get("egg_item_id", "")
		var egg_id: String = raw_egg if raw_egg is String else ""
		var raw_pet: Variant = raw_inc.get("pet_id", "")
		var pet_id: String = raw_pet if raw_pet is String else ""
		var rem: float = maxf(0.0, float(raw_inc.get("remaining_sec", 0.0)))
		var total: float = maxf(0.0, float(raw_inc.get("total_sec", 0.0)))
		if st != "idle" and not pet_id.is_empty() and not DataRegistry.get_pet(pet_id).is_empty():
			if st == "incubating" and rem <= 0.0:
				st = "ready"
			incubator = {
				"state": st,
				"egg_item_id": egg_id,
				"pet_id": pet_id,
				"remaining_sec": 0.0 if st == "ready" else rem,
				"total_sec": maxf(total, rem)
			}

	EventBus.pet_changed.emit(active_pet_id)
	EventBus.smelting_changed.emit()


func _make_idle_incubator() -> Dictionary:
	return {
		"state": "idle",
		"egg_item_id": "",
		"pet_id": "",
		"remaining_sec": 0.0,
		"total_sec": 0.0
	}
