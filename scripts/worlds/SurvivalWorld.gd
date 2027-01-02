extends "res://scripts/worlds/WorldBase.gd"
## Survival World (survival): 1600px day/night defense corridor (35s day harvest & trap building, 35s dual-side night horde!).

const SURVIVAL_WIDTH: float = 1600.0
const DAY_DURATION: float = 35.0
const NIGHT_DURATION: float = 35.0
const MAX_NIGHT_MOBS: int = 10

var is_night: bool = false
var phase_timer: float = DAY_DURATION
var nights_survived: int = 0

var _night_spawn_timer: float = 2.0
var _hud_emit_acc: float = 0.0
var _night_mobs: Array[Node] = []
var _world_modulate: CanvasModulate = null
var _sky_overlay: ColorRect = null


func _ready() -> void:
	super._ready()
	_emit_survival_status()
	EventBus.toast_requested.emit("★ 昼夜生存战开始！趁白天采集并布置木墙、地刺与弩塔！")


func _exit_tree() -> void:
	super._exit_tree()
	EventBus.survival_status_changed.emit(false, 0.0, 0, false)


func _build_world() -> void:
	map_id = "survival"
	build_world_bounds(SURVIVAL_WIDTH)

	# Warm daylight base sky bands
	build_sky_bands([
		{"y": -48.0, "h": 92.0, "color": Color("#4687d8")},
		{"y": 44.0, "h": 72.0, "color": Color("#79bff5")},
		{"y": 116.0, "h": 58.0, "color": Color("#b4e2f7")},
		{"y": 174.0, "h": 46.0, "color": Color("#e4f5e0")}
	])

	# Night sky darkening overlay inside backdrop
	_sky_overlay = ColorRect.new()
	_sky_overlay.position = Vector2(-64.0, -48.0)
	_sky_overlay.size = Vector2(SURVIVAL_WIDTH + 128.0, 270.0)
	_sky_overlay.color = Color(0.05, 0.07, 0.22, 0.0)
	_sky_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg_root.add_child(_sky_overlay)

	# Subtle CanvasModulate for crisp Day/Night atmosphere shift
	_world_modulate = CanvasModulate.new()
	_world_modulate.name = "DayNightTint"
	_world_modulate.color = Color.WHITE
	add_child(_world_modulate)

	# Distant hills & clouds
	for cx in [120.0, 420.0, 740.0, 1080.0, 1380.0]:
		add_pixel_cloud(cx, 38.0 + float(int(cx) % 24), 54.0, Color("#f4faff"))
	for hx in [0.0, 260.0, 560.0, 860.0, 1160.0, 1420.0]:
		add_distant_hill(hx, 220.0, 46.0, Color("#3e7c58"))

	# Wide flat defense corridor ground + raised flanking stone bunkers for multi-level defenses
	build_ground(
		0.0,
		SURVIVAL_WIDTH,
		"res://assets/sprites/tile_grass_top.png",
		"res://assets/sprites/tile_dirt.png",
		Color("#38b764"),
		Color("#684732")
	)
	build_solid_block(330.0, 184.0, 112.0, 32.0, "res://assets/sprites/tile_grass_top.png", "res://assets/sprites/tile_dirt.png", Color("#38b764"), Color("#684732"), true)
	build_solid_block(1158.0, 184.0, 112.0, 32.0, "res://assets/sprites/tile_grass_top.png", "res://assets/sprites/tile_dirt.png", Color("#38b764"), Color("#684732"), true)

	# Multi-tier central outpost lookout platforms (ideal for elevated arrow turrets!)
	build_one_way_platform(610.0, 168.0, 108.0, "res://assets/sprites/tile_wood_platform.png", Color("#a86a3a"))
	build_one_way_platform(882.0, 168.0, 108.0, "res://assets/sprites/tile_wood_platform.png", Color("#a86a3a"))
	build_one_way_platform(728.0, 122.0, 144.0, "res://assets/sprites/tile_wood_platform.png", Color("#a86a3a"))

	# Center Camp Banner
	add_world_banner(
		Vector2(800.0, 48.0),
		"★ 昼夜生存防线 · 立体营地 ★",
		"白天 35s 采集/建木墙·地刺·弩塔 | 撑过天亮赢 生存币(2枚可换影忍!)",
		260.0,
		Color("#63c74d")
	)

	# Center camp return portal -> Pixel Town
	spawn_portal(
		Vector2(800.0, GROUND_Y),
		"pixel_town",
		"返回像素镇",
		"res://assets/sprites/portal_town.png",
		Color("#41a6f6")
	)

	# Abundant daytime resources on both wings & raised cliffs (fast 14s respawn)
	var resource_spawns: Array = [
		{"pos": Vector2(180.0, GROUND_Y), "type": "tree"},
		{"pos": Vector2(260.0, GROUND_Y), "type": "rock"},
		{"pos": Vector2(386.0, 184.0), "type": "coal_rock"},
		{"pos": Vector2(490.0, GROUND_Y), "type": "iron_rock"},
		{"pos": Vector2(548.0, GROUND_Y), "type": "herb"},
		{"pos": Vector2(660.0, 168.0), "type": "pot"},
		{"pos": Vector2(936.0, 168.0), "type": "pot"},
		{"pos": Vector2(1048.0, GROUND_Y), "type": "herb"},
		{"pos": Vector2(1110.0, GROUND_Y), "type": "iron_rock"},
		{"pos": Vector2(1214.0, 184.0), "type": "coal_rock"},
		{"pos": Vector2(1340.0, GROUND_Y), "type": "rock"},
		{"pos": Vector2(1420.0, GROUND_Y), "type": "tree"}
	]
	for rs in resource_spawns:
		register_resource_spawn(rs["pos"], String(rs["type"]), 14.0)

	# Spawn player at center camp
	spawn_player(Vector2(760.0, GROUND_Y - 24.0))


func _process(delta: float) -> void:
	super._process(delta)
	advance_survival_time(delta)


func advance_survival_time(delta: float) -> void:
	if delta <= 0.0:
		return
	_prune_night_mobs()

	phase_timer -= delta
	if phase_timer <= 0.0:
		if not is_night:
			_enter_night_phase()
		else:
			_complete_night_and_enter_day()

	# Smoothly blend day/night atmosphere
	var target_tint: Color = Color("#7a8bc4") if is_night else Color.WHITE
	var target_sky_alpha: float = 0.72 if is_night else 0.0
	if is_instance_valid(_world_modulate):
		_world_modulate.color = _world_modulate.color.lerp(target_tint, clampf(delta * 2.5, 0.0, 1.0))
	if is_instance_valid(_sky_overlay):
		_sky_overlay.color.a = lerpf(_sky_overlay.color.a, target_sky_alpha, clampf(delta * 2.5, 0.0, 1.0))

	if is_night:
		_night_spawn_timer -= delta
		if _night_spawn_timer <= 0.0:
			_spawn_dual_edge_horde()
			_night_spawn_timer = maxf(2.4, 4.6 - float(nights_survived) * 0.4)

	_hud_emit_acc += delta
	if _hud_emit_acc >= 0.25:
		_hud_emit_acc = 0.0
		_emit_survival_status()


func _enter_night_phase() -> void:
	is_night = true
	phase_timer = NIGHT_DURATION
	_night_spawn_timer = 1.6
	AudioManager.play_sfx("sfx_boss_warning")
	EventBus.toast_requested.emit("● 第 %d 夜降临！左右双侧怪潮正在逼近！" % (nights_survived + 1))
	_spawn_dual_edge_horde()
	_emit_survival_status()


func _complete_night_and_enter_day() -> void:
	is_night = false
	phase_timer = DAY_DURATION
	nights_survived += 1
	AudioManager.play_sfx("sfx_quest_done")

	# Dawn rewards: +5 HP, 60 * nights_survived coins, coal x2, survival_token x1
	var coin_reward: int = 60 * nights_survived
	InventoryManager.add_coins(coin_reward)
	InventoryManager.add_item("coal", 2)
	InventoryManager.add_item("survival_token", 1)
	if is_instance_valid(player) and player.has_method("heal"):
		player.heal(5)

	EventBus.toast_requested.emit("★ 成功撑过第 %d 夜！+%d币 +1生存币 +2煤炭 +5HP" % [nights_survived, coin_reward])
	_emit_survival_status()


func _spawn_dual_edge_horde() -> void:
	var mob_id_left: String = _pick_night_mob_id(0)
	var mob_id_right: String = _pick_night_mob_id(1)
	if _night_mobs.size() < MAX_NIGHT_MOBS:
		var ml: Node2D = spawn_monster(Vector2(56.0, GROUND_Y - 22.0), mob_id_left)
		if ml != null:
			if "relentless_aggro" in ml:
				ml.relentless_aggro = true
			_night_mobs.append(ml)
	if _night_mobs.size() < MAX_NIGHT_MOBS:
		var mr: Node2D = spawn_monster(Vector2(SURVIVAL_WIDTH - 56.0, GROUND_Y - 22.0), mob_id_right)
		if mr != null:
			if "relentless_aggro" in mr:
				mr.relentless_aggro = true
			_night_mobs.append(mr)


func _pick_night_mob_id(side_offset: int) -> String:
	if nights_survived <= 0:
		return "green_slime" if ((_night_mobs.size() + side_offset) % 2 == 0) else "grass_beetle"
	if nights_survived == 1:
		return "grass_beetle" if ((_night_mobs.size() + side_offset) % 2 == 0) else "venom_slime"
	return "venom_slime"


func _prune_night_mobs() -> void:
	for i in range(_night_mobs.size() - 1, -1, -1):
		if not is_instance_valid(_night_mobs[i]):
			_night_mobs.remove_at(i)


func _emit_survival_status() -> void:
	EventBus.survival_status_changed.emit(is_night, maxf(0.0, phase_timer), nights_survived, true)
