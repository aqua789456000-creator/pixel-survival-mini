extends Node
## Order-independent 2-slot probabilistic combination crafting engine.
## Implements docs/CONTRACTS.md Section 5.5.

const SCROLL_ITEM_ID: String = "combo_scroll"
const BOOK_ITEM_ID: String = "combo_book_1"
const SCROLL_BONUS: float = 0.35
const BOOK_BONUS: float = 0.50


func preview_combination(item_a: String, item_b: String, use_scroll: bool = false, use_book: bool = false) -> Dictionary:
	var rec: Dictionary = _find_recipe(item_a, item_b)
	if rec.is_empty():
		return {
			"known": false,
			"recipe_id": "",
			"result_id": "",
			"result_count": 0,
			"base_rate": 0.0,
			"final_rate": 0.0,
			"label": "Unknown"
		}

	var base_rate: float = float(rec.get("base_rate", 0.0))
	var bonus: float = (SCROLL_BONUS if use_scroll else 0.0) + (BOOK_BONUS if use_book else 0.0)
	var final_rate: float = clampf(base_rate + bonus, 0.0, 1.0)
	var result_id: String = String(rec.get("result_id", ""))
	var result_count: int = int(rec.get("result_count", 1))
	var result_def: Dictionary = DataRegistry.get_item(result_id)
	var item_label: String = String(result_def.get("name", result_id))

	return {
		"known": true,
		"recipe_id": String(rec.get("id", "")),
		"result_id": result_id,
		"result_count": result_count,
		"base_rate": base_rate,
		"final_rate": final_rate,
		"label": item_label
	}


func attempt_craft(item_a: String, item_b: String, use_scroll: bool = false, use_book: bool = false, rng: RandomNumberGenerator = null) -> Dictionary:
	var preview: Dictionary = preview_combination(item_a, item_b, use_scroll, use_book)
	if not bool(preview.get("known", false)):
		return {
			"valid": false,
			"success": false,
			"result_id": "",
			"result_count": 0,
			"final_rate": 0.0,
			"reason": "unknown_recipe"
		}

	# Check non-consumed combo book requirement first.
	if use_book and not InventoryManager.has_item(BOOK_ITEM_ID, 1):
		return {
			"valid": false,
			"success": false,
			"result_id": "",
			"result_count": 0,
			"final_rate": 0.0,
			"reason": "missing_book"
		}

	# Tally all consumed item requirements (handles item_a == item_b and scroll overlap).
	var required_counts: Dictionary = {}
	required_counts[item_a] = int(required_counts.get(item_a, 0)) + 1
	required_counts[item_b] = int(required_counts.get(item_b, 0)) + 1
	if use_scroll:
		required_counts[SCROLL_ITEM_ID] = int(required_counts.get(SCROLL_ITEM_ID, 0)) + 1

	if use_scroll and not InventoryManager.has_item(SCROLL_ITEM_ID, int(required_counts[SCROLL_ITEM_ID])):
		return {
			"valid": false,
			"success": false,
			"result_id": "",
			"result_count": 0,
			"final_rate": 0.0,
			"reason": "missing_scroll"
		}

	for req_key in required_counts.keys():
		var req_id: String = String(req_key)
		var req_qty: int = int(required_counts[req_key])
		if not InventoryManager.has_item(req_id, req_qty):
			return {
				"valid": false,
				"success": false,
				"result_id": "",
				"result_count": 0,
				"final_rate": 0.0,
				"reason": "missing_ingredients"
			}

	# Consume ingredients (combo_book_1 is NEVER consumed).
	InventoryManager.remove_item(item_a, 1)
	InventoryManager.remove_item(item_b, 1)
	if use_scroll:
		InventoryManager.remove_item(SCROLL_ITEM_ID, 1)

	var roll_rng: RandomNumberGenerator = rng
	if roll_rng == null:
		roll_rng = RandomNumberGenerator.new()
		roll_rng.randomize()

	var final_rate: float = float(preview["final_rate"])
	var result_id: String = String(preview["result_id"])
	var result_count: int = int(preview["result_count"])
	var roll: float = roll_rng.randf()
	var success: bool = (final_rate >= 1.0) or (roll < final_rate)

	if success:
		InventoryManager.add_item(result_id, result_count)
		AudioManager.play_sfx("sfx_craft_ok")
	else:
		InventoryManager.add_item("dust", 1)
		AudioManager.play_sfx("sfx_craft_fail")

	EventBus.craft_attempted.emit(success, result_id, final_rate)
	return {
		"valid": true,
		"success": success,
		"result_id": result_id,
		"result_count": result_count,
		"final_rate": final_rate
	}


func get_book_recipes(book_id: String = BOOK_ITEM_ID) -> Array:
	var out: Array = []
	for rec in DataRegistry.get_recipes():
		if rec is Dictionary and String(rec.get("book_id", "")) == book_id:
			out.append(rec)
	return out


func _find_recipe(item_a: String, item_b: String) -> Dictionary:
	if item_a.is_empty() or item_b.is_empty():
		return {}
	for rec in DataRegistry.get_recipes():
		if not (rec is Dictionary):
			continue
		var ra: String = String(rec.get("item_a", ""))
		var rb: String = String(rec.get("item_b", ""))
		if (ra == item_a and rb == item_b) or (ra == item_b and rb == item_a):
			return rec
	return {}
