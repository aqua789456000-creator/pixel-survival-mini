extends "res://scripts/worlds/WorldBase.gd"
## Pixel Town (pixel_town): Safe hub with 3 NPCs, controls board, and portals to Grasslands & Darklands.

const TOWN_WIDTH: float = 640.0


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

	# Soft pixel clouds
	add_pixel_cloud(56.0, 48.0, 48.0, Color("#f4f9ff"))
	add_pixel_cloud(210.0, 34.0, 62.0, Color("#ffffff"))
	add_pixel_cloud(420.0, 50.0, 52.0, Color("#f4f9ff"))
	add_pixel_cloud(545.0, 38.0, 44.0, Color("#ffffff"))

	# Distant rolling green hills behind the village
	add_distant_hill(20.0, 180.0, 46.0, Color("#5a9c64"))
	add_distant_hill(170.0, 220.0, 58.0, Color("#4b8a58"))
	add_distant_hill(370.0, 210.0, 50.0, Color("#5a9c64"))
	add_distant_hill(510.0, 160.0, 42.0, Color("#4b8a58"))

	# Cozy town cottages & lamp posts
	add_prop_sprite(Vector2(150.0, GROUND_Y), "res://assets/sprites/prop_town_house.png", Vector2(64.0, 48.0), Color("#b86f50"))
	add_prop_sprite(Vector2(320.0, GROUND_Y), "res://assets/sprites/prop_town_house.png", Vector2(64.0, 48.0), Color("#a25a40"))
	add_prop_sprite(Vector2(490.0, GROUND_Y), "res://assets/sprites/prop_town_house.png", Vector2(64.0, 48.0), Color("#b86f50"))
	_add_town_lamp(Vector2(108.0, GROUND_Y))
	_add_town_lamp(Vector2(256.0, GROUND_Y))
	_add_town_lamp(Vector2(384.0, GROUND_Y))
	_add_town_lamp(Vector2(536.0, GROUND_Y))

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
		Vector2(320.0, 56.0),
		"★ 像素镇 · Pixel Town (安全区) ★",
		"A/D 移动 | W/Space 跳跃 | S+Space 下跳 | 1-5 切快捷栏\nJ/左键 使用 | E 交互 | I 背包混合台 | H 回城",
		316.0,
		PixelTheme.COL_GOLD
	)

	# Left Portal -> Grasslands
	spawn_portal(
		Vector2(52.0, GROUND_Y),
		"grasslands",
		"前往草原",
		"res://assets/sprites/portal_grass.png",
		Color("#38b764")
	)

	# 3 Town NPCs
	spawn_npc(
		Vector2(196.0, GROUND_Y),
		"npc_guide",
		"生存导师",
		"res://assets/sprites/npc_guide.png",
		Color("#41a6f6")
	)
	spawn_npc(
		Vector2(320.0, GROUND_Y),
		"npc_miffie",
		"米菲 Miffie",
		"res://assets/sprites/npc_miffie.png",
		Color("#ff77a8")
	)
	spawn_npc(
		Vector2(444.0, GROUND_Y),
		"npc_merchant",
		"杂货商人",
		"res://assets/sprites/npc_merchant.png",
		Color("#feae34")
	)

	# Right Portal -> Darklands
	spawn_portal(
		Vector2(588.0, GROUND_Y),
		"darklands",
		"前往毒界",
		"res://assets/sprites/portal_dark.png",
		Color("#b55088")
	)

	# Spawn player safely in the town plaza
	spawn_player(Vector2(258.0, GROUND_Y - 24.0))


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
