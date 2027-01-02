extends "res://scripts/worlds/WorldBase.gd"
## Darklands (darklands): 2000px toxic realm with poison trees, iron ore, venom slimes, and Boss Venom King arena.

const DARK_WIDTH: float = 2000.0


func _build_world() -> void:
	map_id = "darklands"
	build_world_bounds(DARK_WIDTH)

	# Eerie purple toxic mist sky
	build_sky_bands([
		{"y": -48.0, "h": 92.0, "color": Color("#110a1c")},
		{"y": 44.0, "h": 72.0, "color": Color("#211233")},
		{"y": 116.0, "h": 58.0, "color": Color("#331b4a")},
		{"y": 174.0, "h": 46.0, "color": Color("#46255c")}
	])

	# Eerie pale purple moon
	var moon := ColorRect.new()
	moon.position = Vector2(360.0, 28.0)
	moon.size = Vector2(22.0, 22.0)
	moon.color = Color("#d8a9ff")
	moon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg_root.add_child(moon)

	# Toxic fog wisps
	for mx in [100.0, 380.0, 680.0, 990.0, 1280.0, 1580.0, 1820.0]:
		add_pixel_cloud(mx, 148.0 + float(int(mx) % 24), 68.0, Color(0.55, 0.25, 0.65, 0.28))

	# Jagged dark rock silhouettes
	for hx in [0.0, 230.0, 480.0, 740.0, 1020.0, 1300.0, 1600.0, 1830.0]:
		add_distant_hill(hx, 180.0, 62.0 + float(int(hx) % 24), Color("#1d102c"))
		add_distant_hill(hx + 85.0, 130.0, 40.0, Color("#2a173d"))

	# Dark toxic rock ground
	build_ground(
		0.0,
		DARK_WIDTH,
		"res://assets/sprites/tile_dark_top.png",
		"res://assets/sprites/tile_dark_rock.png",
		Color("#5a3270"),
		Color("#2b1c3a")
	)

	# Staggered dark platforms across hunting zone + 2 tactical dodge platforms in Boss Arena
	var platforms: Array = [
		{"x": 230.0, "y": 170.0, "w": 112.0},
		{"x": 430.0, "y": 132.0, "w": 128.0},
		{"x": 650.0, "y": 168.0, "w": 128.0},
		{"x": 860.0, "y": 128.0, "w": 128.0},
		{"x": 1080.0, "y": 168.0, "w": 128.0},
		{"x": 1250.0, "y": 132.0, "w": 112.0},
		# Boss Arena dodge ledges
		{"x": 1540.0, "y": 164.0, "w": 96.0},
		{"x": 1790.0, "y": 164.0, "w": 96.0}
	]
	for pf in platforms:
		build_one_way_platform(
			float(pf["x"]),
			float(pf["y"]),
			float(pf["w"]),
			"res://assets/sprites/tile_dark_platform.png",
			Color("#4b3563")
		)

	# Entrance & Boss Arena signs
	add_world_banner(
		Vector2(175.0, 100.0),
		"剧毒暗界 · Darklands",
		"小心毒液史莱姆中毒！采集铁矿+毒牙合毒牙刃",
		216.0,
		PixelTheme.COL_POISON
	)
	add_world_banner(
		Vector2(1420.0, 96.0),
		"▲ BOSS 擂台：剧毒史莱姆王 ▲",
		"向右进入擂台迎战！善用高台躲避重压冲击",
		206.0,
		PixelTheme.COL_DANGER
	)

	# Left Return Portal -> Pixel Town
	spawn_portal(
		Vector2(54.0, GROUND_Y),
		"pixel_town",
		"返回像素镇",
		"res://assets/sprites/portal_town.png",
		Color("#41a6f6")
	)

	# Front & Mid-section Resource Nodes (poison_tree, iron_rock, rock)
	var resource_spawns: Array = [
		{"pos": Vector2(210.0, GROUND_Y), "type": "poison_tree"},
		{"pos": Vector2(285.0, 170.0), "type": "iron_rock"},
		{"pos": Vector2(335.0, GROUND_Y), "type": "coal_rock"},
		{"pos": Vector2(390.0, GROUND_Y), "type": "rock"},
		{"pos": Vector2(490.0, 132.0), "type": "iron_rock"},
		{"pos": Vector2(580.0, GROUND_Y), "type": "poison_tree"},
		{"pos": Vector2(655.0, GROUND_Y), "type": "coal_rock"},
		{"pos": Vector2(710.0, 168.0), "type": "iron_rock"},
		{"pos": Vector2(820.0, GROUND_Y), "type": "rock"},
		{"pos": Vector2(920.0, 128.0), "type": "iron_rock"},
		{"pos": Vector2(970.0, GROUND_Y), "type": "coal_rock"},
		{"pos": Vector2(1010.0, GROUND_Y), "type": "poison_tree"},
		{"pos": Vector2(1140.0, 168.0), "type": "rock"},
		{"pos": Vector2(1240.0, GROUND_Y), "type": "coal_rock"},
		{"pos": Vector2(1295.0, 132.0), "type": "iron_rock"},
		{"pos": Vector2(1340.0, GROUND_Y), "type": "poison_tree"}
	]
	for rs in resource_spawns:
		register_resource_spawn(rs["pos"], String(rs["type"]), 28.0)

	# Front & Mid-section Venom Slimes with timed respawns
	var monster_spawns: Array = [
		{"pos": Vector2(340.0, GROUND_Y - 22.0), "id": "venom_slime"},
		{"pos": Vector2(520.0, GROUND_Y - 22.0), "id": "venom_slime"},
		{"pos": Vector2(730.0, 168.0 - 22.0), "id": "venom_slime"},
		{"pos": Vector2(960.0, GROUND_Y - 22.0), "id": "venom_slime"},
		{"pos": Vector2(1220.0, GROUND_Y - 22.0), "id": "venom_slime"}
	]
	for ms in monster_spawns:
		register_monster_spawn(ms["pos"], String(ms["id"]), 18.0)

	# Boss Venom King in rightmost open arena + Free Exploration Reward Chest
	spawn_boss_entity(Vector2(1740.0, GROUND_Y - 40.0), "venom_king_boss")
	spawn_treasure_chest(Vector2(1915.0, GROUND_Y), "darklands_reward_chest", "free_reward")

	# Spawn player safely on the left entrance
	spawn_player(Vector2(104.0, GROUND_Y - 24.0))
