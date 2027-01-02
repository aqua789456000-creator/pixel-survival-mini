extends "res://scripts/worlds/WorldBase.gd"
## Authentic Pixel Town (pixel_town): Multi-tier safe hub matching Pixel Survival Game 2:
## - Ground floor: Brutus (west), Player Spawn, Portal Gatekeeper + single Dynamic Portal (center),
##   Miffie, Red-Hat Merchant, Pet Incubator (east).
## - Upper-West Treasure Terrace (jump with B): Silver Chest & Gold Chest.
## - Upper-East Furnace Terrace (jump with B): Furnace Gatekeeper + Smelting Furnaces.

const TOWN_WIDTH: float = 960.0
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
	enable_ambient_day_night = true
	build_world_bounds(TOWN_WIDTH)

	# Crisp bright sky bands
	build_sky_bands([
		{"y": -80.0, "h": 118.0, "color": Color("#4c86e0")},
		{"y": 38.0, "h": 76.0, "color": Color("#7cb7f7")},
		{"y": 114.0, "h": 60.0, "color": Color("#b2dcfb")},
		{"y": 174.0, "h": 50.0, "color": Color("#dcf2ff")}
	])

	# Fluffy pixel clouds across town sky
	add_pixel_cloud(52.0, 26.0, 52.0, Color("#f7fbff"))
	add_pixel_cloud(230.0, 8.0, 66.0, Color("#ffffff"))
	add_pixel_cloud(435.0, 24.0, 56.0, Color("#f4faff"))
	add_pixel_cloud(640.0, 12.0, 54.0, Color("#ffffff"))
	add_pixel_cloud(820.0, 28.0, 48.0, Color("#f4faff"))

	# Distant green village hills
	add_distant_hill(0.0, 220.0, 48.0, Color("#589e64"))
	add_distant_hill(195.0, 240.0, 62.0, Color("#498b57"))
	add_distant_hill(420.0, 240.0, 52.0, Color("#589e64"))
	add_distant_hill(640.0, 220.0, 58.0, Color("#498b57"))
	add_distant_hill(800.0, 190.0, 44.0, Color("#589e64"))

	# Cozy town houses, trees & warm street lanterns
	add_prop_sprite(Vector2(168.0, GROUND_Y), "res://assets/sprites/prop_town_house.png", Vector2(64.0, 48.0), Color("#b86f50"))
	add_prop_sprite(Vector2(490.0, GROUND_Y), "res://assets/sprites/prop_town_house.png", Vector2(64.0, 48.0), Color("#a25a40"))
	add_prop_sprite(Vector2(730.0, GROUND_Y), "res://assets/sprites/prop_town_house.png", Vector2(64.0, 48.0), Color("#b86f50"))
	add_prop_sprite(Vector2(48.0, GROUND_Y), "res://assets/sprites/res_tree.png", Vector2(32.0, 48.0), Color("#38b764"))
	add_prop_sprite(Vector2(912.0, GROUND_Y), "res://assets/sprites/res_tree.png", Vector2(32.0, 48.0), Color("#38b764"))
	for lx in [124.0, 296.0, 472.0, 608.0, 845.0]:
		_add_town_lamp(Vector2(lx, GROUND_Y))

	# Cobblestone main plaza
	build_ground(
		0.0,
		TOWN_WIDTH,
		"res://assets/sprites/tile_town_stone.png",
		"res://assets/sprites/tile_dirt.png",
		Color("#7a8499"),
		Color("#5a4435")
	)

	# Upper-West Treasure Terrace (accessible via clean stepping ledge or stamina multi-jump B!)
	build_one_way_platform(218.0, 176.0, 64.0, "res://assets/sprites/tile_wood_platform.png", Color("#a86a3a"))
	build_one_way_platform(44.0, 138.0, 212.0, "res://assets/sprites/tile_wood_platform.png", Color("#a86a3a"))

	# Upper-East Furnace Terrace (accessible via clean stepping ledge or stamina multi-jump B!)
	build_one_way_platform(620.0, 176.0, 64.0, "res://assets/sprites/tile_wood_platform.png", Color("#a86a3a"))
	build_one_way_platform(676.0, 138.0, 232.0, "res://assets/sprites/tile_wood_platform.png", Color("#a86a3a"))

	# Compact non-intrusive terrace markers (keeps sky open, sunlit & HUD-clear!)
	add_world_banner(
		Vector2(148.0, 84.0),
		"★ 宝藏高台 · 银/金钥匙开箱",
		"",
		118.0,
		Color("#7ecbff")
	)
	add_world_banner(
		Vector2(786.0, 84.0),
		"★ 锻造高台 · 熔炉与守门人",
		"",
		122.0,
		Color("#ff9f43")
	)

	# Ground Floor — West to East (authentic Pixel Town sequence!)
	spawn_npc(
		Vector2(104.0, GROUND_Y),
		"npc_guide",
		"生存导师 Brutus",
		"res://assets/sprites/npc_guide.png",
		Color("#41a6f6")
	)

	spawn_npc(
		Vector2(342.0, GROUND_Y),
		"npc_portal_keeper",
		"传送门守卫",
		"res://assets/sprites/npc_portal_keeper.png",
		Color("#3ec6ff"),
		func() -> void: EventBus.world_selector_requested.emit()
	)

	# Single authentic summonable portal directly beside Portal Keeper!
	spawn_dynamic_portal(Vector2(424.0, GROUND_Y))

	spawn_npc(
		Vector2(534.0, GROUND_Y),
		"npc_miffie",
		"米菲 Miffie",
		"res://assets/sprites/npc_miffie.png",
		Color("#ff77a8")
	)

	spawn_npc(
		Vector2(666.0, GROUND_Y),
		"npc_merchant",
		"杂货商人",
		"res://assets/sprites/npc_merchant.png",
		Color("#feae34")
	)

	_incubator_station = spawn_station(
		Vector2(786.0, GROUND_Y),
		"incubator",
		"宠物孵化巢",
		"res://assets/sprites/prop_incubator.png",
		Color("#7bc96f"),
		func() -> void: EventBus.smelt_modal_requested.emit("pet")
	)

	# Upper-West Terrace: Silver & Gold Treasure Chests
	spawn_treasure_chest(Vector2(96.0, 138.0), "town_silver_chest", "silver")
	spawn_treasure_chest(Vector2(198.0, 138.0), "town_gold_chest", "gold")

	# Upper-East Terrace: Furnace Gatekeeper & Smelting Furnace
	spawn_npc(
		Vector2(728.0, 138.0),
		"npc_gatekeeper",
		"熔炉守门人",
		"res://assets/sprites/npc_gatekeeper.png",
		Color("#d87f3b")
	)

	_furnace_station = spawn_station(
		Vector2(834.0, 138.0),
		"furnace",
		"冶炼熔炉",
		FURNACE_IDLE_TEX,
		Color("#c45d35"),
		func() -> void: EventBus.smelt_modal_requested.emit("smelt")
	)

	# Spawn player right in the central plaza facing Portal Keeper & Portal!
	spawn_player(Vector2(262.0, GROUND_Y - 24.0))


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
