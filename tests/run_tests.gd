extends SceneTree
## Headless end-to-end verification suite for Pixel Survival Mini (Godot 4.3).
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
var _save_mgr: Node = null


func _initialize() -> void:
	_run_suite.call_deferred()


func _run_suite() -> void:
	# Wait 2 frames so all Autoload singletons finish _enter_tree() and _ready().
	await process_frame
	await process_frame

	print("============================================================")
	print("Pixel Survival Mini — Headless Automated Verification Suite")
	print("============================================================")

	if not _bind_autoloads():
		_finish()
		return

	_test_data_registry()
	_test_inventory_manager()
	_test_crafting_engine()
	_test_quest_manager()
	_test_save_manager()
	await _test_entity_scenes()
	await _test_world_scenes()
	await _test_main_scene_and_transitions()
	await _test_gameplay_and_ui_integration()

	_finish()


func _finish() -> void:
	# Ensure test save file is always cleaned up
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


func _bind_autoloads() -> bool:
	print("\n[0] Binding Autoload Singletons...")
	_event_bus = root.get_node_or_null("EventBus")
	_data_reg = root.get_node_or_null("DataRegistry")
	_audio_mgr = root.get_node_or_null("AudioManager")
	_inv = root.get_node_or_null("InventoryManager")
	_craft = root.get_node_or_null("CraftingEngine")
	_quest = root.get_node_or_null("QuestManager")
	_save_mgr = root.get_node_or_null("SaveManager")

	_assert(_event_bus != null, "Autoload EventBus present")
	_assert(_data_reg != null, "Autoload DataRegistry present")
	_assert(_audio_mgr != null, "Autoload AudioManager present")
	_assert(_inv != null, "Autoload InventoryManager present")
	_assert(_craft != null, "Autoload CraftingEngine present")
	_assert(_quest != null, "Autoload QuestManager present")
	_assert(_save_mgr != null, "Autoload SaveManager present")

	return (
		_event_bus != null
		and _data_reg != null
		and _audio_mgr != null
		and _inv != null
		and _craft != null
		and _quest != null
		and _save_mgr != null
	)


func _test_data_registry() -> void:
	print("\n[1] DataRegistry Sanity Check...")
	_assert_eq(_data_reg.get_all_items().size(), 18, "DataRegistry loads 18 items")
	_assert_eq(_data_reg.get_recipes().size(), 7, "DataRegistry loads 7 recipes")
	_assert_eq(_data_reg.get_all_quests().size(), 2, "DataRegistry loads 2 quests")
	_assert(_data_reg.get_monster("venom_king_boss").get("is_boss", false) == true, "venom_king_boss loaded as boss")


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

	# Signal tracking for inventory_changed and hotbar_selection_changed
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
	_assert_eq(sword_stacks, [1, 1], "Weapon wood_sword does NOT stack (occupies two 1-count slots)")

	# Remove item validation
	_assert(_inv.has_item("wood", 120), "has_item(wood, 120) is true")
	_assert(not _inv.has_item("wood", 121), "has_item(wood, 121) is false")
	_assert(not _inv.remove_item("wood", 121), "remove_item(wood, 121) returns false when insufficient")
	_assert_eq(_inv.count_item("wood"), 120, "Failed remove_item does not deduct items")
	_assert(_inv.remove_item("wood", 100), "remove_item(wood, 100) returns true")
	_assert_eq(_inv.count_item("wood"), 20, "count_item(wood) == 20 after removing 100")

	# Armor equip / unequip defense check
	_inv.reset_to_starter()
	_assert_eq(_inv.add_item("wood_shield", 1), 0, "Added wood_shield to inventory")
	var shield_slot: int = -1
	for i in range(29):
		if String(_inv.get_slot(i).get("item_id", "")) == "wood_shield":
			shield_slot = i
			break
	_assert(shield_slot >= 0, "Located wood_shield slot")
	_assert(not _inv.equip_armor_from_slot(0), "Cannot equip non-armor wood_axe into armor slot")
	_assert(_inv.equip_armor_from_slot(shield_slot), "equip_armor_from_slot succeeds for wood_shield")
	_assert_eq(_inv.get_armor_item_id(), "wood_shield", "get_armor_item_id() == wood_shield")
	_assert_eq(_inv.get_total_defense(), 3, "get_total_defense() == 3 with wood_shield equipped")
	_assert(_inv.get_slot(shield_slot).is_empty(), "Source bag slot cleared after equipping armor")
	_assert(_inv.unequip_armor(), "unequip_armor() returns true")
	_assert_eq(_inv.get_armor_item_id(), "", "Armor slot empty after unequip")
	_assert_eq(_inv.get_total_defense(), 0, "get_total_defense() == 0 after unequip")
	_assert(_inv.has_item("wood_shield", 1), "wood_shield returned to bag after unequip")

	# Shop buy_item / sell_item
	_inv.reset_to_starter()
	_assert(not _inv.buy_item("hp_potion", 1), "buy_item fails when coins (20) < price (25)")
	_assert_eq(_inv.coins, 20, "Coins unchanged after failed buy_item")
	_assert_eq(_inv.count_item("hp_potion"), 2, "Item count unchanged after failed buy_item")

	_inv.add_coins(80)
	_assert_eq(_inv.coins, 100, "add_coins(80) -> coins == 100")
	_assert(_inv.buy_item("hp_potion", 2), "buy_item(hp_potion, 2) succeeds at 25 each")
	_assert_eq(_inv.coins, 50, "coins == 50 after buying 2 hp_potion")
	_assert_eq(_inv.count_item("hp_potion"), 4, "hp_potion count == 4 after buy")

	_assert(_inv.buy_item("wood", 3), "buy_item(wood, 3) succeeds at 10 each")
	_assert_eq(_inv.coins, 20, "coins == 20 after buying 3 wood")
	_assert_eq(_inv.count_item("wood"), 3, "wood count == 3")

	_assert(not _inv.buy_item("boss_core", 1), "Cannot buy unbuyable item (buy_price == 0)")

	_assert(_inv.sell_item("wood", 2), "sell_item(wood, 2) succeeds at 3 each")
	_assert_eq(_inv.coins, 26, "coins == 26 after selling 2 wood")
	_assert_eq(_inv.count_item("wood"), 1, "wood count == 1 after selling 2")
	_assert(not _inv.sell_item("wood", 2), "sell_item fails when player lacks quantity")
	_assert_eq(_inv.coins, 26, "coins unchanged on failed sell_item")

	_event_bus.inventory_changed.disconnect(on_inv)
	_event_bus.hotbar_selection_changed.disconnect(on_hotbar)


func _test_crafting_engine() -> void:
	print("\n[3] CraftingEngine Unit Tests...")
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
	_assert_eq(unk_res.get("success", true), false, "attempt_craft unknown returns success == false")
	_assert_eq(_inv.count_item("wood"), 1, "Unknown craft does not deduct wood")
	_assert_eq(_inv.count_item("herb"), 1, "Unknown craft does not deduct herb")

	# 2) Order independence check (wood + stone == stone + wood)
	var prev_ws: Dictionary = _craft.preview_combination("wood", "stone")
	var prev_sw: Dictionary = _craft.preview_combination("stone", "wood")
	_assert_eq(prev_ws.get("known", false), true, "wood+stone known == true")
	_assert_eq(prev_sw.get("known", false), true, "stone+wood known == true (order independent)")
	_assert_eq(String(prev_ws.get("result_id", "")), "wood_wall", "wood+stone -> wood_wall")
	_assert_eq(String(prev_sw.get("result_id", "")), "wood_wall", "stone+wood -> wood_wall")
	_assert_approx(float(prev_ws.get("base_rate", 0.0)), 0.85, 0.0001, "wood_wall base_rate == 0.85")

	# 3) Same-ingredient recipe: wood + wood -> wood_sword requires >= 2 wood
	_inv.reset_to_starter()
	_inv.add_item("wood", 1)
	var same_fail: Dictionary = _craft.attempt_craft("wood", "wood")
	_assert_eq(same_fail.get("valid", true), false, "wood+wood rejected when only 1 wood owned")
	_assert_eq(_inv.count_item("wood"), 1, "Rejected wood+wood does not deduct the 1 wood")
	_assert_eq(_inv.count_item("wood_sword"), 0, "Rejected wood+wood grants no wood_sword")

	var low_seed: int = _find_seed_for_roll(0.0, 0.05)
	var high_seed: int = _find_seed_for_roll(0.96, 1.0)

	_inv.add_item("wood", 1)  # Now 2 wood
	var rng_ok := RandomNumberGenerator.new()
	rng_ok.seed = low_seed
	var same_ok: Dictionary = _craft.attempt_craft("wood", "wood", false, false, rng_ok)
	_assert_eq(same_ok.get("valid", false), true, "wood+wood valid when 2 wood owned")
	_assert_eq(same_ok.get("success", false), true, "wood+wood succeeds with forced low roll")
	_assert_eq(String(same_ok.get("result_id", "")), "wood_sword", "wood+wood result is wood_sword")
	_assert_eq(_inv.count_item("wood"), 0, "wood+wood consumed 2 wood")
	_assert_eq(_inv.count_item("wood_sword"), 1, "wood+wood granted 1 wood_sword")

	# 4) Rate bonuses (+0.35 scroll, +0.50 book) and 1.0 cap on venom_blade (base 0.45)
	var prev_base: Dictionary = _craft.preview_combination("iron_ore", "venom_fang", false, false)
	var prev_scroll: Dictionary = _craft.preview_combination("iron_ore", "venom_fang", true, false)
	var prev_book: Dictionary = _craft.preview_combination("iron_ore", "venom_fang", false, true)
	var prev_both: Dictionary = _craft.preview_combination("iron_ore", "venom_fang", true, true)
	_assert_approx(float(prev_base.get("final_rate", 0.0)), 0.45, 0.0001, "venom_blade base rate == 0.45")
	_assert_approx(float(prev_scroll.get("final_rate", 0.0)), 0.80, 0.0001, "venom_blade + scroll == 0.80 (+0.35)")
	_assert_approx(float(prev_book.get("final_rate", 0.0)), 0.95, 0.0001, "venom_blade + book == 0.95 (+0.50)")
	_assert_approx(float(prev_both.get("final_rate", 0.0)), 1.0, 0.0001, "venom_blade + scroll + book clamps to 1.0")

	var prev_cap: Dictionary = _craft.preview_combination("wood", "stone", true, false)
	_assert_approx(float(prev_cap.get("final_rate", 0.0)), 1.0, 0.0001, "wood_wall (0.85) + scroll (0.35) clamps to 1.0")

	# 5) use_scroll validation & consumption
	_inv.reset_to_starter()
	_inv.add_item("iron_ore", 1)
	_inv.add_item("venom_fang", 1)
	var no_scroll_res: Dictionary = _craft.attempt_craft("iron_ore", "venom_fang", true, false)
	_assert_eq(no_scroll_res.get("valid", true), false, "use_scroll rejected when player has no combo_scroll")
	_assert_eq(_inv.count_item("iron_ore"), 1, "Rejected use_scroll does not consume iron_ore")

	_inv.add_item("combo_scroll", 1)
	var craft_sig_events: Array = []
	var on_craft := func(s: bool, rid: String, rate: float) -> void:
		craft_sig_events.append({"success": s, "result_id": rid, "rate": rate})
	_event_bus.craft_attempted.connect(on_craft)

	var rng_scroll_ok := RandomNumberGenerator.new()
	rng_scroll_ok.seed = low_seed
	var scroll_ok: Dictionary = _craft.attempt_craft("iron_ore", "venom_fang", true, false, rng_scroll_ok)
	_assert_eq(scroll_ok.get("valid", false), true, "Craft with combo_scroll is valid")
	_assert_eq(scroll_ok.get("success", false), true, "Craft with combo_scroll succeeds on low roll")
	_assert_approx(float(scroll_ok.get("final_rate", 0.0)), 0.80, 0.0001, "Craft result reports final_rate == 0.80")
	_assert_eq(_inv.count_item("combo_scroll"), 0, "use_scroll consumes 1 combo_scroll")
	_assert_eq(_inv.count_item("iron_ore"), 0, "iron_ore consumed")
	_assert_eq(_inv.count_item("venom_fang"), 0, "venom_fang consumed")
	_assert_eq(_inv.count_item("venom_blade"), 1, "venom_blade granted on success")

	# 6) use_book validation & NON-consumption
	_inv.reset_to_starter()
	_inv.add_item("iron_ore", 1)
	_inv.add_item("venom_fang", 1)
	var no_book_res: Dictionary = _craft.attempt_craft("iron_ore", "venom_fang", false, true)
	_assert_eq(no_book_res.get("valid", true), false, "use_book rejected when player lacks combo_book_1")

	_inv.add_item("combo_book_1", 1)
	var rng_book_ok := RandomNumberGenerator.new()
	rng_book_ok.seed = low_seed
	var book_ok: Dictionary = _craft.attempt_craft("iron_ore", "venom_fang", false, true, rng_book_ok)
	_assert_eq(book_ok.get("valid", false), true, "Craft with combo_book_1 is valid")
	_assert_eq(book_ok.get("success", false), true, "Craft with combo_book_1 succeeds on low roll")
	_assert_approx(float(book_ok.get("final_rate", 0.0)), 0.95, 0.0001, "Book craft final_rate == 0.95")
	_assert_eq(_inv.count_item("combo_book_1"), 1, "combo_book_1 is NOT consumed on craft")
	_assert_eq(_inv.count_item("venom_blade"), 1, "venom_blade granted on book craft")

	# 7) Guaranteed failure branch with fixed-seed high roll
	_inv.reset_to_starter()
	_inv.add_item("iron_ore", 1)
	_inv.add_item("venom_fang", 1)
	var rng_fail := RandomNumberGenerator.new()
	rng_fail.seed = high_seed
	var fail_res: Dictionary = _craft.attempt_craft("iron_ore", "venom_fang", false, false, rng_fail)
	_assert_eq(fail_res.get("valid", false), true, "Failed craft roll still has valid == true")
	_assert_eq(fail_res.get("success", true), false, "Forced high roll (>0.96) fails 0.45 recipe")
	_assert_eq(_inv.count_item("iron_ore"), 0, "Failed craft consumes iron_ore")
	_assert_eq(_inv.count_item("venom_fang"), 0, "Failed craft consumes venom_fang")
	_assert_eq(_inv.count_item("venom_blade"), 0, "Failed craft does NOT grant venom_blade")

	_assert(craft_sig_events.size() >= 3, "EventBus.craft_attempted emitted for each valid craft attempt")
	_assert_eq(_craft.get_book_recipes("combo_book_1").size(), 7, "get_book_recipes(combo_book_1) returns 7 recipes")

	_event_bus.craft_attempted.disconnect(on_craft)


func _test_quest_manager() -> void:
	print("\n[4] QuestManager Unit Tests...")
	_inv.reset_to_starter()
	_quest.reset_quests()

	var q_signals: Array = []
	var on_q := func(qid: String, st: String) -> void:
		q_signals.append({"id": qid, "state": st})
	_event_bus.quest_updated.connect(on_q)

	_assert_eq(_quest.get_quest_state("quest_wood_wall"), "not_started", "quest_wood_wall starts not_started")
	_assert_eq(_quest.get_quest_state("quest_slime_jelly"), "not_started", "quest_slime_jelly starts not_started")
	_assert_eq(String(_quest.get_quest_for_npc("npc_guide").get("id", "")), "quest_wood_wall", "npc_guide -> quest_wood_wall")
	_assert_eq(String(_quest.get_quest_for_npc("npc_miffie").get("id", "")), "quest_slime_jelly", "npc_miffie -> quest_slime_jelly")

	# Quest 1: quest_wood_wall (require wood_wall x1 -> 50 coins + hp_potion x2)
	_assert(_quest.accept_quest("quest_wood_wall"), "accept_quest(quest_wood_wall) returns true")
	_assert_eq(_quest.get_quest_state("quest_wood_wall"), "active", "quest_wood_wall state is active")
	_assert(not _quest.can_complete_quest("quest_wood_wall"), "Cannot complete quest_wood_wall without wood_wall")
	var fail_q1: Dictionary = _quest.try_complete_quest("quest_wood_wall")
	_assert_eq(fail_q1.get("success", true), false, "try_complete_quest fails without required wood_wall")

	_inv.add_item("wood_wall", 1)
	_assert(_quest.can_complete_quest("quest_wood_wall"), "can_complete_quest true with wood_wall x1")
	var ok_q1: Dictionary = _quest.try_complete_quest("quest_wood_wall")
	_assert_eq(ok_q1.get("success", false), true, "try_complete_quest(quest_wood_wall) succeeds")
	_assert_eq(_quest.get_quest_state("quest_wood_wall"), "completed", "quest_wood_wall state is completed")
	_assert_eq(_inv.count_item("wood_wall"), 0, "quest_wood_wall deducted 1 wood_wall")
	_assert_eq(_inv.coins, 70, "quest_wood_wall rewarded 50 coins (20 -> 70)")
	_assert_eq(_inv.count_item("hp_potion"), 4, "quest_wood_wall rewarded 2 hp_potion (2 -> 4)")
	var dup_q1: Dictionary = _quest.try_complete_quest("quest_wood_wall")
	_assert_eq(dup_q1.get("success", true), false, "Cannot re-complete already completed quest_wood_wall")

	# Quest 2: quest_slime_jelly (require jelly x10 -> 100 coins + combo_book_1 x1)
	_assert(_quest.accept_quest("quest_slime_jelly"), "accept_quest(quest_slime_jelly) returns true")
	_inv.add_item("jelly", 9)
	_assert(not _quest.can_complete_quest("quest_slime_jelly"), "Cannot complete quest_slime_jelly with only 9 jelly")
	_inv.add_item("jelly", 3)  # Total 12
	_assert(_quest.can_complete_quest("quest_slime_jelly"), "can_complete_quest true with 12 jelly")
	var ok_q2: Dictionary = _quest.try_complete_quest("quest_slime_jelly")
	_assert_eq(ok_q2.get("success", false), true, "try_complete_quest(quest_slime_jelly) succeeds")
	_assert_eq(_quest.get_quest_state("quest_slime_jelly"), "completed", "quest_slime_jelly state is completed")
	_assert_eq(_inv.count_item("jelly"), 2, "quest_slime_jelly deducted 10 jelly (12 -> 2)")
	_assert_eq(_inv.coins, 170, "quest_slime_jelly rewarded 100 coins (70 -> 170)")
	_assert_eq(_inv.count_item("combo_book_1"), 1, "quest_slime_jelly rewarded combo_book_1 x1")

	var found_q2_completed: bool = false
	for ev in q_signals:
		if ev["id"] == "quest_slime_jelly" and ev["state"] == "completed":
			found_q2_completed = true
	_assert(found_q2_completed, "EventBus.quest_updated emitted ('quest_slime_jelly', 'completed')")

	_event_bus.quest_updated.disconnect(on_q)


func _test_save_manager() -> void:
	print("\n[5] SaveManager Round-Trip Unit Tests...")
	_save_mgr.delete_save(TEST_SAVE_PATH)
	_assert(not _save_mgr.has_save(TEST_SAVE_PATH), "Clean start: test save does not exist")

	# Prepare non-default state
	_inv.reset_to_starter()
	_quest.reset_quests()

	_inv.add_item("wood", 17)
	_inv.add_item("venom_blade", 1)
	_inv.add_item("wood_shield", 1)
	_inv.add_item("combo_book_1", 1)
	_inv.add_item("wood_wall", 1)
	_inv.add_item("jelly", 4)

	# Equip wood_shield
	var shield_idx: int = -1
	for i in range(29):
		if String(_inv.get_slot(i).get("item_id", "")) == "wood_shield":
			shield_idx = i
			break
	_assert(shield_idx >= 0 and _inv.equip_armor_from_slot(shield_idx), "Equipped wood_shield before saving")

	_quest.accept_quest("quest_wood_wall")
	_quest.try_complete_quest("quest_wood_wall")
	_quest.accept_quest("quest_slime_jelly")

	_inv.coins = 345
	_inv.set_active_hotbar(2)
	_save_mgr.player_hp = 63
	_save_mgr.current_map = "darklands"

	# Snapshot expected values
	var exp_slots: Array[Dictionary] = []
	for i in range(29):
		exp_slots.append(_inv.get_slot(i).duplicate(true))
	var exp_armor_id: String = _inv.get_armor_item_id()
	var exp_defense: int = _inv.get_total_defense()
	var exp_coins: int = _inv.coins
	var exp_hotbar: int = _inv.active_hotbar_index
	var exp_q1: String = _quest.get_quest_state("quest_wood_wall")
	var exp_q2: String = _quest.get_quest_state("quest_slime_jelly")

	# Save
	_assert(_save_mgr.save_game(TEST_SAVE_PATH), "save_game(TEST_SAVE_PATH) returns true")
	_assert(_save_mgr.has_save(TEST_SAVE_PATH), "has_save(TEST_SAVE_PATH) returns true after save")

	# Wipe in-memory state
	_inv.reset_to_starter()
	_quest.reset_quests()
	_save_mgr.player_hp = 100
	_save_mgr.current_map = "pixel_town"
	_assert_eq(_inv.coins, 20, "Memory wiped: coins reset to 20")
	_assert_eq(_inv.get_total_defense(), 0, "Memory wiped: defense reset to 0")
	_assert_eq(_quest.get_quest_state("quest_wood_wall"), "not_started", "Memory wiped: quest reset")

	# Load
	var loaded_sig: Array[bool] = [false]
	var on_loaded := func() -> void: loaded_sig[0] = true
	_event_bus.game_loaded.connect(on_loaded)

	_assert(_save_mgr.load_game(TEST_SAVE_PATH), "load_game(TEST_SAVE_PATH) returns true")
	_assert(loaded_sig[0], "EventBus.game_loaded emitted on load_game")
	_event_bus.game_loaded.disconnect(on_loaded)

	# Assert 100% round-trip equality
	var all_slots_match: bool = true
	for i in range(29):
		var got: Dictionary = _inv.get_slot(i)
		var exp: Dictionary = exp_slots[i]
		if exp.is_empty():
			if not got.is_empty():
				all_slots_match = false
				printerr("  Slot %d expected empty, got %s" % [i, str(got)])
		else:
			if String(got.get("item_id", "")) != String(exp.get("item_id", "")) or int(got.get("count", -1)) != int(exp.get("count", -2)):
				all_slots_match = false
				printerr("  Slot %d mismatch: expected %s, got %s" % [i, str(exp), str(got)])
	_assert(all_slots_match, "All 29 inventory slots match 100% after save/load round-trip")
	_assert_eq(_inv.get_armor_item_id(), exp_armor_id, "Armor slot restored after load_game")
	_assert_eq(_inv.get_total_defense(), exp_defense, "Defense == 3 restored after load_game")
	_assert_eq(_inv.coins, exp_coins, "Coins == 345 restored after load_game")
	_assert_eq(_inv.active_hotbar_index, exp_hotbar, "Active hotbar index == 2 restored after load_game")
	_assert_eq(_quest.get_quest_state("quest_wood_wall"), exp_q1, "quest_wood_wall state == completed restored")
	_assert_eq(_quest.get_quest_state("quest_slime_jelly"), exp_q2, "quest_slime_jelly state == active restored")
	_assert_eq(_save_mgr.player_hp, 63, "SaveManager.player_hp == 63 restored after load_game")
	_assert_eq(_save_mgr.current_map, "darklands", "SaveManager.current_map == darklands restored after load_game")

	# Cleanup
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
	print("\n[6] Entity Scene Instantiation & Contract Tests...")
	_inv.reset_to_starter()
	_quest.reset_quests()

	# 1. Player.tscn
	var ps_player := _load_packed_scene("res://scenes/entities/Player.tscn")
	if ps_player != null:
		var player: Node = ps_player.instantiate()
		root.add_child(player)
		await _wait_frames(2)
		_assert(player is CharacterBody2D, "Player root is CharacterBody2D")
		_assert(player.is_in_group("player"), "Player is in group 'player'")
		_assert("current_hp" in player and "max_hp" in player, "Player exposes current_hp & max_hp")
		_assert(player.has_method("heal"), "Player has heal()")
		_assert(player.has_method("take_damage"), "Player has take_damage()")
		_assert(player.has_method("set_spawn_position"), "Player has set_spawn_position()")
		if player.has_method("set_spawn_position"):
			player.set_spawn_position(Vector2(100, 100))
		var hp_before: int = int(player.get("current_hp"))
		if player.has_method("take_damage"):
			player.take_damage(15, 1.0, 0.0)
			var hp_after_dmg: int = int(player.get("current_hp"))
			_assert(hp_after_dmg < hp_before, "Player.take_damage reduces current_hp (%d -> %d)" % [hp_before, hp_after_dmg])
		if player.has_method("heal"):
			var hp_pre_heal: int = int(player.get("current_hp"))
			player.heal(10)
			_assert(int(player.get("current_hp")) > hp_pre_heal, "Player.heal increases current_hp")
		await _wait_frames(2)
		player.queue_free()
		await _wait_frames(2)

	# 2. ResourceNode.tscn
	var ps_res := _load_packed_scene("res://scenes/entities/ResourceNode.tscn")
	if ps_res != null:
		for rtype in ["tree", "poison_tree", "rock", "iron_rock", "herb"]:
			var rnode: Node = ps_res.instantiate()
			root.add_child(rnode)
			_assert(rnode.has_method("setup_resource"), "ResourceNode has setup_resource() for %s" % rtype)
			if rnode.has_method("setup_resource"):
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
		if loot.has_method("setup_loot"):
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
			_assert(mob.has_method("setup_monster"), "Monster has setup_monster()")
			_assert(mob.has_method("take_hit"), "Monster has take_hit()")
			if mob.has_method("setup_monster"):
				mob.setup_monster(mob_id)
			await _wait_frames(2)
			if mob.has_method("take_hit"):
				mob.take_hit(5, 1.0, 2, 1.0)
			await _wait_frames(2)
			mob.queue_free()
			await _wait_frames(2)

	# 6. BossVenomKing.tscn
	var ps_boss := _load_packed_scene("res://scenes/entities/BossVenomKing.tscn")
	if ps_boss != null:
		var boss_hp_sigs: Array[int] = [0]
		var on_boss_hp := func(_name: String, _cur: int, _mx: int, _vis: bool) -> void:
			boss_hp_sigs[0] += 1
		_event_bus.boss_hp_changed.connect(on_boss_hp)

		var boss: Node = ps_boss.instantiate()
		root.add_child(boss)
		_assert(boss is CharacterBody2D, "BossVenomKing root is CharacterBody2D")
		_assert(boss.is_in_group("monsters"), "BossVenomKing in group 'monsters'")
		_assert(boss.is_in_group("boss"), "BossVenomKing in group 'boss'")
		_assert(boss.has_method("setup_monster"), "BossVenomKing has setup_monster()")
		_assert(boss.has_method("take_hit"), "BossVenomKing has take_hit()")
		if boss.has_method("setup_monster"):
			boss.setup_monster("venom_king_boss")
		await _wait_frames(2)
		if boss.has_method("take_hit"):
			boss.take_hit(15, 1.0, 4, 2.0)
		await _wait_frames(2)
		_assert(boss_hp_sigs[0] > 0, "BossVenomKing emits EventBus.boss_hp_changed")
		_event_bus.boss_hp_changed.disconnect(on_boss_hp)
		boss.queue_free()
		await _wait_frames(2)


func _test_world_scenes() -> void:
	print("\n[7] World Map Scene Instantiation Tests...")
	for map_path in [
		"res://scenes/worlds/PixelTown.tscn",
		"res://scenes/worlds/Grasslands.tscn",
		"res://scenes/worlds/Darklands.tscn",
	]:
		var ps_world := _load_packed_scene(map_path)
		if ps_world == null:
			continue
		var world: Node = ps_world.instantiate()
		root.add_child(world)
		await _wait_frames(4)
		_assert(is_instance_valid(world) and world.get_child_count() > 0, "World instantiated with children: %s" % map_path)
		world.queue_free()
		await _wait_frames(2)


func _test_main_scene_and_transitions() -> void:
	print("\n[8] Main.tscn & Map Transition Integration Tests...")
	_inv.reset_to_starter()
	_quest.reset_quests()
	_save_mgr.player_hp = 100
	_save_mgr.current_map = "pixel_town"

	var ps_main := _load_packed_scene("res://scenes/Main.tscn")
	if ps_main == null:
		return

	var main_node: Node = ps_main.instantiate()
	root.add_child(main_node)
	await _wait_frames(4)

	_assert(get_nodes_in_group("player").size() >= 1, "Main.tscn spawns a player in group 'player'")
	_assert_eq(_save_mgr.current_map, "pixel_town", "Main starts on pixel_town")

	# Transition to Grasslands
	_event_bus.scene_change_requested.emit("grasslands")
	await _wait_frames(5)
	_assert_eq(_save_mgr.current_map, "grasslands", "scene_change_requested('grasslands') switches current_map")
	_assert(get_nodes_in_group("player").size() >= 1, "Player present after transitioning to grasslands")

	# Transition to Darklands
	_event_bus.scene_change_requested.emit("darklands")
	await _wait_frames(5)
	_assert_eq(_save_mgr.current_map, "darklands", "scene_change_requested('darklands') switches current_map")
	_assert(get_nodes_in_group("player").size() >= 1, "Player present after transitioning to darklands")
	_assert(get_nodes_in_group("boss").size() >= 1, "BossVenomKing present in Darklands")

	# Transition back to PixelTown
	_event_bus.scene_change_requested.emit("pixel_town")
	await _wait_frames(5)
	_assert_eq(_save_mgr.current_map, "pixel_town", "scene_change_requested('pixel_town') returns to pixel_town")
	_assert(get_nodes_in_group("player").size() >= 1, "Player present after returning to pixel_town")

	main_node.queue_free()
	await _wait_frames(3)


func _test_gameplay_and_ui_integration() -> void:
	print("\n[9] Deep Gameplay, Combat, Boss Kill & UI Modal Integration Tests...")
	_inv.reset_to_starter()
	_quest.reset_quests()
	_save_mgr.player_hp = 100
	_save_mgr.current_map = "pixel_town"

	# 1) Shield defense mitigation on Player.take_damage
	_inv.add_item("wood_shield", 1)
	var sh_idx: int = -1
	for i in range(29):
		if String(_inv.get_slot(i).get("item_id", "")) == "wood_shield":
			sh_idx = i
			break
	_inv.equip_armor_from_slot(sh_idx)
	_assert_eq(_inv.get_total_defense(), 3, "Defense == 3 before Player combat test")

	var arena := Node2D.new()
	root.add_child(arena)
	var ps_player := _load_packed_scene("res://scenes/entities/Player.tscn")
	if ps_player != null:
		var p: Node = ps_player.instantiate()
		arena.add_child(p)
		await _wait_frames(2)
		p.set("current_hp", 100)
		p.take_damage(10, 0.0, 0.0)
		_assert_eq(int(p.get("current_hp")), 93, "Wood shield reduces 10 raw damage to 7 (HP 100 -> 93)")
		p.queue_free()
		await _wait_frames(2)

	# 2) ResourceNode tool gating & loot spawning
	var harvested_types: Array[String] = []
	var on_harvest := func(rtype: String, _pos: Vector2) -> void:
		harvested_types.append(rtype)
	_event_bus.resource_harvested.connect(on_harvest)

	var ps_res := _load_packed_scene("res://scenes/entities/ResourceNode.tscn")
	if ps_res != null:
		var tree_node: Node = ps_res.instantiate()
		arena.add_child(tree_node)
		tree_node.setup_resource("tree")
		await _wait_frames(1)
		tree_node.hit_by_tool("pickaxe", 6, 0.0)
		_assert_eq(int(tree_node.get("current_hp")), 18, "Wrong tool (pickaxe on tree) deals 0 damage")
		tree_node.hit_by_tool("axe", 6, 0.0)
		tree_node.hit_by_tool("axe", 6, 0.0)
		tree_node.hit_by_tool("axe", 6, 0.0)
		await _wait_frames(2)
		_assert(harvested_types.has("tree"), "Chopping tree emits EventBus.resource_harvested('tree')")
		_assert(get_nodes_in_group("loot_drops").size() >= 1, "Depleted tree spawns LootDrop(s)")
	_event_bus.resource_harvested.disconnect(on_harvest)

	# Clear spawned loot before boss test
	for ld in get_nodes_in_group("loot_drops"):
		ld.queue_free()
	await _wait_frames(2)

	# 3) PlacedWall durability & destruction
	var ps_wall := _load_packed_scene("res://scenes/entities/PlacedWall.tscn")
	if ps_wall != null:
		var wall: Node = ps_wall.instantiate()
		arena.add_child(wall)
		await _wait_frames(1)
		wall.take_wall_damage(20)
		_assert_eq(int(wall.get("current_hp")), 30, "PlacedWall takes 20 damage (50 -> 30)")
		wall.take_wall_damage(30)
		await _wait_frames(2)
		_assert(not is_instance_valid(wall), "PlacedWall frees itself when durability hits 0")

	# 4) BossVenomKing lethal kill -> drops boss_core + 120 coins + hides boss bar
	var killed_mobs: Array[String] = []
	var last_boss_vis: Array[bool] = [true]
	var on_mob_kill := func(mid: String, _pos: Vector2) -> void:
		killed_mobs.append(mid)
	var on_boss_bar := func(_bn: String, _c: int, _m: int, vis: bool) -> void:
		last_boss_vis[0] = vis
	_event_bus.monster_killed.connect(on_mob_kill)
	_event_bus.boss_hp_changed.connect(on_boss_bar)

	var coins_before_boss: int = _inv.coins
	var ps_boss := _load_packed_scene("res://scenes/entities/BossVenomKing.tscn")
	if ps_boss != null:
		var boss: Node = ps_boss.instantiate()
		arena.add_child(boss)
		boss.setup_monster("venom_king_boss")
		await _wait_frames(1)
		boss.take_hit(240, 1.0)
		await _wait_frames(2)
		_assert(killed_mobs.has("venom_king_boss"), "Killing BossVenomKing emits monster_killed('venom_king_boss')")
		_assert_eq(last_boss_vis[0], false, "Killing BossVenomKing hides boss HP bar")
		_assert_eq(_inv.coins, coins_before_boss + 120, "Killing BossVenomKing grants 120 coins")
		var dropped_ids: Array[String] = []
		for ld in get_nodes_in_group("loot_drops"):
			dropped_ids.append(String(ld.get("item_id")))
		_assert(dropped_ids.has("boss_core"), "BossVenomKing drops boss_core")
		_assert(dropped_ids.has("venom_fang"), "BossVenomKing drops venom_fang")

	_event_bus.monster_killed.disconnect(on_mob_kill)
	_event_bus.boss_hp_changed.disconnect(on_boss_bar)
	arena.queue_free()
	await _wait_frames(2)

	# 5) Main.tscn UI Modal Interactions (Combo Book, NPC Quest/Shop Dialogs, Pause Menu)
	_inv.reset_to_starter()
	_inv.add_item("combo_book_1", 1)
	_inv.add_item("combo_scroll", 1)
	_quest.reset_quests()
	_save_mgr.player_hp = 100
	_save_mgr.current_map = "pixel_town"

	var ps_main := _load_packed_scene("res://scenes/Main.tscn")
	if ps_main != null:
		var main_node: Node = ps_main.instantiate()
		root.add_child(main_node)
		await _wait_frames(3)

		_event_bus.combo_book_opened.emit()
		await _wait_frames(2)
		_assert_eq(bool(get_meta("modal_open", false)), true, "combo_book_opened sets modal_open = true")

		var inv_modal: Node = main_node.get_node_or_null("UILayer/InventoryCraftModal")
		_assert(inv_modal != null and bool(inv_modal.visible), "InventoryCraftModal visible after combo_book_opened")
		if inv_modal != null:
			var tab_btn: Variant = inv_modal.get("_tab_book_btn")
			if tab_btn is Button:
				_assert(not String(tab_btn.text).contains("%%"), "Combo book tab button text has no unescaped '%%' (got: '%s')" % tab_btn.text)

		for npc_id in ["npc_guide", "npc_miffie", "npc_merchant"]:
			_event_bus.npc_interacted.emit(npc_id)
			await _wait_frames(2)
			var npc_modal: Node = main_node.get_node_or_null("UILayer/NpcDialogModal")
			_assert(npc_modal != null and bool(npc_modal.visible), "NpcDialogModal visible for %s" % npc_id)
			_assert_eq(bool(get_meta("modal_open", false)), true, "modal_open == true while talking to %s" % npc_id)

		# Map switch closes modals and resets modal_open
		_event_bus.scene_change_requested.emit("pixel_town")
		await _wait_frames(4)
		_assert_eq(bool(get_meta("modal_open", false)), false, "Map transition closes modals and clears modal_open")

		main_node.queue_free()
		await _wait_frames(3)

