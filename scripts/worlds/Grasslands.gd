extends "res://scripts/worlds/WorldBase.gd"
## Grasslands (grasslands): 1800px multi-tier meadow with resources, green slimes, grass beetles, and respawn loop.

const GRASS_WIDTH: float = 1800.0


func _build_world() -> void:
	map_id = "grasslands"
	build_world_bounds(GRASS_WIDTH)

	# Bright sunlit meadow sky
	build_sky_bands([
		{"y": -48.0, "h": 90.0, "color": Color("#3b82d6")},
		{"y": 42.0, "h": 72.0, "color": Color("#6cc0f5")},
		{"y": 114.0, "h": 58.0, "color": Color("#a8e4fa")},
		{"y": 172.0, "h": 48.0, "color": Color("#d5f7e8")}
	])

	# Scattered clouds across 1800px
	for cx in [90.0, 310.0, 560.0, 820.0, 1080.0, 1340.0, 1610.0]:
		var cy: float = 32.0 + float(int(cx) % 28)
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

	# Multi-tier staggered one-way wooden platforms
	var platforms: Array = [
		{"x": 240.0, "y": 172.0, "w": 112.0},
		{"x": 420.0, "y": 134.0, "w": 128.0},
		{"x": 640.0, "y": 168.0, "w": 112.0},
		{"x": 830.0, "y": 128.0, "w": 144.0},
		{"x": 1060.0, "y": 168.0, "w": 128.0},
		{"x": 1260.0, "y": 126.0, "w": 128.0},
		{"x": 1480.0, "y": 166.0, "w": 144.0}
	]
	for pf in platforms:
		build_one_way_platform(
			float(pf["x"]),
			float(pf["y"]),
			float(pf["w"]),
			"res://assets/sprites/tile_wood_platform.png",
			Color("#a86a3a")
		)

	# Area hint sign near safe entrance
	add_world_banner(
		Vector2(170.0, 100.0),
		"翠绿草原 · Grasslands",
		"伐木(木斧) | 采石(木镐) | 击败绿史莱姆收集果冻",
		210.0,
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

	# Harvestable Resource Nodes (trees, rocks, herbs) with periodic respawn
	var resource_spawns: Array = [
		{"pos": Vector2(210.0, GROUND_Y), "type": "tree"},
		{"pos": Vector2(355.0, GROUND_Y), "type": "rock"},
		{"pos": Vector2(290.0, 172.0), "type": "herb"},
		{"pos": Vector2(485.0, 134.0), "type": "tree"},
		{"pos": Vector2(540.0, GROUND_Y), "type": "herb"},
		{"pos": Vector2(605.0, GROUND_Y), "type": "coal_rock"},
		{"pos": Vector2(695.0, 168.0), "type": "rock"},
		{"pos": Vector2(760.0, GROUND_Y), "type": "tree"},
		{"pos": Vector2(900.0, 128.0), "type": "herb"},
		{"pos": Vector2(980.0, GROUND_Y), "type": "rock"},
		{"pos": Vector2(1090.0, GROUND_Y), "type": "coal_rock"},
		{"pos": Vector2(1120.0, 168.0), "type": "tree"},
		{"pos": Vector2(1210.0, GROUND_Y), "type": "herb"},
		{"pos": Vector2(1320.0, 126.0), "type": "rock"},
		{"pos": Vector2(1410.0, GROUND_Y), "type": "tree"},
		{"pos": Vector2(1545.0, 166.0), "type": "herb"},
		{"pos": Vector2(1590.0, GROUND_Y), "type": "coal_rock"},
		{"pos": Vector2(1660.0, GROUND_Y), "type": "rock"},
		{"pos": Vector2(1735.0, GROUND_Y), "type": "tree"}
	]
	for rs in resource_spawns:
		register_resource_spawn(rs["pos"], String(rs["type"]), 26.0)

	# Monsters (green_slime & grass_beetle) with timed respawns
	var monster_spawns: Array = [
		{"pos": Vector2(320.0, GROUND_Y - 22.0), "id": "green_slime"},
		{"pos": Vector2(470.0, 134.0 - 22.0), "id": "green_slime"},
		{"pos": Vector2(620.0, GROUND_Y - 22.0), "id": "grass_beetle"},
		{"pos": Vector2(860.0, GROUND_Y - 22.0), "id": "green_slime"},
		{"pos": Vector2(920.0, 128.0 - 22.0), "id": "grass_beetle"},
		{"pos": Vector2(1140.0, GROUND_Y - 22.0), "id": "green_slime"},
		{"pos": Vector2(1310.0, GROUND_Y - 22.0), "id": "grass_beetle"},
		{"pos": Vector2(1520.0, 166.0 - 22.0), "id": "green_slime"},
		{"pos": Vector2(1620.0, GROUND_Y - 22.0), "id": "grass_beetle"}
	]
	for ms in monster_spawns:
		register_monster_spawn(ms["pos"], String(ms["id"]), 15.0)

	# Spawn player safely by the town portal
	spawn_player(Vector2(104.0, GROUND_Y - 24.0))
