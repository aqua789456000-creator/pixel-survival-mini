extends "res://scripts/worlds/WorldBase.gd"
## Complex Multi-Layer Darklands (darklands): 2400px x 650px Toxic Abyss
## - Stepped obsidian cliffs, 2 bubbling Toxic Acid Chasms with wooden bridges
## - High shadow ledges with Iron Ore & Pots
## - Deep Underground Venom Crypt (y=376, 1180px wide) with Moving Stone Traps, Iron Ore, Mummies & Venom Slimes
## - Far-East Venom King Boss Citadel (defeating Venom King unlocks Dark Knight!)

const DARK_WIDTH: float = 2400.0
const CAVE_FLOOR_Y: float = 376.0


func _build_world() -> void:
	map_id = "darklands"
	cam_limit_top = -160
	cam_limit_bottom = 446
	build_world_bounds(DARK_WIDTH, -240.0, 520.0)

	# Eerie purple toxic mist sky
	build_sky_bands([
		{"y": -160.0, "h": 204.0, "color": Color("#110a1c")},
		{"y": 44.0, "h": 72.0, "color": Color("#211233")},
		{"y": 116.0, "h": 58.0, "color": Color("#331b4a")},
		{"y": 174.0, "h": 46.0, "color": Color("#46255c")}
	])

	# Pale toxic moon
	var moon := ColorRect.new()
	moon.position = Vector2(360.0, 14.0)
	moon.size = Vector2(24.0, 24.0)
	moon.color = Color("#d8a9ff")
	moon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg_root.add_child(moon)

	# Toxic fog wisps
	for mx in [100.0, 420.0, 760.0, 1100.0, 1460.0, 1820.0, 2140.0]:
		add_pixel_cloud(mx, 136.0 + float(int(mx) % 28), 72.0, Color(0.55, 0.25, 0.65, 0.28))

	# Jagged obsidian silhouettes
	for hx in [0.0, 260.0, 540.0, 820.0, 1120.0, 1420.0, 1740.0, 2060.0]:
		add_distant_hill(hx, 190.0, 64.0 + float(int(hx) % 24), Color("#1d102c"))
		add_distant_hill(hx + 90.0, 140.0, 42.0, Color("#2a173d"))

	# Underground Venom Crypt backdrop (extends up to y=216 so shafts show stone brickwork!)
	build_cave_backdrop(476.0, GROUND_Y, 1190.0, 166.0, Color(0.86, 0.72, 1.0))
	for lx in [580.0, 780.0, 960.0, 1180.0, 1380.0, 1550.0]:
		add_underground_lantern(Vector2(lx, 312.0), Color("#63c74d"))

	# === SURFACE STRATUM: Obsidian Cliffs, Acid Chasms & Crypt Shafts ===
	# West Entrance (y=216..292)
	build_solid_block(0.0, GROUND_Y, 340.0, 76.0, "res://assets/sprites/tile_dark_top.png", "res://assets/sprites/tile_dark_rock.png", Color("#5a3270"), Color("#2b1c3a"), true)
	# Acid Chasm #1 (x=340..468): bridge at y=216, toxic acid pool at y=244, solid rock below at y=264..292
	build_bridge(340.0, GROUND_Y, 128.0)
	build_hazard_pool(340.0, 244.0, 128.0, 24.0, "acid")
	build_solid_block(340.0, 264.0, 128.0, 28.0, "res://assets/sprites/tile_dark_rock.png", "res://assets/sprites/tile_dark_rock.png", Color("#2b1c3a"), Color("#2b1c3a"), false)

	# Raised Obsidian Mesa #1 (y=168..292)
	build_solid_block(468.0, 168.0, 352.0, 124.0, "res://assets/sprites/tile_dark_top.png", "res://assets/sprites/tile_dark_rock.png", Color("#5a3270"), Color("#2b1c3a"), true)
	build_one_way_platform(428.0, 192.0, 44.0, "res://assets/sprites/tile_dark_platform.png", Color("#4b3563"))
	build_one_way_platform(820.0, 192.0, 44.0, "res://assets/sprites/tile_dark_platform.png", Color("#4b3563"))

	# Crypt Entrance Shaft #1 Bridge (x=820..916)
	build_bridge(820.0, GROUND_Y, 96.0)

	# Mid Shadow Plateau (y=184..292)
	build_solid_block(916.0, 184.0, 344.0, 108.0, "res://assets/sprites/tile_dark_top.png", "res://assets/sprites/tile_dark_rock.png", Color("#5a3270"), Color("#2b1c3a"), true)
	# Upper Basalt Ridge (y=148..292)
	build_solid_block(1260.0, 148.0, 220.0, 144.0, "res://assets/sprites/tile_dark_top.png", "res://assets/sprites/tile_dark_rock.png", Color("#5a3270"), Color("#2b1c3a"), true)
	build_one_way_platform(1216.0, 166.0, 48.0, "res://assets/sprites/tile_dark_platform.png", Color("#4b3563"))

	# Crypt Shaft #2 Bridge (x=1480..1576)
	build_bridge(1480.0, GROUND_Y, 96.0)
	build_one_way_platform(1480.0, 178.0, 52.0, "res://assets/sprites/tile_dark_platform.png", Color("#4b3563"))

	# Acid Chasm #2 (x=1576..1696) before Boss Citadel
	build_bridge(1576.0, GROUND_Y, 120.0)
	build_hazard_pool(1576.0, 244.0, 120.0, 24.0, "acid")
	build_solid_block(1576.0, 264.0, 120.0, 28.0, "res://assets/sprites/tile_dark_rock.png", "res://assets/sprites/tile_dark_rock.png", Color("#2b1c3a"), Color("#2b1c3a"), false)

	# Far-East Venom King Boss Citadel (solid down to bottom!)
	build_solid_block(1696.0, GROUND_Y, 704.0, 260.0, "res://assets/sprites/tile_dark_top.png", "res://assets/sprites/tile_dark_rock.png", Color("#5a3270"), Color("#2b1c3a"), true)

	# === UNDERGROUND VENOM CRYPT ===
	build_solid_block(0.0, 292.0, 480.0, 184.0, "res://assets/sprites/tile_dark_rock.png", "res://assets/sprites/tile_dark_rock.png", Color("#2b1c3a"), Color("#181425"), false)
	build_solid_block(480.0, CAVE_FLOOR_Y, 1216.0, 100.0, "res://assets/sprites/tile_cave_stone.png", "res://assets/sprites/tile_dark_rock.png", Color("#5a3270"), Color("#181425"), true)
	for shaft_x in [838.0, 1498.0]:
		for rung_y in [334.0, 294.0, 254.0]:
			build_one_way_platform(shaft_x, rung_y, 60.0, "res://assets/sprites/tile_dark_platform.png", Color("#4b3563"))

	# High Shadow Ledges + Boss Citadel Dodge Platforms
	var platforms: Array = [
		{"x": 220.0, "y": 148.0, "w": 112.0},
		{"x": 540.0, "y": 92.0, "w": 144.0},
		{"x": 960.0, "y": 106.0, "w": 144.0},
		{"x": 1150.0, "y": 54.0, "w": 144.0},
		# Boss Arena dodge ledges
		{"x": 1820.0, "y": 162.0, "w": 104.0},
		{"x": 2000.0, "y": 114.0, "w": 128.0},
		{"x": 2180.0, "y": 162.0, "w": 104.0}
	]
	for pf in platforms:
		build_one_way_platform(
			float(pf["x"]),
			float(pf["y"]),
			float(pf["w"]),
			"res://assets/sprites/tile_dark_platform.png",
			Color("#4b3563")
		)

	add_world_banner(Vector2(174.0, 120.0), "★ 剧毒暗界 · 深渊地窟", "跨过酸液峡谷 · 下潜剧毒地窟采铁矿", 162.0, PixelTheme.COL_POISON)
	add_world_banner(Vector2(1060.0, 304.0), "◆ 剧毒地窟 · 富铁矿脉与隐秘宝箱 ◆", "", 166.0, PixelTheme.COL_POISON)
	add_world_banner(Vector2(1795.0, 134.0), "▲ 剧毒史莱姆王 · 击败解锁暗黑骑士 ▲", "", 156.0, PixelTheme.COL_DANGER)

	spawn_portal(Vector2(54.0, GROUND_Y), "pixel_town", "返回像素镇", "res://assets/sprites/portal_town.png", Color("#41a6f6"))

	# === RESOURCES ===
	var resource_spawns: Array = [
		{"pos": Vector2(204.0, GROUND_Y), "type": "poison_tree"},
		{"pos": Vector2(276.0, 148.0), "type": "iron_rock"},
		{"pos": Vector2(530.0, 168.0), "type": "poison_tree"},
		{"pos": Vector2(640.0, 168.0), "type": "iron_rock"},
		{"pos": Vector2(750.0, 168.0), "type": "coal_rock"},
		{"pos": Vector2(610.0, 92.0), "type": "pot"},
		{"pos": Vector2(1020.0, 184.0), "type": "poison_tree"},
		{"pos": Vector2(1130.0, 184.0), "type": "iron_rock"},
		{"pos": Vector2(1215.0, 54.0), "type": "iron_rock"},
		{"pos": Vector2(1340.0, 148.0), "type": "coal_rock"},
		{"pos": Vector2(1420.0, 148.0), "type": "poison_tree"},
		# Underground Venom Crypt
		{"pos": Vector2(530.0, CAVE_FLOOR_Y), "type": "pot"},
		{"pos": Vector2(710.0, CAVE_FLOOR_Y), "type": "iron_rock"},
		{"pos": Vector2(970.0, CAVE_FLOOR_Y), "type": "coal_rock"},
		{"pos": Vector2(1120.0, CAVE_FLOOR_Y), "type": "iron_rock"},
		{"pos": Vector2(1290.0, CAVE_FLOOR_Y), "type": "iron_rock"},
		{"pos": Vector2(1410.0, CAVE_FLOOR_Y), "type": "pot"}
	]
	for rs in resource_spawns:
		register_resource_spawn(rs["pos"], String(rs["type"]), 26.0)

	# Underground Moving Stone Traps
	spawn_moving_stone_trap(Vector2(760.0, CAVE_FLOOR_Y - 12.0), 48.0, 2.0, 2)
	spawn_moving_stone_trap(Vector2(1220.0, CAVE_FLOOR_Y - 12.0), 48.0, 2.2, 2)

	# === MONSTERS ===
	var monster_spawns: Array = [
		{"pos": Vector2(580.0, 168.0 - 22.0), "id": "venom_slime"},
		{"pos": Vector2(730.0, 168.0 - 22.0), "id": "venom_slime"},
		{"pos": Vector2(1070.0, 184.0 - 22.0), "id": "venom_slime"},
		{"pos": Vector2(1020.0, 82.0), "id": "fira"},
		{"pos": Vector2(1370.0, 148.0 - 22.0), "id": "mummy"},
		# Underground Crypt Mobs
		{"pos": Vector2(680.0, CAVE_FLOOR_Y - 22.0), "id": "mummy"},
		{"pos": Vector2(1040.0, CAVE_FLOOR_Y - 22.0), "id": "venom_slime"},
		{"pos": Vector2(1350.0, CAVE_FLOOR_Y - 22.0), "id": "venom_slime"}
	]
	for ms in monster_spawns:
		register_monster_spawn(ms["pos"], String(ms["id"]), 18.0)

	# Crypt Secret Chest + Boss Venom King + Boss Reward Chest
	spawn_treasure_chest(Vector2(600.0, CAVE_FLOOR_Y), "darklands_crypt_chest", "free_reward")
	spawn_boss_entity(Vector2(2070.0, GROUND_Y - 40.0), "venom_king_boss")
	spawn_treasure_chest(Vector2(2315.0, GROUND_Y), "darklands_reward_chest", "free_reward")

	spawn_player(Vector2(104.0, GROUND_Y - 24.0))
