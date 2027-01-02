extends CharacterBody2D
## Arena final boss: Flame Demon Lord.
## Features high-speed demon leaps with landing flame shockwaves, 3-way fireball fan barrages,
## wall/turret bashing, boss HP bar signaling, and guaranteed arena victory drops.
## Contract: docs/CONTRACTS.md Section 7.6 (Layer 3 Monster, mask Layer 1 Terrain, groups "monsters" & "boss").

const EntityVFX = preload("res://scripts/entities/EntityVFX.gd")
const LOOT_DROP_SCENE: PackedScene = preload("res://scenes/entities/LootDrop.tscn")

const GRAVITY: float = 680.0
const MAX_FALL_SPEED: float = 400.0
const ENGAGE_RANGE: float = 1200.0
const LEAP_SHOCKWAVE_RADIUS: float = 62.0
const HEAVY_SHOCKWAVE_RADIUS: float = 76.0
const FIREBALL_SPEED: float = 165.0
const FIREBALL_SPREAD_RAD: float = 0.24

enum DemonState { CHASE, CAST_FIREBALL, AIR_LEAP, AIR_HEAVY_SLAM }

@export var monster_id: String = "arena_demon_boss"

var boss_name: String = "烈焰魔王"
var max_hp: int = 340
var current_hp: int = 340
var contact_damage: int = 26
var move_speed: float = 90.0
var jump_velocity: float = -275.0
var jump_interval: float = 1.5
var fireball_interval: float = 3.2
var contact_poison_duration: float = 2.5
var coin_drop: int = 220
var drops: Array = []

var _sprite: Sprite2D = null
var _collision_shape: CollisionShape2D = null
var _hurtbox_area: Area2D = null
var _nodes_built: bool = false

var _state: DemonState = DemonState.CHASE
var _facing_dir: float = -1.0
var _jump_timer: float = 0.9
var _fireball_timer: float = 2.4
var _cast_telegraph_timer: float = 0.0
var _leaps_until_heavy: int = 2
var _anim_timer: float = 0.0
var _hurt_flash_timer: float = 0.0
var _recoil_scale: Vector2 = Vector2.ONE
var _wall_attack_cooldown: float = 0.0
var _poison_dps: int = 0
var _poison_timer: float = 0.0
var _poison_tick_acc: float = 0.0
var _bar_shown: bool = false
var _is_dead: bool = false
var _spawn_origin: Vector2 = Vector2.ZERO
var _spawn_origin_recorded: bool = false


func _ready() -> void:
	add_to_group("monsters")
	add_to_group("boss")
	collision_layer = 4
	collision_mask = 1
	z_index = 9
	_build_nodes()
	_apply_boss_def()


func _exit_tree() -> void:
	if _bar_shown and not _is_dead:
		_bar_shown = false
		EventBus.boss_hp_changed.emit(boss_name, 0, max_hp, false)


func setup_monster(p_monster_id: String = "arena_demon_boss") -> void:
	monster_id = p_monster_id if not p_monster_id.is_empty() else "arena_demon_boss"
	if _nodes_built:
		_apply_boss_def()


func take_hit(
	damage: int,
	knockback_dir: float,
	poison_dps: int = 0,
	poison_duration: float = 0.0
) -> void:
	take_hit_detailed(damage, knockback_dir, 140.0, false, poison_dps, poison_duration)


func take_hit_detailed(
	damage: int,
	knockback_dir: float,
	knockback_strength: float = 140.0,
	is_crit: bool = false,
	poison_dps: int = 0,
	poison_duration: float = 0.0
) -> void:
	if _is_dead:
		return
	var dmg: int = maxi(1, damage)
	current_hp = maxi(0, current_hp - dmg)
	_hurt_flash_timer = 0.16 if is_crit else 0.13
	_recoil_scale = Vector2(1.22, 0.80) if is_crit else Vector2(1.14, 0.88)
	_ensure_bar_visible()

	if absf(knockback_dir) > 0.01 and _state == DemonState.CHASE and knockback_strength > 10.0:
		velocity.x += signf(knockback_dir) * clampf(knockback_strength * 0.22, 16.0, 52.0)

	AudioManager.play_sfx("sfx_crit" if is_crit else "sfx_hit_mob", 0.84 if is_crit else 0.74)
	EntityVFX.spawn_hit_sparks(
		get_parent(),
		global_position + Vector2(0.0, -32.0),
		Color(1.0, 0.88, 0.25) if is_crit else Color(1.0, 0.45, 0.18),
		Color.WHITE,
		11 if is_crit else 7,
		knockback_dir,
		125.0 if is_crit else 92.0
	)
	var text_col: Color = Color(1.0, 0.90, 0.22) if is_crit else (Color(0.82, 0.45, 1.0) if (poison_dps > 0 and poison_duration > 0.0) else Color.WHITE)
	EntityVFX.spawn_floating_text(
		get_parent(),
		global_position + Vector2(0.0, -62.0),
		("CRIT -%d!" % dmg) if is_crit else ("-%d" % dmg),
		text_col,
		is_crit
	)

	if poison_dps > 0 and poison_duration > 0.0:
		_poison_dps = maxi(_poison_dps, poison_dps)
		_poison_timer = maxf(_poison_timer, poison_duration)

	EventBus.boss_hp_changed.emit(boss_name, current_hp, max_hp, true)
	if current_hp <= 0:
		_die()


func _build_nodes() -> void:
	if _nodes_built:
		return
	_nodes_built = true

	_sprite = Sprite2D.new()
	_sprite.name = "Sprite2D"
	_sprite.hframes = 4
	_sprite.vframes = 1
	_sprite.frame = 0
	_sprite.position = Vector2(0.0, -32.0)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sprite)

	_collision_shape = CollisionShape2D.new()
	_collision_shape.name = "CollisionShape2D"
	var rect := RectangleShape2D.new()
	rect.size = Vector2(42.0, 46.0)
	_collision_shape.shape = rect
	_collision_shape.position = Vector2(0.0, -23.0)
	add_child(_collision_shape)

	_hurtbox_area = Area2D.new()
	_hurtbox_area.name = "ContactArea"
	_hurtbox_area.collision_layer = 0
	_hurtbox_area.collision_mask = 2
	_hurtbox_area.monitoring = true
	_hurtbox_area.monitorable = false
	var hurt_shape := CollisionShape2D.new()
	var hurt_rect := RectangleShape2D.new()
	hurt_rect.size = Vector2(46.0, 46.0)
	hurt_shape.shape = hurt_rect
	hurt_shape.position = Vector2(0.0, -23.0)
	_hurtbox_area.add_child(hurt_shape)
	add_child(_hurtbox_area)


func _apply_boss_def() -> void:
	var def: Dictionary = DataRegistry.get_monster(monster_id)
	if def.is_empty():
		def = DataRegistry.get_monster("arena_demon_boss")
		monster_id = "arena_demon_boss"

	boss_name = String(def.get("name", "烈焰魔王"))
	max_hp = maxi(1, int(def.get("max_hp", 340)))
	current_hp = max_hp
	contact_damage = maxi(1, int(def.get("damage", 26)))
	move_speed = float(def.get("move_speed", 90.0))
	jump_velocity = float(def.get("jump_velocity", -275.0))
	jump_interval = maxf(0.7, float(def.get("jump_interval", 1.5)))
	fireball_interval = maxf(1.5, float(def.get("fireball_interval", 3.2)))
	contact_poison_duration = float(def.get("poison_duration", 2.5))
	coin_drop = int(def.get("coin_drop", 220))
	drops = def.get("drops", [])

	var fw: int = int(def.get("frame_width", 64))
	var fh: int = int(def.get("frame_height", 64))

	if _sprite != null:
		var sheet_path: String = String(def.get("sprite_sheet", "res://assets/sprites/boss_arena_demon_sheet.png"))
		var tex: Texture2D = DataRegistry.load_texture(sheet_path)
		if tex == null:
			tex = EntityVFX.make_fallback_sheet(fw, fh, 4, Color(0.84, 0.22, 0.16, 1.0))
		_sprite.texture = tex
		_sprite.hframes = 4
		_sprite.vframes = 1
		_sprite.position = Vector2(0.0, -float(fh) * 0.5)


func _physics_process(delta: float) -> void:
	if _is_dead:
		return
	if not _spawn_origin_recorded:
		_spawn_origin = global_position
		_spawn_origin_recorded = true
	if get_tree() == null or get_tree().paused or bool(get_tree().get_meta("modal_open", false)):
		return

	if global_position.y > 650.0:
		global_position = _spawn_origin
		velocity = Vector2.ZERO

	_update_poison(delta)
	if _is_dead:
		return

	if _wall_attack_cooldown > 0.0:
		_wall_attack_cooldown = maxf(0.0, _wall_attack_cooldown - delta)

	var player: Node2D = _find_player()
	var dist_to_player: float = 9999.0
	if player != null:
		dist_to_player = global_position.distance_to(player.global_position)
		if dist_to_player <= ENGAGE_RANGE:
			_ensure_bar_visible()

	var prev_state: DemonState = _state
	_update_demon_ai(delta, player, dist_to_player)

	velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)
	move_and_slide()

	if (prev_state == DemonState.AIR_LEAP or prev_state == DemonState.AIR_HEAVY_SLAM) and is_on_floor():
		_trigger_flame_landing(player, prev_state == DemonState.AIR_HEAVY_SLAM)

	_handle_wall_collisions()
	_check_player_contact(player)
	_update_visuals(delta)


func _update_demon_ai(delta: float, player: Node2D, dist_to_player: float) -> void:
	match _state:
		DemonState.CHASE:
			if player == null or dist_to_player > ENGAGE_RANGE + 120.0:
				velocity.x = move_toward(velocity.x, 0.0, 260.0 * delta)
				return

			var dx: float = player.global_position.x - global_position.x
			_facing_dir = 1.0 if dx >= 0.0 else -1.0

			if is_on_floor():
				velocity.x = move_toward(velocity.x, _facing_dir * move_speed * 0.9, 320.0 * delta)
				_fireball_timer -= delta
				_jump_timer -= delta

				if _fireball_timer <= 0.0:
					_fireball_timer = fireball_interval
					_state = DemonState.CAST_FIREBALL
					_cast_telegraph_timer = 0.38
				elif _jump_timer <= 0.0:
					_jump_timer = jump_interval
					if _leaps_until_heavy <= 0:
						_leaps_until_heavy = 2
						_state = DemonState.AIR_HEAVY_SLAM
						velocity.y = jump_velocity * 1.22
						velocity.x = clampf(dx * 1.35, -210.0, 210.0)
						AudioManager.play_sfx("sfx_slime_jump", 0.56)
					else:
						_leaps_until_heavy -= 1
						_state = DemonState.AIR_LEAP
						velocity.y = jump_velocity * 0.95
						velocity.x = _facing_dir * move_speed * 1.75
						AudioManager.play_sfx("sfx_slime_jump", 0.70)

		DemonState.CAST_FIREBALL:
			velocity.x = move_toward(velocity.x, 0.0, 380.0 * delta)
			if player != null:
				_facing_dir = 1.0 if (player.global_position.x >= global_position.x) else -1.0
			_cast_telegraph_timer -= delta
			if _cast_telegraph_timer <= 0.0:
				_fire_three_way_fireballs(player)
				_state = DemonState.CHASE

		DemonState.AIR_LEAP:
			pass

		DemonState.AIR_HEAVY_SLAM:
			if velocity.y > 0.0:
				velocity.y = minf(velocity.y + 420.0 * delta, MAX_FALL_SPEED + 70.0)


func _fire_three_way_fireballs(player: Node2D) -> void:
	var origin: Vector2 = global_position + Vector2(_facing_dir * 16.0, -30.0)
	var base_dir: Vector2 = Vector2(_facing_dir, 0.0)
	if player != null:
		var target_pos: Vector2 = player.global_position + Vector2(0.0, -14.0)
		var delta_vec: Vector2 = target_pos - origin
		if delta_vec.length_squared() > 1.0:
			base_dir = delta_vec.normalized()

	var fireball_damage: int = maxi(10, int(round(float(contact_damage) * 0.72)))
	AudioManager.play_sfx("sfx_turret_shoot", 0.62)
	for angle_offset in [-FIREBALL_SPREAD_RAD, 0.0, FIREBALL_SPREAD_RAD]:
		var dir: Vector2 = base_dir.rotated(angle_offset)
		EntityVFX.spawn_enemy_fireball(
			get_parent(),
			origin,
			dir,
			FIREBALL_SPEED,
			fireball_damage,
			contact_poison_duration,
			Color(1.0, 0.36, 0.10, 1.0)
		)


func _trigger_flame_landing(player: Node2D, is_heavy: bool) -> void:
	_state = DemonState.CHASE
	velocity.x *= 0.35
	_recoil_scale = Vector2(1.30, 0.72) if is_heavy else Vector2(1.18, 0.84)
	var radius: float = HEAVY_SHOCKWAVE_RADIUS if is_heavy else LEAP_SHOCKWAVE_RADIUS
	AudioManager.play_sfx("sfx_hit_mob", 0.52 if is_heavy else 0.66)
	EventBus.camera_shake_requested.emit(6.4 if is_heavy else 3.8, 0.25 if is_heavy else 0.16)
	EntityVFX.spawn_shockwave(
		get_parent(),
		global_position,
		Color(1.0, 0.42, 0.14, 0.96),
		radius
	)
	EntityVFX.spawn_hit_sparks(
		get_parent(),
		global_position + Vector2(0.0, -6.0),
		Color(1.0, 0.48, 0.14),
		Color(1.0, 0.92, 0.45),
		12 if is_heavy else 7,
		0.0,
		118.0
	)

	if player != null and player.has_method("take_damage"):
		var dx: float = player.global_position.x - global_position.x
		var dy: float = absf(player.global_position.y - global_position.y)
		if absf(dx) <= radius and dy <= 44.0:
			var kb: float = signf(dx)
			if absf(kb) < 0.01:
				kb = _facing_dir
			var mult: float = 1.20 if is_heavy else 0.85
			var slam_dmg: int = int(round(float(contact_damage) * mult))
			player.take_damage(slam_dmg, kb, contact_poison_duration)


func _handle_wall_collisions() -> void:
	if _wall_attack_cooldown > 0.0:
		return
	for i in range(get_slide_collision_count()):
		var col := get_slide_collision(i)
		if col == null:
			continue
		var collider: Object = col.get_collider()
		if collider is Node and (collider as Node).is_in_group("placed_walls"):
			if collider.has_method("take_wall_damage"):
				collider.take_wall_damage(maxi(18, contact_damage))
				_wall_attack_cooldown = 0.70
				break


func _check_player_contact(player: Node2D) -> void:
	if _hurtbox_area != null:
		for body in _hurtbox_area.get_overlapping_bodies():
			if body.is_in_group("player") and body.has_method("take_damage"):
				var kb: float = signf(body.global_position.x - global_position.x)
				if absf(kb) < 0.01:
					kb = _facing_dir
				body.take_damage(contact_damage, kb, contact_poison_duration)
				return
	if player != null and player.has_method("take_damage"):
		var delta_vec: Vector2 = (player.global_position + Vector2(0.0, -12.0)) - (global_position + Vector2(0.0, -23.0))
		if delta_vec.length() <= 27.0:
			var kb: float = signf(delta_vec.x)
			if absf(kb) < 0.01:
				kb = _facing_dir
			player.take_damage(contact_damage, kb, contact_poison_duration)


func _update_poison(delta: float) -> void:
	if _poison_timer <= 0.0:
		return
	_poison_timer -= delta
	_poison_tick_acc += delta
	if _poison_tick_acc >= 1.0:
		_poison_tick_acc -= 1.0
		var dot: int = maxi(1, _poison_dps)
		current_hp = maxi(0, current_hp - dot)
		EntityVFX.spawn_floating_text(
			get_parent(),
			global_position + Vector2(0.0, -62.0),
			"-%d" % dot,
			Color(0.75, 0.35, 1.0)
		)
		EventBus.boss_hp_changed.emit(boss_name, current_hp, max_hp, true)
		if current_hp <= 0:
			_die()
			return
	if _poison_timer <= 0.0:
		_poison_timer = 0.0
		_poison_dps = 0
		_poison_tick_acc = 0.0


func _update_visuals(delta: float) -> void:
	if _sprite == null:
		return
	_sprite.flip_h = (_facing_dir < 0.0)
	_recoil_scale = _recoil_scale.lerp(Vector2.ONE, clampf(delta * 14.0, 0.0, 1.0))

	var base_scale := Vector2.ONE
	match _state:
		DemonState.CAST_FIREBALL:
			_sprite.frame = 3
			base_scale = Vector2(1.12, 0.94)
		DemonState.AIR_LEAP, DemonState.AIR_HEAVY_SLAM:
			_sprite.frame = 2 if velocity.y < 0.0 else 3
			base_scale = Vector2(0.92, 1.12)
		DemonState.CHASE:
			base_scale = Vector2.ONE
			_anim_timer += delta * 4.5
			_sprite.frame = int(_anim_timer) % 2

	_sprite.scale = Vector2(base_scale.x * _recoil_scale.x, base_scale.y * _recoil_scale.y)

	if _hurt_flash_timer > 0.0:
		_hurt_flash_timer = maxf(0.0, _hurt_flash_timer - delta)
		_sprite.modulate = Color(2.4, 2.4, 2.4, 1.0)
	elif _state == DemonState.CAST_FIREBALL:
		_sprite.modulate = Color(1.5, 0.85, 0.55, 1.0)
	elif _poison_timer > 0.0:
		_sprite.modulate = Color(0.95, 0.65, 1.0, 1.0)
	else:
		_sprite.modulate = Color.WHITE


func _ensure_bar_visible() -> void:
	if not _bar_shown:
		_bar_shown = true
		EventBus.boss_hp_changed.emit(boss_name, current_hp, max_hp, true)


func _die() -> void:
	if _is_dead:
		return
	_is_dead = true
	_bar_shown = false

	EventBus.boss_hp_changed.emit(boss_name, 0, max_hp, false)
	AudioManager.play_sfx("sfx_quest_done")
	EventBus.camera_shake_requested.emit(7.5, 0.32)
	EntityVFX.spawn_hit_sparks(
		get_parent(),
		global_position + Vector2(0.0, -32.0),
		Color(1.0, 0.55, 0.16),
		Color(1.0, 0.94, 0.45),
		20,
		0.0,
		150.0
	)

	if coin_drop > 0:
		InventoryManager.add_coins(coin_drop)

	var parent_node: Node = get_parent()
	for drop_entry in drops:
		if not (drop_entry is Dictionary):
			continue
		var drop_dict: Dictionary = drop_entry
		var chance: float = float(drop_dict.get("chance", 1.0))
		if randf() <= chance:
			var min_amt: int = int(drop_dict.get("min", 1))
			var max_amt: int = int(drop_dict.get("max", min_amt))
			var qty: int = randi_range(min_amt, maxi(min_amt, max_amt))
			var drop_item_id: String = String(drop_dict.get("item_id", ""))
			if qty > 0 and not drop_item_id.is_empty() and parent_node != null:
				if drop_item_id == "iron_bar" and qty > 1:
					for _i in range(qty):
						_spawn_single_loot(parent_node, drop_item_id, 1)
				else:
					_spawn_single_loot(parent_node, drop_item_id, qty)

	EventBus.monster_killed.emit(monster_id, global_position)
	EventBus.toast_requested.emit("★ 称霸竞技场！%s 已被击败！" % boss_name)
	queue_free()


func _spawn_single_loot(parent_node: Node, drop_item_id: String, qty: int) -> void:
	var loot := LOOT_DROP_SCENE.instantiate() as Node2D
	if loot == null:
		return
	var spawn_world: Vector2 = global_position + Vector2(randf_range(-24.0, 24.0), -20.0)
	loot.position = (parent_node as Node2D).to_local(spawn_world) if parent_node is Node2D else spawn_world
	if loot.has_method("setup_loot"):
		loot.setup_loot(drop_item_id, qty)
	parent_node.call_deferred("add_child", loot)


func _find_player() -> Node2D:
	if get_tree() == null:
		return null
	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return null
	return players[0] as Node2D
