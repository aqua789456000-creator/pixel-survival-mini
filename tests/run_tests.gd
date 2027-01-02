extends SceneTree
## Headless end-to-end verification suite for Pixel Survival Mini (Wave 1 + Wave 2, Godot 4.3).
## Run with:
##   godot --headless --path /home/antigravity/pixel-survival-mini -s res://tests/run_tests.gd

const TEST_SAVE_PATH: String = "user://test_verify_save.json"

var _passed: int = 0
var _failed: int = 0
var _failures: Array[String] = []

var _event_bus: Node = null
var _data_reg: Node = null
var _audio_mgr: Node = null
var _inv: Node = null
var _craft: Node = null
var _quest: Node = null
var _smelt: Node = null
var _pet: Node = null
var _hero: Node = null
var _save_mgr: Node = null


func _initialize() -> void:
	_run_suite.call_deferred()


func _run_suite() -> void:
	# Wait 2 frames so all Autoload singletons finish _enter_tree() and _ready().
	await process_frame
	await process_frame

	print("============================================================")
	print("Pixel Survival Mini — Headless Verification Suite (W1 + W2 + v2.0 PC)")
	print("============================================================")

	if not _bind_autoloads():
		_finish()
		return

	_test_data_registry()
	_test_inventory_manager()
	_test_crafting_engine()
	_test_quest_manager()
	_test_smelting_manager()
	_test_pet_manager()
	_test_save_manager()
	await _test_entity_scenes()
	await _test_world_scenes()
	await _test_main_scene_and_transitions()
	await _test_gameplay_and_ui_integration()
	await _test_wave2_mode_and_combat_behaviors()
	await _test_v1_authentic_features()
	await _test_v2_pc_overhaul_features()
	await _test_v21_gear_and_evolutions()

	_finish()


func _finish() -> void:
	if _save_mgr != null and _save_mgr.has_method("delete_save"):
		_save_mgr.delete_save(TEST_SAVE_PATH)

	print("------------------------------------------------------------")
	print("Summary: %d passed, %d failed" % [_passed, _failed])
	if _failed > 0:
		print("Failures:")
		for msg in _failures:
			print("  [FAIL] %s" % msg)
		print("RESULT: FAILED")
		quit(1)
	else:
		print("RESULT: ALL TESTS PASSED")
		quit(0)


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		_failures.append(msg)
		printerr("  [FAIL] %s" % msg)


func _assert_eq(actual: Variant, expected: Variant, msg: String) -> void:
	if actual == expected:
		_passed += 1
	else:
		_failed += 1
		var detail := "%s (expected=%s, actual=%s)" % [msg, str(expected), str(actual)]
		_failures.append(detail)
		printerr("  [FAIL] %s" % detail)


func _assert_approx(actual: float, expected: float, eps: float, msg: String) -> void:
	if absf(actual - expected) <= eps:
		_passed += 1
	else:
		_failed += 1
		var detail := "%s (expected=%.4f, actual=%.4f)" % [msg, expected, actual]
		_failures.append(detail)
		printerr("  [FAIL] %s" % detail)


func _wait_frames(n: int = 2) -> void:
	for i in range(n):
		await process_frame
		await physics_frame


func _find_seed_for_roll(min_val: float, max_val: float) -> int:
	var rng := RandomNumberGenerator.new()
	for s in range(1, 50000):
		rng.seed = s
		var v: float = rng.randf()
		if v >= min_val and v < max_val:
			return s
	return 1


func _reset_all_managers() -> void:
	_inv.reset_to_starter()
	_quest.reset_quests()
	_smelt.reset_smelting()
	_pet.reset_pets()
	_hero.reset_heroes()
	_save_mgr.player_hp = 5
	_save_mgr.current_map = "pixel_town"


func _bind_autoloads() -> bool:
	print("\n[0] Binding Autoload Singletons (10 total)...")
	_event_bus = root.get_node_or_null("EventBus")
	_data_reg = root.get_node_or_null("DataRegistry")
	_audio_mgr = root.get_node_or_null("AudioManager")
	_inv = root.get_node_or_null("InventoryManager")
	_craft = root.get_node_or_null("CraftingEngine")
	_quest = root.get_node_or_null("QuestManager")
	_smelt = root.get_node_or_null("SmeltingManager")
	_pet = root.get_node_or_null("PetManager")
	_hero = root.get_node_or_null("HeroManager")
	_save_mgr = root.get_node_or_null("SaveManager")

	_assert(_event_bus != null, "Autoload EventBus present")
	_assert(_data_reg != null, "Autoload DataRegistry present")
	_assert(_audio_mgr != null, "Autoload AudioManager present")
	_assert(_inv != null, "Autoload InventoryManager present")
	_assert(_craft != null, "Autoload CraftingEngine present")
	_assert(_quest != null, "Autoload QuestManager present")
	_assert(_smelt != null, "Autoload SmeltingManager present")
	_assert(_pet != null, "Autoload PetManager present")
	_assert(_hero != null, "Autoload HeroManager present")
	_assert(_save_mgr != null, "Autoload SaveManager present")

	return (
		_event_bus != null
		and _data_reg != null
		and _audio_mgr != null
		and _inv != null
		and _craft != null
		and _quest != null
		and _smelt != null
		and _pet != null
		and _hero != null
		and _save_mgr != null
	)


func _test_data_registry() -> void:
	print("\n[1] DataRegistry Sanity Check (Wave 1 + Wave 2 + v1.0 + v2.0 + v2.1 Gear/Evo tables)...")
	_assert_eq(_data_reg.get_all_items().size(), 71, "DataRegistry loads 71 items")
	_assert_eq(_data_reg.get_recipes().size(), 49, "DataRegistry loads 49 recipes")
	_assert_eq(_data_reg.get_all_quests().size(), 3, "DataRegistry loads 3 quests")
	_assert_eq(_data_reg.get_all_monsters().size(), 9, "DataRegistry loads 9 monsters")
	_assert_eq(_data_reg.get_smelting_recipes().size(), 3, "DataRegistry loads 3 smelting recipes")
	_assert_eq(_data_reg.get_all_pets().size(), 2, "DataRegistry loads 2 pets")
	_assert_eq(_data_reg.get_all_heroes().size(), 8, "DataRegistry loads 8 playable heroes")
	_assert_eq(_data_reg.get_evolution_chains().size(), 8, "DataRegistry loads 8 endgame evolution chains")
	_assert(_data_reg.get_monster("venom_king_boss").get("is_boss", false) == true, "venom_king_boss is boss")
	_assert(_data_reg.get_monster("arena_demon_boss").get("is_boss", false) == true, "arena_demon_boss is boss")
	_assert(_data_reg.get_monster("rexy_boss").get("is_boss", false) == true, "rexy_boss is boss")
	_assert_eq(String(_data_reg.get_pet_by_egg("slime_egg").get("id", "")), "pet_green_slime", "slime_egg -> pet_green_slime")
	_assert_eq(String(_data_reg.get_pet_by_egg("venom_egg").get("id", "")), "pet_venom_imp", "venom_egg -> pet_venom_imp")
	_assert_eq(String(_data_reg.get_resource_node_def("coal_rock").get("required_tool", "")), "pickaxe", "coal_rock requires pickaxe")
	_assert_eq(String(_data_reg.get_resource_node_def("copper_rock").get("required_tool", "")), "pickaxe", "copper_rock requires pickaxe")
	_assert_eq(String(_data_reg.get_resource_node_def("pot").get("required_tool", "")), "any", "pot breakable by any tool/weapon")


func _test_inventory_manager() -> void:
	print("\n[2] InventoryManager Unit Tests...")
	_inv.reset_to_starter()

	# Starter loadout
	_assert_eq(_inv.get_slot(0).get("item_id", ""), "wood_axe", "Starter slot 0 is wood_axe")
	_assert_eq(int(_inv.get_slot(0).get("count", 0)), 1, "Starter slot 0 count == 1")
	_assert_eq(_inv.get_slot(1).get("item_id", ""), "wood_pickaxe", "Starter slot 1 is wood_pickaxe")
	_assert_eq(int(_inv.get_slot(1).get("count", 0)), 1, "Starter slot 1 count == 1")
	_assert_eq(_inv.get_slot(2).get("item_id", ""), "hp_potion", "Starter slot 2 is hp_potion")
	_assert_eq(int(_inv.get_slot(2).get("count", 0)), 2, "Starter slot 2 count == 2")
	_assert_eq(_inv.coins, 20, "Starter coins == 20")
	_assert_eq(_inv.get_active_item_id(), "wood_axe", "Default active hotbar item is wood_axe")
	_assert_eq(_inv.get_total_defense(), 0, "Default defense == 0")

	var inv_sig_count: Array[int] = [0]
	var hotbar_sig_val: Array[int] = [-1]
	var on_inv := func() -> void: inv_sig_count[0] += 1
	var on_hotbar := func(idx: int) -> void: hotbar_sig_val[0] = idx
	_event_bus.inventory_changed.connect(on_inv)
	_event_bus.hotbar_selection_changed.connect(on_hotbar)

	_inv.set_active_hotbar(2)
	_assert_eq(_inv.active_hotbar_index, 2, "set_active_hotbar(2) updates active_hotbar_index")
	_assert_eq(hotbar_sig_val[0], 2, "set_active_hotbar emits EventBus.hotbar_selection_changed(2)")
	_assert_eq(_inv.get_active_item_id(), "hp_potion", "Active item at hotbar 2 is hp_potion")
	_inv.set_active_hotbar(99)
	_assert_eq(_inv.active_hotbar_index, 4, "set_active_hotbar clamps upper bound to 4")
	_inv.set_active_hotbar(-5)
	_assert_eq(_inv.active_hotbar_index, 0, "set_active_hotbar clamps lower bound to 0")

	# Material stacking up to 99
	var left1: int = _inv.add_item("wood", 60)
	_assert_eq(left1, 0, "add_item(wood, 60) fits with 0 leftover")
	_assert_eq(_inv.count_item("wood"), 60, "count_item(wood) == 60")
	_assert(inv_sig_count[0] > 0, "add_item emits EventBus.inventory_changed")

	var left2: int = _inv.add_item("wood", 60)
	_assert_eq(left2, 0, "add_item(wood, 60) second batch fits with 0 leftover")
	_assert_eq(_inv.count_item("wood"), 120, "count_item(wood) == 120 across stacks")

	var wood_stacks: Array[int] = []
	for i in range(29):
		var s: Dictionary = _inv.get_slot(i)
		if String(s.get("item_id", "")) == "wood":
			wood_stacks.append(int(s.get("count", 0)))
	wood_stacks.sort()
	_assert_eq(wood_stacks, [21, 99], "Material wood splits cleanly into 99 + 21 stacks")

	# Non-stackable weapon (stack_max = 1)
	var left_sw: int = _inv.add_item("wood_sword", 2)
	_assert_eq(left_sw, 0, "add_item(wood_sword, 2) fits in 2 slots")
	_assert_eq(_inv.count_item("wood_sword"), 2, "count_item(wood_sword) == 2")
	var sword_stacks: Array[int] = []
	for i in range(29):
		var s: Dictionary = _inv.get_slot(i)
		if String(s.get("item_id", "")) == "wood_sword":
			sword_stacks.append(int(s.get("count", 0)))
	_assert_eq(sword_stacks, [1, 1], "Weapon wood_sword does NOT stack")

	# Remove item validation
	_assert(_inv.has_item("wood", 120), "has_item(wood, 120) is true")
	_assert(not _inv.has_item("wood", 121), "has_item(wood, 121) is false")
	_assert(not _inv.remove_item("wood", 121), "remove_item(wood, 121) returns false when insufficient")
	_assert_eq(_inv.count_item("wood"), 120, "Failed remove_item does not deduct items")
	_assert(_inv.remove_item("wood", 100), "remove_item(wood, 100) returns true")
	_assert_eq(_inv.count_item("wood"), 20, "count_item(wood) == 20 after removing 100")

	# Armor equip / swap (wood_shield +3 -> iron_shield +7) / unequip
	_inv.reset_to_starter()
	_assert_eq(_inv.add_item("wood_shield", 1), 0, "Added wood_shield")
	_assert_eq(_inv.add_item("iron_shield", 1), 0, "Added iron_shield")
	var shield_slot: int = -1
	var iron_shield_slot: int = -1
	for i in range(29):
		var iid: String = String(_inv.get_slot(i).get("item_id", ""))
		if iid == "wood_shield":
			shield_slot = i
		elif iid == "iron_shield":
			iron_shield_slot = i
	_assert(shield_slot >= 0 and iron_shield_slot >= 0, "Located wood_shield & iron_shield slots")
	_assert(not _inv.equip_armor_from_slot(0), "Cannot equip non-armor wood_axe")
	_assert(_inv.equip_armor_from_slot(shield_slot), "equip_armor_from_slot succeeds for wood_shield")
	_assert_eq(_inv.get_armor_item_id(), "wood_shield", "get_armor_item_id() == wood_shield")
	_assert_eq(_inv.get_total_defense(), 1, "get_total_defense() == 1 with wood_shield")
	_assert(_inv.equip_armor_from_slot(iron_shield_slot), "Swapping to iron_shield succeeds")
	_assert_eq(_inv.get_armor_item_id(), "iron_shield", "get_armor_item_id() == iron_shield")
	_assert_eq(_inv.get_total_defense(), 5, "get_total_defense() == 5 with iron_shield")
	_assert(_inv.has_item("wood_shield", 1), "Previous wood_shield returned to bag on swap")
	_assert(_inv.unequip_armor(), "unequip_armor() returns true")
	_assert_eq(_inv.get_armor_item_id(), "", "Armor slot empty after unequip")
	_assert_eq(_inv.get_total_defense(), 0, "get_total_defense() == 0 after unequip")
	_assert(_inv.has_item("iron_shield", 1), "iron_shield returned to bag after unequip")

	# Shop buy_item / sell_item (Wave 1 + Wave 2 stock)
	_inv.reset_to_starter()
	_assert(not _inv.buy_item("hp_potion", 1), "buy_item fails when coins (20) < price (25)")
	_inv.add_coins(200)
	_assert_eq(_inv.coins, 220, "add_coins(200) -> coins == 220")
	_assert(_inv.buy_item("hp_potion", 2), "buy_item(hp_potion, 2) succeeds at 25 each")
	_assert_eq(_inv.coins, 170, "coins == 170 after buying 2 hp_potion")
	_assert(_inv.buy_item("slime_egg", 1), "buy_item(slime_egg, 1) succeeds at 120")
	_assert_eq(_inv.coins, 50, "coins == 50 after buying slime_egg")
	_assert(_inv.buy_item("coal", 2), "buy_item(coal, 2) succeeds at 15 each")
	_assert_eq(_inv.coins, 20, "coins == 20 after buying 2 coal")
	_assert(not _inv.buy_item("boss_core", 1), "Cannot buy unbuyable item (buy_price == 0)")
	_assert(_inv.sell_item("coal", 1), "sell_item(coal, 1) succeeds at 5")
	_assert_eq(_inv.coins, 25, "coins == 25 after selling 1 coal")
	_assert_eq(_inv.count_item("coal"), 1, "coal count == 1 after selling 1")
	_assert(not _inv.sell_item("coal", 2), "sell_item fails when quantity insufficient")

	_event_bus.inventory_changed.disconnect(on_inv)
	_event_bus.hotbar_selection_changed.disconnect(on_hotbar)


func _test_crafting_engine() -> void:
	print("\n[3] CraftingEngine Unit Tests (Wave 1 + Wave 2 recipes)...")
	_inv.reset_to_starter()

	# 1) Unknown recipe preview & attempt does not deduct materials
	_inv.add_item("wood", 1)
	_inv.add_item("herb", 1)
	var unk_prev: Dictionary = _craft.preview_combination("wood", "herb")
	_assert_eq(unk_prev.get("known", true), false, "Unknown combo wood+herb returns known == false")
	_assert_eq(String(unk_prev.get("label", "")), "Unknown", "Unknown combo label == 'Unknown'")
	_assert_approx(float(unk_prev.get("final_rate", -1.0)), 0.0, 0.0001, "Unknown combo final_rate == 0.0")

	var unk_res: Dictionary = _craft.attempt_craft("wood", "herb")
	_assert_eq(unk_res.get("valid", true), false, "attempt_craft unknown returns valid == false")
	_assert_eq(_inv.count_item("wood"), 1, "Unknown craft does not deduct wood")
	_assert_eq(_inv.count_item("herb"), 1, "Unknown craft does not deduct herb")

	# 2) Order independence check
	var prev_ws: Dictionary = _craft.preview_combination("wood", "stone")
	var prev_sw: Dictionary = _craft.preview_combination("stone", "wood")
	_assert_eq(prev_ws.get("known", false), true, "wood+stone known == true")
	_assert_eq(prev_sw.get("known", false), true, "stone+wood known == true (order independent)")
	_assert_eq(String(prev_ws.get("result_id", "")), "wood_wall", "wood+stone -> wood_wall")
	_assert_eq(String(prev_sw.get("result_id", "")), "wood_wall", "stone+wood -> wood_wall")

	# 3) Same-ingredient recipe: wood + wood -> wood_sword requires >= 2 wood
	_inv.reset_to_starter()
	_inv.add_item("wood", 1)
	var same_fail: Dictionary = _craft.attempt_craft("wood", "wood")
	_assert_eq(same_fail.get("valid", true), false, "wood+wood rejected when only 1 wood owned")
	_assert_eq(_inv.count_item("wood"), 1, "Rejected wood+wood does not deduct wood")

	var low_seed: int = _find_seed_for_roll(0.0, 0.05)
	var high_seed: int = _find_seed_for_roll(0.96, 1.0)

	_inv.add_item("wood", 1)
	var rng_ok := RandomNumberGenerator.new()
	rng_ok.seed = low_seed
	var same_ok: Dictionary = _craft.attempt_craft("wood", "wood", false, false, rng_ok)
	_assert_eq(same_ok.get("valid", false), true, "wood+wood valid when 2 wood owned")
	_assert_eq(same_ok.get("success", false), true, "wood+wood succeeds with low roll")
	_assert_eq(_inv.count_item("wood"), 0, "wood+wood consumed 2 wood")
	_assert_eq(_inv.count_item("wood_sword"), 1, "wood+wood granted 1 wood_sword")

	# 4) Rate bonuses (+0.35 scroll, +0.50 book) & 1.0 clamp
	var prev_base: Dictionary = _craft.preview_combination("iron_ore", "venom_fang", false, false)
	var prev_scroll: Dictionary = _craft.preview_combination("iron_ore", "venom_fang", true, false)
	var prev_book: Dictionary = _craft.preview_combination("iron_ore", "venom_fang", false, true)
	var prev_both: Dictionary = _craft.preview_combination("iron_ore", "venom_fang", true, true)
	_assert_approx(float(prev_base.get("final_rate", 0.0)), 0.45, 0.0001, "venom_blade base rate == 0.45")
	_assert_approx(float(prev_scroll.get("final_rate", 0.0)), 0.80, 0.0001, "venom_blade + scroll == 0.80")
	_assert_approx(float(prev_book.get("final_rate", 0.0)), 0.95, 0.0001, "venom_blade + book == 0.95")
	_assert_approx(float(prev_both.get("final_rate", 0.0)), 1.0, 0.0001, "venom_blade + scroll + book clamps to 1.0")

	# 5) use_scroll consumed vs use_book never consumed + forced fail branch
	_inv.reset_to_starter()
	_inv.add_item("iron_ore", 1)
	_inv.add_item("venom_fang", 1)
	_inv.add_item("combo_scroll", 1)
	var rng_s := RandomNumberGenerator.new()
	rng_s.seed = low_seed
	var r_scroll: Dictionary = _craft.attempt_craft("iron_ore", "venom_fang", true, false, rng_s)
	_assert_eq(r_scroll.get("success", false), true, "Scroll craft succeeds on low roll")
	_assert_eq(_inv.count_item("combo_scroll"), 0, "combo_scroll consumed")

	_inv.reset_to_starter()
	_inv.add_item("iron_ore", 1)
	_inv.add_item("venom_fang", 1)
	_inv.add_item("combo_book_1", 1)
	var rng_b := RandomNumberGenerator.new()
	rng_b.seed = low_seed
	var r_book: Dictionary = _craft.attempt_craft("iron_ore", "venom_fang", false, true, rng_b)
	_assert_eq(r_book.get("success", false), true, "Book craft succeeds on low roll")
	_assert_eq(_inv.count_item("combo_book_1"), 1, "combo_book_1 NEVER consumed")

	_inv.reset_to_starter()
	_inv.add_item("iron_ore", 1)
	_inv.add_item("venom_fang", 1)
	var rng_fail := RandomNumberGenerator.new()
	rng_fail.seed = high_seed
	var fail_res: Dictionary = _craft.attempt_craft("iron_ore", "venom_fang", false, false, rng_fail)
	_assert_eq(fail_res.get("valid", false), true, "Failed craft still valid == true")
	_assert_eq(fail_res.get("success", true), false, "High roll fails 0.45 recipe")
	_assert_eq(_inv.count_item("venom_blade"), 0, "Failed craft yields no item")

	# 6) Wave 2 recipes: pretzel chain, spike_trap x2, arrow_turret, flame_greatsword
	_assert_eq(String(_craft.preview_combination("beetle_shell", "herb").get("result_id", "")), "honey_bug", "beetle_shell + herb -> honey_bug")
	_assert_eq(String(_craft.preview_combination("honey_bug", "herb").get("result_id", "")), "pretzel", "honey_bug + herb -> pretzel")
	_assert_eq(String(_craft.preview_combination("wood_wall", "iron_bar").get("result_id", "")), "arrow_turret", "wood_wall + iron_bar -> arrow_turret")
	_assert_eq(String(_craft.preview_combination("dark_bar", "boss_core").get("result_id", "")), "flame_greatsword", "dark_bar + boss_core -> flame_greatsword")
	_assert_eq(String(_craft.preview_combination("iron_bar", "fire_gem").get("result_id", "")), "flame_greatsword", "iron_bar + fire_gem -> flame_greatsword")

	_inv.reset_to_starter()
	_inv.add_item("wood_wall", 1)
	_inv.add_item("stone", 1)
	var rng_trap := RandomNumberGenerator.new()
	rng_trap.seed = low_seed
	var trap_res: Dictionary = _craft.attempt_craft("wood_wall", "stone", false, false, rng_trap)
	_assert_eq(trap_res.get("success", false), true, "wood_wall + stone crafts spike_trap")
	_assert_eq(_inv.count_item("spike_trap"), 2, "spike_trap recipe yields result_count == 2")

	_assert_eq(_craft.get_book_recipes("combo_book_1").size(), 49, "get_book_recipes(combo_book_1) returns all 49 recipes")


func _test_quest_manager() -> void:
	print("\n[4] QuestManager Unit Tests (3 quests including quest_pretzel)...")
	_reset_all_managers()

	_assert_eq(String(_quest.get_quest_for_npc("npc_guide").get("id", "")), "quest_wood_wall", "npc_guide -> quest_wood_wall")
	_assert_eq(String(_quest.get_quest_for_npc("npc_miffie").get("id", "")), "quest_slime_jelly", "npc_miffie -> quest_slime_jelly")
	_assert_eq(String(_quest.get_quest_for_npc("npc_gatekeeper").get("id", "")), "quest_pretzel", "npc_gatekeeper -> quest_pretzel")

	# Quest 1: quest_wood_wall
	_assert(_quest.accept_quest("quest_wood_wall"), "accept quest_wood_wall")
	_inv.add_item("wood_wall", 1)
	_assert_eq(_quest.try_complete_quest("quest_wood_wall").get("success", false), true, "complete quest_wood_wall")
	_assert_eq(_inv.coins, 70, "quest_wood_wall coins 20 -> 70")
	_assert_eq(_inv.count_item("hp_potion"), 4, "quest_wood_wall hp_potion 2 -> 4")

	# Quest 2: quest_slime_jelly
	_assert(_quest.accept_quest("quest_slime_jelly"), "accept quest_slime_jelly")
	_inv.add_item("jelly", 12)
	_assert_eq(_quest.try_complete_quest("quest_slime_jelly").get("success", false), true, "complete quest_slime_jelly")
	_assert_eq(_inv.count_item("jelly"), 2, "quest_slime_jelly deducted 10 jelly")
	_assert_eq(_inv.coins, 170, "quest_slime_jelly coins 70 -> 170")
	_assert_eq(_inv.count_item("combo_book_1"), 1, "quest_slime_jelly rewarded combo_book_1")

	# Quest 3: quest_pretzel (pretzel x1 -> 80 coins + coal x5 + iron_ore x2)
	_assert(_quest.accept_quest("quest_pretzel"), "accept quest_pretzel")
	_assert(not _quest.can_complete_quest("quest_pretzel"), "cannot complete quest_pretzel without pretzel")
	_inv.add_item("pretzel", 1)
	_assert(_quest.can_complete_quest("quest_pretzel"), "can_complete_quest(quest_pretzel) true with pretzel x1")
	_assert_eq(_quest.try_complete_quest("quest_pretzel").get("success", false), true, "complete quest_pretzel")
	_assert_eq(_quest.get_quest_state("quest_pretzel"), "completed", "quest_pretzel state == completed")
	_assert_eq(_inv.count_item("pretzel"), 0, "quest_pretzel deducted 1 pretzel")
	_assert_eq(_inv.coins, 250, "quest_pretzel coins 170 -> 250 (+80)")
	_assert_eq(_inv.count_item("coal"), 5, "quest_pretzel rewarded coal x5")
	_assert_eq(_inv.count_item("iron_ore"), 2, "quest_pretzel rewarded iron_ore x2")


func _test_smelting_manager() -> void:
	print("\n[5] SmeltingManager Unit Tests (furnace unlock, timer, full-bag guard)...")
	_reset_all_managers()

	var smelt_sigs: Array[int] = [0]
	var on_smelt := func() -> void: smelt_sigs[0] += 1
	_event_bus.smelting_changed.connect(on_smelt)

	# Only slot 0 unlocked before quest_pretzel
	_assert_eq(_smelt.get_unlocked_furnace_count(), 1, "Initially only 1 furnace unlocked")
	_assert(_smelt.is_furnace_unlocked(0), "Furnace 0 unlocked")
	_assert(not _smelt.is_furnace_unlocked(1), "Furnace 1 locked before quest_pretzel")
	_assert(not _smelt.is_furnace_unlocked(2), "Furnace 2 locked before quest_pretzel")
	_assert(not _smelt.is_any_furnace_active(), "No furnace active initially")

	# Ingredients check & locked slot rejection
	_assert(not _smelt.can_start_smelt("smelt_iron_bar"), "Cannot smelt iron_bar without ore+coal")
	_inv.add_item("iron_ore", 1)
	_inv.add_item("coal", 1)
	_assert(_smelt.can_start_smelt("smelt_iron_bar"), "can_start_smelt(smelt_iron_bar) true with iron_ore+coal")
	_assert(not _smelt.start_smelt(1, "smelt_iron_bar"), "Cannot start smelt in locked slot 1")
	_assert_eq(_inv.count_item("iron_ore"), 1, "Failed locked start_smelt did not consume iron_ore")

	# Start smelting in slot 0
	_assert(_smelt.start_smelt(0, "smelt_iron_bar"), "start_smelt(0, smelt_iron_bar) succeeds")
	_assert_eq(_inv.count_item("iron_ore"), 0, "start_smelt consumed iron_ore")
	_assert_eq(_inv.count_item("coal"), 0, "start_smelt consumed coal")
	_assert(_smelt.is_any_furnace_active(), "is_any_furnace_active() true while smelting")
	var st0: Dictionary = _smelt.get_furnace_state(0)
	_assert_eq(String(st0.get("state", "")), "smelting", "Furnace 0 state == smelting")
	_assert_eq(String(st0.get("result_id", "")), "iron_bar", "Furnace 0 result_id == iron_bar")
	_assert_approx(float(st0.get("remaining_sec", 0.0)), 6.0, 0.05, "Furnace 0 remaining_sec == 6.0")
	_assert(not _smelt.collect_smelt(0), "Cannot collect furnace 0 while still smelting")

	# Deterministic time advance
	_smelt.advance_time(2.5)
	st0 = _smelt.get_furnace_state(0)
	_assert_eq(String(st0.get("state", "")), "smelting", "Still smelting after 2.5s")
	_assert_approx(float(st0.get("remaining_sec", 0.0)), 3.5, 0.05, "Remaining == 3.5s after 2.5s")

	_smelt.advance_time(4.0)
	st0 = _smelt.get_furnace_state(0)
	_assert_eq(String(st0.get("state", "")), "ready", "Furnace 0 transitions to ready at 0s")
	_assert(_smelt.is_any_furnace_active(), "is_any_furnace_active() remains true when ready")

	# Full-bag guard on collect_smelt: fill all 29 slots with wood_sword
	_inv.reset_to_starter()
	for _i in range(29):
		_inv.add_item("wood_sword", 1)
	_assert(not _smelt.collect_smelt(0), "collect_smelt returns false when inventory is completely full")
	_assert_eq(String(_smelt.get_furnace_state(0).get("state", "")), "ready", "Furnace 0 remains ready (bar not lost!)")

	# Collect after freeing space
	_inv.reset_to_starter()
	_assert(_smelt.collect_smelt(0), "collect_smelt(0) succeeds when bag has space")
	_assert_eq(_inv.count_item("iron_bar"), 1, "Collected iron_bar x1")
	_assert_eq(String(_smelt.get_furnace_state(0).get("state", "")), "idle", "Furnace 0 returns to idle after collect")
	_assert(not _smelt.is_any_furnace_active(), "is_any_furnace_active() false once collected")

	# Complete quest_pretzel to unlock furnaces 1 & 2, then smelt dark_bar (iron_bar + 2 coal + venom_fang -> 9s)
	_inv.add_item("pretzel", 1)
	_quest.accept_quest("quest_pretzel")
	_quest.try_complete_quest("quest_pretzel")
	_assert_eq(_smelt.get_unlocked_furnace_count(), 3, "All 3 furnaces unlocked after quest_pretzel completed")
	_assert(_smelt.is_furnace_unlocked(1) and _smelt.is_furnace_unlocked(2), "Furnaces 1 & 2 unlocked")

	_inv.add_item("venom_fang", 1)  # Already have iron_bar x1 + coal x5 from quest reward
	_assert(_smelt.can_start_smelt("smelt_dark_bar"), "can_start_smelt(smelt_dark_bar) true with iron_bar + 2 coal + venom_fang")
	_assert(_smelt.start_smelt(2, "smelt_dark_bar"), "start_smelt(2, smelt_dark_bar) succeeds in unlocked slot 2")
	_assert_eq(_inv.count_item("coal"), 3, "smelt_dark_bar consumed 2 coal (5 -> 3)")
	_assert_eq(_inv.count_item("venom_fang"), 0, "smelt_dark_bar consumed 1 venom_fang")
	_smelt.advance_time(9.5)
	_assert(_smelt.collect_smelt(2), "collect_smelt(2) collects dark_bar")
	_assert_eq(_inv.count_item("dark_bar"), 1, "Collected dark_bar x1")
	_assert(smelt_sigs[0] >= 4, "EventBus.smelting_changed emitted across smelting lifecycle")

	_event_bus.smelting_changed.disconnect(on_smelt)


func _test_pet_manager() -> void:
	print("\n[6] PetManager Unit Tests (egg incubation, hatch, equip/unequip)...")
	_reset_all_managers()

	var hatched_list: Array[String] = []
	var active_changes: Array[String] = []
	var on_hatched := func(pid: String) -> void: hatched_list.append(pid)
	var on_pet_chg := func(pid: String) -> void: active_changes.append(pid)
	_event_bus.egg_hatched.connect(on_hatched)
	_event_bus.pet_changed.connect(on_pet_chg)

	_assert_eq(String(_pet.get_incubator_state().get("state", "")), "idle", "Incubator starts idle")
	_assert_eq(_pet.get_owned_pets().size(), 0, "Owned pets empty initially")
	_assert_eq(_pet.get_active_pet_id(), "", "Active pet empty initially")
	_assert(not _pet.start_incubation("slime_egg"), "Cannot incubate without slime_egg in inventory")
	_assert(not _pet.start_incubation("wood"), "Cannot incubate non-egg item")

	# Hatch slime_egg (8s -> pet_green_slime)
	_inv.add_item("slime_egg", 1)
	_assert(_pet.start_incubation("slime_egg"), "start_incubation(slime_egg) succeeds")
	_assert_eq(_inv.count_item("slime_egg"), 0, "start_incubation consumed 1 slime_egg")
	var ist: Dictionary = _pet.get_incubator_state()
	_assert_eq(String(ist.get("state", "")), "incubating", "Incubator state == incubating")
	_assert_eq(String(ist.get("pet_id", "")), "pet_green_slime", "Incubating pet_green_slime")
	_assert_approx(float(ist.get("remaining_sec", 0.0)), 8.0, 0.05, "Hatch duration == 8.0s")
	_assert_eq(_pet.collect_hatched_pet(), "", "Cannot collect pet before hatch finishes")

	_inv.add_item("venom_egg", 1)
	_assert(not _pet.start_incubation("venom_egg"), "Cannot start second egg while incubator busy")
	_assert_eq(_inv.count_item("venom_egg"), 1, "Rejected second egg not consumed")

	_pet.advance_time(4.0)
	_assert_eq(String(_pet.get_incubator_state().get("state", "")), "incubating", "Still incubating at 4.0s")
	_pet.advance_time(4.5)
	_assert_eq(String(_pet.get_incubator_state().get("state", "")), "ready", "Incubator ready at 0s")

	var first_pet: String = _pet.collect_hatched_pet()
	_assert_eq(first_pet, "pet_green_slime", "collect_hatched_pet returns pet_green_slime")
	_assert(_pet.has_pet("pet_green_slime"), "has_pet(pet_green_slime) is true")
	_assert_eq(_pet.get_active_pet_id(), "pet_green_slime", "First hatched pet auto-equips")
	_assert_eq(String(_pet.get_active_pet_def().get("id", "")), "pet_green_slime", "get_active_pet_def matches")
	_assert_eq(String(_pet.get_incubator_state().get("state", "")), "idle", "Incubator back to idle")
	_assert(hatched_list.has("pet_green_slime"), "EventBus.egg_hatched emitted for pet_green_slime")

	# Hatch venom_egg (12s -> pet_venom_imp)
	_assert(_pet.start_incubation("venom_egg"), "start_incubation(venom_egg) succeeds")
	_pet.advance_time(12.5)
	var second_pet: String = _pet.collect_hatched_pet()
	_assert_eq(second_pet, "pet_venom_imp", "collect_hatched_pet returns pet_venom_imp")
	_assert_eq(_pet.get_owned_pets().size(), 2, "Owned pets count == 2")
	_assert_eq(_pet.get_active_pet_id(), "pet_green_slime", "Existing active pet preserved when hatching 2nd pet")

	# Equip & unequip
	_assert(_pet.equip_pet("pet_venom_imp"), "equip_pet(pet_venom_imp) succeeds")
	_assert_eq(_pet.get_active_pet_id(), "pet_venom_imp", "Active pet switched to pet_venom_imp")
	_assert(not _pet.equip_pet("unknown_pet"), "equip_pet rejects unowned/invalid pet")
	_pet.unequip_pet()
	_assert_eq(_pet.get_active_pet_id(), "", "unequip_pet clears active_pet_id")
	_assert(active_changes.size() >= 3, "EventBus.pet_changed emitted on hatch/equip/unequip")

	_event_bus.egg_hatched.disconnect(on_hatched)
	_event_bus.pet_changed.disconnect(on_pet_chg)


func _test_save_manager() -> void:
	print("\n[7] SaveManager Round-Trip (v2 Smelting + Pets + v1 Backcompat)...")
	_save_mgr.delete_save(TEST_SAVE_PATH)
	_assert(not _save_mgr.has_save(TEST_SAVE_PATH), "Clean start: test save absent")

	_reset_all_managers()
	_inv.add_item("wood", 17)
	_inv.add_item("venom_blade", 1)
	_inv.add_item("iron_shield", 1)
	_inv.add_item("combo_book_1", 1)
	_inv.add_item("wood_wall", 1)
	_inv.add_item("pretzel", 1)
	_inv.add_item("iron_ore", 2)
	_inv.add_item("coal", 3)
	_inv.add_item("slime_egg", 1)
	_inv.add_item("venom_egg", 1)

	# Equip iron_shield (+7 DEF)
	var sh_idx: int = -1
	for i in range(29):
		if String(_inv.get_slot(i).get("item_id", "")) == "iron_shield":
			sh_idx = i
			break
	_assert(sh_idx >= 0 and _inv.equip_armor_from_slot(sh_idx), "Equipped iron_shield before save")

	# Quests: wood_wall + pretzel completed, slime_jelly active
	_quest.accept_quest("quest_wood_wall")
	_quest.try_complete_quest("quest_wood_wall")
	_quest.accept_quest("quest_pretzel")
	_quest.try_complete_quest("quest_pretzel")
	_quest.accept_quest("quest_slime_jelly")

	# Smelting: slot 0 smelting (mid-timer), slot 1 ready
	_assert(_smelt.start_smelt(0, "smelt_iron_bar"), "Started slot 0 smelt before save")
	_smelt.advance_time(6.5)  # slot 0 now ready
	_assert(_smelt.start_smelt(1, "smelt_iron_bar"), "Started slot 1 smelt before save")
	_smelt.advance_time(2.0)  # slot 1 has ~4.0s remaining

	# Pets: hatch slime_egg, then start incubating venom_egg
	_assert(_pet.start_incubation("slime_egg"), "Started slime_egg before save")
	_pet.advance_time(8.5)
	_assert_eq(_pet.collect_hatched_pet(), "pet_green_slime", "Hatched pet_green_slime before save")
	_assert(_pet.start_incubation("venom_egg"), "Started venom_egg incubation before save")
	_pet.advance_time(3.0)  # ~9.0s remaining

	_inv.coins = 345
	_inv.set_active_hotbar(2)
	_save_mgr.player_hp = 63
	_save_mgr.current_map = "survival"

	var exp_slots: Array[Dictionary] = []
	for i in range(29):
		exp_slots.append(_inv.get_slot(i).duplicate(true))
	var exp_s1_rem: float = float(_smelt.get_furnace_state(1).get("remaining_sec", 0.0))
	var exp_inc_rem: float = float(_pet.get_incubator_state().get("remaining_sec", 0.0))

	_assert(_save_mgr.save_game(TEST_SAVE_PATH), "save_game(TEST_SAVE_PATH) returns true")
	_assert(_save_mgr.has_save(TEST_SAVE_PATH), "has_save(TEST_SAVE_PATH) true")

	# Wipe everything
	_reset_all_managers()
	_assert_eq(_inv.coins, 20, "Memory wiped: coins == 20")
	_assert_eq(_inv.get_total_defense(), 0, "Memory wiped: defense == 0")
	_assert(not _smelt.is_any_furnace_active(), "Memory wiped: smelting idle")
	_assert_eq(_pet.get_owned_pets().size(), 0, "Memory wiped: pets empty")

	var loaded_sig: Array[bool] = [false]
	var on_loaded := func() -> void: loaded_sig[0] = true
	_event_bus.game_loaded.connect(on_loaded)
	_assert(_save_mgr.load_game(TEST_SAVE_PATH), "load_game(TEST_SAVE_PATH) returns true")
	_assert(loaded_sig[0], "EventBus.game_loaded emitted")
	_event_bus.game_loaded.disconnect(on_loaded)

	# Verify 100% v2 round-trip
	var slots_ok: bool = true
	for i in range(29):
		var got: Dictionary = _inv.get_slot(i)
		var exp: Dictionary = exp_slots[i]
		if exp.is_empty():
			if not got.is_empty():
				slots_ok = false
		elif String(got.get("item_id", "")) != String(exp.get("item_id", "")) or int(got.get("count", -1)) != int(exp.get("count", -2)):
			slots_ok = false
	_assert(slots_ok, "All 29 inventory slots match 100% after v2 save/load")
	_assert_eq(_inv.get_armor_item_id(), "iron_shield", "Armor iron_shield restored")
	_assert_eq(_inv.get_total_defense(), 5, "Defense == 5 restored")
	_assert_eq(_inv.coins, 345, "Coins == 345 restored")
	_assert_eq(_inv.active_hotbar_index, 2, "Hotbar index == 2 restored")
	_assert_eq(_quest.get_quest_state("quest_wood_wall"), "completed", "quest_wood_wall restored")
	_assert_eq(_quest.get_quest_state("quest_pretzel"), "completed", "quest_pretzel restored")
	_assert_eq(_quest.get_quest_state("quest_slime_jelly"), "active", "quest_slime_jelly restored")
	_assert_eq(_save_mgr.player_hp, 63, "player_hp == 63 restored")
	_assert_eq(_save_mgr.current_map, "survival", "current_map == survival restored")

	# Verify Smelting & Pet restoration
	_assert_eq(String(_smelt.get_furnace_state(0).get("state", "")), "ready", "Furnace 0 'ready' restored")
	_assert_eq(String(_smelt.get_furnace_state(1).get("state", "")), "smelting", "Furnace 1 'smelting' restored")
	_assert_approx(float(_smelt.get_furnace_state(1).get("remaining_sec", 0.0)), exp_s1_rem, 0.1, "Furnace 1 remaining_sec restored")
	_assert(_pet.has_pet("pet_green_slime"), "Owned pet_green_slime restored")
	_assert_eq(_pet.get_active_pet_id(), "pet_green_slime", "Active pet_green_slime restored")
	_assert_eq(String(_pet.get_incubator_state().get("state", "")), "incubating", "Incubator 'incubating' restored")
	_assert_eq(String(_pet.get_incubator_state().get("pet_id", "")), "pet_venom_imp", "Incubating pet_venom_imp restored")
	_assert_approx(float(_pet.get_incubator_state().get("remaining_sec", 0.0)), exp_inc_rem, 0.1, "Incubator remaining_sec restored")

	# Backward compatibility: load a legacy v1 save (no smelting/pets keys)
	var v1_payload := {
		"version": 1,
		"inventory": {"slots": [{"item_id": "wood_axe", "count": 1}], "armor_slot": {}, "coins": 88, "active_hotbar_index": 0},
		"quests": {"quest_wood_wall": "completed"},
		"player_hp": 77,
		"current_map": "grasslands"
	}
	var f := FileAccess.open(TEST_SAVE_PATH, FileAccess.WRITE)
	_assert(f != null, "Wrote legacy v1 save fixture")
	if f != null:
		f.store_string(JSON.stringify(v1_payload))
		f.close()
		_assert(_save_mgr.load_game(TEST_SAVE_PATH), "load_game handles v1 save cleanly")
		_assert_eq(_inv.coins, 88, "v1 save coins restored")
		_assert_eq(_save_mgr.player_hp, 77, "v1 save player_hp restored")
		_assert_eq(_save_mgr.current_map, "grasslands", "v1 save current_map restored")
		_assert(not _smelt.is_any_furnace_active(), "v1 save defaults smelting to idle")
		_assert_eq(_pet.get_owned_pets().size(), 0, "v1 save defaults owned_pets to empty")
		_assert_eq(_hero.get_active_hero_id(), "suit_man", "v1 save defaults active hero to suit_man")

	_save_mgr.delete_save(TEST_SAVE_PATH)
	_assert(not _save_mgr.has_save(TEST_SAVE_PATH), "Test save deleted cleanly")


func _load_packed_scene(path: String) -> PackedScene:
	_assert(ResourceLoader.exists(path), "Scene exists: %s" % path)
	if not ResourceLoader.exists(path):
		return null
	var res: Resource = ResourceLoader.load(path)
	var ps := res as PackedScene
	_assert(ps != null, "Scene loaded as PackedScene: %s" % path)
	return ps


func _test_entity_scenes() -> void:
	print("\n[8] Entity Scene Instantiation & Contract Tests (all 10 entity scenes)...")
	_reset_all_managers()

	# 1. Player.tscn (v2.0 authentic 5-HP starter)
	var ps_player := _load_packed_scene("res://scenes/entities/Player.tscn")
	if ps_player != null:
		var player: Node = ps_player.instantiate()
		root.add_child(player)
		await _wait_frames(2)
		_assert(player is CharacterBody2D, "Player root is CharacterBody2D")
		_assert(player.is_in_group("player"), "Player in group 'player'")
		_assert("current_hp" in player and "max_hp" in player, "Player exposes current_hp & max_hp")
		_assert_eq(int(player.get("max_hp")), 5, "Starter hero Suit Man has authentic 5 max_hp")
		_assert(player.has_method("heal") and player.has_method("take_damage") and player.has_method("set_spawn_position"), "Player exposes contract methods")
		player.set_spawn_position(Vector2(100, 100))
		var hp_before: int = int(player.get("current_hp"))
		player.take_damage(2, 1.0, 0.0, false, false)
		_assert_eq(int(player.get("current_hp")), hp_before - 2, "Player.take_damage(2) reduces 5-HP starter to 3")
		var hp_pre_heal: int = int(player.get("current_hp"))
		player.heal(2)
		_assert(int(player.get("current_hp")) > hp_pre_heal, "Player.heal increases current_hp")
		await _wait_frames(2)
		player.queue_free()
		await _wait_frames(2)

	# 2. ResourceNode.tscn (all 8 types including copper_rock & pot)
	var ps_res := _load_packed_scene("res://scenes/entities/ResourceNode.tscn")
	if ps_res != null:
		for rtype in ["tree", "poison_tree", "rock", "copper_rock", "coal_rock", "iron_rock", "herb", "pot"]:
			var rnode: Node = ps_res.instantiate()
			root.add_child(rnode)
			_assert(rnode.has_method("setup_resource"), "ResourceNode has setup_resource() for %s" % rtype)
			rnode.setup_resource(rtype)
			await _wait_frames(1)
			rnode.queue_free()
			await _wait_frames(1)

	# 3. LootDrop.tscn
	var ps_loot := _load_packed_scene("res://scenes/entities/LootDrop.tscn")
	if ps_loot != null:
		var loot: Node = ps_loot.instantiate()
		root.add_child(loot)
		_assert(loot.has_method("setup_loot"), "LootDrop has setup_loot()")
		loot.setup_loot("jelly", 2)
		await _wait_frames(2)
		loot.queue_free()
		await _wait_frames(2)

	# 4. PlacedWall.tscn
	var ps_wall := _load_packed_scene("res://scenes/entities/PlacedWall.tscn")
	if ps_wall != null:
		var wall: Node = ps_wall.instantiate()
		root.add_child(wall)
		await _wait_frames(2)
		_assert(wall is StaticBody2D, "PlacedWall root is StaticBody2D")
		if wall is CollisionObject2D:
			_assert((wall.collision_layer & 1) != 0, "PlacedWall is on Layer 1 (Terrain)")
		wall.queue_free()
		await _wait_frames(2)

	# 5. Monster.tscn
	var ps_mob := _load_packed_scene("res://scenes/entities/Monster.tscn")
	if ps_mob != null:
		for mob_id in ["green_slime", "grass_beetle", "venom_slime"]:
			var mob: Node = ps_mob.instantiate()
			root.add_child(mob)
			_assert(mob is CharacterBody2D, "Monster (%s) root is CharacterBody2D" % mob_id)
			_assert(mob.is_in_group("monsters"), "Monster (%s) in group 'monsters'" % mob_id)
			mob.setup_monster(mob_id)
			await _wait_frames(1)
			mob.take_hit(5, 1.0, 2, 1.0)
			await _wait_frames(1)
			mob.queue_free()
			await _wait_frames(1)

	# 6. BossVenomKing.tscn
	var ps_boss := _load_packed_scene("res://scenes/entities/BossVenomKing.tscn")
	if ps_boss != null:
		var boss: Node = ps_boss.instantiate()
		root.add_child(boss)
		_assert(boss is CharacterBody2D and boss.is_in_group("monsters") and boss.is_in_group("boss"), "BossVenomKing groups & type")
		boss.setup_monster("venom_king_boss")
		await _wait_frames(1)
		boss.take_hit(15, 1.0, 4, 2.0)
		await _wait_frames(2)
		boss.queue_free()
		await _wait_frames(2)

	# 7. PetCompanion.tscn (Wave 2)
	var ps_pet := _load_packed_scene("res://scenes/entities/PetCompanion.tscn")
	if ps_pet != null:
		var dummy_owner := Node2D.new()
		root.add_child(dummy_owner)
		for pet_id in ["pet_green_slime", "pet_venom_imp"]:
			var pet_node: Node = ps_pet.instantiate()
			root.add_child(pet_node)
			_assert(pet_node is Node2D, "PetCompanion (%s) is Node2D" % pet_id)
			_assert(pet_node.is_in_group("pets"), "PetCompanion (%s) in group 'pets'" % pet_id)
			_assert(pet_node.has_method("setup_pet"), "PetCompanion exposes setup_pet()")
			if pet_node.has_method("setup_pet"):
				pet_node.setup_pet(pet_id, dummy_owner)
			await _wait_frames(2)
			pet_node.queue_free()
			await _wait_frames(1)
		dummy_owner.queue_free()
		await _wait_frames(1)

	# 8. SpikeTrap.tscn (Wave 2)
	var ps_spike := _load_packed_scene("res://scenes/entities/SpikeTrap.tscn")
	if ps_spike != null:
		var spike: Node = ps_spike.instantiate()
		root.add_child(spike)
		await _wait_frames(2)
		_assert(spike is Area2D, "SpikeTrap is Area2D")
		_assert(spike.is_in_group("placed_traps"), "SpikeTrap in group 'placed_traps'")
		if spike is CollisionObject2D:
			_assert((spike.collision_mask & 4) != 0, "SpikeTrap detects Monster layer (mask includes 4)")
		spike.queue_free()
		await _wait_frames(2)

	# 9. ArrowTurret.tscn (Wave 2)
	var ps_turret := _load_packed_scene("res://scenes/entities/ArrowTurret.tscn")
	if ps_turret != null:
		var turret: Node = ps_turret.instantiate()
		root.add_child(turret)
		await _wait_frames(2)
		_assert(turret.is_in_group("placed_traps"), "ArrowTurret in group 'placed_traps'")
		_assert(turret.has_method("take_wall_damage"), "ArrowTurret supports take_wall_damage()")
		turret.queue_free()
		await _wait_frames(2)

	# 10. BossArenaDemon.tscn (Wave 2)
	var ps_demon := _load_packed_scene("res://scenes/entities/BossArenaDemon.tscn")
	if ps_demon != null:
		var demon_sigs: Array[int] = [0]
		var on_dhp := func(_n: String, _c: int, _m: int, _v: bool) -> void: demon_sigs[0] += 1
		_event_bus.boss_hp_changed.connect(on_dhp)

		var demon: Node = ps_demon.instantiate()
		root.add_child(demon)
		_assert(demon is CharacterBody2D, "BossArenaDemon is CharacterBody2D")
		_assert(demon.is_in_group("monsters") and demon.is_in_group("boss"), "BossArenaDemon in 'monsters' & 'boss'")
		_assert(demon.has_method("setup_monster") and demon.has_method("take_hit"), "BossArenaDemon exposes setup_monster & take_hit")
		demon.setup_monster("arena_demon_boss")
		await _wait_frames(2)
		demon.take_hit(20, 1.0, 6, 3.0)
		await _wait_frames(2)
		_assert(demon_sigs[0] > 0, "BossArenaDemon emits EventBus.boss_hp_changed")
		_event_bus.boss_hp_changed.disconnect(on_dhp)
		demon.queue_free()
		await _wait_frames(2)


func _test_world_scenes() -> void:
	print("\n[9] World Map Scene Instantiation Tests (all 5 maps)...")
	_reset_all_managers()
	for map_path in [
		"res://scenes/worlds/PixelTown.tscn",
		"res://scenes/worlds/Grasslands.tscn",
		"res://scenes/worlds/Darklands.tscn",
		"res://scenes/worlds/ArenaWorld.tscn",
		"res://scenes/worlds/SurvivalWorld.tscn",
	]:
		var ps_world := _load_packed_scene(map_path)
		if ps_world == null:
			continue
		var world: Node = ps_world.instantiate()
		root.add_child(world)
		await _wait_frames(4)
		_assert(is_instance_valid(world) and world.get_child_count() > 0, "World instantiated with children: %s" % map_path)

		# Verify coal_rock presence in Grasslands & Darklands
		if map_path.ends_with("Grasslands.tscn") or map_path.ends_with("Darklands.tscn"):
			var has_coal: bool = false
			for rnode in get_nodes_in_group("resources"):
				if "resource_type" in rnode and String(rnode.get("resource_type")) == "coal_rock":
					has_coal = true
					break
			_assert(has_coal, "World contains coal_rock nodes: %s" % map_path)

		world.queue_free()
		await _wait_frames(2)


func _test_main_scene_and_transitions() -> void:
	print("\n[10] Main.tscn & All 5 Map Transition Integration Tests...")
	_reset_all_managers()

	var arena_events: Array = []
	var surv_events: Array = []
	var on_arena := func(w: int, t: float, b: bool, a: bool) -> void:
		arena_events.append({"wave": w, "timer": t, "boss": b, "active": a})
	var on_surv := func(n: bool, t: float, ns: int, a: bool) -> void:
		surv_events.append({"night": n, "timer": t, "nights": ns, "active": a})
	_event_bus.arena_status_changed.connect(on_arena)
	_event_bus.survival_status_changed.connect(on_surv)

	var ps_main := _load_packed_scene("res://scenes/Main.tscn")
	if ps_main == null:
		return

	var main_node: Node = ps_main.instantiate()
	root.add_child(main_node)
	await _wait_frames(4)

	_assert(get_nodes_in_group("player").size() >= 1, "Main.tscn spawns player on pixel_town")
	_assert_eq(_save_mgr.current_map, "pixel_town", "Main starts on pixel_town")

	# Grasslands
	_event_bus.scene_change_requested.emit("grasslands")
	await _wait_frames(5)
	_assert_eq(_save_mgr.current_map, "grasslands", "Transitioned to grasslands")
	_assert(get_nodes_in_group("player").size() >= 1, "Player present in grasslands")

	# Darklands
	_event_bus.scene_change_requested.emit("darklands")
	await _wait_frames(5)
	_assert_eq(_save_mgr.current_map, "darklands", "Transitioned to darklands")
	_assert(get_nodes_in_group("boss").size() >= 1, "BossVenomKing present in darklands")

	# ArenaWorld
	arena_events.clear()
	_event_bus.scene_change_requested.emit("arena")
	await _wait_frames(5)
	_assert_eq(_save_mgr.current_map, "arena", "Transitioned to arena")
	_assert(get_nodes_in_group("player").size() >= 1, "Player present in arena")
	var arena_active_seen: bool = false
	for ev in arena_events:
		if bool(ev["active"]):
			arena_active_seen = true
	_assert(arena_active_seen, "ArenaWorld emits arena_status_changed(active=true)")

	# SurvivalWorld (leaving ArenaWorld should emit active=false)
	surv_events.clear()
	_event_bus.scene_change_requested.emit("survival")
	await _wait_frames(5)
	_assert_eq(_save_mgr.current_map, "survival", "Transitioned to survival")
	_assert(get_nodes_in_group("player").size() >= 1, "Player present in survival")
	var arena_deactivated: bool = (not arena_events.is_empty()) and (not bool(arena_events[-1]["active"]))
	_assert(arena_deactivated, "Leaving ArenaWorld emits arena_status_changed(active=false)")
	var surv_active_seen: bool = false
	for ev in surv_events:
		if bool(ev["active"]):
			surv_active_seen = true
	_assert(surv_active_seen, "SurvivalWorld emits survival_status_changed(active=true)")

	# Back to PixelTown (leaving SurvivalWorld emits active=false)
	_event_bus.scene_change_requested.emit("pixel_town")
	await _wait_frames(5)
	_assert_eq(_save_mgr.current_map, "pixel_town", "Returned to pixel_town")
	var surv_deactivated: bool = (not surv_events.is_empty()) and (not bool(surv_events[-1]["active"]))
	_assert(surv_deactivated, "Leaving SurvivalWorld emits survival_status_changed(active=false)")

	_event_bus.arena_status_changed.disconnect(on_arena)
	_event_bus.survival_status_changed.disconnect(on_surv)
	main_node.queue_free()
	await _wait_frames(3)


func _test_gameplay_and_ui_integration() -> void:
	print("\n[11] Deep Wave 1 + Wave 2 Combat, Pet, Trap, Boss & UI Integration Tests...")
	_reset_all_managers()

	# 1) Shield defense mitigation + authentic 0-damage BLOCK (iron_shield +5 DEF, +2 HP -> 7 max_hp)
	_inv.add_item("iron_shield", 1)
	var sh_idx: int = -1
	for i in range(29):
		if String(_inv.get_slot(i).get("item_id", "")) == "iron_shield":
			sh_idx = i
			break
	_inv.equip_armor_from_slot(sh_idx)
	_assert_eq(_inv.get_total_defense(), 5, "Iron shield gives DEF == 5")

	var arena := Node2D.new()
	root.add_child(arena)
	var ps_player := _load_packed_scene("res://scenes/entities/Player.tscn")
	if ps_player != null:
		var p: Node = ps_player.instantiate()
		arena.add_child(p)
		await _wait_frames(2)
		p.set("current_hp", 7)
		p.take_damage(5, 0.0, 0.0, false, false)
		_assert_eq(int(p.get("current_hp")), 7, "Iron shield (DEF 5) blocks 5 raw damage completely (0 dmg)")
		p.set("_invincible_timer", 0.0)
		p.take_damage(8, 0.0, 0.0, false, false)
		_assert_eq(int(p.get("current_hp")), 4, "Iron shield (DEF 5) reduces 8 raw damage to 3 (7 -> 4)")

		# Auto-spawn / switch / remove PetCompanion on Player via PetManager
		_inv.add_item("slime_egg", 1)
		_pet.start_incubation("slime_egg")
		_pet.advance_time(8.5)
		_pet.collect_hatched_pet()
		await _wait_frames(3)
		_assert(get_nodes_in_group("pets").size() >= 1, "Player auto-spawns PetCompanion on pet_changed")

		_pet.unequip_pet()
		await _wait_frames(3)
		_assert_eq(get_nodes_in_group("pets").size(), 0, "Player removes PetCompanion on unequip_pet")

		# Egg usage on Player emits smelt_modal_requested("pet")
		var modal_tabs: Array[String] = []
		var on_smelt_req := func(tab: String) -> void: modal_tabs.append(tab)
		_event_bus.smelt_modal_requested.connect(on_smelt_req)
		if p.has_method("_use_active_item"):
			p._use_active_item(_data_reg.get_item("slime_egg"))
			_assert(modal_tabs.has("pet"), "Using slime_egg emits smelt_modal_requested('pet')")
			# Place spike_trap & arrow_turret via Player._use_active_item
			_inv.add_item("spike_trap", 1)
			_inv.add_item("arrow_turret", 1)
			p.set_spawn_position(Vector2(100, 100))
			p._use_active_item(_data_reg.get_item("spike_trap"))
			await _wait_frames(2)
			p.set_spawn_position(Vector2(200, 100))
			p._use_active_item(_data_reg.get_item("arrow_turret"))
			await _wait_frames(2)
			_assert(get_nodes_in_group("placed_traps").size() >= 2, "Player places SpikeTrap & ArrowTurret into placed_traps")
		_event_bus.smelt_modal_requested.disconnect(on_smelt_req)

		p.queue_free()
		await _wait_frames(2)

	# Clean traps
	for tr in get_nodes_in_group("placed_traps"):
		tr.queue_free()
	await _wait_frames(2)

	# 2) ResourceNode coal_rock harvesting & iron_pickaxe power (12)
	var harvested: Array[String] = []
	var on_h := func(rt: String, _pos: Vector2) -> void: harvested.append(rt)
	_event_bus.resource_harvested.connect(on_h)
	var ps_res := _load_packed_scene("res://scenes/entities/ResourceNode.tscn")
	if ps_res != null:
		var coal_node: Node = ps_res.instantiate()
		arena.add_child(coal_node)
		coal_node.setup_resource("coal_rock")
		await _wait_frames(1)
		coal_node.hit_by_tool("axe", 12, 0.0)
		_assert_eq(int(coal_node.get("current_hp")), 24, "Wrong tool (axe on coal_rock) deals 0 damage")
		coal_node.hit_by_tool("pickaxe", 12, 0.0)
		coal_node.hit_by_tool("pickaxe", 12, 0.0)
		await _wait_frames(2)
		_assert(harvested.has("coal_rock"), "Mining coal_rock emits resource_harvested('coal_rock')")
		var saw_coal_drop: bool = false
		for ld in get_nodes_in_group("loot_drops"):
			if String(ld.get("item_id")) == "coal":
				saw_coal_drop = true
		_assert(saw_coal_drop, "Depleted coal_rock drops coal LootDrop")
	_event_bus.resource_harvested.disconnect(on_h)
	for ld in get_nodes_in_group("loot_drops"):
		ld.queue_free()
	await _wait_frames(2)

	# 3) ArrowTurret durability & destruction
	var ps_turret := _load_packed_scene("res://scenes/entities/ArrowTurret.tscn")
	if ps_turret != null:
		var turret: Node = ps_turret.instantiate()
		arena.add_child(turret)
		await _wait_frames(1)
		turret.take_wall_damage(50)
		_assert(is_instance_valid(turret), "ArrowTurret survives 50 damage (120 HP)")
		turret.take_wall_damage(80)
		await _wait_frames(2)
		_assert(not is_instance_valid(turret), "ArrowTurret frees itself when HP hits 0")

	# 4) BossArenaDemon lethal kill -> drops fire_gem, venom_egg, iron_bar + 220 coins + hides boss bar
	var killed: Array[String] = []
	var boss_vis: Array[bool] = [true]
	var on_mk := func(mid: String, _p: Vector2) -> void: killed.append(mid)
	var on_bv := func(_bn: String, _c: int, _m: int, vis: bool) -> void: boss_vis[0] = vis
	_event_bus.monster_killed.connect(on_mk)
	_event_bus.boss_hp_changed.connect(on_bv)

	var coins_pre_demon: int = _inv.coins
	var ps_demon := _load_packed_scene("res://scenes/entities/BossArenaDemon.tscn")
	if ps_demon != null:
		var demon: Node = ps_demon.instantiate()
		arena.add_child(demon)
		demon.setup_monster("arena_demon_boss")
		await _wait_frames(1)
		demon.take_hit(420, 1.0)
		await _wait_frames(2)
		_assert(killed.has("arena_demon_boss"), "Killing BossArenaDemon emits monster_killed('arena_demon_boss')")
		_assert_eq(boss_vis[0], false, "Killing BossArenaDemon hides boss HP bar")
		_assert_eq(_inv.coins, coins_pre_demon + 220, "Killing BossArenaDemon grants 220 coins")
		var d_ids: Array[String] = []
		for ld in get_nodes_in_group("loot_drops"):
			d_ids.append(String(ld.get("item_id")))
		_assert(d_ids.has("fire_gem"), "BossArenaDemon drops fire_gem")
		_assert(d_ids.has("venom_egg"), "BossArenaDemon drops venom_egg")
		_assert(d_ids.has("iron_bar"), "BossArenaDemon drops iron_bar")

	_event_bus.monster_killed.disconnect(on_mk)
	_event_bus.boss_hp_changed.disconnect(on_bv)
	arena.queue_free()
	await _wait_frames(2)

	# 5) Main.tscn UI Modal Interactions (ComboBook, SmeltPetModal smelt+pet tabs, all 4 NPCs including npc_gatekeeper)
	_reset_all_managers()
	_inv.add_item("combo_book_1", 1)
	_inv.add_item("combo_scroll", 1)
	_inv.add_item("iron_ore", 2)
	_inv.add_item("coal", 2)
	_inv.add_item("slime_egg", 1)

	var ps_main := _load_packed_scene("res://scenes/Main.tscn")
	if ps_main != null:
		var main_node: Node = ps_main.instantiate()
		root.add_child(main_node)
		await _wait_frames(3)

		# Combo book modal
		_event_bus.combo_book_opened.emit()
		await _wait_frames(2)
		_assert_eq(bool(get_meta("modal_open", false)), true, "combo_book_opened sets modal_open = true")
		var inv_modal: Node = main_node.get_node_or_null("UILayer/InventoryCraftModal")
		_assert(inv_modal != null and bool(inv_modal.visible), "InventoryCraftModal visible")
		if inv_modal != null:
			var tab_btn: Variant = inv_modal.get("_tab_book_btn")
			if tab_btn is Button:
				_assert(not String(tab_btn.text).contains("%%"), "Combo book tab text has no unescaped double-percent")

		# SmeltPetModal (smelt & pet tabs)
		_event_bus.smelt_modal_requested.emit("smelt")
		await _wait_frames(2)
		var smelt_modal: Node = main_node.get_node_or_null("UILayer/SmeltPetModal")
		_assert(smelt_modal != null and bool(smelt_modal.visible), "SmeltPetModal visible on smelt_modal_requested('smelt')")
		_assert_eq(bool(get_meta("modal_open", false)), true, "modal_open == true when SmeltPetModal open")
		_event_bus.smelt_modal_requested.emit("pet")
		await _wait_frames(2)
		_assert(smelt_modal != null and bool(smelt_modal.visible), "SmeltPetModal switches cleanly to 'pet' tab")

		# All 4 NPCs including npc_gatekeeper
		for npc_id in ["npc_guide", "npc_miffie", "npc_gatekeeper", "npc_merchant"]:
			_event_bus.npc_interacted.emit(npc_id)
			await _wait_frames(2)
			var npc_modal: Node = main_node.get_node_or_null("UILayer/NpcDialogModal")
			_assert(npc_modal != null and bool(npc_modal.visible), "NpcDialogModal visible for %s" % npc_id)
			_assert_eq(bool(get_meta("modal_open", false)), true, "modal_open == true for %s" % npc_id)

		# Map switch closes all modals & clears modal_open
		_event_bus.scene_change_requested.emit("pixel_town")
		await _wait_frames(4)
		_assert_eq(bool(get_meta("modal_open", false)), false, "Map transition closes modals and clears modal_open")

		main_node.queue_free()
		await _wait_frames(3)


func _test_wave2_mode_and_combat_behaviors() -> void:
	print("\n[12] Wave 2 Dynamic Mode Loops, Live Trap/Turret/Pet Combat & Furnace Swap...")
	_reset_all_managers()

	# 1) ArenaWorld: 3 escalating waves (20s each) -> BossArenaDemon spawns at 60s
	var ps_arena := _load_packed_scene("res://scenes/worlds/ArenaWorld.tscn")
	if ps_arena != null:
		var arena_world: Node = ps_arena.instantiate()
		root.add_child(arena_world)
		await _wait_frames(2)
		_assert_eq(int(arena_world.get("current_wave")), 1, "ArenaWorld starts on wave 1")
		_assert_eq(bool(arena_world.get("boss_spawned")), false, "ArenaWorld boss not spawned at t=0")
		_assert(get_nodes_in_group("monsters").size() >= 2, "ArenaWorld spawns initial wave 1 monsters")

		arena_world.advance_arena_time(21.0)
		await _wait_frames(1)
		_assert_eq(int(arena_world.get("current_wave")), 2, "ArenaWorld advances to wave 2 after 21s")
		_assert_eq(bool(arena_world.get("boss_spawned")), false, "Boss still not spawned at wave 2")

		arena_world.advance_arena_time(20.0)
		await _wait_frames(1)
		_assert_eq(int(arena_world.get("current_wave")), 3, "ArenaWorld advances to wave 3 after 41s")

		arena_world.advance_arena_time(20.0)
		await _wait_frames(2)
		_assert_eq(bool(arena_world.get("boss_spawned")), true, "ArenaWorld spawns BossArenaDemon at 60s")
		_assert(get_nodes_in_group("boss").size() >= 1, "BossArenaDemon node present in 'boss' group")

		arena_world.queue_free()
		await _wait_frames(3)

	# 2) SurvivalWorld: 35s Day -> 35s Night (dual-edge horde) -> Dawn (+60 coins, +2 coal, +5 HP)
	_reset_all_managers()
	var ps_surv := _load_packed_scene("res://scenes/worlds/SurvivalWorld.tscn")
	if ps_surv != null:
		var surv_world: Node = ps_surv.instantiate()
		root.add_child(surv_world)
		await _wait_frames(2)

		var players: Array[Node] = get_nodes_in_group("player")
		_assert(not players.is_empty(), "SurvivalWorld spawned player")
		var p: Node = players[0] if not players.is_empty() else null
		if p != null:
			p.set("current_hp", 1)
		var coins_before: int = _inv.coins
		var coal_before: int = _inv.count_item("coal")

		_assert_eq(bool(surv_world.get("is_night")), false, "SurvivalWorld starts in Daytime")
		_assert_eq(int(surv_world.get("nights_survived")), 0, "SurvivalWorld nights_survived starts at 0")

		# Trigger Night phase
		surv_world.advance_survival_time(35.5)
		await _wait_frames(2)
		_assert_eq(bool(surv_world.get("is_night")), true, "SurvivalWorld transitions to Night after 35s")
		var left_mob: bool = false
		var right_mob: bool = false
		for m in get_nodes_in_group("monsters"):
			if m is Node2D:
				if (m as Node2D).global_position.x < 300.0:
					left_mob = true
				elif (m as Node2D).global_position.x > 1300.0:
					right_mob = true
		_assert(left_mob and right_mob, "SurvivalWorld Night spawns horde from BOTH left and right corridor edges")

		# Trigger Dawn rewards
		surv_world.advance_survival_time(35.5)
		await _wait_frames(2)
		_assert_eq(bool(surv_world.get("is_night")), false, "SurvivalWorld returns to Day after 35s Night")
		_assert_eq(int(surv_world.get("nights_survived")), 1, "nights_survived incremented to 1")
		_assert_eq(_inv.coins, coins_before + 60, "Dawn awards 60 * 1 coins")
		_assert_eq(_inv.count_item("coal"), coal_before + 2, "Dawn awards coal x2")
		if p != null:
			_assert_eq(int(p.get("current_hp")), 5, "Dawn heals 5-HP starter back to full (1 + 5 -> 5)")

		surv_world.queue_free()
		await _wait_frames(3)

	# 3) PixelTown Furnace Station dynamic idle <-> lit texture swap
	_reset_all_managers()
	var ps_town := _load_packed_scene("res://scenes/worlds/PixelTown.tscn")
	if ps_town != null:
		var town: Node = ps_town.instantiate()
		root.add_child(town)
		await _wait_frames(2)
		_assert_eq(bool(town.get("_furnace_is_lit")), false, "PixelTown furnace starts idle (not lit)")
		_inv.add_item("iron_ore", 1)
		_inv.add_item("coal", 1)
		_smelt.start_smelt(0, "smelt_iron_bar")
		await _wait_frames(1)
		_assert_eq(bool(town.get("_furnace_is_lit")), true, "PixelTown furnace swaps to lit sprite when smelting")
		_smelt.advance_time(6.5)
		_smelt.collect_smelt(0)
		await _wait_frames(1)
		_assert_eq(bool(town.get("_furnace_is_lit")), false, "PixelTown furnace returns to idle after collection")
		town.queue_free()
		await _wait_frames(3)

	# 4) Live SpikeTrap, ArrowTurret & PetCompanion combat + healing
	_reset_all_managers()
	var test_stage := Node2D.new()
	root.add_child(test_stage)

	# 4a) SpikeTrap deals 10 dmg to overlapping green_slime (16 -> 6) and loses 5 durability (90 -> 85)
	var ps_spike := _load_packed_scene("res://scenes/entities/SpikeTrap.tscn")
	var ps_mob := _load_packed_scene("res://scenes/entities/Monster.tscn")
	if ps_spike != null and ps_mob != null:
		var spike: Node2D = ps_spike.instantiate()
		var mob: Node2D = ps_mob.instantiate()
		spike.position = Vector2(200.0, 200.0)
		mob.position = Vector2(200.0, 200.0)
		test_stage.add_child(spike)
		test_stage.add_child(mob)
		mob.setup_monster("green_slime")
		await _wait_frames(3)
		_assert_eq(int(mob.get("current_hp")), 6, "SpikeTrap deals 10 damage to overlapping green_slime (16 -> 6)")
		_assert_eq(int(spike.get("current_hp")), 85, "SpikeTrap loses 5 durability on trigger (90 -> 85)")
		spike.queue_free()
		mob.queue_free()
		await _wait_frames(2)

	# 4b) ArrowTurret fires bolt that hits nearby grass_beetle (38 -> < 38)
	var ps_turret := _load_packed_scene("res://scenes/entities/ArrowTurret.tscn")
	if ps_turret != null and ps_mob != null:
		var turret: Node2D = ps_turret.instantiate()
		var beetle: Node2D = ps_mob.instantiate()
		turret.position = Vector2(200.0, 200.0)
		beetle.position = Vector2(260.0, 200.0)
		test_stage.add_child(turret)
		test_stage.add_child(beetle)
		beetle.setup_monster("grass_beetle")
		turret.set("_fire_timer", 0.0)
		await _wait_frames(15)
		_assert(int(beetle.get("current_hp")) < 38, "ArrowTurret pixel bolt hits nearby grass_beetle (hp=%d < 38)" % int(beetle.get("current_hp")))
		turret.queue_free()
		beetle.queue_free()
		await _wait_frames(2)

	# 4c) PetCompanion (pet_green_slime) attacks nearby monster AND heals injured 5-HP owner (+1 HP)
	var ps_player := _load_packed_scene("res://scenes/entities/Player.tscn")
	var ps_pet := _load_packed_scene("res://scenes/entities/PetCompanion.tscn")
	if ps_player != null and ps_pet != null and ps_mob != null:
		var owner_p: Node2D = ps_player.instantiate()
		var pet_c: Node2D = ps_pet.instantiate()
		var target_m: Node2D = ps_mob.instantiate()
		owner_p.position = Vector2(300.0, 200.0)
		pet_c.position = Vector2(300.0, 200.0)
		target_m.position = Vector2(345.0, 200.0)
		test_stage.add_child(owner_p)
		test_stage.add_child(pet_c)
		test_stage.add_child(target_m)
		target_m.setup_monster("grass_beetle")
		pet_c.setup_pet("pet_green_slime", owner_p)
		await _wait_frames(1)
		owner_p.set("current_hp", 2)
		pet_c.set("_attack_timer", 0.0)
		pet_c.set("_heal_timer", 0.0)
		await _wait_frames(3)
		_assert(int(target_m.get("current_hp")) < 38, "PetCompanion auto-attacks nearby grass_beetle")
		_assert(int(owner_p.get("current_hp")) > 2, "pet_green_slime heals injured owner (+1 HP: 2 -> 3)")
		owner_p.queue_free()
		pet_c.queue_free()
		target_m.queue_free()
		await _wait_frames(2)

	test_stage.queue_free()
	await _wait_frames(2)

	# 5) Active pet cleanly persists (exactly 1 instance, no duplicates/orphans) across Main.tscn map transitions
	_reset_all_managers()
	_inv.add_item("venom_egg", 1)
	_pet.start_incubation("venom_egg")
	_pet.advance_time(12.5)
	_pet.collect_hatched_pet()

	var ps_main := _load_packed_scene("res://scenes/Main.tscn")
	if ps_main != null:
		var main_node: Node = ps_main.instantiate()
		root.add_child(main_node)
		await _wait_frames(4)
		_assert_eq(get_nodes_in_group("pets").size(), 1, "Main starts with exactly 1 active PetCompanion on pixel_town")

		for next_map in ["arena", "survival", "pixel_town"]:
			_event_bus.scene_change_requested.emit(next_map)
			await _wait_frames(5)
			_assert_eq(get_nodes_in_group("pets").size(), 1, "Exactly 1 PetCompanion persists after switching to %s" % next_map)

		main_node.queue_free()
		await _wait_frames(3)


func _test_v1_authentic_features() -> void:
	print("\n[13] Authentic v1.0 Overhaul Verification (4-Slot Gear, Dust, WorldSelect, Chests, Rexy)...")
	_reset_all_managers()

	# 1) Starter slot 3 has Plunger with strong knockback; tools have 0 knockback
	_assert_eq(String(_inv.get_slot(3).get("item_id", "")), "plunger", "Starter hotbar slot 3 is plunger")
	_assert(float(_data_reg.get_item("plunger").get("knockback", 0.0)) >= 200.0, "Plunger has high authentic knockback (>= 200)")
	_assert_approx(float(_data_reg.get_item("wood_axe").get("knockback", 99.0)), 0.0, 0.001, "Wood Axe has 0 knockback")

	# 2) 4-Slot Equipment (Helmet, Body Armor, Shield, Ring) stacking + Save/Load round-trip
	_inv.add_item("wood_helmet", 1)
	_inv.add_item("copper_armor", 1)
	_inv.add_item("copper_shield", 1)
	_inv.add_item("silver_ring", 1)
	for i in range(29):
		var iid: String = String(_inv.get_slot(i).get("item_id", ""))
		if iid in ["wood_helmet", "copper_armor", "copper_shield", "silver_ring"]:
			_assert(_inv.equip_armor_from_slot(i), "Equipped %s into its dedicated slot" % iid)

	_assert_eq(_inv.get_equip_slot_item_id("helmet"), "wood_helmet", "Helmet slot holds wood_helmet")
	_assert_eq(_inv.get_equip_slot_item_id("body"), "copper_armor", "Body slot holds copper_armor")
	_assert_eq(_inv.get_equip_slot_item_id("shield"), "copper_shield", "Shield slot holds copper_shield")
	_assert_eq(_inv.get_equip_slot_item_id("ring"), "silver_ring", "Ring slot holds silver_ring")
	_assert(_inv.get_total_defense() >= 9, "4-slot gear stacks total defense (%d >= 9)" % _inv.get_total_defense())
	_assert(_inv.get_max_hp_bonus() > 0, "4-slot gear adds max HP bonus")
	_assert(_inv.get_max_stamina_bonus() > 0, "4-slot gear adds max Stamina bonus")
	_assert(_inv.get_ring_hp_regen_interval() > 0.0, "Silver Ring enables passive HP regen")

	# Save / Load round-trip for 4-slot equipment
	_assert(_save_mgr.save_game(TEST_SAVE_PATH), "SaveManager saves 4-slot gear cleanly")
	_inv.reset_to_starter()
	_assert_eq(_inv.get_equip_slot_item_id("helmet"), "", "Reset clears helmet_slot")
	_assert(_save_mgr.load_game(TEST_SAVE_PATH), "SaveManager reloads 4-slot gear")
	_assert_eq(_inv.get_equip_slot_item_id("helmet"), "wood_helmet", "Helmet persists after load")
	_assert_eq(_inv.get_equip_slot_item_id("body"), "copper_armor", "Body armor persists after load")
	_assert_eq(_inv.get_equip_slot_item_id("shield"), "copper_shield", "Shield persists after load")
	_assert_eq(_inv.get_equip_slot_item_id("ring"), "silver_ring", "Ring persists after load")

	# 3) Crafting failure yields Dust x1 (authentic PS2 mechanic)
	_inv.reset_to_starter()
	_inv.add_item("iron_ore", 1)
	_inv.add_item("venom_fang", 1)
	var fail_rng := RandomNumberGenerator.new()
	fail_rng.seed = _find_seed_for_roll(0.96, 1.0)
	var fail_res: Dictionary = _craft.attempt_craft("iron_ore", "venom_fang", false, false, fail_rng)
	_assert_eq(fail_res.get("success", true), false, "High roll fails venom_blade craft")
	_assert_eq(_inv.count_item("dust"), 1, "Failed combination craft grants 1 dust")

	# 4) Copper Bar smelting recipe works in unlocked Furnace 0
	_reset_all_managers()
	_inv.add_item("copper_ore", 1)
	_inv.add_item("coal", 1)
	_assert(_smelt.can_start_smelt("smelt_copper_bar"), "can_start_smelt(smelt_copper_bar) true")
	_assert(_smelt.start_smelt(0, "smelt_copper_bar"), "start_smelt(0, smelt_copper_bar) succeeds")
	_smelt.advance_time(4.5)
	_assert(_smelt.collect_smelt(0), "collect_smelt(0) yields copper_bar")
	_assert_eq(_inv.count_item("copper_bar"), 1, "Collected copper_bar x1")

	# 5) WorldSelectModal & authentic PixelTown/Grasslands nodes + Rexy Boss
	var ps_ws := _load_packed_scene("res://scenes/ui/WorldSelectModal.tscn")
	_assert(ps_ws != null, "WorldSelectModal.tscn loads cleanly")
	if ps_ws != null:
		var ws: Control = ps_ws.instantiate()
		root.add_child(ws)
		await _wait_frames(2)
		ws.open_modal()
		_assert(ws.is_open(), "WorldSelectModal opens cleanly")
		_event_bus.set_active_portal_map("darklands")
		_assert_eq(_event_bus.active_portal_map, "darklands", "EventBus switches active_portal_map to darklands")
		_event_bus.set_active_portal_map("grasslands")
		ws.close_modal()
		_assert(not ws.is_open(), "WorldSelectModal closes cleanly")
		ws.queue_free()
		await _wait_frames(2)

	var ps_boss := _load_packed_scene("res://scenes/entities/BossVenomKing.tscn")
	if ps_boss != null:
		var rexy: Node2D = ps_boss.instantiate()
		root.add_child(rexy)
		rexy.setup_monster("rexy_boss")
		await _wait_frames(2)
		var hp0: int = int(rexy.get("current_hp"))
		rexy.take_hit_detailed(18, 1.0, 0, 0.0, 215.0, true)
		_assert(int(rexy.get("current_hp")) == hp0 - 18, "Rexy Boss takes detailed crit hit cleanly")
		rexy.queue_free()
		await _wait_frames(2)


func _test_v2_pc_overhaul_features() -> void:
	print("\n[14] v2.0 PC-First Overhaul Verification (8 Heroes, Diverse Unlocks, 5-HP Combat, Multi-Layer Maps)...")
	_reset_all_managers()

	# 1) Starter duo unlocked with authentic 5 HP; 6 other heroes locked
	var ordered: Array = _data_reg.get_hero_list_ordered()
	_assert_eq(ordered.size(), 8, "get_hero_list_ordered() returns 8 heroes")
	_assert_eq(_hero.get_unlocked_count(), 2, "2 starter heroes unlocked initially")
	_assert(_hero.is_unlocked("suit_man") and _hero.is_unlocked("nurse"), "suit_man & nurse unlocked at start")
	_assert_eq(int(_data_reg.get_hero("suit_man").get("base_hp", 0)), 5, "suit_man base_hp == 5")
	_assert_eq(int(_data_reg.get_hero("nurse").get("base_hp", 0)), 5, "nurse base_hp == 5")
	_assert(not _hero.select_hero("ninja"), "Cannot select locked hero ninja")

	# 2) Diverse Unlock Pathway A: Coin recruitment (cavemun - 180 coins)
	var fail_buy: Dictionary = _hero.buy_hero_with_coins("cavemun")
	_assert_eq(fail_buy.get("ok", true), false, "Cavemun coin recruitment fails when coins < 180")
	_inv.add_coins(200)
	var ok_buy: Dictionary = _hero.buy_hero_with_coins("cavemun")
	_assert_eq(ok_buy.get("ok", false), true, "Cavemun coin recruitment succeeds with 180+ coins")
	_assert(_hero.is_unlocked("cavemun"), "Cavemun unlocked via coins")
	_assert_eq(_hero.get_active_hero_id(), "cavemun", "Cavemun auto-selected on recruitment")

	# 3) Diverse Unlock Pathway B: Boss Kill -> Backstreet (rexy_boss) & Dark Knight (venom_king_boss)
	_event_bus.monster_killed.emit("rexy_boss", Vector2.ZERO)
	_assert(_hero.is_unlocked("backstreet"), "Backstreet unlocked by defeating rexy_boss")
	_event_bus.monster_killed.emit("venom_king_boss", Vector2.ZERO)
	_assert(_hero.is_unlocked("dark_knight"), "Dark Knight unlocked by defeating venom_king_boss")

	# 4) Diverse Unlock Pathway C: Quest Completion -> Pirate (quest_slime_jelly)
	_event_bus.quest_updated.emit("quest_slime_jelly", "completed")
	_assert(_hero.is_unlocked("pirate"), "Pirate unlocked by completing quest_slime_jelly quest")

	# 5) Diverse Unlock Pathway D: Treasure Chest Milestone -> Soldier (2 chests opened)
	_event_bus.chest_opened.emit("free_reward")
	_assert(not _hero.is_unlocked("soldier"), "Soldier still locked after 1 chest")
	_event_bus.chest_opened.emit("silver")
	_assert(_hero.is_unlocked("soldier"), "Soldier unlocked after 2nd chest opened")

	# 6) Diverse Unlock Pathway E: Underground Secret Shrine -> Ninja
	_event_bus.secret_area_discovered.emit("town_underground_shrine")
	_assert(_hero.is_unlocked("ninja"), "Ninja unlocked by discovering Pixel Town underground shrine")
	_assert_eq(_hero.get_unlocked_count(), 8, "All 8 heroes unlocked through diverse gameplay pathways")

	# 7) Alternate Unlock Pathway F: Survival Token exchange -> Ninja (2 survival_token)
	_hero.reset_heroes()
	_inv.reset_to_starter()
	_assert(not _hero.is_unlocked("ninja"), "Ninja locked after reset")
	var tok_fail: Dictionary = _hero.unlock_hero_with_tokens("ninja")
	_assert_eq(tok_fail.get("ok", true), false, "Ninja token exchange fails without 2 survival_token")
	_inv.add_item("survival_token", 2)
	var tok_ok: Dictionary = _hero.unlock_hero_with_tokens("ninja")
	_assert_eq(tok_ok.get("ok", false), true, "Ninja unlocked via 2 survival_token exchange")
	_assert_eq(_inv.count_item("survival_token"), 0, "2 survival_token deducted cleanly")

	# 8) SaveManager v3 Hero Persistence Round-Trip
	_hero.unlock_hero("dark_knight", "test_save")
	_hero.select_hero("dark_knight")
	_assert(_save_mgr.save_game(TEST_SAVE_PATH), "SaveManager v3 saves heroes state")
	_hero.reset_heroes()
	_assert_eq(_hero.get_active_hero_id(), "suit_man", "Reset restores suit_man")
	_assert(_save_mgr.load_game(TEST_SAVE_PATH), "SaveManager v3 reloads heroes state")
	_assert_eq(_hero.get_active_hero_id(), "dark_knight", "Active hero dark_knight restored")
	_assert(_hero.is_unlocked("ninja") and _hero.is_unlocked("dark_knight"), "Unlocked heroes restored from save")
	_save_mgr.delete_save(TEST_SAVE_PATH)

	# 9) Dark Knight Poison Immunity + Hero HP Persistence Across Map Transitions
	var ps_player := _load_packed_scene("res://scenes/entities/Player.tscn")
	if ps_player != null:
		var dk: Node = ps_player.instantiate()
		root.add_child(dk)
		await _wait_frames(2)
		_assert_eq(int(dk.get("max_hp")), 12, "Dark Knight has 12 base max_hp")
		dk.set("current_hp", 12)
		dk.take_damage(5, 0.0, 5.0, false, false)
		_assert_eq(int(dk.get("current_hp")), 10, "Dark Knight DEF 3 reduces 5 raw dmg to 2 (12 -> 10)")
		_assert_eq(bool(dk.get("_is_poisoned")), false, "Dark Knight is completely immune to poison")
		dk.queue_free()
		await _wait_frames(2)

	# Verify selecting Ninja in PixelTown & loading Grasslands preserves full 9/9 HP (no clobber to 5!)
	_reset_all_managers()
	_hero.unlock_hero("ninja", "verify")
	var ps_main := _load_packed_scene("res://scenes/Main.tscn")
	if ps_main != null:
		var main_n: Node = ps_main.instantiate()
		root.add_child(main_n)
		await _wait_frames(3)
		_hero.select_hero("ninja")
		await _wait_frames(2)
		main_n.load_map("grasslands")
		await _wait_frames(3)
		var live_p: Node = get_first_node_in_group("player")
		_assert(live_p != null, "Grasslands spawned Ninja player")
		if live_p != null:
			_assert_eq(int(live_p.get("max_hp")), 9, "Ninja has 9 max_hp in Grasslands")
			_assert_eq(int(live_p.get("current_hp")), 9, "Ninja preserves full 9/9 HP across map transition")
		main_n.queue_free()
		await _wait_frames(3)

	# 10) HeroSelectModal.tscn opens and closes cleanly
	var ps_hm := _load_packed_scene("res://scenes/ui/HeroSelectModal.tscn")
	if ps_hm != null:
		var hm: Control = ps_hm.instantiate()
		root.add_child(hm)
		await _wait_frames(2)
		hm.open_modal()
		_assert(hm.is_open(), "HeroSelectModal opens cleanly")
		hm.close_modal()
		_assert(not hm.is_open(), "HeroSelectModal closes cleanly")
		hm.queue_free()
		await _wait_frames(2)

	# 11) Multi-Layer Vertical Map Geometry & Hazards Verification
	_reset_all_managers()
	var ps_town := _load_packed_scene("res://scenes/worlds/PixelTown.tscn")
	if ps_town != null:
		var tw: Node = ps_town.instantiate()
		root.add_child(tw)
		await _wait_frames(2)
		_assert(int(tw.get("cam_limit_bottom")) >= 440, "PixelTown extends vertically for underground chamber")
		var has_secret_wall: bool = false
		for n in get_nodes_in_group("resources"):
			if String(n.get("resource_type")) == "cracked_wall":
				has_secret_wall = true
		_assert(has_secret_wall, "PixelTown spawns breakable East cracked stone wall")
		tw.queue_free()
		await _wait_frames(2)

	var ps_grass := _load_packed_scene("res://scenes/worlds/Grasslands.tscn")
	if ps_grass != null:
		var gw: Node = ps_grass.instantiate()
		root.add_child(gw)
		await _wait_frames(2)
		_assert(int(gw.get("cam_limit_bottom")) >= 440, "Grasslands extends vertically for underground mine")
		_assert(int(gw.get("cam_limit_top")) <= -150, "Grasslands extends upward for sky canopy ruins")
		var has_pot: bool = false
		for n in get_nodes_in_group("resources"):
			if String(n.get("resource_type")) == "pot":
				has_pot = true
		_assert(has_pot, "Grasslands spawns breakable ceramic pots")
		gw.queue_free()
		await _wait_frames(2)

	var ps_dark := _load_packed_scene("res://scenes/worlds/Darklands.tscn")
	if ps_dark != null:
		var dw: Node = ps_dark.instantiate()
		root.add_child(dw)
		await _wait_frames(2)
		_assert(int(dw.get("cam_limit_bottom")) >= 440, "Darklands extends vertically for underground venom crypt")
		dw.queue_free()
		await _wait_frames(2)


func _test_v21_gear_and_evolutions() -> void:
	print("\n[15] v2.1 Weapons, Armor, Rings & 8 Endgame Evolution Trees Verification...")
	_reset_all_managers()

	# 1) All 49 recipes have unique unordered (item_a, item_b) pairs
	var seen_pairs: Dictionary = {}
	var dup_count: int = 0
	for rec in _data_reg.get_recipes():
		var a: String = String(rec.get("item_a", ""))
		var b: String = String(rec.get("item_b", ""))
		var key: String = ("%s|%s" % [a, b]) if a <= b else ("%s|%s" % [b, a])
		if seen_pairs.has(key):
			dup_count += 1
		seen_pairs[key] = String(rec.get("id", ""))
	_assert_eq(dup_count, 0, "Zero duplicate unordered ingredient pairs across all 49 recipes")

	# 2) Verify all 8 multi-stage graduation evolution chains end-to-end via CraftingEngine
	var chains: Array = _data_reg.get_evolution_chains()
	_assert_eq(chains.size(), 8, "8 endgame evolution chains registered in evolutions.json")
	var ok_rng := RandomNumberGenerator.new()
	ok_rng.seed = _find_seed_for_roll(0.0, 0.20)
	for ch in chains:
		var stages: Array = ch.get("stages", [])
		_assert(stages.size() >= 3, "Evolution chain %s has >= 3 stages" % String(ch.get("id", "")))
		_inv.reset_to_starter()
		_inv.add_item("combo_book_1", 1)
		var first_id: String = String(stages[0].get("item_id", ""))
		_inv.add_item(first_id, 1)
		for idx in range(1, stages.size()):
			var prev_id: String = String(stages[idx - 1].get("item_id", ""))
			var cur_id: String = String(stages[idx].get("item_id", ""))
			var mat_id: String = String(stages[idx].get("material", ""))
			_inv.add_item(mat_id, 1)
			var prev: Dictionary = _craft.preview_combination(prev_id, mat_id, false, true)
			_assert_eq(String(prev.get("result_id", "")), cur_id, "Evo preview %s + %s -> %s" % [prev_id, mat_id, cur_id])
			ok_rng.seed = _find_seed_for_roll(0.0, 0.20)
			var cres: Dictionary = _craft.attempt_craft(prev_id, mat_id, false, true, ok_rng)
			_assert_eq(cres.get("success", false), true, "Evo craft succeeded: %s -> %s" % [prev_id, cur_id])
			_assert(_inv.has_item(cur_id, 1), "Inventory holds evolved %s" % cur_id)
		var final_id: String = String(stages[stages.size() - 1].get("item_id", ""))
		_assert_eq(String(_data_reg.get_item(final_id).get("rarity", "")), "legendary", "Final stage %s is legendary" % final_id)

	# 3) Standalone transitional gear has NO evo_next and crafts cleanly
	for tid in ["bone_club", "beetle_axe", "iron_claymore", "shadow_dagger", "slime_cap", "bone_buckler", "beetle_mail", "copper_band"]:
		var tdef: Dictionary = _data_reg.get_item(tid)
		_assert(not tdef.is_empty(), "Transitional item exists: %s" % tid)
		_assert(String(tdef.get("evo_next", "")).is_empty(), "Transitional item %s does NOT evolve" % tid)

	# 4) 4-Slot Legendary Graduation Set Stats (DEF, ATK, HP, Stamina, Crit, Lifesteal & Regen)
	_reset_all_managers()
	for eq_id in ["dragon_crown", "titan_armor", "aegis_shield", "chaos_ring"]:
		_inv.add_item(eq_id, 1)
	for i in range(29):
		var sid: String = String(_inv.get_slot(i).get("item_id", ""))
		if sid in ["dragon_crown", "titan_armor", "aegis_shield", "chaos_ring"]:
			_assert(_inv.equip_armor_from_slot(i), "Equipped legendary %s" % sid)
	_assert_eq(_inv.get_total_defense(), 23, "Full legendary set stacks DEF == 23")
	_assert_eq(_inv.get_total_attack_bonus(), 14, "Full legendary set stacks +ATK == 14")
	_assert_eq(_inv.get_max_hp_bonus(), 25, "Full legendary set stacks +HP == 25")
	_assert_approx(_inv.get_total_crit_bonus(), 0.26, 0.001, "Dragon Crown + Chaos Ring stacks +26% crit")
	_assert_approx(_inv.get_total_lifesteal_chance(), 0.18, 0.001, "Chaos Ring provides 18% lifesteal")

	# Swap to Phoenix Ring -> 3.5s HP regen
	_inv.add_item("phoenix_ring", 1)
	for i in range(29):
		if String(_inv.get_slot(i).get("item_id", "")) == "phoenix_ring":
			_inv.equip_armor_from_slot(i)
			break
	_assert_approx(_inv.get_ring_hp_regen_interval(), 3.5, 0.01, "Phoenix Ring regenerates 1 HP every 3.5s")

	# 5) InventoryCraftModal Evolution Tree tab opens & renders all 8 chains cleanly
	var ps_inv := _load_packed_scene("res://scenes/ui/InventoryCraftModal.tscn")
	if ps_inv != null:
		var modal: Control = ps_inv.instantiate()
		root.add_child(modal)
		await _wait_frames(2)
		modal.open_evolution_tab()
		_assert(modal.is_open(), "InventoryCraftModal opens directly to Evolution Tree tab")
		_assert_eq(String(modal.get("_right_tab_mode")), "evo", "Right tab mode is 'evo'")
		modal.close_modal()
		modal.queue_free()
		await _wait_frames(2)




