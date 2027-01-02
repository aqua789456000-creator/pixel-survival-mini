extends "res://scripts/worlds/WorldBase.gd"
## Authentic Grasslands (grasslands): 1800px sunlit multi-tier exploration meadow with
## Trees, Rocks, Copper Ore, Herbs, Pink/Green Slimes, Grass Beetles, Flying Firas, Mummies,
## Grassland Rexy Boss guarding the eastern cliff, and a Free Exploration Reward Chest!

const GRASS_WIDTH: float = 1800.0


func _build_world() -> void:
	map_id = "grasslands"
	enable_ambient_day_night = true
	build_world_bounds(GRASS_WIDTH)

	# Bright sunlit meadow sky
	build_sky_bands([
		{"y": -80.0, "h": 118.0, "color": Color("#3b82d6")},
		{"y": 38.0, "h": 76.0, "color": Color("#6cc0f5")},
		{"y": 114.0, "h": 58.0, "color": Color("#a8e4fa")},
		{"y": 172.0, "h": 52.0, "color": Color("#d5f7e8")}
	])

	# Scattered clouds across 1800px
	for cx in [90.0, 310.0, 560.0, 820.0, 1080.0, 1340.0, 1610.0]:
		var cy: float = 18.0 + float(int(cx) % 28)
		add_pixel_cloud(cx, cy, 48.0 + float(int(cx) % 18), Color("#f6fbff"))

	# Rolling background hills
	for hx in [0.0, 240.0, 520.0, 780.0, 1060.0, 1320.0, 1580.0]:
		add_distant_hill(hx, 230.0, 52.0 + float(int(hx) % 20), Color("#4c9a5e"))
		add_distant_hill(hx + 110.0, 170.0, 36.0, Color("#3a7e4f"))

	# Main grass ground
	build_ground(
		0.0,
		GRASS_WIDTH,
		"res://assets/sprites/tile_grass_top.png",
		"res://assets/sprites/tile_dirt.png",
		Color("#38b764"),
		Color("#744c33")
	)

	# Multi-tier staggered one-way wooden platforms (easy to chain-jump with B!)
	var platforms: Array = [
		{"x": 230.0, "y": 172.0, "w": 112.0},
		{"x": 410.0, "y": 134.0, "w": 128.0},
		{"x": 630.0, "y": 168.0, "w": 112.0},
		{"x": 820.0, "y": 128.0, "w": 144.0},
		{"x": 1050.0, "y": 168.0, "w": 128.0},
		{"x": 1245.0, "y": 126.0, "w": 128.0},
		{"x": 1460.0, "y": 164.0, "w": 112.0}
	]
	for pf in platforms:
		build_one_way_platform(
			float(pf["x"]),
			float(pf["y"]),
			float(pf["w"]),
			"res://assets/sprites/tile_wood_platform.png",
			Color("#a86a3a")
		)

	# Compact entrance marker (keeps sky open and HUD unobstructed)
	add_world_banner(
		Vector2(166.0, 128.0),
		"★ 翠绿草原 · 东端领主 Rexy",
		"",
		122.0,
		PixelTheme.COL_SUCCESS
	)

	# Left Return Portal -> Pixel Town
	spawn_portal(
		Vector2(54.0, GROUND_Y),
		"pixel_town",
		"返回像素镇",
		"res://assets/sprites/portal_town.png",
		Color("#41a6f6")
	)

	# Harvestable Resource Nodes (trees, rocks, copper_rock, coal_rock, herbs)
	var resource_spawns: Array = [
		{"pos": Vector2(205.0, GROUND_Y), "type": "tree"},
		{"pos": Vector2(285.0, 172.0), "type": "herb"},
		{"pos": Vector2(350.0, GROUND_Y), "type": "copper_rock"},
		{"pos": Vector2(475.0, 134.0), "type": "tree"},
		{"pos": Vector2(535.0, GROUND_Y), "type": "herb"},
		{"pos": Vector2(600.0, GROUND_Y), "type": "coal_rock"},
		{"pos": Vector2(685.0, 168.0), "type": "copper_rock"},
		{"pos": Vector2(755.0, GROUND_Y), "type": "tree"},
		{"pos": Vector2(890.0, 128.0), "type": "herb"},
		{"pos": Vector2(975.0, GROUND_Y), "type": "rock"},
		{"pos": Vector2(1075.0, GROUND_Y), "type": "copper_rock"},
		{"pos": Vector2(1115.0, 168.0), "type": "tree"},
		{"pos": Vector2(1205.0, GROUND_Y), "type": "herb"},
		{"pos": Vector2(1305.0, 126.0), "type": "coal_rock"},
		{"pos": Vector2(1395.0, GROUND_Y), "type": "rock"}
	]
	for rs in resource_spawns:
		register_resource_spawn(rs["pos"], String(rs["type"]), 24.0)

	# Authentic Pixel Survival Game 2 Grassland Monsters
	var monster_spawns: Array = [
		{"pos": Vector2(290.0, GROUND_Y - 22.0), "id": "pink_slime"},
		{"pos": Vector2(455.0, 134.0 - 22.0), "id": "green_slime"},
		{"pos": Vector2(580.0, GROUND_Y - 22.0), "id": "grass_beetle"},
		{"pos": Vector2(720.0, 126.0), "id": "fira"},
		{"pos": Vector2(850.0, GROUND_Y - 22.0), "id": "pink_slime"},
		{"pos": Vector2(920.0, 128.0 - 22.0), "id": "grass_beetle"},
		{"pos": Vector2(1060.0, GROUND_Y - 22.0), "id": "mummy"},
		{"pos": Vector2(1180.0, 118.0), "id": "fira"},
		{"pos": Vector2(1310.0, GROUND_Y - 22.0), "id": "mummy"}
	]
	for ms in monster_spawns:
		register_monster_spawn(ms["pos"], String(ms["id"]), 15.0)

	# Far-East Grassland Boss: Rexy + Free Exploration Reward Chest!
	spawn_boss_entity(Vector2(1590.0, GROUND_Y - 38.0), "rexy_boss")
	spawn_treasure_chest(Vector2(1724.0, GROUND_Y), "grasslands_reward_chest", "free_reward")

	# Spawn player safely by the town portal
	spawn_player(Vector2(108.0, GROUND_Y - 24.0))
