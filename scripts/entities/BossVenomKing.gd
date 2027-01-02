extends CharacterBody2D
## Darklands final boss: Giant Venom Slime King.
## Features pursuit hops, telegraphed high-jump slam with shockwave AoE + poison,
## periodic venom_slime summoning (capped at 3 live summons), and boss HP bar signaling.
## Contract: docs/CONTRACTS.md Section 3.2 & Section 6 (Layer 3 Monster, groups "monsters" & "boss").

const EntityVFX = preload("res://scripts/entities/EntityVFX.gd")
const LOOT_DROP_SCENE: PackedScene = preload("res://scenes/entities/LootDrop.tscn")
const MONSTER_SCENE: PackedScene = preload("res://scenes/entities/Monster.tscn")

const GRAVITY: float = 640.0
const MAX_FALL_SPEED: float = 380.0
const ENGAGE_RANGE: float = 340.0
const SLAM_SHOCKWAVE_RADIUS: float = 68.0
const MAX_SUMMONED_MINIONS: int = 3

enum BossState { IDLE_CHASE, CHARGE_SLAM, AIR_SLAM }

@export var monster_id: String = "venom_king_boss"

var boss_name: String = "剧毒史莱姆王"
var max_hp: int = 240
var current_hp: int = 240
var contact_damage: int = 22
var move_speed: float = 78.0
var jump_velocity: float = -260.0
var jump_interval: float = 1.8
var summon_interval: float = 8.0
var summon_monster_id: String = "venom_slime"
var contact_poison_duration: float = 3.0
var coin_drop: int = 120
var drops: Array = []

var _sprite: Sprite2D = null
var _collision_shape: CollisionShape2D = null
var _hurtbox_area: Area2D = null
var _nodes_built: bool = false

var _state: BossState = BossState.IDLE_CHASE
var _facing_dir: float = -1.0
var _jump_timer: float = 1.2
var _hops_until_slam: int = 2
var _charge_timer: float = 0.0
var _summon_timer: float = 6.0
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
var _summoned_minions: Array[Node] = []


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


func setup_monster(p_monster_id: String = "venom_king_boss") -> void:
	monster_id = p_monster_id if not p_monster_id.is_empty() else "venom_king_boss"
	if _nodes_built:
		_apply_boss_def()


func take_hit(
	damage: int,
	knockback_dir: float,
	poison_dps: int = 0,
	poison_duration: float = 0.0
) -> void:
	take_hit_detailed(damage, knockback_dir, poison_dps, poison_duration, 140.0, false)


func take_hit_detailed(
	damage: int,
	knockback_dir: float,
	poison_dps: int = 0,
	poison_duration: float = 0.0,
	knockback_strength: float = 140.0,
	is_crit: bool = false
) -> void:
	if _is_dead:
		return
	var dmg: int = maxi(1, damage)
	current_hp = maxi(0, current_hp - dmg)
	_hurt_flash_timer = 0.16 if is_crit else 0.13
	_recoil_scale = Vector2(1.22, 0.80) if is_crit else Vector2(1.14, 0.88)
	_ensure_bar_visible()

	# Boss has heavy knockback resistance, scaled slightly by weapon knockback
	if absf(knockback_dir) > 0.01 and _state == BossState.IDLE_CHASE and knockback_strength > 10.0:
		velocity.x += signf(knockback_dir) * clampf(knockback_strength * 0.24, 18.0, 58.0)

	AudioManager.play_sfx("sfx_crit" if is_crit else "sfx_hit_mob", 0.86 if is_crit else 0.78)
	var spark_col: Color = Color(1.0, 0.90, 0.28) if is_crit else (Color(0.55, 1.0, 0.42) if monster_id == "rexy_boss" else Color(0.84, 0.50, 1.0))
	EntityVFX.spawn_hit_sparks(
		get_parent(),
		global_position + Vector2(0.0, -30.0),
		spark_col,
		Color.WHITE,
		11 if is_crit else 7,
		knockback_dir,
		125.0 if is_crit else 92.0
	)
	var text_col: Color = Color(1.0, 0.90, 0.22) if is_crit else (Color(0.82, 0.45, 1.0) if (poison_dps > 0 and poison_duration > 0.0) else Color.WHITE)
	EntityVFX.spawn_floating_text(
		get_parent(),
		global_position + Vector2(0.0, -60.0),
		("★%d!" % dmg) if is_crit else ("-%d" % dmg),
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
	rect.size = Vector2(42.0, 44.0)
	_collision_shape.shape = rect
	_collision_shape.position = Vector2(0.0, -22.0)
	add_child(_collision_shape)

	_hurtbox_area = Area2D.new()
	_hurtbox_area.name = "ContactArea"
	_hurtbox_area.collision_layer = 0
	_hurtbox_area.collision_mask = 2
	_hurtbox_area.monitoring = true
	_hurtbox_area.monitorable = false
	var hurt_shape := CollisionShape2D.new()
	var hurt_rect := RectangleShape2D.new()
	hurt_rect.size = Vector2(46.0, 44.0)
	hurt_shape.shape = hurt_rect
	hurt_shape.position = Vector2(0.0, -22.0)
	_hurtbox_area.add_child(hurt_shape)
	add_child(_hurtbox_area)


func _apply_boss_def() -> void:
	var def: Dictionary = DataRegistry.get_monster(monster_id)
	if def.is_empty():
		def = DataRegistry.get_monster("venom_king_boss")
		monster_id = "venom_king_boss"

	boss_name = String(def.get("name", "剧毒史莱姆王"))
	max_hp = maxi(1, int(def.get("max_hp", 240)))
	current_hp = max_hp
	contact_damage = maxi(1, int(def.get("damage", 22)))
	move_speed = float(def.get("move_speed", 78.0))
	jump_velocity = float(def.get("jump_velocity", -260.0))
	jump_interval = maxf(0.8, float(def.get("jump_interval", 1.8)))
	summon_interval = maxf(3.0, float(def.get("summon_interval", 8.0)))
	summon_monster_id = String(def.get("summon_monster_id", "venom_slime"))
	contact_poison_duration = float(def.get("poison_duration", 3.0))
	coin_drop = int(def.get("coin_drop", 120))
	drops = def.get("drops", [])

	var fw: int = int(def.get("frame_width", 64))
	var fh: int = int(def.get("frame_height", 64))

	if _sprite != null:
		var sheet_path: String = String(def.get("sprite_sheet", "res://assets/sprites/boss_venom_king_sheet.png"))
		var tex: Texture2D = DataRegistry.load_texture(sheet_path)
		if tex == null:
			tex = EntityVFX.make_fallback_sheet(fw, fh, 4, Color(0.48, 0.18, 0.72, 1.0))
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

	if global_position.y > 820.0:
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

	# Periodic venom_slime summoning while engaged
	if player != null and dist_to_player <= ENGAGE_RANGE + 40.0:
		_summon_timer -= delta
		if _summon_timer <= 0.0:
			_summon_timer = summon_interval
			_try_summon_minion()

	var was_in_air_slam: bool = (_state == BossState.AIR_SLAM)
	_update_boss_ai(delta, player, dist_to_player)

	velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)
	move_and_slide()

	if was_in_air_slam and is_on_floor():
		_trigger_slam_impact(player)

	_handle_wall_collisions()
	_check_player_contact(player)
	_update_visuals(delta)


func _update_boss_ai(delta: float, player: Node2D, dist_to_player: float) -> void:
	match _state:
		BossState.IDLE_CHASE:
			if is_on_floor():
				velocity.x = move_toward(velocity.x, 0.0, 260.0 * delta)
				if player == null or dist_to_player > ENGAGE_RANGE + 80.0:
					return
				_jump_timer -= delta
				if _jump_timer <= 0.0:
					var dx: float = player.global_position.x - global_position.x
					_facing_dir = 1.0 if dx >= 0.0 else -1.0
					if _hops_until_slam <= 0:
						_state = BossState.CHARGE_SLAM
						_charge_timer = 0.55
						_hops_until_slam = 2
					else:
						_hops_until_slam -= 1
						velocity.y = jump_velocity * 0.85
						velocity.x = _facing_dir * move_speed * 1.45
						_jump_timer = jump_interval
						AudioManager.play_sfx("sfx_slime_jump", 0.72)

		BossState.CHARGE_SLAM:
			velocity.x = move_toward(velocity.x, 0.0, 320.0 * delta)
			if player != null:
				_facing_dir = 1.0 if (player.global_position.x >= global_position.x) else -1.0
			_charge_timer -= delta
			if _charge_timer <= 0.0:
				_state = BossState.AIR_SLAM
				velocity.y = jump_velocity * 1.28
				var horizontal_pull: float = _facing_dir * move_speed * 1.65
				if player != null:
					var dx: float = clampf(player.global_position.x - global_position.x, -170.0, 170.0)
					horizontal_pull = dx * 1.25
				velocity.x = horizontal_pull
				AudioManager.play_sfx("sfx_slime_jump", 0.58)

		BossState.AIR_SLAM:
			# Slam descends rapidly once past apex
			if velocity.y > 0.0:
				velocity.y = minf(velocity.y + 380.0 * delta, MAX_FALL_SPEED + 60.0)


func _trigger_slam_impact(player: Node2D) -> void:
	_state = BossState.IDLE_CHASE
	_jump_timer = jump_interval
	velocity.x *= 0.3
	_recoil_scale = Vector2(1.30, 0.72)
	AudioManager.play_sfx("sfx_hit_mob", 0.56)
	EventBus.camera_shake_requested.emit(5.8, 0.24)
	var shock_col: Color = Color(0.96, 0.62, 0.24, 0.95) if monster_id == "rexy_boss" else Color(0.55, 0.96, 0.35, 0.95)
	EntityVFX.spawn_shockwave(
		get_parent(),
		global_position,
		shock_col,
		SLAM_SHOCKWAVE_RADIUS
	)
	EntityVFX.spawn_hit_sparks(
		get_parent(),
		global_position + Vector2(0.0, -6.0),
		shock_col,
		Color.WHITE,
		10,
		0.0,
		110.0
	)

	if player != null and player.has_method("take_damage"):
		var dx: float = player.global_position.x - global_position.x
		var dy: float = absf(player.global_position.y - global_position.y)
		if absf(dx) <= SLAM_SHOCKWAVE_RADIUS and dy <= 42.0:
			var kb: float = signf(dx)
			if absf(kb) < 0.01:
				kb = _facing_dir
			var slam_damage: int = contact_damage + 2
			player.take_damage(slam_damage, kb, contact_poison_duration, true, true)


func _try_summon_minion() -> void:
	# Prune freed/dead minions first
	var alive: Array[Node] = []
	for m in _summoned_minions:
		if is_instance_valid(m) and not m.is_queued_for_deletion():
			alive.append(m)
	_summoned_minions = alive

	if _summoned_minions.size() >= MAX_SUMMONED_MINIONS:
		return

	var parent_node: Node = get_parent()
	if parent_node == null:
		return

	var minion := MONSTER_SCENE.instantiate() as Node2D
	if minion == null:
		return
	var offset_x: float = randf_range(-42.0, 42.0)
	if absf(offset_x) < 16.0:
		offset_x = 28.0 * _facing_dir
	var spawn_world: Vector2 = global_position + Vector2(offset_x, -16.0)
	minion.position = (parent_node as Node2D).to_local(spawn_world) if parent_node is Node2D else spawn_world
	if minion.has_method("setup_monster"):
		minion.setup_monster(summon_monster_id)
	parent_node.call_deferred("add_child", minion)
	_summoned_minions.append(minion)

	AudioManager.play_sfx("sfx_slime_jump", 0.85)
	var summon_def: Dictionary = DataRegistry.get_monster(summon_monster_id)
	var summon_name: String = String(summon_def.get("name", "小怪"))
	EntityVFX.spawn_floating_text(
		parent_node,
		global_position + Vector2(0.0, -64.0),
		"召唤 %s!" % summon_name,
		Color(1.0, 0.72, 0.38) if monster_id == "rexy_boss" else Color(0.76, 0.48, 1.0)
	)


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
				collider.take_wall_damage(maxi(14, contact_damage * 2))
				_wall_attack_cooldown = 0.75
				break


func _check_player_contact(player: Node2D) -> void:
	if _hurtbox_area != null:
		for body in _hurtbox_area.get_overlapping_bodies():
			if body.is_in_group("player") and body.has_method("take_damage"):
				var kb: float = signf(body.global_position.x - global_position.x)
				if absf(kb) < 0.01:
					kb = _facing_dir
				body.take_damage(contact_damage, kb, contact_poison_duration, true, true)
				return
	if player != null and player.has_method("take_damage"):
		var delta_vec: Vector2 = (player.global_position + Vector2(0.0, -12.0)) - (global_position + Vector2(0.0, -22.0))
		if delta_vec.length() <= 26.0:
			var kb: float = signf(delta_vec.x)
			if absf(kb) < 0.01:
				kb = _facing_dir
			player.take_damage(contact_damage, kb, contact_poison_duration, true, true)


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
			global_position + Vector2(0.0, -60.0),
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
		BossState.CHARGE_SLAM:
			_sprite.frame = 1
			base_scale = Vector2(1.20, 0.80)
		BossState.AIR_SLAM:
			_sprite.frame = 2 if velocity.y < 0.0 else 3
			base_scale = Vector2(0.90, 1.12)
		BossState.IDLE_CHASE:
			base_scale = Vector2.ONE
			if not is_on_floor():
				_sprite.frame = 2 if velocity.y < 0.0 else 3
			else:
				_anim_timer += delta * 2.8
				_sprite.frame = int(_anim_timer) % 2

	_sprite.scale = Vector2(base_scale.x * _recoil_scale.x, base_scale.y * _recoil_scale.y)

	if _hurt_flash_timer > 0.0:
		_hurt_flash_timer = maxf(0.0, _hurt_flash_timer - delta)
		_sprite.modulate = Color(2.4, 2.4, 2.4, 1.0)
	elif _state == BossState.CHARGE_SLAM:
		_sprite.modulate = Color(1.30, 0.95, 0.65, 1.0) if monster_id == "rexy_boss" else Color(0.85, 1.35, 0.65, 1.0)
	elif _poison_timer > 0.0:
		_sprite.modulate = Color(0.88, 0.62, 1.0, 1.0)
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
	EventBus.camera_shake_requested.emit(7.0, 0.30)
	EntityVFX.spawn_hit_sparks(
		get_parent(),
		global_position + Vector2(0.0, -30.0),
		Color(1.0, 0.85, 0.30),
		Color.WHITE,
		18,
		0.0,
		140.0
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
				# Burst multi-item boss drops across a celebratory arc
				if drop_item_id == "venom_fang" and qty > 1:
					for _i in range(qty):
						_spawn_single_loot(parent_node, drop_item_id, 1)
				else:
					_spawn_single_loot(parent_node, drop_item_id, qty)

	EventBus.monster_killed.emit(monster_id, global_position)
	EventBus.toast_requested.emit("★ 讨伐成功！%s 已被击败！" % boss_name)
	queue_free()


func _spawn_single_loot(parent_node: Node, drop_item_id: String, qty: int) -> void:
	var loot := LOOT_DROP_SCENE.instantiate() as Node2D
	if loot == null:
		return
	var spawn_world: Vector2 = global_position + Vector2(randf_range(-20.0, 20.0), -20.0)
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
