extends Node
## Central read-only JSON configuration & pixel texture loader.
## Locked in Wave 0 & Wave 2 — see docs/CONTRACTS.md Sections 5.2 & 7.

const RESOURCE_NODE_DEFS: Dictionary = {
	"tree": {
		"id": "tree",
		"name": "草原树木",
		"required_tool": "axe",
		"max_hp": 18,
		"sprite": "res://assets/sprites/res_tree.png",
		"sfx": "sfx_chop",
		"drops": [{"item_id": "wood", "chance": 1.0, "min": 1, "max": 2}]
	},
	"poison_tree": {
		"id": "poison_tree",
		"name": "毒界枯木",
		"required_tool": "axe",
		"max_hp": 24,
		"sprite": "res://assets/sprites/res_poison_tree.png",
		"sfx": "sfx_chop",
		"drops": [{"item_id": "wood", "chance": 1.0, "min": 2, "max": 3}]
	},
	"rock": {
		"id": "rock",
		"name": "岩石",
		"required_tool": "pickaxe",
		"max_hp": 20,
		"sprite": "res://assets/sprites/res_rock.png",
		"sfx": "sfx_mine",
		"drops": [{"item_id": "stone", "chance": 1.0, "min": 1, "max": 2}]
	},
	"copper_rock": {
		"id": "copper_rock",
		"name": "铜矿脉",
		"required_tool": "pickaxe",
		"max_hp": 24,
		"sprite": "res://assets/sprites/res_copper_rock.png",
		"sfx": "sfx_mine",
		"drops": [
			{"item_id": "copper_ore", "chance": 1.0, "min": 1, "max": 2},
			{"item_id": "stone", "chance": 0.5, "min": 1, "max": 1}
		]
	},
	"coal_rock": {
		"id": "coal_rock",
		"name": "煤矿脉",
		"required_tool": "pickaxe",
		"max_hp": 24,
		"sprite": "res://assets/sprites/res_coal_rock.png",
		"sfx": "sfx_mine",
		"drops": [
			{"item_id": "coal", "chance": 1.0, "min": 1, "max": 2},
			{"item_id": "stone", "chance": 0.5, "min": 1, "max": 1}
		]
	},
	"iron_rock": {
		"id": "iron_rock",
		"name": "铁矿脉",
		"required_tool": "pickaxe",
		"max_hp": 32,
		"sprite": "res://assets/sprites/res_iron_rock.png",
		"sfx": "sfx_mine",
		"drops": [
			{"item_id": "iron_ore", "chance": 1.0, "min": 1, "max": 2},
			{"item_id": "stone", "chance": 0.5, "min": 1, "max": 1}
		]
	},
	"herb": {
		"id": "herb",
		"name": "野生草药",
		"required_tool": "any",
		"max_hp": 6,
		"sprite": "res://assets/sprites/res_herb.png",
		"sfx": "sfx_chop",
		"drops": [{"item_id": "herb", "chance": 1.0, "min": 1, "max": 2}]
	},
	"pot": {
		"id": "pot",
		"name": "古老陶罐",
		"required_tool": "any",
		"max_hp": 6,
		"sprite": "res://assets/sprites/prop_pot.png",
		"sfx": "sfx_mine",
		"drops": [
			{"item_id": "bone", "chance": 0.45, "min": 1, "max": 1},
			{"item_id": "coal", "chance": 0.40, "min": 1, "max": 2},
			{"item_id": "jelly", "chance": 0.35, "min": 1, "max": 1},
			{"item_id": "silver_key", "chance": 0.14, "min": 1, "max": 1},
			{"item_id": "gradius", "chance": 0.08, "min": 1, "max": 1},
			{"item_id": "copper_band", "chance": 0.06, "min": 1, "max": 1}
		]
	}
}

var _items: Dictionary = {}
var _recipes: Array = []
var _monsters: Dictionary = {}
var _quests: Dictionary = {}
var _shop: Dictionary = {}
var _smelting: Array = []
var _pets: Dictionary = {}
var _heroes: Dictionary = {}
var _hero_order: Array[String] = []
var _evolutions: Dictionary = {}
var _texture_cache: Dictionary = {}


func _enter_tree() -> void:
	reload_all()


func reload_all() -> void:
	_items = _load_json_dict("res://data/items.json")
	_recipes = _load_json_array("res://data/recipes.json")
	_monsters = _load_json_dict("res://data/monsters.json")
	var quest_bundle: Dictionary = _load_json_dict("res://data/quests.json")
	_quests = quest_bundle.get("quests", {})
	_shop = quest_bundle.get("shop", {})
	_smelting = _load_json_array("res://data/smelting.json")
	_pets = _load_json_dict("res://data/pets.json")
	_heroes = _load_json_dict("res://data/heroes.json") if FileAccess.file_exists("res://data/heroes.json") else {}
	_evolutions = _load_json_dict("res://data/evolutions.json") if FileAccess.file_exists("res://data/evolutions.json") else {}
	_hero_order.clear()
	for k in _heroes.keys():
		_hero_order.append(String(k))
	_hero_order.sort_custom(func(a: String, b: String) -> bool:
		return int(_heroes.get(a, {}).get("order", 99)) < int(_heroes.get(b, {}).get("order", 99))
	)


func get_item(item_id: String) -> Dictionary:
	return _items.get(item_id, {})


func get_all_items() -> Dictionary:
	return _items


func get_recipes() -> Array:
	return _recipes


func get_monster(monster_id: String) -> Dictionary:
	return _monsters.get(monster_id, {})


func get_all_monsters() -> Dictionary:
	return _monsters


func get_quest(quest_id: String) -> Dictionary:
	return _quests.get(quest_id, {})


func get_all_quests() -> Dictionary:
	return _quests


func get_shop_config() -> Dictionary:
	return _shop


func get_smelting_recipes() -> Array:
	return _smelting


func get_smelting_recipe(smelt_id: String) -> Dictionary:
	for rec in _smelting:
		if String(rec.get("id", "")) == smelt_id:
			return rec
	return {}


func get_pet(pet_id: String) -> Dictionary:
	return _pets.get(pet_id, {})


func get_all_pets() -> Dictionary:
	return _pets


func get_pet_by_egg(egg_item_id: String) -> Dictionary:
	for pet in _pets.values():
		if String(pet.get("egg_item_id", "")) == egg_item_id:
			return pet
	return {}


func get_hero(hero_id: String) -> Dictionary:
	return _heroes.get(hero_id, {})


func get_all_heroes() -> Dictionary:
	return _heroes


func get_hero_list_ordered() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for hid in _hero_order:
		var def: Variant = _heroes.get(hid, {})
		if def is Dictionary and not (def as Dictionary).is_empty():
			out.append(def)
	return out


func get_evolution_chains() -> Array:
	var chains: Variant = _evolutions.get("chains", [])
	return chains if chains is Array else []


func get_transitional_showcase() -> Array:
	var lst: Variant = _evolutions.get("transitional_showcase", [])
	return lst if lst is Array else []


func get_evolution_chain_for_item(item_id: String) -> Dictionary:
	for ch in get_evolution_chains():
		if not (ch is Dictionary):
			continue
		for st in ch.get("stages", []):
			if st is Dictionary and String(st.get("item_id", "")) == item_id:
				return ch
	return {}


func get_resource_node_def(resource_type: String) -> Dictionary:
	return RESOURCE_NODE_DEFS.get(resource_type, {})


func get_item_icon_path(item_id: String) -> String:
	var item_def: Dictionary = get_item(item_id)
	if item_def.has("icon"):
		return String(item_def["icon"])
	return "res://assets/sprites/icon_%s.png" % item_id


func load_texture(res_path: String) -> Texture2D:
	if res_path.is_empty():
		return null
	if _texture_cache.has(res_path):
		return _texture_cache[res_path]
	if ResourceLoader.exists(res_path):
		var tex := ResourceLoader.load(res_path) as Texture2D
		if tex != null:
			_texture_cache[res_path] = tex
			return tex
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			var dyn_tex := ImageTexture.create_from_image(img)
			_texture_cache[res_path] = dyn_tex
			return dyn_tex
	return null


func _load_json_dict(path: String) -> Dictionary:
	var parsed: Variant = _parse_json_file(path)
	if parsed is Dictionary:
		return parsed
	push_error("DataRegistry: expected Dictionary in %s" % path)
	return {}


func _load_json_array(path: String) -> Array:
	var parsed: Variant = _parse_json_file(path)
	if parsed is Array:
		return parsed
	push_error("DataRegistry: expected Array in %s" % path)
	return []


func _parse_json_file(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		push_error("DataRegistry: missing file %s" % path)
		return null
	var text: String = FileAccess.get_file_as_string(path)
	var json := JSON.new()
	var err: Error = json.parse(text)
	if err != OK:
		push_error("DataRegistry: JSON parse error in %s line %d: %s" % [path, json.get_error_line(), json.get_error_message()])
		return null
	return json.data
