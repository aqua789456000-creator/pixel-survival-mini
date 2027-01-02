extends "res://scripts/worlds/WorldBase.gd"
## Multi-Tier Flame Arena (arena): 1080px volcanic coliseum with solid side ramparts,
## 3-tier center platforms, corner magma basins, 3 escalating waves (60s), and Flame Demon Lord!

const ARENA_WIDTH: float = 1080.0
const WAVE_DURATION: float = 20.0
const TOTAL_WAVES: int = 3
const BOSS_SPAWN_TIME: float = 60.0
const MAX_REGULAR_MOBS: int = 6

var elapsed_sec: float = 0.0
var current_wave: int = 1
var boss_spawned: bool = false
var boss_defeated: bool = false

var _wave_spawn_timer: float = 1.5
var _hud_emit_acc: float = 0.0
var _active_mobs: Array[Node] = []
var _boss_node: Node2D = null


func _ready() -> void:
	super._ready()
	EventBus.monster_killed.connect(_on_monster_killed)
	_emit_arena_status()
	EventBus.toast_requested.emit("★ 烈焰竞技场开始！善用三层高台撑过 3 波怪潮迎战烈焰魔王！")


func _exit_tree() -> void:
	super._exit_tree()
	if EventBus.monster_killed.is_connected(_on_monster_killed):
		EventBus.monster_killed.disconnect(_on_monster_killed)
	EventBus.arena_status_changed.emit(0, 0.0, false, false)
	EventBus.boss_hp_changed.emit("", 0, 1, false)


func _build_world() -> void:
	map_id = "arena"
	cam_limit_top = -140
	cam_limit_bottom = 290
	build_world_bounds(ARENA_WIDTH, -220.0, 380.0)

	# Fiery crimson volcanic coliseum backdrop
	build_sky_bands([
		{"y": -140.0, "h": 180.0, "color": Color("#1d0914")},
		{"y": 40.0, "h": 70.0, "color": Color("#3b1220")},
		{"y": 110.0, "h": 58.0, "color": Color("#631d26")},
		{"y": 168.0, "h": 52.0, "color": Color("#8c2d23")}
	])

	for cx in [120.0, 360.0, 620.0, 880.0]:
		add_pixel_cloud(cx, 118.0 + float(int(cx) % 24), 68.0, Color(0.95, 0.38, 0.18, 0.22))

	for px in [180.0, 380.0, 540.0, 700.0, 900.0]:
		var pillar := ColorRect.new()
		pillar.position = Vector2(px - 10.0, 44.0)
		pillar.size = Vector2(20.0, GROUND_Y - 44.0)
		pillar.color = Color("#28131d")
		pillar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg_root.add_child(pillar)

		var brazier := ColorRect.new()
		brazier.position = Vector2(px - 7.0, 36.0)
		brazier.size = Vector2(14.0, 8.0)
		brazier.color = Color("#feae34")
		brazier.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg_root.add_child(brazier)

	# Main volcanic arena floor + stepped solid side ramparts
	build_ground(0.0, ARENA_WIDTH, "res://assets/sprites/tile_dark_top.png", "res://assets/sprites/tile_dark_rock.png", Color("#5e2c3a"), Color("#2b151e"))
	build_solid_block(0.0, 180.0, 112.0, 36.0, "res://assets/sprites/tile_dark_top.png", "res://assets/sprites/tile_dark_rock.png", Color("#5e2c3a"), Color("#2b151e"), true)
	build_solid_block(968.0, 180.0, 112.0, 36.0, "res://assets/sprites/tile_dark_top.png", "res://assets/sprites/tile_dark_rock.png", Color("#5e2c3a"), Color("#2b151e"), true)

	# 3-Tier symmetrical coliseum combat platforms
	var platforms: Array = [
		{"x": 144.0, "y": 168.0, "w": 112.0},
		{"x": 310.0, "y": 124.0, "w": 112.0},
		{"x": 468.0, "y": 80.0, "w": 144.0},
		{"x": 658.0, "y": 124.0, "w": 112.0},
		{"x": 824.0, "y": 168.0, "w": 112.0}
	]
	for pf in platforms:
		build_one_way_platform(
			float(pf["x"]),
			float(pf["y"]),
			float(pf["w"]),
			"res://assets/sprites/tile_dark_platform.png",
			Color("#4f2836")
		)

	# Ceramic supply pots on ramparts
	register_resource_spawn(Vector2(1024.0, 180.0), "pot", 28.0)

	add_world_banner(
		Vector2(540.0, 22.0),
		"◆ 烈焰竞技场 · 立体斗兽台 ◆",
		"3 波递进怪潮（60秒）→ 烈焰魔王降临！善用三层高台躲火球",
		240.0,
		PixelTheme.COL_DANGER
	)

	spawn_portal(Vector2(54.0, 180.0), "pixel_town", "撤离回城", "res://assets/sprites/portal_town.png", Color("#41a6f6"))

	spawn_player(Vector2(180.0, GROUND_Y - 24.0))

	_spawn_arena_mob("green_slime", Vector2(760.0, GROUND_Y - 22.0))
	_spawn_arena_mob("pink_slime", Vector2(880.0, GROUND_Y - 22.0))


func _process(delta: float) -> void:
	super._process(delta)
	advance_arena_time(delta)


func advance_arena_time(delta: float) -> void:
	if delta <= 0.0:
		return
	elapsed_sec += delta
	_prune_dead_mobs()

	if not boss_spawned:
		var new_wave: int = clampi(int(floorf(elapsed_sec / WAVE_DURATION)) + 1, 1, TOTAL_WAVES)
		if new_wave != current_wave:
			current_wave = new_wave
			EventBus.toast_requested.emit("★ 竞技场第 %d 波开始！" % current_wave)
			_spawn_wave_burst(current_wave)
			_emit_arena_status()

		if elapsed_sec >= BOSS_SPAWN_TIME:
			_trigger_arena_boss()
		else:
			_wave_spawn_timer -= delta
			if _wave_spawn_timer <= 0.0:
				_spawn_wave_reinforcement(current_wave)
				_wave_spawn_timer = 5.0 if current_wave == 1 else (4.4 if current_wave == 2 else 3.8)

	_hud_emit_acc += delta
	if _hud_emit_acc >= 0.25:
		_hud_emit_acc = 0.0
		_emit_arena_status()


func _trigger_arena_boss() -> void:
	if boss_spawned:
		return
	boss_spawned = true
	current_wave = TOTAL_WAVES
	AudioManager.play_sfx("sfx_boss_warning")
	EventBus.toast_requested.emit("▲ 烈焰魔王降临竞技场！")
	_boss_node = spawn_arena_boss(Vector2(820.0, GROUND_Y - 40.0), "arena_demon_boss")
	_emit_arena_status()


func _spawn_wave_burst(wave_idx: int) -> void:
	if wave_idx == 2:
		_spawn_arena_mob("grass_beetle", Vector2(720.0, GROUND_Y - 22.0))
		_spawn_arena_mob("mummy", Vector2(900.0, GROUND_Y - 22.0))
	elif wave_idx == 3:
		_spawn_arena_mob("venom_slime", Vector2(680.0, GROUND_Y - 22.0))
		_spawn_arena_mob("venom_slime", Vector2(900.0, GROUND_Y - 22.0))


func _spawn_wave_reinforcement(wave_idx: int) -> void:
	if _active_mobs.size() >= MAX_REGULAR_MOBS:
		return
	var spawn_x: float = 900.0 if (_active_mobs.size() % 2 == 0) else 280.0
	if is_instance_valid(player) and absf(player.global_position.x - spawn_x) < 90.0:
		spawn_x = 900.0 if spawn_x < 540.0 else 280.0
	var mob_id: String = "green_slime"
	if wave_idx == 1:
		mob_id = "green_slime" if (_active_mobs.size() % 2 == 0) else "grass_beetle"
	elif wave_idx == 2:
		mob_id = "mummy" if (_active_mobs.size() % 2 == 0) else "venom_slime"
	else:
		mob_id = "venom_slime"
	_spawn_arena_mob(mob_id, Vector2(spawn_x, GROUND_Y - 22.0))


func _spawn_arena_mob(monster_id: String, pos: Vector2) -> void:
	if _active_mobs.size() >= MAX_REGULAR_MOBS:
		return
	var mob: Node2D = spawn_monster(pos, monster_id)
	if mob != null:
		if "relentless_aggro" in mob:
			mob.relentless_aggro = true
		_active_mobs.append(mob)


func _prune_dead_mobs() -> void:
	for i in range(_active_mobs.size() - 1, -1, -1):
		if not is_instance_valid(_active_mobs[i]):
			_active_mobs.remove_at(i)


func _on_monster_killed(monster_id: String, _world_pos: Vector2) -> void:
	if monster_id == "arena_demon_boss" and not boss_defeated:
		boss_defeated = true
		AudioManager.play_sfx("sfx_quest_done")
		EventBus.toast_requested.emit("★ 烈焰魔王已被击败！竞技场制霸！")
		_emit_arena_status()


func _emit_arena_status() -> void:
	var remain: float = maxf(0.0, BOSS_SPAWN_TIME - elapsed_sec) if not boss_spawned else 0.0
	EventBus.arena_status_changed.emit(current_wave, remain, boss_spawned, true)
