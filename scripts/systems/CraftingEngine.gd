extends Node
## WAVE 0 INTERFACE STUB — @craft-save implements full logic in Wave 1.
## Exact public method signatures locked by docs/CONTRACTS.md Section 5.5.


func preview_combination(_item_a: String, _item_b: String, _use_scroll: bool = false, _use_book: bool = false) -> Dictionary:
	return {
		"known": false,
		"recipe_id": "",
		"result_id": "",
		"result_count": 0,
		"base_rate": 0.0,
		"final_rate": 0.0,
		"label": "Unknown"
	}


func attempt_craft(_item_a: String, _item_b: String, _use_scroll: bool = false, _use_book: bool = false, _rng: RandomNumberGenerator = null) -> Dictionary:
	return {
		"valid": false,
		"success": false,
		"result_id": "",
		"result_count": 0,
		"final_rate": 0.0,
		"reason": "stub"
	}


func get_book_recipes(book_id: String = "combo_book_1") -> Array:
	var out: Array = []
	for rec in DataRegistry.get_recipes():
		if String(rec.get("book_id", "")) == book_id:
			out.append(rec)
	return out
