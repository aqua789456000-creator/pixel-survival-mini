extends "res://scripts/worlds/WorldBase.gd"
## Pixel Town (pixel_town): Safe hub with 4 NPCs, Smelting Furnace, Pet Incubator, and 4 portals (Grasslands, Survival, Arena, Darklands).

const TOWN_WIDTH: float = 860.0
const FURNACE_IDLE_TEX: String = "res://assets/sprites/prop_furnace_idle.png"
const FURNACE_LIT_TEX: String = "res://assets/sprites/prop_furnace_lit.png"

var _furnace_station: Dictionary = {}
var _incubator_station: Dictionary = {}
var _furnace_is_lit: bool = false


func _ready() -> void:
	super._ready()
	EventBus.smelting_changed.connect(_refresh_station_visuals)
	EventBus.pet_changed.connect(_on_pet_changed)
	EventBus.egg_hatched.connect(_on_pet_changed)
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
	if EventBus.game_loaded.is_connected(_refresh_station_visuals):
		EventBus.game_loaded.disconnect(_refresh_station_visuals)


func _build_world() -> void:
	map_id = "pixel_town"
	build_world_bounds(TOWN_WIDTH)

	# Warm bright sunlit sky bands
	build_sky_bands([
		{"y": -48.0, "h": 92.0, "color": Color("#5b8fe5")},
		{"y": 44.0, "h": 72.0, "color": Color("#83b9f5")},
		{"y": 116.0, "h": 58.0, "color": Color("#b4dcfa")},
		{"y": 174.0, "h": 46.0, "color": Color("#d9f0ff")}
	])

	# Soft pixel clouds across 860px
	add_pixel_cloud(56.0, 48.0, 48.0, Color("#f4f9ff"))
	add_pixel_cloud(210.0, 34.0, 62.0, Color("#ffffff"))
	add_pixel_cloud(420.0, 46.0, 54.0, Color("#f4f9ff"))
	add_pixel_cloud(610.0, 36.0, 50.0, Color("#ffffff"))
	add_pixel_cloud(760.0, 50.0, 46.0, Color("#f4f9ff"))

	# Distant rolling green hills behind the village
	add_distant_hill(10.0, 200.0, 46.0, Color("#5a9c64"))
	add_distant_hill(185.0, 220.0, 58.0, Color("#4b8a58"))
	add_distant_hill(390.0, 230.0, 50.0, Color("#5a9c64"))
	add_distant_hill(590.0, 210.0, 54.0, Color("#4b8a58"))
	add_distant_hill(740.0, 170.0, 42.0, Color("#5a9c64"))

	# Cozy town cottages & lamp posts (offset between NPCs so name labels stay crisp)
	add_prop_sprite(Vector2(258.0, GROUND_Y), "res://assets/sprites/prop_town_house.png", Vector2(64.0, 48.0), Color("#b86f50"))
	add_prop_sprite(Vector2(506.0, GROUND_Y), "res://assets/sprites/prop_town_house.png", Vector2(64.0, 48.0), Color("#a25a40"))
	add_prop_sprite(Vector2(688.0, GROUND_Y), "res://assets/sprites/prop_town_house.png", Vector2(64.0, 48.0), Color("#b86f50"))
	for lx in [172.0, 344.0, 426.0, 592.0]:
		_add_town_lamp(Vector2(lx, GROUND_Y))

	# Cobblestone ground
	build_ground(
		0.0,
		TOWN_WIDTH,
		"res://assets/sprites/tile_town_stone.png",
		"res://assets/sprites/tile_dirt.png",
		Color("#7a8499"),
		Color("#5a4435")
	)

	# Clear town welcome banner & newbie keybind guide
	add_world_banner(
		Vector2(430.0, 54.0),
		"★ 像素镇 · Pixel Town (安全区) ★",
		"A/D 移动 | W/Space 跳跃 | S+Space 下跳 | 1-5 切快捷栏\nJ/左键 使用 | E 交互 | I 背包混合 | P 熔炉/宠物 | H 回城",
		330.0,
		PixelTheme.COL_GOLD
	)

	# Left Portals -> Grasslands & Survival
	spawn_portal(
		Vector2(46.0, GROUND_Y),
		"grasslands",
		"前往草原",
		"res://assets/sprites/portal_grass.png",
		Color("#38b764")
	)
	spawn_portal(
		Vector2(124.0, GROUND_Y),
		"survival",
		"昼夜生存",
		"res://assets/sprites/portal_survival.png",
		Color("#3b7dd8")
	)

	# 4 Town NPCs + 2 Interactive Craft/Pet Stations
	spawn_npc(
		Vector2(214.0, GROUND_Y),
		"npc_guide",
		"生存导师",
		"res://assets/sprites/npc_guide.png",
		Color("#41a6f6")
	)
	spawn_npc(
		Vector2(300.0, GROUND_Y),
		"npc_miffie",
		"米菲 Miffie",
		"res://assets/sprites/npc_miffie.png",
		Color("#ff77a8")
	)

	_furnace_station = spawn_station(
		Vector2(388.0, GROUND_Y),
		"furnace",
		"冶炼熔炉",
		FURNACE_IDLE_TEX,
		Color("#c45d35"),
		func() -> void: EventBus.smelt_modal_requested.emit("smelt")
	)

	spawn_npc(
		Vector2(466.0, GROUND_Y),
		"npc_gatekeeper",
		"熔炉守门人",
		"res://assets/sprites/npc_gatekeeper.png",
		Color("#d87f3b")
	)

	_incubator_station = spawn_station(
		Vector2(548.0, GROUND_Y),
		"incubator",
		"宠物孵化巢",
		"res://assets/sprites/prop_incubator.png",
		Color("#7bc96f"),
		func() -> void: EventBus.smelt_modal_requested.emit("pet")
	)

	spawn_npc(
		Vector2(636.0, GROUND_Y),
		"npc_merchant",
		"杂货商人",
		"res://assets/sprites/npc_merchant.png",
		Color("#feae34")
	)

	# Right Portals -> Arena & Darklands
	spawn_portal(
		Vector2(738.0, GROUND_Y),
		"arena",
		"烈焰竞技场",
		"res://assets/sprites/portal_arena.png",
		Color("#e43b44")
	)
	spawn_portal(
		Vector2(814.0, GROUND_Y),
		"darklands",
		"前往毒界",
		"res://assets/sprites/portal_dark.png",
		Color("#b55088")
	)

	# Spawn player safely in the town plaza
	spawn_player(Vector2(344.0, GROUND_Y - 24.0))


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
