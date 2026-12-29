extends Node
## WAVE 2 INTERFACE STUB — @craft-save implements full logic in Wave 2.
## Exact public method signatures locked by docs/CONTRACTS.md Section 7.5.

var owned_pets: Array[String] = []
var active_pet_id: String = ""


func reset_pets() -> void:
	owned_pets.clear()
	active_pet_id = ""


func get_incubator_state() -> Dictionary:
	return {"state": "idle", "egg_item_id": "", "pet_id": "", "remaining_sec": 0.0, "total_sec": 0.0}


func start_incubation(_egg_item_id: String) -> bool:
	return false


func advance_time(_delta_sec: float) -> void:
	pass


func collect_hatched_pet() -> String:
	return ""


func has_pet(pet_id: String) -> bool:
	return owned_pets.has(pet_id)


func get_owned_pets() -> Array[String]:
	return owned_pets


func equip_pet(_pet_id: String) -> bool:
	return false


func unequip_pet() -> void:
	active_pet_id = ""


func get_active_pet_id() -> String:
	return active_pet_id


func get_active_pet_def() -> Dictionary:
	return DataRegistry.get_pet(active_pet_id) if not active_pet_id.is_empty() else {}


func serialize() -> Dictionary:
	return {}


func deserialize(_data: Dictionary) -> void:
	pass
