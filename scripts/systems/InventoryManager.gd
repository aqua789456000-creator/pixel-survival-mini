extends Node
## Inventory, hotbar, armor equipment, currency, and shop transaction manager.
## Implements docs/CONTRACTS.md Section 5.4.

const HOTBAR_SIZE: int = 5
const BAG_SIZE: int = 24
const TOTAL_SLOTS: int = 29

var slots: Array[Dictionary] = []
var armor_slot: Dictionary = {} # Shield slot (preserved name for contract/test compatibility)
var helmet_slot: Dictionary = {}
var body_slot: Dictionary = {}
var ring_slot: Dictionary = {}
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
	slots[3] = {"item_id": "plunger", "count": 1}
	armor_slot = {}
	helmet_slot = {}
	body_slot = {}
	ring_slot = {}
	coins = 20
	active_hotbar_index = 0
	EventBus.inventory_changed.emit()
	EventBus.hotbar_selection_changed.emit(active_hotbar_index)


func add_item(item_id: String, amount: int = 1) -> int:
	if amount <= 0:
		return 0
	var item_def: Dictionary = DataRegistry.get_item(item_id)
	if item_def.is_empty():
		return amount

	var stack_max: int = _get_stack_max(item_def)
	var remaining: int = amount
	var changed: bool = false

	# Pass 1: stack onto existing non-full slots of the same item.
	for i in range(slots.size()):
		if remaining <= 0:
			break
		var slot: Dictionary = slots[i]
		if slot.is_empty():
			continue
		if String(slot.get("item_id", "")) == item_id:
			var cur: int = int(slot.get("count", 0))
			if cur < stack_max:
				var space: int = stack_max - cur
				var to_add: int = mini(remaining, space)
				slots[i] = {"item_id": item_id, "count": cur + to_add}
				remaining -= to_add
				changed = true

	# Pass 2: fill empty slots.
	for i in range(slots.size()):
		if remaining <= 0:
			break
		if slots[i].is_empty():
			var to_add: int = mini(remaining, stack_max)
			slots[i] = {"item_id": item_id, "count": to_add}
			remaining -= to_add
			changed = true

	if changed:
		EventBus.inventory_changed.emit()
	return remaining


func remove_item(item_id: String, amount: int = 1) -> bool:
	if item_id.is_empty() or amount <= 0:
		return false
	if not has_item(item_id, amount):
		return false

	var remaining: int = amount
	for i in range(slots.size() - 1, -1, -1):
		if remaining <= 0:
			break
		var slot: Dictionary = slots[i]
		if slot.is_empty():
			continue
		if String(slot.get("item_id", "")) == item_id:
			var cur: int = int(slot.get("count", 0))
			if cur <= remaining:
				remaining -= cur
				slots[i] = {}
			else:
				slots[i] = {"item_id": item_id, "count": cur - remaining}
				remaining = 0

	EventBus.inventory_changed.emit()
	return true


func has_item(item_id: String, amount: int = 1) -> bool:
	if item_id.is_empty():
		return false
	if amount <= 0:
		return true
	return count_item(item_id) >= amount


func count_item(item_id: String) -> int:
	if item_id.is_empty():
		return 0
	var total: int = 0
	for slot in slots:
		if not slot.is_empty() and String(slot.get("item_id", "")) == item_id:
			total += int(slot.get("count", 0))
	return total


func get_slot(index: int) -> Dictionary:
	if index >= 0 and index < slots.size():
		return slots[index]
	return {}


func set_slot(index: int, slot_data: Dictionary) -> void:
	if index < 0 or index >= slots.size():
		return
	if slot_data.is_empty():
		slots[index] = {}
	else:
		var raw_id: Variant = slot_data.get("item_id", "")
		var item_id: String = raw_id if raw_id is String else ""
		var count: int = int(slot_data.get("count", 0))
		if item_id.is_empty() or count <= 0:
			slots[index] = {}
		else:
			slots[index] = {"item_id": item_id, "count": count}
	EventBus.inventory_changed.emit()


func swap_slots(index_a: int, index_b: int) -> void:
	if index_a < 0 or index_b < 0 or index_a >= slots.size() or index_b >= slots.size():
		return
	if index_a == index_b:
		return
	var tmp: Dictionary = slots[index_a]
	slots[index_a] = slots[index_b]
	slots[index_b] = tmp
	EventBus.inventory_changed.emit()


func set_active_hotbar(index: int) -> void:
	active_hotbar_index = clampi(index, 0, HOTBAR_SIZE - 1)
	EventBus.hotbar_selection_changed.emit(active_hotbar_index)


func get_active_item_id() -> String:
	var slot: Dictionary = get_slot(active_hotbar_index)
	return String(slot.get("item_id", ""))


func get_active_item_def() -> Dictionary:
	var item_id: String = get_active_item_id()
	return DataRegistry.get_item(item_id) if not item_id.is_empty() else {}


func _get_equip_slot_type(item_def: Dictionary) -> String:
	return String(item_def.get("equip_slot", "shield"))


func _read_equip_slot(slot_type: String) -> Dictionary:
	match slot_type:
		"helmet":
			return helmet_slot
		"body":
			return body_slot
		"ring":
			return ring_slot
		_:
			return armor_slot


func _write_equip_slot(slot_type: String, value: Dictionary) -> void:
	match slot_type:
		"helmet":
			helmet_slot = value
		"body":
			body_slot = value
		"ring":
			ring_slot = value
		_:
			armor_slot = value


func get_equip_slot_item_id(slot_type: String) -> String:
	return String(_read_equip_slot(slot_type).get("item_id", ""))


func equip_armor_from_slot(slot_index: int) -> bool:
	if slot_index < 0 or slot_index >= slots.size():
		return false
	var slot: Dictionary = slots[slot_index]
	if slot.is_empty():
		return false
	var item_id: String = String(slot.get("item_id", ""))
	var item_def: Dictionary = DataRegistry.get_item(item_id)
	if String(item_def.get("category", "")) != "armor":
		return false

	var slot_type: String = _get_equip_slot_type(item_def)
	var prev_armor: Dictionary = _read_equip_slot(slot_type).duplicate(true)
	_write_equip_slot(slot_type, {"item_id": item_id, "count": 1})
	var cur_count: int = int(slot.get("count", 1))
	if cur_count > 1:
		slots[slot_index] = {"item_id": item_id, "count": cur_count - 1}
		if not prev_armor.is_empty():
			var prev_id: String = String(prev_armor.get("item_id", ""))
			var prev_count: int = int(prev_armor.get("count", 1))
			add_item(prev_id, prev_count)
	else:
		if not prev_armor.is_empty():
			slots[slot_index] = prev_armor
		else:
			slots[slot_index] = {}

	EventBus.inventory_changed.emit()
	return true


func unequip_armor(slot_type: String = "shield") -> bool:
	var target: Dictionary = _read_equip_slot(slot_type)
	if target.is_empty():
		return false
	var empty_idx: int = -1
	for i in range(HOTBAR_SIZE, slots.size()):
		if slots[i].is_empty():
			empty_idx = i
			break
	if empty_idx == -1:
		for i in range(HOTBAR_SIZE):
			if slots[i].is_empty():
				empty_idx = i
				break
	if empty_idx == -1:
		return false

	slots[empty_idx] = target.duplicate(true)
	_write_equip_slot(slot_type, {})
	EventBus.inventory_changed.emit()
	return true


func get_armor_item_id() -> String:
	return String(armor_slot.get("item_id", ""))


func get_total_defense() -> int:
	var total: int = 0
	for slot_type in ["shield", "helmet", "body", "ring"]:
		var eq_id: String = get_equip_slot_item_id(slot_type)
		if not eq_id.is_empty():
			total += int(DataRegistry.get_item(eq_id).get("defense", 0))
	return total


func get_total_attack_bonus() -> int:
	var total: int = 0
	for slot_type in ["shield", "helmet", "body", "ring"]:
		var eq_id: String = get_equip_slot_item_id(slot_type)
		if not eq_id.is_empty():
			total += int(DataRegistry.get_item(eq_id).get("attack_bonus", 0))
	return total


func get_max_hp_bonus() -> int:
	var total: int = 0
	for slot_type in ["shield", "helmet", "body", "ring"]:
		var eq_id: String = get_equip_slot_item_id(slot_type)
		if not eq_id.is_empty():
			total += int(DataRegistry.get_item(eq_id).get("max_hp_bonus", 0))
	return total


func get_max_stamina_bonus() -> int:
	var total: int = 0
	for slot_type in ["shield", "helmet", "body", "ring"]:
		var eq_id: String = get_equip_slot_item_id(slot_type)
		if not eq_id.is_empty():
			total += int(DataRegistry.get_item(eq_id).get("max_stamina_bonus", 0))
	return total


func get_ring_hp_regen_interval() -> float:
	var ring_id: String = get_equip_slot_item_id("ring")
	if ring_id.is_empty():
		return 0.0
	return float(DataRegistry.get_item(ring_id).get("hp_regen_sec", 0.0))


func get_total_crit_bonus() -> float:
	var total: float = 0.0
	for slot_type in ["shield", "helmet", "body", "ring"]:
		var eq_id: String = get_equip_slot_item_id(slot_type)
		if not eq_id.is_empty():
			total += float(DataRegistry.get_item(eq_id).get("crit_bonus", 0.0))
	return total


func get_total_lifesteal_chance() -> float:
	var total: float = 0.0
	for slot_type in ["shield", "helmet", "body", "ring"]:
		var eq_id: String = get_equip_slot_item_id(slot_type)
		if not eq_id.is_empty():
			total += float(DataRegistry.get_item(eq_id).get("lifesteal_chance", 0.0))
	return total


func add_coins(amount: int) -> void:
	if amount == 0:
		return
	coins = maxi(0, coins + amount)
	EventBus.inventory_changed.emit()


func spend_coins(amount: int) -> bool:
	if amount < 0 or coins < amount:
		return false
	coins -= amount
	EventBus.inventory_changed.emit()
	return true


func buy_item(item_id: String, amount: int = 1) -> bool:
	if amount <= 0:
		return false
	var item_def: Dictionary = DataRegistry.get_item(item_id)
	if item_def.is_empty():
		return false
	var buy_price: int = int(item_def.get("buy_price", 0))
	if buy_price <= 0:
		return false
	var total_cost: int = buy_price * amount
	if coins < total_cost:
		return false
	if not _can_fit_item(item_id, amount):
		return false

	coins -= total_cost
	var leftover: int = add_item(item_id, amount)
	if leftover > 0:
		var added: int = amount - leftover
		if added > 0:
			remove_item(item_id, added)
		coins += total_cost
		EventBus.inventory_changed.emit()
		return false

	AudioManager.play_sfx("sfx_pickup")
	return true


func sell_item(item_id: String, amount: int = 1) -> bool:
	if amount <= 0:
		return false
	var item_def: Dictionary = DataRegistry.get_item(item_id)
	if item_def.is_empty():
		return false
	var sell_price: int = int(item_def.get("sell_price", 0))
	if sell_price <= 0:
		return false
	if not has_item(item_id, amount):
		return false
	if not remove_item(item_id, amount):
		return false

	coins += sell_price * amount
	AudioManager.play_sfx("sfx_pickup")
	EventBus.inventory_changed.emit()
	return true


func _serialize_equip_dict(d: Dictionary) -> Dictionary:
	if d.is_empty():
		return {}
	return {
		"item_id": String(d.get("item_id", "")),
		"count": int(d.get("count", 1))
	}


func _deserialize_equip_dict(raw: Variant) -> Dictionary:
	if raw is Dictionary and not raw.is_empty():
		var raw_id: Variant = raw.get("item_id", "")
		var eq_id: String = raw_id if raw_id is String else ""
		var eq_cnt: int = int(raw.get("count", 1))
		var eq_def: Dictionary = DataRegistry.get_item(eq_id)
		if not eq_id.is_empty() and eq_cnt > 0 and String(eq_def.get("category", "")) == "armor":
			return {"item_id": eq_id, "count": eq_cnt}
	return {}


func serialize() -> Dictionary:
	var out_slots: Array = []
	for i in range(TOTAL_SLOTS):
		if i < slots.size() and not slots[i].is_empty():
			out_slots.append({
				"item_id": String(slots[i].get("item_id", "")),
				"count": int(slots[i].get("count", 0))
			})
		else:
			out_slots.append({})
	return {
		"slots": out_slots,
		"armor_slot": _serialize_equip_dict(armor_slot),
		"helmet_slot": _serialize_equip_dict(helmet_slot),
		"body_slot": _serialize_equip_dict(body_slot),
		"ring_slot": _serialize_equip_dict(ring_slot),
		"coins": int(coins),
		"active_hotbar_index": int(active_hotbar_index)
	}


func deserialize(data: Dictionary) -> void:
	slots.clear()
	var raw_slots: Variant = data.get("slots", [])
	for i in range(TOTAL_SLOTS):
		if raw_slots is Array and i < raw_slots.size() and raw_slots[i] is Dictionary:
			var entry: Dictionary = raw_slots[i]
			var raw_id: Variant = entry.get("item_id", "")
			var item_id: String = raw_id if raw_id is String else ""
			var count: int = int(entry.get("count", 0))
			if not item_id.is_empty() and count > 0 and not DataRegistry.get_item(item_id).is_empty():
				slots.append({"item_id": item_id, "count": count})
			else:
				slots.append({})
		else:
			slots.append({})

	armor_slot = _deserialize_equip_dict(data.get("armor_slot", {}))
	helmet_slot = _deserialize_equip_dict(data.get("helmet_slot", {}))
	body_slot = _deserialize_equip_dict(data.get("body_slot", {}))
	ring_slot = _deserialize_equip_dict(data.get("ring_slot", {}))

	coins = maxi(0, int(data.get("coins", 20)))
	active_hotbar_index = clampi(int(data.get("active_hotbar_index", 0)), 0, HOTBAR_SIZE - 1)
	EventBus.inventory_changed.emit()
	EventBus.hotbar_selection_changed.emit(active_hotbar_index)


func _get_stack_max(item_def: Dictionary) -> int:
	if item_def.has("stack_max"):
		return maxi(1, int(item_def["stack_max"]))
	var cat: String = String(item_def.get("category", ""))
	if cat == "tool" or cat == "weapon" or cat == "armor" or cat == "book":
		return 1
	return 99


func _can_fit_item(item_id: String, amount: int) -> bool:
	if amount <= 0:
		return true
	var item_def: Dictionary = DataRegistry.get_item(item_id)
	if item_def.is_empty():
		return false
	var stack_max: int = _get_stack_max(item_def)
	var capacity: int = 0
	for slot in slots:
		if slot.is_empty():
			capacity += stack_max
		elif String(slot.get("item_id", "")) == item_id:
			capacity += maxi(0, stack_max - int(slot.get("count", 0)))
		if capacity >= amount:
			return true
	return capacity >= amount
