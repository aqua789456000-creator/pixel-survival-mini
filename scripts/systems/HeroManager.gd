extends Node
## 8-Hero Character Roster & Diverse Unlock Manager (v2.0 PC-First Overhaul).
## Supports 6+ distinct unlock methods:
##  - Starter free duo (suit_man, nurse)
##  - Coin recruitment (cavemun - 180 coins)
##  - Boss defeat triggers (backstreet <- rexy_boss, dark_knight <- venom_king_boss)
##  - Quest completion trigger (pirate <- miffie_jelly)
##  - Treasure chest milestone (soldier <- 2 chests opened)
##  - Hidden underground shrine discovery OR Survival Token exchange (ninja)

const DEFAULT_HERO_ID: String = "suit_man"
const STARTER_HEROES: Array[String] = ["suit_man", "nurse"]

var active_hero_id: String = DEFAULT_HERO_ID
var unlocked_heroes: Array[String] = ["suit_man", "nurse"]
var chests_opened_count: int = 0
var discovered_secrets: Array[String] = []
var defeated_bosses: Array[String] = []


func _ready() -> void:
	if not EventBus.monster_killed.is_connected(_on_monster_killed):
		EventBus.monster_killed.connect(_on_monster_killed)
	if not EventBus.quest_updated.is_connected(_on_quest_updated):
		EventBus.quest_updated.connect(_on_quest_updated)
	if not EventBus.chest_opened.is_connected(_on_chest_opened):
		EventBus.chest_opened.connect(_on_chest_opened)
	if not EventBus.secret_area_discovered.is_connected(_on_secret_area_discovered):
		EventBus.secret_area_discovered.connect(_on_secret_area_discovered)


func reset_heroes() -> void:
	active_hero_id = DEFAULT_HERO_ID
	unlocked_heroes = STARTER_HEROES.duplicate()
	chests_opened_count = 0
	discovered_secrets.clear()
	defeated_bosses.clear()
	EventBus.hero_changed.emit(active_hero_id)


func get_active_hero_id() -> String:
	return active_hero_id


func get_active_hero_def() -> Dictionary:
	var def: Dictionary = DataRegistry.get_hero(active_hero_id)
	if def.is_empty():
		def = DataRegistry.get_hero(DEFAULT_HERO_ID)
	if def.is_empty():
		return {
			"id": DEFAULT_HERO_ID,
			"name": "西装男",
			"base_hp": 5,
			"base_mp": 5,
			"base_stamina": 5,
			"atk_bonus": 0,
			"def_bonus": 0,
			"speed_mult": 1.0,
			"attack_speed_mult": 1.0,
			"crit_chance": 0.16,
			"harvest_mult": 1.0,
			"knockback_mult": 1.0,
			"coin_mult": 1.0,
			"heal_bonus": 0,
			"poison_immune": false,
			"bonus_loot": false,
			"sprite_sheet": "res://assets/sprites/hero_suit_man_sheet.png"
		}
	return def


func is_unlocked(hero_id: String) -> bool:
	return unlocked_heroes.has(hero_id)


func get_unlocked_count() -> int:
	return unlocked_heroes.size()


func get_total_hero_count() -> int:
	return maxi(1, DataRegistry.get_all_heroes().size())


func get_active_base_hp() -> int:
	return maxi(1, int(get_active_hero_def().get("base_hp", 5)))


func get_active_base_mp() -> int:
	return maxi(1, int(get_active_hero_def().get("base_mp", 5)))


func get_active_base_stamina() -> int:
	return maxi(3, int(get_active_hero_def().get("base_stamina", 5)))


func get_active_attack_bonus() -> int:
	return int(get_active_hero_def().get("atk_bonus", 0))


func get_active_defense_bonus() -> int:
	return int(get_active_hero_def().get("def_bonus", 0))


func get_speed_multiplier() -> float:
	return float(get_active_hero_def().get("speed_mult", 1.0))


func get_attack_speed_multiplier() -> float:
	return maxf(0.5, float(get_active_hero_def().get("attack_speed_mult", 1.0)))


func get_crit_chance() -> float:
	return clampf(float(get_active_hero_def().get("crit_chance", 0.16)), 0.05, 0.75)


func get_harvest_multiplier() -> float:
	return maxf(1.0, float(get_active_hero_def().get("harvest_mult", 1.0)))


func get_knockback_multiplier() -> float:
	return maxf(0.5, float(get_active_hero_def().get("knockback_mult", 1.0)))


func get_coin_multiplier() -> float:
	return maxf(1.0, float(get_active_hero_def().get("coin_mult", 1.0)))


func get_heal_bonus() -> int:
	return int(get_active_hero_def().get("heal_bonus", 0))


func is_poison_immune() -> bool:
	return bool(get_active_hero_def().get("poison_immune", false))


func has_bonus_loot() -> bool:
	return bool(get_active_hero_def().get("bonus_loot", false))


func select_hero(hero_id: String) -> bool:
	if not is_unlocked(hero_id):
		return false
	if DataRegistry.get_hero(hero_id).is_empty():
		return false
	active_hero_id = hero_id
	EventBus.hero_changed.emit(active_hero_id)
	return true


func unlock_hero(hero_id: String, reason: String = "") -> bool:
	if DataRegistry.get_hero(hero_id).is_empty():
		return false
	if unlocked_heroes.has(hero_id):
		return false
	unlocked_heroes.append(hero_id)
	var def: Dictionary = DataRegistry.get_hero(hero_id)
	var hero_name: String = String(def.get("name", hero_id))
	AudioManager.play_sfx("sfx_quest_done")
	var suffix: String = ("（%s）" % reason) if not reason.is_empty() else ""
	EventBus.toast_requested.emit("★ 新人物解锁：【%s】%s 按 C 随时切换！" % [hero_name, suffix])
	EventBus.hero_unlocked.emit(hero_id)
	return true


func buy_hero_with_coins(hero_id: String) -> Dictionary:
	var def: Dictionary = DataRegistry.get_hero(hero_id)
	if def.is_empty():
		return {"ok": false, "message": "未知角色"}
	if is_unlocked(hero_id):
		return {"ok": false, "message": "该角色已解锁"}
	if String(def.get("unlock_type", "")) != "coins":
		return {"ok": false, "message": "该角色需通过特定玩法解锁"}
	var cost: int = int(def.get("unlock_cost", 180))
	if not InventoryManager.spend_coins(cost):
		return {"ok": false, "message": "像素币不足（需要 %d 币）" % cost}
	unlock_hero(hero_id, "金币招募")
	select_hero(hero_id)
	return {"ok": true, "message": "已招募并切换为【%s】！" % String(def.get("name", hero_id))}


func unlock_hero_with_tokens(hero_id: String) -> Dictionary:
	var def: Dictionary = DataRegistry.get_hero(hero_id)
	if def.is_empty():
		return {"ok": false, "message": "未知角色"}
	if is_unlocked(hero_id):
		return {"ok": false, "message": "该角色已解锁"}
	var token_cost: int = int(def.get("unlock_token_cost", 0))
	if token_cost <= 0:
		return {"ok": false, "message": "该角色不支持生存币兑换"}
	if InventoryManager.count_item("survival_token") < token_cost:
		return {"ok": false, "message": "生存币不足（需要 %d 枚生存币）" % token_cost}
	if not InventoryManager.remove_item("survival_token", token_cost):
		return {"ok": false, "message": "扣除生存币失败"}
	unlock_hero(hero_id, "生存币兑换")
	select_hero(hero_id)
	return {"ok": true, "message": "已兑换并切换为【%s】！" % String(def.get("name", hero_id))}


func get_unlock_progress_text(hero_id: String) -> String:
	var def: Dictionary = DataRegistry.get_hero(hero_id)
	if def.is_empty():
		return ""
	if is_unlocked(hero_id):
		return "已解锁"
	var utype: String = String(def.get("unlock_type", ""))
	match utype:
		"coins":
			var cost: int = int(def.get("unlock_cost", 180))
			return "需 %d 像素币（当前 %d）" % [cost, InventoryManager.coins]
		"boss_kill":
			return String(def.get("unlock_desc", "击败指定 Boss 解锁"))
		"quest_complete":
			return String(def.get("unlock_desc", "完成指定任务解锁"))
		"chest_count":
			var need: int = int(def.get("unlock_count", 2))
			return "开启宝箱进度：%d / %d" % [mini(chests_opened_count, need), need]
		"secret_or_token":
			var need_tok: int = int(def.get("unlock_token_cost", 2))
			var have_tok: int = InventoryManager.count_item("survival_token")
			return "探秘像素镇地下祭坛 或 生存币 %d/%d" % [mini(have_tok, need_tok), need_tok]
		_:
			return String(def.get("unlock_desc", "特殊方式解锁"))


func _on_monster_killed(monster_id: String, _world_pos: Vector2) -> void:
	if not defeated_bosses.has(monster_id) and monster_id.ends_with("_boss"):
		defeated_bosses.append(monster_id)
	for def in DataRegistry.get_hero_list_ordered():
		var hid: String = String(def.get("id", ""))
		if is_unlocked(hid):
			continue
		if String(def.get("unlock_type", "")) == "boss_kill" and String(def.get("unlock_target", "")) == monster_id:
			var mdef: Dictionary = DataRegistry.get_monster(monster_id)
			var mname: String = String(mdef.get("name", monster_id))
			unlock_hero(hid, "讨伐 %s" % mname)


func _on_quest_updated(quest_id: String, new_state: String) -> void:
	if new_state != "completed":
		return
	for def in DataRegistry.get_hero_list_ordered():
		var hid: String = String(def.get("id", ""))
		if is_unlocked(hid):
			continue
		if String(def.get("unlock_type", "")) == "quest_complete" and String(def.get("unlock_target", "")) == quest_id:
			unlock_hero(hid, "任务奖励")


func _on_chest_opened(_chest_tier: String) -> void:
	chests_opened_count += 1
	for def in DataRegistry.get_hero_list_ordered():
		var hid: String = String(def.get("id", ""))
		if is_unlocked(hid):
			continue
		if String(def.get("unlock_type", "")) == "chest_count":
			var need: int = int(def.get("unlock_count", 2))
			if chests_opened_count >= need:
				unlock_hero(hid, "寻宝达人 %d/%d" % [chests_opened_count, need])


func _on_secret_area_discovered(area_id: String) -> void:
	if not discovered_secrets.has(area_id):
		discovered_secrets.append(area_id)
	for def in DataRegistry.get_hero_list_ordered():
		var hid: String = String(def.get("id", ""))
		if is_unlocked(hid):
			continue
		var utype: String = String(def.get("unlock_type", ""))
		if utype in ["secret", "secret_or_token"] and String(def.get("unlock_target", "")) == area_id:
			unlock_hero(hid, "发现地下密室秘坛")


func serialize() -> Dictionary:
	return {
		"active_hero_id": active_hero_id,
		"unlocked_heroes": unlocked_heroes.duplicate(),
		"chests_opened_count": chests_opened_count,
		"discovered_secrets": discovered_secrets.duplicate(),
		"defeated_bosses": defeated_bosses.duplicate()
	}


func deserialize(data: Dictionary) -> void:
	unlocked_heroes = STARTER_HEROES.duplicate()
	var raw_unlocked: Variant = data.get("unlocked_heroes", [])
	if raw_unlocked is Array:
		for entry in raw_unlocked:
			var hid: String = String(entry)
			if not hid.is_empty() and not unlocked_heroes.has(hid):
				unlocked_heroes.append(hid)
	var raw_active: String = String(data.get("active_hero_id", DEFAULT_HERO_ID))
	active_hero_id = raw_active if unlocked_heroes.has(raw_active) else DEFAULT_HERO_ID
	chests_opened_count = maxi(0, int(data.get("chests_opened_count", 0)))
	discovered_secrets.clear()
	var raw_sec: Variant = data.get("discovered_secrets", [])
	if raw_sec is Array:
		for s in raw_sec:
			var sid: String = String(s)
			if not sid.is_empty() and not discovered_secrets.has(sid):
				discovered_secrets.append(sid)
	defeated_bosses.clear()
	var raw_boss: Variant = data.get("defeated_bosses", [])
	if raw_boss is Array:
		for b in raw_boss:
			var bid: String = String(b)
			if not bid.is_empty() and not defeated_bosses.has(bid):
				defeated_bosses.append(bid)
	EventBus.hero_changed.emit(active_hero_id)
