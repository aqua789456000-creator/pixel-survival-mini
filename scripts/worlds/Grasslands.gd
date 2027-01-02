extends "res://scripts/worlds/WorldBase.gd"
## Complex Multi-Layer Grasslands (grasslands): 2400px x 660px 4-Strata Exploration World
## - Stratum 1 (Sky Canopy Ruins y=12..134): Floating sky islands, Flying Firas, Pots & Sky Treasure Chest!
## - Stratum 2 (Stepped Raised Mesas & Ravine Bridges y=156..216): Solid grassy cliffs, 3 bridge ravines,
##   Trees, Copper/Coal/Rock, Herbs, Pots, Pink/Green Slimes, Grass Beetles & Mummies!
## - Stratum 3 (Subterranean Mining Cavern y=376, 1420px wide): 3 vertical access shafts, hanging lanterns,
##   Moving Stone Crusher Traps, rich Copper/Coal/Iron Ore veins, Mummies & Underground Secret Chest!
## - Far-East Amphitheater (x=1740..2400): Rexy Boss (unlocks Backstreet Boy!) & East Reward Chest!

const GRASS_WIDTH: float = 2400.0
const CAVE_FLOOR_Y: float = 376.0


func _build_world() -> void:
	map_id = "grasslands"
	enable_ambient_day_night = true
	cam_limit_top = -170
	cam_limit_bottom = 446
	build_world_bounds(GRASS_WIDTH, -260.0, 520.0)

	# Bright sunlit meadow sky extending high for sky islands
	build_sky_bands([
		{"y": -160.0, "h": 198.0, "color": Color("#3b82d6")},
		{"y": 38.0, "h": 76.0, "color": Color("#6cc0f5")},
		{"y": 114.0, "h": 58.0, "color": Color("#a8e4fa")},
		{"y": 172.0, "h": 52.0, "color": Color("#d5f7e8")}
	])

	# Scattered clouds across high sky & mid sky
	for cx in [90.0, 310.0, 590.0, 880.0, 1180.0, 1490.0, 1820.0, 2140.0]:
		var cy: float = -48.0 + float(int(cx) % 62)
		add_pixel_cloud(cx, cy, 52.0 + float(int(cx) % 20), Color("#f6fbff"))

	# Rolling background hills
	for hx in [0.0, 260.0, 540.0, 820.0, 1100.0, 1380.0, 1660.0, 1940.0, 2180.0]:
		add_distant_hill(hx, 240.0, 56.0 + float(int(hx) % 22), Color("#4c9a5e"))
		add_distant_hill(hx + 115.0, 180.0, 38.0, Color("#3a7e4f"))

	# Subterranean Mining Cavern Backdrop (extends up to y=216 so ravine shafts show crisp stone brickwork!)
	build_cave_backdrop(316.0, GROUND_Y, 1430.0, 166.0)
	for lx in [428.0, 620.0, 840.0, 1040.0, 1228.0, 1450.0, 1680.0]:
		add_underground_lantern(Vector2(lx, 312.0), Color("#feae34"))

	# === SURFACE STRATUM: Stepped Solid Cliffs, Valleys & 3 Ravine Bridges ===
	# West Spawn Clearing (y=216..292)
	build_solid_block(0.0, GROUND_Y, 380.0, 76.0, "res://assets/sprites/tile_grass_top.png", "res://assets/sprites/tile_dirt.png", Color("#38b764"), Color("#744c33"), true)
	# Ravine Shaft #1 + Bridge (x=380..476)
	build_bridge(380.0, GROUND_Y, 96.0)
	# Central High Mesa Cliff (raised 48px! y=168..292)
	build_solid_block(476.0, 168.0, 384.0, 124.0, "res://assets/sprites/tile_grass_top.png", "res://assets/sprites/tile_dirt.png", Color("#38b764"), Color("#744c33"), true)
	build_one_way_platform(436.0, 192.0, 44.0, "res://assets/sprites/tile_wood_platform.png", Color("#a86a3a"))
	build_one_way_platform(860.0, 192.0, 48.0, "res://assets/sprites/tile_wood_platform.png", Color("#a86a3a"))
	# Mid Sunken Valley Floor (y=216..292)
	build_solid_block(860.0, GROUND_Y, 320.0, 76.0, "res://assets/sprites/tile_grass_top.png", "res://assets/sprites/tile_dirt.png", Color("#38b764"), Color("#744c33"), true)
	# Ravine Shaft #2 + Bridge (x=1180..1276)
	build_bridge(1180.0, GROUND_Y, 96.0)
	# Eastern Highland Mesa (raised 60px! y=156..292)
	build_solid_block(1276.0, 156.0, 344.0, 136.0, "res://assets/sprites/tile_grass_top.png", "res://assets/sprites/tile_dirt.png", Color("#38b764"), Color("#744c33"), true)
	build_one_way_platform(1236.0, 186.0, 44.0, "res://assets/sprites/tile_wood_platform.png", Color("#a86a3a"))
	build_one_way_platform(1620.0, 186.0, 44.0, "res://assets/sprites/tile_wood_platform.png", Color("#a86a3a"))
	# Ravine Shaft #3 + Bridge into Boss Valley (x=1620..1740)
	build_bridge(1620.0, GROUND_Y, 120.0)
	# Far-East Rexy Boss Amphitheater (solid all the way down, forms east cave wall!)
	build_solid_block(1740.0, GROUND_Y, 660.0, 260.0, "res://assets/sprites/tile_grass_top.png", "res://assets/sprites/tile_dirt.png", Color("#38b764"), Color("#744c33"), true)

	# === UNDERGROUND STRATUM: Mining Cavern Floor, Left Wall & Climbing Rungs ===
	build_solid_block(0.0, 292.0, 320.0, 184.0, "res://assets/sprites/tile_cave_stone.png", "res://assets/sprites/tile_cave_stone.png", Color("#3a4466"), Color("#262b44"), false)
	build_solid_block(320.0, CAVE_FLOOR_Y, 1420.0, 100.0, "res://assets/sprites/tile_cave_stone.png", "res://assets/sprites/tile_cave_stone.png", Color("#5a6988"), Color("#262b44"), true)
	for shaft_x in [398.0, 1198.0, 1656.0]:
		for rung_y in [334.0, 294.0, 254.0]:
			build_one_way_platform(shaft_x, rung_y, 60.0, "res://assets/sprites/tile_wood_platform.png", Color("#a86a3a"))

	# === SKY CANOPY & BOSS ARENA PLATFORMS ===
	var sky_platforms: Array = [
		{"x": 236.0, "y": 146.0, "w": 112.0},
		{"x": 392.0, "y": 100.0, "w": 112.0},
		{"x": 576.0, "y": 78.0, "w": 160.0},
		{"x": 850.0, "y": 106.0, "w": 112.0},
		{"x": 920.0, "y": 46.0, "w": 144.0},
		{"x": 1140.0, "y": 14.0, "w": 180.0},
		{"x": 1410.0, "y": 72.0, "w": 144.0},
		# Rexy Boss Arena tactical dodge ledges
		{"x": 1860.0, "y": 164.0, "w": 112.0},
		{"x": 2030.0, "y": 118.0, "w": 128.0},
		{"x": 2200.0, "y": 164.0, "w": 104.0}
	]
	for pf in sky_platforms:
		build_one_way_platform(
			float(pf["x"]),
			float(pf["y"]),
			float(pf["w"]),
			"res://assets/sprites/tile_wood_platform.png",
			Color("#a86a3a")
		)

	# World directional signposts
	add_world_banner(Vector2(172.0, 128.0), "★ 翠绿草原 · 立体探索", "断崖木桥(S+空格)下矿洞 · 高空寻云端宝箱", 154.0, PixelTheme.COL_SUCCESS)
	add_world_banner(Vector2(1040.0, 304.0), "◆ 草原地下矿洞 · 小心石块陷阱与木乃伊 ◆", "", 176.0, Color("#feae34"))
	add_world_banner(Vector2(1795.0, 134.0), "▲ 霸王龙领地 · 击败解锁街头小子 ▲", "", 148.0, PixelTheme.COL_DANGER)

	# Return Portal -> Pixel Town
	spawn_portal(Vector2(54.0, GROUND_Y), "pixel_town", "返回像素镇", "res://assets/sprites/portal_town.png", Color("#41a6f6"))

	# === RICH LAYERED RESOURCES (Trees, Copper, Coal, Iron, Herbs, Ceramic Pots) ===
	var resource_spawns: Array = [
		# Surface & Raised Mesas
		{"pos": Vector2(196.0, GROUND_Y), "type": "tree"},
		{"pos": Vector2(288.0, GROUND_Y), "type": "herb"},
		{"pos": Vector2(342.0, GROUND_Y), "type": "pot"},
		{"pos": Vector2(540.0, 168.0), "type": "tree"},
		{"pos": Vector2(636.0, 168.0), "type": "copper_rock"},
		{"pos": Vector2(730.0, 168.0), "type": "pot"},
		{"pos": Vector2(805.0, 168.0), "type": "herb"},
		{"pos": Vector2(930.0, GROUND_Y), "type": "coal_rock"},
		{"pos": Vector2(1040.0, GROUND_Y), "type": "tree"},
		{"pos": Vector2(1130.0, GROUND_Y), "type": "pot"},
		{"pos": Vector2(1340.0, 156.0), "type": "copper_rock"},
		{"pos": Vector2(1450.0, 156.0), "type": "tree"},
		{"pos": Vector2(1555.0, 156.0), "type": "rock"},
		# Sky Canopy
		{"pos": Vector2(292.0, 146.0), "type": "herb"},
		{"pos": Vector2(656.0, 78.0), "type": "pot"},
		{"pos": Vector2(990.0, 46.0), "type": "herb"},
		{"pos": Vector2(1480.0, 72.0), "type": "pot"},
		# Underground Mining Cavern (High-value Copper, Coal, Iron & Pots!)
		{"pos": Vector2(360.0, CAVE_FLOOR_Y), "type": "pot"},
		{"pos": Vector2(530.0, CAVE_FLOOR_Y), "type": "copper_rock"},
		{"pos": Vector2(720.0, CAVE_FLOOR_Y), "type": "coal_rock"},
		{"pos": Vector2(835.0, CAVE_FLOOR_Y), "type": "copper_rock"},
		{"pos": Vector2(1130.0, CAVE_FLOOR_Y), "type": "iron_rock"},
		{"pos": Vector2(1310.0, CAVE_FLOOR_Y), "type": "coal_rock"},
		{"pos": Vector2(1510.0, CAVE_FLOOR_Y), "type": "copper_rock"},
		{"pos": Vector2(1585.0, CAVE_FLOOR_Y), "type": "pot"}
	]
	for rs in resource_spawns:
		register_resource_spawn(rs["pos"], String(rs["type"]), 24.0)

	# === AUTHENTIC MOVING STONE CRUSHER TRAPS IN UNDERGROUND CAVERN ===
	spawn_moving_stone_trap(Vector2(630.0, CAVE_FLOOR_Y - 12.0), 48.0, 1.85, 1)
	spawn_moving_stone_trap(Vector2(950.0, CAVE_FLOOR_Y - 12.0), 48.0, 2.15, 1)
	spawn_moving_stone_trap(Vector2(1405.0, CAVE_FLOOR_Y - 12.0), 48.0, 1.95, 1)

	# === LAYERED MONSTERS ===
	var monster_spawns: Array = [
		# Surface & Mesas
		{"pos": Vector2(270.0, GROUND_Y - 22.0), "id": "pink_slime"},
		{"pos": Vector2(605.0, 168.0 - 22.0), "id": "green_slime"},
		{"pos": Vector2(760.0, 168.0 - 22.0), "id": "grass_beetle"},
		{"pos": Vector2(990.0, GROUND_Y - 22.0), "id": "pink_slime"},
		{"pos": Vector2(1390.0, 156.0 - 22.0), "id": "grass_beetle"},
		{"pos": Vector2(1520.0, 156.0 - 22.0), "id": "mummy"},
		# Sky Canopy Firas
		{"pos": Vector2(640.0, 56.0), "id": "fira"},
		{"pos": Vector2(1010.0, 26.0), "id": "fira"},
		{"pos": Vector2(1490.0, 48.0), "id": "fira"},
		# Underground Cave Guardians
		{"pos": Vector2(560.0, CAVE_FLOOR_Y - 22.0), "id": "green_slime"},
		{"pos": Vector2(790.0, CAVE_FLOOR_Y - 22.0), "id": "mummy"},
		{"pos": Vector2(1160.0, CAVE_FLOOR_Y - 22.0), "id": "mummy"},
		{"pos": Vector2(1500.0, CAVE_FLOOR_Y - 22.0), "id": "grass_beetle"}
	]
	for ms in monster_spawns:
		register_monster_spawn(ms["pos"], String(ms["id"]), 16.0)

	# === 3 EXPLORATION TREASURE CHESTS (Sky, Underground, Boss Sanctuary) + REXY BOSS ===
	spawn_treasure_chest(Vector2(1230.0, 14.0), "grasslands_sky_chest", "free_reward")
	spawn_treasure_chest(Vector2(1040.0, CAVE_FLOOR_Y), "grasslands_cave_chest", "free_reward")
	spawn_boss_entity(Vector2(2090.0, GROUND_Y - 38.0), "rexy_boss")
	spawn_treasure_chest(Vector2(2315.0, GROUND_Y), "grasslands_reward_chest", "free_reward")

	# Spawn player safely by the town portal
	spawn_player(Vector2(108.0, GROUND_Y - 24.0))
