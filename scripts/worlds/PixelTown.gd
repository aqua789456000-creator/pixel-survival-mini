extends "res://scripts/worlds/WorldBase.gd"
## Authentic Multi-Layer Pixel Town (pixel_town): 4 Vertical Strata Safe Hub
## - Stratum 1 (Sky Sanctuary y=56): Silver & Gold Treasure Chests
## - Stratum 2 (Mid Terraces y=136): West Balcony & East Furnace Workshop
## - Stratum 3 (Ground Plaza y=216): Brutus, Hero Statue Shrine, Portal Keeper + Dynamic Portal,
##   Miffie, Merchant, Pet Incubator, West Cellar Hatch Bridge, & East Breakable Cracked Stone Wall!
## - Stratum 4 (Secret Underground Cavern y=376): Ceramic Pots, Hidden Basement Chest, &
##   Shinobi Secret Shrine (discovering unlocks Ninja hero!)

const TOWN_WIDTH: float = 1120.0
const CAVE_FLOOR_Y: float = 376.0
const FURNACE_IDLE_TEX: String = "res://assets/sprites/prop_furnace_idle.png"
const FURNACE_LIT_TEX: String = "res://assets/sprites/prop_furnace_lit.png"

var _furnace_station: Dictionary = {}
var _incubator_station: Dictionary = {}
var _ninja_shrine_station: Dictionary = {}
var _furnace_is_lit: bool = false


func _ready() -> void:
	super._ready()
	EventBus.smelting_changed.connect(_refresh_station_visuals)
	EventBus.pet_changed.connect(_on_pet_changed)
	EventBus.egg_hatched.connect(_on_pet_changed)
	EventBus.hero_unlocked.connect(_on_hero_unlocked)
	EventBus.game_loaded.connect(_refresh_station_visuals)
	_refresh_station_visuals()


func _exit_tree() -> void:
	super._exit_tree()
	if EventBus.smelting_changed.is_connected(_refresh_station_visuals):
		EventBus.smelting_changed.disconnect(_refresh_station_visuals)
	if EventBus.pet_changed.is_connected(_on_pet_changed):
		EventBus.pet_changed.disconnect(_on_pet_changed)
	if EventBus.egg_hatched.is_connected(_on_pet_changed):
		EventBus.egg_hatched.disconnect(_on_pet_changed)
	if EventBus.hero_unlocked.is_connected(_on_hero_unlocked):
		EventBus.hero_unlocked.disconnect(_on_hero_unlocked)
	if EventBus.game_loaded.is_connected(_refresh_station_visuals):
		EventBus.game_loaded.disconnect(_refresh_station_visuals)


func _build_world() -> void:
	map_id = "pixel_town"
	enable_ambient_day_night = true
	cam_limit_top = -150
	cam_limit_bottom = 442
	build_world_bounds(TOWN_WIDTH, -240.0, 520.0)

	# Bright sunlit sky bands
	build_sky_bands([
		{"y": -140.0, "h": 178.0, "color": Color("#4682dc")},
		{"y": 38.0, "h": 76.0, "color": Color("#7cb7f7")},
		{"y": 114.0, "h": 60.0, "color": Color("#b2dcfb")},
		{"y": 174.0, "h": 50.0, "color": Color("#dcf2ff")}
	])

	# Fluffy pixel clouds across town sky
	add_pixel_cloud(52.0, -28.0, 56.0, Color("#ffffff"))
	add_pixel_cloud(260.0, -12.0, 66.0, Color("#f7fbff"))
	add_pixel_cloud(490.0, 14.0, 58.0, Color("#ffffff"))
	add_pixel_cloud(710.0, -18.0, 62.0, Color("#f4faff"))
	add_pixel_cloud(940.0, 16.0, 52.0, Color("#ffffff"))

	# Distant green village hills
	add_distant_hill(0.0, 220.0, 48.0, Color("#589e64"))
	add_distant_hill(210.0, 240.0, 62.0, Color("#498b57"))
	add_distant_hill(460.0, 240.0, 52.0, Color("#589e64"))
	add_distant_hill(700.0, 230.0, 58.0, Color("#498b57"))
	add_distant_hill(910.0, 220.0, 46.0, Color("#589e64"))

	# Underground Cavern dark stone backdrop (extends up to y=216 so drop shafts show crisp cave masonry!)
	build_cave_backdrop(152.0, GROUND_Y, 896.0, 166.0)
	for lx in [264.0, 382.0, 444.0, 760.0, 952.0]:
		add_underground_lantern(Vector2(lx, 312.0), Color("#73eff7") if lx == 760.0 else Color("#feae34"))

	# Cozy town houses, trees & warm street lanterns
	add_prop_sprite(Vector2(142.0, GROUND_Y), "res://assets/sprites/prop_town_house.png", Vector2(64.0, 48.0), Color("#b86f50"))
	add_prop_sprite(Vector2(525.0, GROUND_Y), "res://assets/sprites/prop_town_house.png", Vector2(64.0, 48.0), Color("#a25a40"))
	add_prop_sprite(Vector2(760.0, GROUND_Y), "res://assets/sprites/prop_town_house.png", Vector2(64.0, 48.0), Color("#b86f50"))
	add_prop_sprite(Vector2(42.0, GROUND_Y), "res://assets/sprites/res_tree.png", Vector2(32.0, 48.0), Color("#38b764"))
	add_prop_sprite(Vector2(1060.0, GROUND_Y), "res://assets/sprites/res_tree.png", Vector2(32.0, 48.0), Color("#38b764"))
	for lx in [118.0, 326.0, 508.0, 646.0, 868.0]:
		_add_town_lamp(Vector2(lx, GROUND_Y))

	# Stratum 3: Cobblestone Plaza split for 2 vertical basement shafts (height=76 -> ceiling at y=292)
	build_solid_block(0.0, GROUND_Y, 232.0, 76.0, "res://assets/sprites/tile_town_stone.png", "res://assets/sprites/tile_cave_stone.png", Color("#7a8499"), Color("#3a4466"), true)
	build_bridge(232.0, GROUND_Y, 64.0)  # West Cellar Hatch (S + Space to drop down!)
	build_solid_block(296.0, GROUND_Y, 624.0, 76.0, "res://assets/sprites/tile_town_stone.png", "res://assets/sprites/tile_cave_stone.png", Color("#7a8499"), Color("#3a4466"), true)
	build_bridge(920.0, GROUND_Y, 64.0)  # East Secret Shaft Bridge (guarded by cracked stone wall!)
	build_solid_block(984.0, GROUND_Y, 136.0, 76.0, "res://assets/sprites/tile_town_stone.png", "res://assets/sprites/tile_cave_stone.png", Color("#7a8499"), Color("#3a4466"), true)

	# Authentic Pixel Town East Breakable Cracked Stone Wall!
	spawn_breakable_secret_wall(
		Vector2(908.0, GROUND_Y),
		24,
		"★ 东侧裂缝石墙已击碎！可从此处直通地下影忍密室！"
	)

	# Stratum 4: Underground Cavern Walls, Floor & Easy Shaft Climbing Rungs
	build_solid_block(0.0, 292.0, 160.0, 184.0, "res://assets/sprites/tile_cave_stone.png", "res://assets/sprites/tile_cave_stone.png", Color("#3a4466"), Color("#262b44"), false)
	build_solid_block(1040.0, 292.0, 80.0, 184.0, "res://assets/sprites/tile_cave_stone.png", "res://assets/sprites/tile_cave_stone.png", Color("#3a4466"), Color("#262b44"), false)
	build_solid_block(0.0, CAVE_FLOOR_Y, TOWN_WIDTH, 100.0, "res://assets/sprites/tile_cave_stone.png", "res://assets/sprites/tile_cave_stone.png", Color("#5a6988"), Color("#262b44"), true)
	for shaft_x in [240.0, 928.0]:
		for rung_y in [334.0, 294.0, 254.0]:
			build_one_way_platform(shaft_x, rung_y, 48.0, "res://assets/sprites/tile_wood_platform.png", Color("#a86a3a"))

	# Stratum 2: Mid Terraces (West Balcony & East Furnace Workshop)
	build_one_way_platform(220.0, 176.0, 64.0, "res://assets/sprites/tile_wood_platform.png", Color("#a86a3a"))
	build_one_way_platform(44.0, 136.0, 212.0, "res://assets/sprites/tile_wood_platform.png", Color("#a86a3a"))

	build_one_way_platform(644.0, 176.0, 64.0, "res://assets/sprites/tile_wood_platform.png", Color("#a86a3a"))
	build_one_way_platform(708.0, 136.0, 240.0, "res://assets/sprites/tile_wood_platform.png", Color("#a86a3a"))

	# Stratum 1: Sky Treasure Sanctuary (reached via stepping cloud deck at y=96!)
	build_one_way_platform(236.0, 96.0, 64.0, "res://assets/sprites/tile_wood_platform.png", Color("#a86a3a"))
	build_one_way_platform(44.0, 56.0, 196.0, "res://assets/sprites/tile_wood_platform.png", Color("#a86a3a"))

	# Crisp non-intrusive strata markers
	add_world_banner(Vector2(142.0, 0.0), "★ 云端宝库 · 银/金钥匙开箱", "", 126.0, Color("#7ecbff"))
	add_world_banner(Vector2(828.0, 82.0), "★ 锻造高台 · 熔炉与守门人", "", 126.0, Color("#ff9f43"))
	add_world_banner(Vector2(580.0, 304.0), "◆ 像素镇地下密室 · 探寻影忍秘坛 ◆", "", 168.0, Color("#73eff7"))

	# Ground Plaza NPCs & Stations (West -> East)
	spawn_npc(Vector2(92.0, GROUND_Y), "npc_guide", "生存导师 Brutus", "res://assets/sprites/npc_guide.png", Color("#41a6f6"))

	spawn_station(
		Vector2(182.0, GROUND_Y),
		"hero_shrine",
		"英雄圣坛(C)",
		"res://assets/sprites/prop_hero_shrine.png",
		Color("#feae34"),
		func() -> void: EventBus.hero_modal_requested.emit()
	)

	spawn_npc(
		Vector2(382.0, GROUND_Y),
		"npc_portal_keeper",
		"传送门守卫",
		"res://assets/sprites/npc_portal_keeper.png",
		Color("#3ec6ff"),
		func() -> void: EventBus.world_selector_requested.emit()
	)

	spawn_dynamic_portal(Vector2(464.0, GROUND_Y))

	spawn_npc(Vector2(574.0, GROUND_Y), "npc_miffie", "米菲 Miffie", "res://assets/sprites/npc_miffie.png", Color("#ff77a8"))
	spawn_npc(Vector2(692.0, GROUND_Y), "npc_merchant", "杂货商人", "res://assets/sprites/npc_merchant.png", Color("#feae34"))

	_incubator_station = spawn_station(
		Vector2(804.0, GROUND_Y),
		"incubator",
		"宠物孵化巢",
		"res://assets/sprites/prop_incubator.png",
		Color("#7bc96f"),
		func() -> void: EventBus.smelt_modal_requested.emit("pet")
	)

	# Stratum 1: Sky Treasure Sanctuary Chests
	spawn_treasure_chest(Vector2(92.0, 56.0), "town_silver_chest", "silver")
	spawn_treasure_chest(Vector2(190.0, 56.0), "town_gold_chest", "gold")

	# Stratum 2: West Balcony pots & East Furnace Workshop
	register_resource_spawn(Vector2(118.0, 136.0), "pot", 30.0)
	spawn_npc(Vector2(762.0, 136.0), "npc_gatekeeper", "熔炉守门人", "res://assets/sprites/npc_gatekeeper.png", Color("#d87f3b"))
	_furnace_station = spawn_station(
		Vector2(868.0, 136.0),
		"furnace",
		"冶炼熔炉",
		FURNACE_IDLE_TEX,
		Color("#c45d35"),
		func() -> void: EventBus.smelt_modal_requested.emit("smelt")
	)

	# Stratum 4: Underground Secret Chamber — Pots, Free Secret Chest & Shinobi Shrine!
	for px in [210.0, 488.0, 622.0, 884.0]:
		register_resource_spawn(Vector2(px, CAVE_FLOOR_Y), "pot", 35.0)
	spawn_treasure_chest(Vector2(382.0, CAVE_FLOOR_Y), "town_underground_chest", "free_reward")

	_ninja_shrine_station = spawn_station(
		Vector2(760.0, CAVE_FLOOR_Y),
		"ninja_shrine",
		"影忍秘坛",
		"res://assets/sprites/prop_ninja_shrine.png",
		Color("#73eff7"),
		func() -> void: _on_ninja_shrine_interacted()
	)

	# Spawn player right in the sunlit plaza beside the Cellar Hatch & Portal Keeper!
	spawn_player(Vector2(318.0, GROUND_Y - 24.0))


func _on_ninja_shrine_interacted() -> void:
	if not HeroManager.is_unlocked("ninja"):
		EventBus.secret_area_discovered.emit("town_underground_shrine")
		EntityVFX.spawn_hit_sparks(interact_root, Vector2(760.0, CAVE_FLOOR_Y - 22.0), Color("#73eff7"), Color("#fee761"), 18, 0.0, 125.0)
	else:
		EventBus.toast_requested.emit("影忍之力已觉醒！正在打开人物切换界面...")
		EventBus.hero_modal_requested.emit()


func _on_hero_unlocked(_hero_id: String) -> void:
	_refresh_station_visuals()


func _on_pet_changed(_pet_id: String = "") -> void:
	_refresh_station_visuals()


func _refresh_station_visuals() -> void:
	if not _furnace_station.is_empty():
		var active: bool = SmeltingManager.is_any_furnace_active()
		if active != _furnace_is_lit:
			_furnace_is_lit = active
			set_station_texture(
				_furnace_station,
				FURNACE_LIT_TEX if active else FURNACE_IDLE_TEX,
				Color("#ff7733") if active else Color("#736b78")
			)
		var has_ready_smelt: bool = false
		for i in range(SmeltingManager.MAX_FURNACES):
			if String(SmeltingManager.get_furnace_state(i).get("state", "idle")) == "ready":
				has_ready_smelt = true
				break
		var f_marker: Label = _furnace_station.get("quest_marker", null)
		if is_instance_valid(f_marker):
			f_marker.visible = has_ready_smelt
			f_marker.text = "★"

	if not _incubator_station.is_empty():
		var inc_state: String = String(PetManager.get_incubator_state().get("state", "idle"))
		var i_marker: Label = _incubator_station.get("quest_marker", null)
		if is_instance_valid(i_marker):
			i_marker.visible = (inc_state == "ready")
			i_marker.text = "!"

	if not _ninja_shrine_station.is_empty():
		var n_marker: Label = _ninja_shrine_station.get("quest_marker", null)
		if is_instance_valid(n_marker):
			n_marker.visible = not HeroManager.is_unlocked("ninja")
			n_marker.text = "★"


func _add_town_lamp(pos_bottom: Vector2) -> void:
	var post := ColorRect.new()
	post.position = Vector2(pos_bottom.x - 1.0, pos_bottom.y - 26.0)
	post.size = Vector2(2.0, 26.0)
	post.color = Color("#3a4466")
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	decor_root.add_child(post)

	var lantern := ColorRect.new()
	lantern.position = Vector2(pos_bottom.x - 3.0, pos_bottom.y - 31.0)
	lantern.size = Vector2(6.0, 6.0)
	lantern.color = Color("#feae34")
	lantern.mouse_filter = Control.MOUSE_FILTER_IGNORE
	decor_root.add_child(lantern)
