extends Node
## WAVE 0 INTERFACE STUB — @craft-save implements full logic in Wave 1.
## Exact public method signatures locked by docs/CONTRACTS.md Section 5.4.

const HOTBAR_SIZE: int = 5
const BAG_SIZE: int = 24
const TOTAL_SLOTS: int = 29

var slots: Array[Dictionary] = []
var armor_slot: Dictionary = {}
var coins: int = 20
var active_hotbar_index: int = 0


func _ready() -> void:
	reset_to_starter()


func reset_to_starter() -> void:
	slots.clear()
	for i in range(TOTAL_SLOTS):
		slots.append({})
	slots[0] = {"item_id": "wood_axe", "count": 1}
	slots[1] = {"item_id": "wood_pickaxe", "count": 1}
	slots[2] = {"item_id": "hp_potion", "count": 2}
	armor_slot = {}
	coins = 20
	active_hotbar_index = 0


func add_item(_item_id: String, amount: int = 1) -> int:
	return amount


func remove_item(_item_id: String, _amount: int = 1) -> bool:
	return false


func has_item(_item_id: String, _amount: int = 1) -> bool:
	return false


func count_item(_item_id: String) -> int:
	return 0


func get_slot(index: int) -> Dictionary:
	if index >= 0 and index < slots.size():
		return slots[index]
	return {}


func set_slot(index: int, slot_data: Dictionary) -> void:
	if index >= 0 and index < slots.size():
		slots[index] = slot_data


func swap_slots(index_a: int, index_b: int) -> void:
	if index_a < 0 or index_b < 0 or index_a >= slots.size() or index_b >= slots.size():
		return
	var tmp: Dictionary = slots[index_a]
	slots[index_a] = slots[index_b]
	slots[index_b] = tmp


func set_active_hotbar(index: int) -> void:
	active_hotbar_index = clampi(index, 0, HOTBAR_SIZE - 1)
	EventBus.hotbar_selection_changed.emit(active_hotbar_index)


func get_active_item_id() -> String:
	var slot: Dictionary = get_slot(active_hotbar_index)
	return String(slot.get("item_id", ""))


func get_active_item_def() -> Dictionary:
	var item_id: String = get_active_item_id()
	return DataRegistry.get_item(item_id) if not item_id.is_empty() else {}


func equip_armor_from_slot(_slot_index: int) -> bool:
	return false


func unequip_armor() -> bool:
	return false


func get_armor_item_id() -> String:
	return String(armor_slot.get("item_id", ""))


func get_total_defense() -> int:
	var armor_id: String = get_armor_item_id()
	if armor_id.is_empty():
		return 0
	return int(DataRegistry.get_item(armor_id).get("defense", 0))


func add_coins(amount: int) -> void:
	coins = maxi(0, coins + amount)


func spend_coins(amount: int) -> bool:
	if coins < amount:
		return false
	coins -= amount
	return true


func buy_item(_item_id: String, _amount: int = 1) -> bool:
	return false


func sell_item(_item_id: String, _amount: int = 1) -> bool:
	return false


func serialize() -> Dictionary:
	return {"slots": slots, "armor_slot": armor_slot, "coins": coins, "active_hotbar_index": active_hotbar_index}


func deserialize(_data: Dictionary) -> void:
	pass
